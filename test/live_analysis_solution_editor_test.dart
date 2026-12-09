import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_draft.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_editing.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/team_solution_store.dart';

/// Own solutions, steps E2–E6 (docs/implementation/live-analysis-solution-
/// editor.md): the list under Analysinnehåll and the form.
void main() {
  final bundled = Map<String, dynamic>.from(
    jsonDecode(
          File('assets/live_analysis/teamzone_example.json').readAsStringSync(),
        )
        as Map,
  );

  Future<_Library> open(
    WidgetTester tester, {
    Set<String> may = const {'team'},
    Size size = const Size(420, 900),
    Map<String, dynamic>? team,
  }) async {
    final source = _Library(may);
    if (team != null) source.seed('team', team);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sv'),
        supportedLocales: const [Locale('sv'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: ContentLibraryView(
            teamId: 'team',
            source: source,
            loadBase: () async => bundled,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('content-solutions')));
    await tester.pumpAndSettle();
    return source;
  }

  /// Scrolls [target] into view, building it first in a lazy list.
  Future<void> reveal(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      final list = ['sol-question-list', 'sol-form', 'sol-list']
          .map((key) => find.byKey(Key(key)))
          .firstWhere((finder) => finder.evaluate().isNotEmpty);
      final scrollable = find
          .descendant(of: list, matching: find.byType(Scrollable))
          .first;
      // From the top down, moving the list itself: a drag could land on a
      // text field that scrolls on its own.
      final position = tester.state<ScrollableState>(scrollable).position;
      position.jumpTo(0);
      await tester.pumpAndSettle();
      while (target.evaluate().isEmpty &&
          position.pixels < position.maxScrollExtent) {
        position.jumpTo(
          (position.pixels + 200).clamp(0, position.maxScrollExtent),
        );
        await tester.pumpAndSettle();
      }
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    await reveal(tester, target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Saves; a warning (same answers as another) is passed.
  Future<void> save(WidgetTester tester) async {
    await tap(tester, 'sol-save');
    final anyway = find.byKey(const Key('sol-save-anyway'));
    if (anyway.evaluate().isNotEmpty) {
      await tester.tap(anyway);
      await tester.pumpAndSettle();
    }
  }

  Future<void> type(WidgetTester tester, String key, String text) async {
    final target = find.byKey(Key(key));
    await reveal(tester, target);
    await tester.enterText(target, text);
    // A focused field pulls the list back to itself.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  Future<String> origin(WidgetTester tester, String id) async {
    final target = find.byKey(Key('sol-origin-$id'));
    await reveal(tester, target);
    final chip = tester.widget<Chip>(target);
    return (chip.label as Text).data!;
  }

  Map<String, dynamic> response(_Library source, String id) =>
      Map<String, dynamic>.from(
        (source.imported.last.$2['responses'] as List).singleWhere(
              (r) => r['id'] == id,
            )
            as Map,
      );

  testWidgets('a new solution on a small phone, saved in the team package', (
    tester,
  ) async {
    final source = await open(tester, size: const Size(360, 640));
    expect(await origin(tester, 'resp.close_inside'), 'TeamZone');
    await tap(tester, 'sol-new');

    // Nothing filled in: explained, not saved.
    await save(tester);
    expect(find.byKey(const Key('sol-issues')), findsOneWidget);
    expect(source.imported, isEmpty);

    await tap(tester, 'sol-area-build_up');
    await type(tester, 'sol-command', 'Stäng kanten');
    await type(tester, 'sol-name', 'Stäng kanten högt');
    await type(tester, 'sol-instruction', 'Yttern pressar utifrån och in.');
    await tap(tester, 'sol-add-requires');
    await tap(tester, 'sol-area-group-build_up');
    await tap(tester, 'sol-q-q.build_up.type');
    await tap(tester, 'sol-a-short');
    await tap(tester, 'sol-pick-done');
    await reveal(tester, find.byKey(const Key('sol-preview')));
    expect(
      find.descendant(
        of: find.byKey(const Key('sol-preview')),
        matching: find.text('STÄNG KANTEN'),
      ),
      findsOneWidget,
    );
    expect(find.text('Visas när: Kort'), findsOneWidget);
    await save(tester);

    final package = source.imported.single;
    expect(package.$1, 'team');
    expect(package.$2['package']['key'], 'team.team');
    expect(package.$2['package']['version'], '1.0.0');
    final saved = (package.$2['responses'] as List).single as Map;
    expect(saved['id'], startsWith('resp.team.stang_kanten-'));
    expect(saved['requires'], [
      {
        'answer': {
          'question': 'q.build_up.type',
          'in': ['short'],
        },
      },
    ]);
    expect(find.text('Sparad. Gäller från nästa match.'), findsOneWidget);
    expect(await origin(tester, '${saved['id']}'), 'Lagets');
  });

  testWidgets('rewrite TeamZone\'s, then back to the original', (tester) async {
    final source = await open(tester);
    await tap(tester, 'sol-row-resp.close_inside');
    await tap(tester, 'sol-act-rewrite');
    // What it builds on is filled in.
    final kept = find.byKey(const Key('sol-requires-q.wide.path'));
    await reveal(tester, kept);
    expect(kept, findsOneWidget);
    await type(tester, 'sol-command', 'Stäng in');
    await save(tester);
    expect(response(source, 'resp.close_inside')['command']['sv'], 'STÄNG IN');
    expect(await origin(tester, 'resp.close_inside'), 'Omskriven');

    await tap(tester, 'sol-row-resp.close_inside');
    await tap(tester, 'sol-act-restore');
    expect(source.imported.last.$2['responses'], isEmpty);
    expect(source.imported.last.$2['package']['version'], '1.0.1');
    expect(await origin(tester, 'resp.close_inside'), 'TeamZone');
  });

  testWidgets('hide one for the team and show it again', (tester) async {
    final source = await open(tester);
    await tap(tester, 'sol-row-resp.close_inside');
    await tap(tester, 'sol-act-hide');
    expect(response(source, 'resp.close_inside')['hidden'], isTrue);
    expect(await origin(tester, 'resp.close_inside'), 'Dold');

    await tap(tester, 'sol-row-resp.close_inside');
    await tap(tester, 'sol-act-show');
    expect(source.imported.last.$2['responses'], isEmpty);
    expect(await origin(tester, 'resp.close_inside'), 'TeamZone');
  });

  testWidgets('an own one is deleted after a question', (tester) async {
    final source = await open(tester);
    await tap(tester, 'sol-new');
    await tap(tester, 'sol-area-on_loss');
    await type(tester, 'sol-command', 'Direkt');
    await type(tester, 'sol-name', 'Spela direkt');
    await type(tester, 'sol-instruction', 'Första passningen framåt.');
    await tap(tester, 'sol-add-requires');
    await tap(tester, 'sol-area-group-on_loss');
    await tap(tester, 'sol-q-q.on_loss.type');
    await tap(tester, 'sol-a-retreat');
    await tap(tester, 'sol-pick-done');
    await save(tester);
    final id =
        '${(source.imported.single.$2['responses'] as List).single['id']}';

    await tap(tester, 'sol-row-$id');
    await tap(tester, 'sol-act-delete');
    await tap(tester, 'sol-delete-confirm');
    expect(source.imported.last.$2['responses'], isEmpty);
    expect(find.byKey(Key('sol-row-$id')), findsNothing);
  });

  // Found on the test site 2026-12-09: with the team's package there (the
  // Eksjö one), a new solution must keep what is in it.
  testWidgets('a new solution keeps what the team package has', (tester) async {
    final eksjo = Map<String, dynamic>.from(
      jsonDecode(
            File('docs/content/packages/eksjo-a.team.json').readAsStringSync(),
          )
          as Map,
    );
    final source = await open(tester, team: eksjo);
    expect(await origin(tester, 'resp.lock_wide'), 'Omskriven');
    await tap(tester, 'sol-new');
    await tap(tester, 'sol-area-on_loss');
    await type(tester, 'sol-command', 'Direkt');
    await type(tester, 'sol-name', 'Spela direkt');
    await type(tester, 'sol-instruction', 'Första passningen framåt.');
    await tap(tester, 'sol-add-requires');
    await tap(tester, 'sol-area-group-on_loss');
    await tap(tester, 'sol-q-q.on_loss.type');
    await tap(tester, 'sol-a-retreat');
    await tap(tester, 'sol-pick-done');
    await save(tester);
    final saved = source.imported.single.$2;
    expect(saved['package']['key'], 'eksjo.a');
    expect(saved['package']['version'], '1.0.1');
    expect(saved['principles'], eksjo['principles']);
    expect(
      [for (final r in saved['responses'] as List) r['id']],
      ['resp.lock_wide', startsWith('resp.team.direkt-')],
    );
  });

  // 2026-12-09: a save that failed after the form had closed lost the
  // coach's solution. The form now stays open with what went wrong.
  testWidgets('a failed save keeps the form and what was written', (
    tester,
  ) async {
    final source = await open(tester);
    source.refuse = 'analysis_content_version_exists';
    await tap(tester, 'sol-new');
    await tap(tester, 'sol-area-press');
    await type(tester, 'sol-command', 'Ensam press');
    await type(tester, 'sol-name', 'Ensam press');
    // The field stops at what the package takes.
    await type(tester, 'sol-instruction', 'x' * 301);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('sol-instruction')))
          .controller!
          .text,
      hasLength(300),
    );
    await type(tester, 'sol-instruction', 'Nian pressar ensam.');
    await tap(tester, 'sol-add-requires');
    await tap(tester, 'sol-area-group-press');
    await tap(tester, 'sol-q-q.press.height');
    await tap(tester, 'sol-a-high');
    await tap(tester, 'sol-pick-done');
    await save(tester);
    expect(find.byKey(const Key('sol-form')), findsOneWidget);
    expect(
      find.textContaining('Någon annan sparade samtidigt'),
      findsOneWidget,
    );
    expect(source.imported, isEmpty);

    // Saved on the next try; the form closes.
    await save(tester);
    expect(find.byKey(const Key('sol-form')), findsNothing);
    expect(
      (source.imported.single.$2['responses'] as List).single['command']['sv'],
      'ENSAM PRESS',
    );
    expect(find.text('Sparad. Gäller från nästa match.'), findsOneWidget);
  });

  // E6: the club admin writes the club's solutions; every team gets them
  // and may rewrite them for itself.
  testWidgets('the club level: saved for the club, seen by the team', (
    tester,
  ) async {
    final source = await open(tester, may: {'team', 'club'});
    await tester.tap(find.text('Klubben'));
    await tester.pumpAndSettle();
    await tap(tester, 'sol-row-resp.close_inside');
    await tap(tester, 'sol-act-rewrite');
    await type(tester, 'sol-command', 'Klubbstäng');
    await save(tester);
    expect(source.imported.last.$1, 'club');
    expect(source.imported.last.$2['package']['key'], 'club.solutions');
    expect(
      find.text('Sparad för klubben. Gäller lagens nästa match.'),
      findsOneWidget,
    );
    expect(await origin(tester, 'resp.close_inside'), 'Omskriven');

    // The switch is at the top of the list.
    await reveal(tester, find.text('Laget'));
    await tester.tap(find.text('Laget'));
    await tester.pumpAndSettle();
    expect(await origin(tester, 'resp.close_inside'), 'Klubbens');
    await tap(tester, 'sol-row-resp.close_inside');
    await tap(tester, 'sol-act-rewrite');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('sol-command')))
          .controller!
          .text,
      'KLUBBSTÄNG',
    );
    await type(tester, 'sol-command', 'Lagstäng');
    await save(tester);
    expect(source.imported.last.$1, 'team');
    expect(await origin(tester, 'resp.close_inside'), 'Omskriven');
  });

  testWidgets('without the club right: no level switch', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('sol-scope')), findsNothing);
  });

  /// A page with one button that opens the form from a match (E4, E5).
  Future<_Library> fromMatch(
    WidgetTester tester,
    SolutionDraft? Function(TeamSolutionStore store) start, {
    Set<String> may = const {'team'},
  }) async {
    final source = _Library(may);
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sv'),
        supportedLocales: const [Locale('sv'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const Key('go'),
              onPressed: () => editTeamSolution(
                context,
                teamId: 'team',
                start: start,
                source: source,
                loadBase: () async => bundled,
              ),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('go')));
    await tester.pumpAndSettle();
    return source;
  }

  // E4: Skriv om för laget from the solution sheet in a match.
  testWidgets('rewritten for the team from the match', (tester) async {
    final source = await fromMatch(
      tester,
      (store) =>
          SolutionDraft.fromJson(store.solution('resp.close_inside')!.json),
    );
    expect(find.byKey(const Key('sol-form')), findsOneWidget);
    await type(tester, 'sol-command', 'Stäng in');
    await save(tester);
    expect(find.byKey(const Key('sol-form')), findsNothing);
    expect(response(source, 'resp.close_inside')['command']['sv'], 'STÄNG IN');
    expect(
      find.text('Sparad för laget. Gäller från nästa match.'),
      findsOneWidget,
    );
  });

  testWidgets('from the match without the right: said, no form', (
    tester,
  ) async {
    await fromMatch(tester, (store) => SolutionDraft(), may: const {});
    expect(find.byKey(const Key('sol-form')), findsNothing);
    expect(find.text('Du får inte ändra lagets lösningar.'), findsOneWidget);
  });

  // E5: Spara som lösning on an own instruction after the match.
  testWidgets('an own instruction saved as a solution', (tester) async {
    final source = await fromMatch(
      tester,
      (store) => draftFromOwn(
        area: 'press',
        command: 'Ensam press',
        instruction: 'Nian pressar ensam.',
        answers: {
          'q.press.height': ['high'],
        },
        content: store.content,
      ),
    );
    // Area, text and what it builds on are filled in.
    await reveal(tester, find.byKey(const Key('sol-requires-q.press.height')));
    expect(
      find.byKey(const Key('sol-requires-q.press.height')),
      findsOneWidget,
    );
    await save(tester);
    final saved = (source.imported.single.$2['responses'] as List).single;
    expect(saved['command']['sv'], 'ENSAM PRESS');
    expect(saved['area'], 'press');
    expect(saved['instruction']['sv'], 'Nian pressar ensam.');
    expect(saved['id'], startsWith('resp.team.ensam'));
  });

  testWidgets('without the right to plan: the list only', (tester) async {
    final source = await open(tester, may: const {});
    expect(find.byKey(const Key('sol-new')), findsNothing);
    await tester.tap(find.byKey(const Key('sol-row-resp.close_inside')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sol-act-rewrite')), findsNothing);
    expect(source.imported, isEmpty);
  });
}

/// The server's packages: an import makes a new active version and
/// retires the one before with the same key.
class _Library implements ContentLibrarySource {
  _Library(this.may);
  final Set<String> may;
  final rows = <Map<String, dynamic>>[];
  final packages = <String, Map<String, dynamic>>{};
  final imported = <(String, Map<String, dynamic>)>[];

  /// The next import is refused with this reason.
  String? refuse;

  /// A package already on the server.
  void seed(String scope, Map<String, dynamic> content) {
    final id = 'seed${packages.length}';
    packages[id] = content;
    rows.add({
      'id': id,
      'scope': scope,
      'key': content['package']['key'],
      'version': content['package']['version'],
      'status': 'active',
      'title': content['package']['title'],
    });
  }

  @override
  Future<ContentLibrary> list(String teamId) async => ContentLibrary.fromJson({
    'may_import': {for (final scope in may) scope: true},
    'packages': rows,
  });

  @override
  Future<Map<String, dynamic>> export(String packageId, String teamId) async =>
      Map<String, dynamic>.from(
        jsonDecode(jsonEncode(packages[packageId])) as Map,
      );

  @override
  Future<Map<String, dynamic>> import(
    String scope,
    String? teamId,
    Map<String, dynamic> content,
  ) async {
    final no = refuse;
    if (no != null) {
      refuse = null;
      throw ContentImportRejected(no);
    }
    final copy = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(content)) as Map,
    );
    imported.add((scope, copy));
    for (final row in rows) {
      if (row['scope'] == scope && row['key'] == copy['package']['key']) {
        row['status'] = 'retired';
      }
    }
    final id = 'p${imported.length}';
    packages[id] = copy;
    rows.add({
      'id': id,
      'scope': scope,
      'key': copy['package']['key'],
      'version': copy['package']['version'],
      'status': 'active',
      'title': copy['package']['title'],
    });
    return const {};
  }

  @override
  Future<void> retire(String packageId) async {}
}
