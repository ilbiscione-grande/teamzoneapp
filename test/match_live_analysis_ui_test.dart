import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/app/teamzone_app.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/identity/identity_models.dart';
import 'package:teamzone_app/src/core/identity/identity_services.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:teamzone_app/src/features/calendar/calendar_services.dart';
import 'package:teamzone_app/src/features/match/match_models.dart';
import 'package:teamzone_app/src/features/match/match_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_profile.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/match_plan_services.dart';
import 'package:teamzone_app/src/features/team_development/team_development_services.dart';
import 'package:teamzone_app/src/features/workspaces/module_services.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('Geist')
      ..addFont(rootBundle.load('assets/fonts/Geist/Geist-Regular.ttf'));
    await font.load();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // These are the old Analys; Live Analysis 2.0 has its own tests.
    LiveAnalysis2.enabled = false;
  });

  /// A match begun with the old method (T3 §14): it keeps the old view.
  void beganTheOldWay(FakeAnalysisServer server) {
    server.items['old-1'] =
        AnalysisItem(
            id: 'old-1',
            kind: 'flag',
            recordedAt: DateTime.utc(2026, 12, 4, 17),
            definitionSnapshot: const {'sv': 'Press', 'en': 'Press'},
            detail: const {
              'type': 'problem',
              'area': 'press',
              'content': 'teamzone.example@0.7.0',
            },
            status: 'resolved',
          ).toRecordJson()
          ..['state'] = 'active'
          ..['revision'] = 1
          ..['updated_at'] = '2026-12-04T17:00:00.000Z'
          ..['received_at'] = '2026-12-04T17:00:00.000Z';
  }

  /// Opens the played match in Live, as a leader would.
  Future<void> openLive(
    WidgetTester tester,
    FakeAnalysisServer server, {
    Size size = const Size(700, 1400),
    MatchServices? match,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TeamZoneApp(
        environment: const AppEnvironment(name: 'verification'),
        locale: const Locale('sv'),
        services: AppServices(
          identity: _Identity(),
          modules: _Modules(),
          calendar: _Calendar(server),
          match: match ?? _Match(),
          isConfigured: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('drawer-workspace-match_workspace')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spelade'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Yesterday United'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('module-match-phase')),
        matching: find.text('Live'),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Opens Analys. In the first period the guided start comes first; the
  /// tests of the full Analys go on to Fri registrering.
  Future<void> openAnalysis(WidgetTester tester, {bool guide = false}) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('match-live-part')),
        matching: find.text('Analys'),
      ),
    );
    await tester.pumpAndSettle();
    final free = find.byKey(const Key('analysis-guide-free'));
    if (!guide && free.evaluate().isNotEmpty) {
      await tester.tap(free);
      await tester.pumpAndSettle();
    }
  }

  // Screenshots of Live at the sizes the layout must hold (run with
  // --dart-define=SCREENS=<folder>); skipped otherwise.
  const screens = String.fromEnvironment('SCREENS');
  testWidgets('screenshots of Live at eight sizes', (tester) async {
    LiveAnalysis2.enabled = true;
    // Real time runs here (toImage), so the deep-link stream starts.
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    addTearDown(() => LiveAnalysis2.enabled = false);
    await tester.runAsync(() async {
      for (final (family, files) in [
        ('Geist', ['Regular', 'Medium', 'SemiBold', 'Bold']),
        (
          'BricolageGrotesque',
          ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'],
        ),
      ]) {
        final loader = FontLoader(family);
        for (final file in files) {
          loader.addFont(
            rootBundle.load('assets/fonts/$family/$family-$file.ttf'),
          );
        }
        await loader.load();
      }
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File(const String.fromEnvironment('ICON_FONT')).readAsBytesSync(),
            ),
          ),
        );
      await icons.load();
    });
    final server = FakeAnalysisServer();
    _seed(server);
    // S5 (2026-12-14): a free player seen once – a way towards HITTA
    // FRIA – and a problem the coach picked.
    for (final (id, kind, key, detail, status) in [
      (
        'x1000000',
        'answer',
        'q.press.free_player',
        <String, dynamic>{
          'values': ['fb'],
          'content': 'teamzone.example@0.7.0',
        },
        'current',
      ),
      (
        'x2000000',
        'flag',
        'our_build_up',
        <String, dynamic>{
          'type': 'problem',
          'area': 'our_build_up',
          'situation': 'sit.stuck_build_up',
          'content': 'teamzone.example@0.7.0',
        },
        'open',
      ),
    ]) {
      const at = '2026-12-04T18:20:00.000Z';
      server.items[id] = {
        'id': id,
        'kind': kind,
        'definition_key': key,
        'definition_snapshot': {'sv': 'Vi fastnar i uppspelet', 'en': key},
        'recorded_at': at,
        'updated_at': at,
        'detail': detail,
        'related_ids': <String>[],
        'status': status,
        'state': 'active',
        'revision': 1,
      };
    }
    await openLive(tester, server);
    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      final view = tester.binding.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final size = tester.view.physicalSize;
      await tester.runAsync(() async {
        final image = await layer.toImage(Offset.zero & size);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$screens/$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    for (final (w, h) in [
      (360.0, 640.0),
      (390.0, 844.0),
      (844.0, 390.0),
      (768.0, 1024.0),
      (1024.0, 768.0),
      (1280.0, 800.0),
      (1366.0, 768.0),
      (1920.0, 1080.0),
    ]) {
      tester.view.physicalSize = Size(w, h);
      await tester.pumpAndSettle();
      final part = find.byKey(const Key('match-live-part'));
      // Rapportering first, then Analys.
      if (find
          .byKey(const Key('match-live-compact-header'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(
          find.descendant(
            of: part,
            matching: find.byIcon(Icons.scoreboard_outlined),
          ),
        );
        await tester.pumpAndSettle();
      }
      final toggle = find.byKey(const Key('live-panel-toggle'));
      if (toggle.evaluate().isNotEmpty) {
        // The shared workspace: with the reporting panel and without.
        // Named by what shows: the choice is kept from size to size.
        String named() => find.byKey(const Key('live-panel')).evaluate().isEmpty
            ? 'delad-utan-panel'
            : 'delad-med-panel';
        await shot('${w.toInt()}x${h.toInt()}-${named()}');
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        await shot('${w.toInt()}x${h.toInt()}-${named()}');
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        continue;
      }
      await shot('${w.toInt()}x${h.toInt()}-rapportering');
      if (part.evaluate().isEmpty) continue;
      await tester.tap(
        find
            .descendant(
              of: part,
              matching: find.byIcon(Icons.insights_outlined),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await shot('${w.toInt()}x${h.toInt()}-analys');
    }
  }, skip: screens.isEmpty);

  // T3 (2026-12-16): the tactical core's Matchläge, a match in progress
  // (Gullringen: 3-4-3, man, high), at phone, tablet and desktop sizes.
  testWidgets('screenshots of the core Matchläge (T3)', (tester) async {
    LiveAnalysis2.enabled = true;
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    addTearDown(() => LiveAnalysis2.enabled = false);
    await tester.runAsync(() async {
      for (final (family, files) in [
        ('Geist', ['Regular', 'Medium', 'SemiBold', 'Bold']),
        (
          'BricolageGrotesque',
          ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'],
        ),
      ]) {
        final loader = FontLoader(family);
        for (final file in files) {
          loader.addFont(
            rootBundle.load('assets/fonts/$family/$family-$file.ttf'),
          );
        }
        await loader.load();
      }
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File(const String.fromEnvironment('ICON_FONT')).readAsBytesSync(),
            ),
          ),
        );
      await icons.load();
    });
    final server = FakeAnalysisServer()..canDecide = true;
    const key = 'teamzone.core@1.2.0#b3275b1a7af7';
    var n = 0;
    void put(
      String kind,
      String? definition,
      Map<String, dynamic> detail, {
      String? status,
      List<String> related = const [],
      Map<String, dynamic> snapshot = const {'sv': '', 'en': ''},
      int seconds = 0,
    }) {
      final id = 'c${(++n).toString().padLeft(7, '0')}';
      final at = DateTime.utc(2026, 12, 4, 18).add(Duration(seconds: n));
      server.items[id] = {
        'id': id,
        'kind': kind,
        'definition_key': definition,
        'definition_snapshot': snapshot,
        'recorded_at': at.toIso8601String(),
        'updated_at': at.toIso8601String(),
        'elapsed_seconds': seconds,
        'display_minute': "${seconds ~/ 60 + 1}'",
        'detail': {...detail, 'content': key},
        'related_ids': related,
        'status': status,
        'state': 'active',
        'revision': 1,
      };
    }

    for (final (q, v) in [
      ('q_base_formation', '4-2-3-1'),
      ('q_a_base_formation', '3-4-3'),
      ('q_a_base_type', 'man'),
      ('q_a_base_height', 'high'),
      ('q_b_base_structure', '3_2'),
      ('q_b_base_type', 'short'),
      ('q_a01', 'yes'),
    ]) {
      put('answer', q, {
        'values': [v],
      }, status: 'current');
    }
    const context = {
      'track': 'us',
      'answers': {
        'q_base_formation': ['4-2-3-1'],
        'q_a_base_formation': ['3-4-3'],
        'q_a_base_type': ['man'],
        'q_a_base_height': ['high'],
      },
    };
    for (final (response, command, track, status) in [
      ('s_a01', 'ROTERA', 'us', 'active'),
      ('s_b01', 'STÄNG MITTEN', 'them', 'active'),
      ('s_a02', 'ANVÄND MV', 'us', 'closed'),
    ]) {
      put(
        'decision',
        response,
        {
          'response': response,
          'track': track,
          'area': 'press',
          'instruction':
              'Låt 6:an och en 8:a byta yta – sök spelaren som blir fri.',
          'context': context,
          'active_from': 504,
        },
        status: status,
        snapshot: {
          'sv': command,
          'en': command,
          'command': {'sv': command, 'en': command},
        },
        seconds: 504,
      );
    }
    final rotera = server.items.keys.elementAt(7);
    for (final result in ['working', 'working', 'partly']) {
      put(
        'evaluation',
        's_a01',
        {'type': 'quick'},
        status: result,
        related: [rotera],
        seconds: 900,
      );
    }
    await openLive(tester, server);
    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      final view = tester.binding.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final size = tester.view.physicalSize;
      await tester.runAsync(() async {
        final image = await layer.toImage(Offset.zero & size);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$screens/t3-$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    for (final (w, h) in [
      (360.0, 640.0),
      (390.0, 844.0),
      (844.0, 390.0),
      (600.0, 960.0),
      (768.0, 1024.0),
      (1024.0, 768.0),
      (1366.0, 768.0),
      (1920.0, 1080.0),
    ]) {
      tester.view.physicalSize = Size(w, h);
      await tester.pumpAndSettle();
      final part = find.byKey(const Key('match-live-part'));
      if (part.evaluate().isNotEmpty &&
          find.byKey(const Key('core-body')).evaluate().isEmpty) {
        await tester.tap(
          find
              .descendant(
                of: part,
                matching: find.byIcon(Icons.insights_outlined),
              )
              .first,
        );
        await tester.pumpAndSettle();
      }
      await shot('${w.toInt()}x${h.toInt()}');
    }
    // A phone with an instruction opened, and De har bollen.
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('core-pill-$rotera')));
    await tester.pumpAndSettle();
    await shot('390x844-instruktion');
    await tester.tap(find.byKey(Key('core-pill-$rotera')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('De har bollen'));
    await tester.pumpAndSettle();
    await shot('390x844-de-har-bollen');
  }, skip: screens.isEmpty);

  testWidgets('the analysis row in Rapportering: off, on, one tap (M5)', (
    tester,
  ) async {
    LiveAnalysis2.enabled = true;
    addTearDown(() => LiveAnalysis2.enabled = false);
    final server = FakeAnalysisServer();
    beganTheOldWay(server);
    await openLive(tester, server);
    // Off by default.
    expect(find.byKey(const Key('report-strip')), findsNothing);
    await tester.tap(find.byKey(const Key('report-strip-toggle')));
    await tester.pumpAndSettle();
    final strip = find.byKey(const Key('report-strip'));
    expect(strip, findsOneWidget);
    // One thing: a question with one answer per tap.
    final answers = find.descendant(
      of: strip,
      matching: find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
              'report-strip-answer-',
            ),
      ),
    );
    expect(answers, findsWidgets);
    await tester.tap(answers.first);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(
      server.items.values.where((item) => item['kind'] == 'answer'),
      hasLength(1),
    );
    // Rapportering is still there, under the row.
    expect(
      find.byKey(const ValueKey('match-live-reporting-played')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('report-strip-close')));
    await tester.pumpAndSettle();
    expect(strip, findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('teamzone.analysis.live2.strip'), 'off');
  });

  group('the shared workspace on a wide screen (responsive R4)', () {
    // The app's own menu differs on a wide screen: open as on a tablet,
    // then widen the window.
    Future<void> openWide(
      WidgetTester tester,
      FakeAnalysisServer server,
    ) async {
      await openLive(tester, server);
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
    }

    Finder reporting() =>
        find.byKey(const ValueKey('match-live-reporting-played'));

    testWidgets('report and answer side by side, no tab to switch', (
      tester,
    ) async {
      LiveAnalysis2.enabled = true;
      addTearDown(() => LiveAnalysis2.enabled = false);
      final server = FakeAnalysisServer();
      await openWide(tester, server);
      // One header across both: no switch, no second score.
      expect(find.byKey(const Key('match-live-part')), findsNothing);
      expect(find.byKey(const Key('live-header')), findsOneWidget);
      expect(find.byKey(const Key('live2-header')), findsNothing);
      // The clock is run from the header, with the reporting's own rights.
      expect(find.byKey(const Key('live-primary')), findsOneWidget);
      // On from 1280 px, until the user says otherwise.
      final panel = find.byKey(const Key('live-panel'));
      expect(panel, findsOneWidget);
      expect(find.byKey(const Key('core-layout-wide')), findsOneWidget);
      // An event from the panel: its sheet opens, nothing else moves.
      await tester.tap(
        find.descendant(of: panel, matching: find.text('Hörna')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tapAt(const Offset(1300, 20));
      await tester.pumpAndSettle();
      // And an observation beside it, one tap.
      final answer = find.byKey(
        const Key('core-ground-q_a_base_formation-4-4-2'),
      );
      await tester.ensureVisible(answer);
      await tester.tap(answer);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(
        server.items.values.where((item) => item['kind'] == 'answer'),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the panel choice is kept on the device and across sizes', (
      tester,
    ) async {
      LiveAnalysis2.enabled = true;
      addTearDown(() => LiveAnalysis2.enabled = false);
      final server = FakeAnalysisServer();
      await openWide(tester, server);
      final panel = find.byKey(const Key('live-panel'));
      final toggle = find.byKey(const Key('live-panel-toggle'));
      expect(panel, findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('teamzone.analysis.live2.panel'), 'off');
      // Too narrow for the panel: tabs again; the choice is untouched.
      tester.view.physicalSize = const Size(900, 1200);
      await tester.pumpAndSettle();
      expect(toggle, findsNothing);
      expect(find.byKey(const Key('match-live-part')), findsOneWidget);
      expect(prefs.getString('teamzone.analysis.live2.panel'), 'off');
      // Wide again: still hidden, as chosen; on again where asked.
      tester.view.physicalSize = const Size(1920, 1080);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      // Between 1024 and 1280 it is off unless chosen – here it was.
      tester.view.physicalSize = const Size(1024, 768);
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('resizing during a match starts nothing over', (tester) async {
      LiveAnalysis2.enabled = true;
      addTearDown(() => LiveAnalysis2.enabled = false);
      final server = FakeAnalysisServer();
      await openWide(tester, server);
      final reportingState = tester.state(reporting());
      final answer = find.byKey(
        const Key('core-ground-q_a_base_formation-4-4-2'),
      );
      await tester.ensureVisible(answer);
      await tester.tap(answer);
      await tester.pumpAndSettle();
      for (final size in const [
        Size(390, 844),
        Size(844, 390),
        Size(768, 1024),
        Size(1920, 1080),
        Size(1366, 768),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size');
        // The same reporting all along: its clock, queue and counters.
        expect(tester.state(reporting()), same(reportingState));
      }
      // The analysis too: what was registered is where it was.
      final value = find.byKey(
        const Key('core-ground-value-q_a_base_formation'),
      );
      await tester.ensureVisible(value);
      expect(tester.widget<Text>(value).data, '4-4-2');
    });
  });

  testWidgets('Analys folds the match header into one row (M4)', (
    tester,
  ) async {
    LiveAnalysis2.enabled = true;
    addTearDown(() => LiveAnalysis2.enabled = false);
    final server = FakeAnalysisServer();
    // A standing tablet: Rapportering keeps the page's header there.
    await openLive(tester, server);
    expect(find.byKey(const Key('module-match-header')), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('match-live-part')),
        matching: find.text('Analys'),
      ),
    );
    await tester.pumpAndSettle();
    // Date and phases make room for the analysis; the switch stays.
    expect(find.byKey(const Key('module-match-header')), findsNothing);
    final head = find.byKey(const Key('match-live-compact-header'));
    expect(head, findsOneWidget);
    expect(tester.getSize(head).height, lessThanOrEqualTo(56));
    expect(find.byKey(const Key('core-ground-us')), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Förberedelse and Efteranalys are a menu away.
    await tester.tap(find.byKey(const Key('match-live-phases')));
    await tester.pumpAndSettle();
    expect(find.text('Efteranalys'), findsOneWidget);
    await tester.tapAt(const Offset(10, 600));
    await tester.pumpAndSettle();
    // Back to Rapportering: the header as before.
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('match-live-part')),
        matching: find.byIcon(Icons.scoreboard_outlined),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('module-match-header')), findsOneWidget);
    expect(head, findsNothing);
  });

  testWidgets('Live Analysis 2.0 is Analys where it is on (step 1e)', (
    tester,
  ) async {
    LiveAnalysis2.enabled = true;
    addTearDown(() => LiveAnalysis2.enabled = false);
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('match-live-part')),
        matching: find.text('Analys'),
      ),
    );
    await tester.pumpAndSettle();
    // A new match: the tactical core's Matchläge (T3), not the old
    // guide or Observera; both tracks side by side on a tablet.
    expect(find.byKey(const Key('core-ground-us')), findsOneWidget);
    expect(find.byKey(const Key('core-ground-them')), findsOneWidget);
    expect(find.byKey(const Key('analysis-guide')), findsNothing);
    expect(find.byKey(const Key('analysis-view')), findsNothing);
    final formation = find.byKey(
      const Key('core-ground-q_a_base_formation-4-3-3'),
    );
    await tester.ensureVisible(formation);
    await tester.tap(formation);
    await tester.pumpAndSettle();
    expect(server.items.values.single['kind'], 'answer');
    // Rapportering is where it was (an icon in the slim header).
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('match-live-part')),
        matching: find.byIcon(Icons.scoreboard_outlined),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the guided start: one question, one tap, then the picture', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester, guide: true);
    expect(find.byKey(const Key('analysis-guide')), findsOneWidget);
    expect(find.byKey(const Key('analysis-view')), findsNothing);
    expect(find.text('Deras formation'), findsOneWidget);
    expect(find.text('0/11'), findsOneWidget);

    // A formation is the opponent's structure in build-up.
    await tester.tap(find.byKey(const Key('analysis-guide-answer-4-3-3')));
    await tester.pumpAndSettle();
    final structure = server.items.values.single;
    expect(structure['kind'], 'structure');
    expect(structure['phase'], 'opp_build_up');
    expect(structure['detail'], {'formation': '4-3-3'});
    expect(find.text('Uppspel'), findsOneWidget);

    // Vet inte än: it comes back after the others.
    await tester.tap(find.byKey(const Key('analysis-guide-later')));
    await tester.pumpAndSettle();
    expect(find.text('De söker'), findsOneWidget);

    // Back to an earlier question: another answer changes it, nothing is
    // added.
    await tester.tap(
      find.byKey(const Key('analysis-guide-answer-opp_attack.seeks_winger')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pressar högt'), findsOneWidget);
    await tester.tap(find.byKey(const Key('analysis-guide-back')));
    await tester.pumpAndSettle();
    expect(find.text('De söker'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('analysis-guide-answer-opp_attack.seeks_striker')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pressar högt'), findsOneWidget);
    // What stands now (a replaced formation stays in the history).
    List<String?> active() => [
      for (final item in server.items.values)
        if (item['state'] == 'active' && item['status'] != 'replaced')
          item['definition_key'] as String?,
    ];
    expect(active(), ['formation:4-3-3', 'opp_attack.seeks_striker']);

    // The rest: press first line answered, the others skipped; Uppspel
    // comes back last.
    await tester.tap(
      find.byKey(const Key('analysis-guide-answer-opp_press.first_line_two')),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 7; i++) {
      await tester.tap(find.byKey(const Key('analysis-guide-skip')));
      await tester.pumpAndSettle();
    }
    expect(find.text('Uppspel'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('analysis-guide-answer-opp_attack.short_build_up')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('analysis-guide-picture')), findsOneWidget);
    expect(find.text('11/11'), findsOneWidget);
    expect(find.text('4-3-3'), findsOneWidget);
    // In the picture a tap changes the answer: 2 becomes 3.
    final three = find.byKey(
      const Key('analysis-guide-pick-opp_press.first_line_three'),
    );
    await tester.scrollUntilVisible(
      three,
      100,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('analysis-guide-picture')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(three);
    await tester.pumpAndSettle();
    expect(active(), contains('opp_press.first_line_three'));
    expect(active(), isNot(contains('opp_press.first_line_two')));
    expect(active(), hasLength(4));
    // The formation opens its question; another one replaces it.
    final formation = find.byKey(const Key('analysis-guide-change-formation'));
    await tester.scrollUntilVisible(
      formation,
      -100,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('analysis-guide-picture')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(formation);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('analysis-guide-answer-4-4-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('analysis-guide-picture')), findsOneWidget);
    expect(active(), contains('formation:4-4-2'));
    expect(active(), isNot(contains('formation:4-3-3')));

    // Fri registrering: the full Analys, and the guide can come back.
    final done = find.byKey(const Key('analysis-guide-done'));
    await tester.scrollUntilVisible(
      done,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('analysis-guide-picture')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('analysis-guide')), findsNothing);
    expect(find.byKey(const Key('analysis-view')), findsOneWidget);
    expect(
      find.byKey(
        const Key('analysis-observe-count-opp_press.first_line_three'),
      ),
      findsOneWidget, // The guide registered as Observera does.
    );
    await tester.tap(find.byKey(const Key('analysis-guide-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('analysis-guide-picture')), findsOneWidget);
  });

  const press = 'opp_press.man_oriented';

  testWidgets('one tap registers at the match time; it can be undone', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    // Rapportering is still there, Analys beside it.
    expect(find.byKey(const Key('match-live-part')), findsOneWidget);
    await openAnalysis(tester);
    expect(find.textContaining('2–1'), findsOneWidget);
    expect(find.textContaining("30+3'"), findsOneWidget);
    expect(find.text('Synkat'), findsOneWidget);

    await tester.tap(find.byKey(const Key('analysis-observe-$press')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('analysis-observe-count-$press')),
      findsOneWidget,
    );
    final saved = server.items.values.single;
    expect(saved['definition_key'], press);
    expect(saved['period'], 1);
    expect(saved['elapsed_seconds'], 32 * 60 + 10);
    expect(saved['display_minute'], '30+3');
    expect(saved['clock_source'], 'match_clock');
    expect(
      saved['definition_snapshot'],
      containsPair('sv', 'Manorienterad press'),
    );
    expect(find.byKey(const Key('analysis-last')), findsOneWidget);

    await tester.tap(find.byKey(const Key('analysis-last-undo')));
    await tester.pumpAndSettle();
    expect(saved['state'], 'voided');
    expect(
      find.byKey(const Key('analysis-observe-count-$press')),
      findsNothing,
    );
  });

  testWidgets('a long press asks for details first', (tester) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester);
    await tester.longPress(find.byKey(const Key('analysis-observe-$press')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('analysis-detail-number')),
      '9',
    );
    await tester.tap(find.byKey(const Key('analysis-detail-side-left')));
    await tester.enterText(
      find.byKey(const Key('analysis-detail-minute')),
      '12',
    );
    await tester.ensureVisible(find.byKey(const Key('analysis-detail-save')));
    await tester.tap(find.byKey(const Key('analysis-detail-save')));
    await tester.pumpAndSettle();
    final saved = server.items.values.single;
    expect(saved['detail'], {'shirt_number': 9, 'side': 'left'});
    expect(saved['display_minute'], '12');
    expect(saved['clock_source'], 'manual');
  });

  testWidgets('a structure change keeps the old one in the log', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester);
    for (final formation in ['4-4-2', '3-5-2']) {
      await tester.tap(
        find.byKey(const Key('analysis-structure-opp_high_press')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('analysis-formation-$formation')));
      await tester.pumpAndSettle();
    }
    expect(
      find.descendant(
        of: find.byKey(const Key('analysis-structure-opp_high_press')),
        matching: find.text('3-5-2'),
      ),
      findsOneWidget,
    );
    expect(
      server.items.values.where((item) => item['status'] == 'replaced'),
      hasLength(1),
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('analysis-view')),
        matching: find.text('Logg'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Deras höga press: 4-4-2'), findsOneWidget);
    expect(find.textContaining('Ersatt'), findsOneWidget);
    expect(find.textContaining('Deras höga press: 3-5-2'), findsOneWidget);
  });

  testWidgets('a deciding leader adds the team\'s own observation', (
    tester,
  ) async {
    final server = FakeAnalysisServer()..canDecide = true;
    await openLive(tester, server);
    await openAnalysis(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('analysis-own-add')),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(const Key('analysis-own-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('analysis-text')),
      'Nr 10 faller ner',
    );
    await tester.tap(find.byKey(const Key('analysis-text-save')));
    await tester.pumpAndSettle();
    expect(server.profileRevision, 1);
    final own = AnalysisProfile(server.profile).ownObservations.single;
    expect(own.phase, 'opp_press');
    expect(find.text('Nr 10 faller ner'), findsOneWidget);
  });

  testWidgets('wide: Observera beside Matchbild or Logg', (tester) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server, size: const Size(1280, 900));
    await openAnalysis(tester);
    expect(find.byKey(const Key('analysis-panels')), findsOneWidget);
    expect(find.byKey(const Key('analysis-patterns-none')), findsOneWidget);
    await tester.tap(find.byKey(const Key('analysis-observe-$press')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('analysis-view')),
        matching: find.text('Logg'),
      ),
    );
    await tester.pumpAndSettle();
    final id = server.items.keys.single;
    expect(find.byKey(Key('analysis-log-$id')), findsOneWidget);
    // Observera stays beside it.
    expect(find.byKey(const Key('analysis-observe-$press')), findsOneWidget);
  });

  testWidgets('three taps make a pattern a leader confirms', (tester) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('analysis-observe-$press')));
      await tester.pumpAndSettle();
    }
    // A quiet dot on Matchbild, no notice.
    expect(find.byKey(const Key('analysis-picture-dot')), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('analysis-view')),
        matching: find.text('Matchbild'),
      ),
    );
    await tester.pumpAndSettle();
    const key = 'repeat:$press';
    expect(find.byKey(const Key('analysis-pattern-$key')), findsOneWidget);
    expect(
      find.textContaining('Möjligt mönster – inte verifierat'),
      findsOneWidget,
    );
    expect(find.textContaining('3 gånger'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);

    await tester.tap(find.byKey(const Key('analysis-pattern-confirm-$key')));
    await tester.pumpAndSettle();
    final review = server.items.values.singleWhere(
      (item) => item['kind'] == 'pattern_review',
    );
    expect(review['definition_key'], key);
    expect(review['status'], 'confirmed');
    expect(review['related_ids'], hasLength(3));
    expect(find.text('Bekräftade mönster'), findsOneWidget);
    expect(find.textContaining('Bekräftat av ledare'), findsOneWidget);
    expect(find.byKey(const Key('analysis-picture-dot')), findsNothing);
  });

  testWidgets('a phone in Planläge still reaches Analys', (tester) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    // The phone's size: Live goes to Planläge with its own header bar.
    tester.view.physicalSize = const Size(390, 844);
    // A status bar at the top, as on a real phone.
    tester.view.padding = const FakeViewPadding(top: 40);
    await tester.pumpAndSettle();
    // Planläge draws its own header: the page's app bar is gone.
    expect(find.byKey(const Key('module-match-phase')), findsNothing);
    // The switch is below the status bar, where it can be tapped.
    expect(
      tester.getTopLeft(find.byKey(const Key('match-live-part'))).dy,
      greaterThanOrEqualTo(40),
    );
    expect(find.byKey(const Key('match-live-part')), findsOneWidget);
    await openAnalysis(tester);
    await tester.tap(find.byKey(const Key('analysis-observe-$press')));
    await tester.pumpAndSettle();
    expect(server.items, hasLength(1));
    // Back to Rapportering, which keeps its Planläge.
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('match-live-part')),
        matching: find.text('Rapportering'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('analysis-header')), findsNothing);
  });

  testWidgets('Rapportering offline says the event is not saved', (
    tester,
  ) async {
    final match = _OfflineMatch();
    await openLive(tester, FakeAnalysisServer(), match: match);
    await tester.tap(find.byIcon(Icons.play_arrow).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ingen anslutning'), findsOneWidget);
    expect(find.textContaining('annan ledare'), findsNothing);
    // Försök igen sends the same command (the same id) once online.
    match.online = true;
    await tester.tap(find.text('Försök igen'));
    await tester.pumpAndSettle();
    expect(match.sent, hasLength(2));
    expect(match.sent.toSet(), hasLength(1));
    expect(find.textContaining('Ingen anslutning'), findsNothing);
  });

  testWidgets('without the analysis right there is no Analys', (tester) async {
    final server = FakeAnalysisServer()..denied = true;
    await openLive(tester, server);
    expect(find.byKey(const Key('match-live-part')), findsNothing);
    // Efteranalys (where a played match opens) asked too, for Taktisk
    // analys; nothing but reads.
    expect(server.calls.toSet(), {'get'});
    expect(find.byKey(const Key('analysis-review')), findsNothing);
    expect(find.byKey(const Key('analysis-header')), findsNothing);
  });

  test('Rapportering and Analys share one event:live channel', () {
    // Two joins to one topic from one client: the server closes the
    // first, and Rapportering got no more signals (found 2026-12-05).
    final services = SupabaseEventPreparationServices(
      SupabaseClient('http://localhost:54321', 'test-key'),
    );
    expect(
      identical(services.watchEventLive('a'), services.watchEventLive('a')),
      isTrue,
    );
    expect(
      identical(services.watchEventLive('a'), services.watchEventLive('b')),
      isFalse,
    );
    // The same for the analysis topic: Live and Efteranalys share it.
    final analysis = SupabaseMatchAnalysisServices(
      SupabaseClient('http://localhost:54321', 'test-key'),
    );
    expect(identical(analysis.watch('a'), analysis.watch('a')), isTrue);
    expect(identical(analysis.watch('a'), analysis.watch('b')), isFalse);
  });

  test('the profile keeps favourites and own observations apart', () {
    var profile = const AnalysisProfile({'rest': 1});
    profile = AnalysisProfile(profile.withFavorite(press, true));
    profile = AnalysisProfile(
      profile.withOwnObservation(
        'opp_attack',
        ' Byter sida ofta ',
        '0123456789abcdef0123456789abcdef',
      ),
    );
    final own = profile.ownObservations.single;
    expect(own.key, 'opp_attack.team_0123456789ab');
    expect(own.label.sv, 'Byter sida ofta');
    expect(own.snapshot()['source'], 'team');
    expect(profile.observationsIn('opp_attack').last.key, own.key);
    profile = AnalysisProfile(profile.withFavorite(own.key, true));
    profile = AnalysisProfile(profile.withoutOwnObservation(own.key));
    expect(profile.ownObservations, isEmpty);
    expect(profile.favorites, [press]);
    expect(profile.json['rest'], 1);
  });

  Future<void> showPart(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('analysis-view')),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapPress(WidgetTester tester, int times) async {
    for (var i = 0; i < times; i++) {
      await tester.tap(find.byKey(const Key('analysis-observe-$press')));
      await tester.pumpAndSettle();
    }
  }

  const general = 'resp.press_man';

  testWidgets('a repeat gives a suggestion on Taktik; Inte nu sets it aside', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester);
    await tapPress(tester, 2);
    // A quiet dot on Taktik, no notice.
    expect(find.byKey(const Key('analysis-tactics-dot')), findsOneWidget);
    await showPart(tester, 'Taktik');
    expect(find.byKey(const Key('analysis-response-$general')), findsOneWidget);
    expect(find.textContaining('Förslag – ej verifierat'), findsOneWidget);
    expect(find.textContaining('2× Manorienterad press'), findsOneWidget);
    expect(find.byKey(const Key('analysis-tactics-dot')), findsNothing);

    await tester.tap(
      find.byKey(const Key('analysis-response-dismiss-$general')),
    );
    await tester.pumpAndSettle();
    final verdict = server.items.values.singleWhere(
      (item) => item['kind'] == 'insight',
    );
    expect(verdict['definition_key'], 'response:$general');
    expect(verdict['status'], 'dismissed');
    expect(verdict['related_ids'], hasLength(2));
    expect(find.byKey(const Key('analysis-suggestions-none')), findsOneWidget);
    expect(find.text('Inte nu (1)'), findsOneWidget);
  });

  testWidgets('a leader adapts a general response for the team', (
    tester,
  ) async {
    final server = FakeAnalysisServer()..canDecide = true;
    await openLive(tester, server);
    await openAnalysis(tester);
    await tapPress(tester, 2);
    await showPart(tester, 'Taktik');
    await tester.tap(find.byKey(const Key('analysis-response-adapt-$general')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('analysis-response-field-name')),
      'Vår rotation',
    );
    await tester.tap(find.byKey(const Key('analysis-response-save')));
    await tester.pumpAndSettle();
    final saved = (server.profile['responses'] as List).single as Map;
    expect(saved['name'], 'Vår rotation');
    expect(saved['source_key'], general);
    expect(saved['triggers'], [press]);
    expect(saved['key'], startsWith('team:'));
    // The copy is used in its place; the original is not changed.
    expect(find.byKey(const Key('analysis-response-$general')), findsNothing);
    expect(find.text('Vår rotation'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(Key('analysis-response-${saved['key']}')),
        matching: find.textContaining('Lagets'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a club admin adds a response to the club bank', (tester) async {
    final server = FakeAnalysisServer()..clubAdmin = true;
    await openLive(tester, server);
    await openAnalysis(tester);
    await showPart(tester, 'Taktik');
    await tester.tap(find.byKey(const Key('analysis-response-bank-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('analysis-bank-new')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('analysis-response-field-name')),
      'Klubbens rotation',
    );
    await tester.enterText(
      find.byKey(const Key('analysis-response-field-action')),
      'Byt plats med åttan.',
    );
    await tester.tap(find.byKey(const Key('analysis-response-triggers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('analysis-trigger-$press')));
    await tester.tap(find.byKey(const Key('analysis-trigger-done')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('analysis-response-save')));
    await tester.pumpAndSettle();
    final saved = server.clubResponses.values.single;
    expect(saved['name'], 'Klubbens rotation');
    expect(saved['triggers'], [press]);
    expect(saved['phase'], 'opp_press');
    expect(
      find.byKey(Key('analysis-bank-club:${saved['id']}')),
      findsOneWidget,
    );
  });

  testWidgets('a suggestion becomes an instruction that is evaluated', (
    tester,
  ) async {
    final server = FakeAnalysisServer()..canDecide = true;
    await openLive(tester, server);
    await openAnalysis(tester);
    await tapPress(tester, 2);
    await showPart(tester, 'Taktik');
    expect(find.byKey(const Key('analysis-adjustments-none')), findsOneWidget);
    await tester.tap(find.byKey(const Key('analysis-response-adopt-$general')));
    await tester.pumpAndSettle();
    // The response's action is the instruction to start from.
    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('analysis-adjustment-instruction')),
          )
          .controller!
          .text,
      startsWith('Använd rotationer, positionsbyten'),
    );
    await tester.enterText(
      find.byKey(const Key('analysis-adjustment-responsible')),
      'Anna',
    );
    await tester.tap(find.byKey(const Key('analysis-adjustment-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kommunicerad').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('analysis-adjustment-save')));
    await tester.pumpAndSettle();

    final adjustment = server.items.values.singleWhere(
      (item) => item['kind'] == 'adjustment',
    );
    final id = adjustment['id'] as String;
    expect(adjustment['status'], 'communicated');
    expect(adjustment['definition_key'], general);
    expect(adjustment['related_ids'], hasLength(2));
    expect((adjustment['detail'] as Map)['responsible'], 'Anna');
    expect((adjustment['detail'] as Map)['started_minute'], '30+3');
    // An active instruction now, no longer a suggestion.
    expect(find.byKey(Key('analysis-adjustment-$id')), findsOneWidget);
    expect(find.byKey(const Key('analysis-response-$general')), findsNothing);
    expect(find.byKey(Key('analysis-adjustment-compare-$id')), findsNothing);

    await tester.tap(find.byKey(Key('analysis-adjustment-eval-partly-$id')));
    await tester.pumpAndSettle();
    final evaluation = server.items.values.singleWhere(
      (item) => item['kind'] == 'evaluation',
    );
    expect(evaluation['status'], 'partly');
    expect(evaluation['related_ids'], [id]);
    expect(find.textContaining('Fungerar delvis'), findsOneWidget);

    // Closed through the status menu: folded away at the bottom.
    await tester.tap(find.byKey(Key('analysis-adjustment-status-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('analysis-adjustment-set-closed-$id')));
    await tester.pumpAndSettle();
    expect(server.items[id]!['status'], 'closed');
    expect(
      find.byKey(const Key('analysis-adjustments-finished')),
      findsOneWidget,
    );
  });

  testWidgets('an analyst proposes; a leader who decides gives it', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester);
    await showPart(tester, 'Taktik');
    await tester.tap(find.byKey(const Key('analysis-adjustment-new')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('analysis-adjustment-status')), findsNothing);
    await tester.enterText(
      find.byKey(const Key('analysis-adjustment-instruction')),
      'Sex låg i uppspelet',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('analysis-adjustment-save')));
    await tester.pumpAndSettle();
    final adjustment = server.items.values.single;
    final id = adjustment['id'] as String;
    expect(adjustment['status'], 'proposed');
    expect(find.text('Väntar på beslut'), findsOneWidget);
    expect(
      find.byKey(Key('analysis-adjustment-communicate-$id')),
      findsNothing,
    );
  });

  testWidgets('an observation in the log becomes an adjustment', (
    tester,
  ) async {
    final server = FakeAnalysisServer()..canDecide = true;
    await openLive(tester, server);
    await openAnalysis(tester);
    await tapPress(tester, 1);
    final observation = server.items.keys.single;
    await showPart(tester, 'Logg');
    await tester.tap(find.byKey(Key('analysis-log-adjust-$observation')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('analysis-adjustment-instruction')),
      'Byt plats åtta och tia',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('analysis-adjustment-save')));
    await tester.pumpAndSettle();
    final adjustment = server.items.values.singleWhere(
      (item) => item['kind'] == 'adjustment',
    );
    expect(adjustment['related_ids'], [observation]);
    expect(adjustment['definition_key'], press);
    expect(find.textContaining('Justering · Föreslagen'), findsOneWidget);
  });

  testWidgets('at half-time the first half is offered; three messages saved', (
    tester,
  ) async {
    final server = FakeAnalysisServer()..canDecide = true;
    await openLive(tester, server, match: _HalfTime());
    await openAnalysis(tester);
    await tapPress(tester, 2);
    expect(find.byKey(const Key('analysis-summary-offer')), findsOneWidget);
    await tester.tap(find.byKey(const Key('analysis-summary-offer-open')));
    await tester.pumpAndSettle();
    expect(find.text('Halvtid'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('analysis-summary-header')))
          .data,
      contains('1:a halvlek · 2 observationer'),
    );
    expect(
      find.byKey(const Key('analysis-summary-behaviour-0')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('analysis-summary-pick-exploit-0')));
    await tester.enterText(
      find.byKey(const Key('analysis-summary-keep')),
      'Tålamod i uppspelet',
    );
    await tester.tap(find.byKey(const Key('analysis-summary-save')));
    await tester.pumpAndSettle();
    final summary = server.items.values.singleWhere(
      (item) => item['kind'] == 'summary',
    );
    expect(summary['definition_key'], 'summary:period_1');
    final detail = summary['detail'] as Map;
    expect(detail['keep'], 'Tålamod i uppspelet');
    expect(detail['exploit'], startsWith('Använd rotationer'));
    expect(detail['period'], 1);
    expect(find.byKey(const Key('analysis-summary-saved')), findsOneWidget);

    // Saved: changed in place, and no longer offered.
    await tester.enterText(
      find.byKey(const Key('analysis-summary-fix')),
      'Kortare avstånd',
    );
    await tester.tap(find.byKey(const Key('analysis-summary-save')));
    await tester.pumpAndSettle();
    expect(
      server.items.values.where((item) => item['kind'] == 'summary'),
      hasLength(1),
    );
    expect((summary['detail'] as Map)['fix'], 'Kortare avstånd');
    await tester.tap(find.byKey(const Key('analysis-summary-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('analysis-summary-offer')), findsNothing);
  });

  testWidgets('a systematic window counts every situation; shares at its end', (
    tester,
  ) async {
    const zonal = 'opp_press.zonal';
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester);
    await tester.tap(find.byKey(const Key('analysis-window-start')));
    await tester.pumpAndSettle();
    final go = find.byKey(const Key('analysis-window-go'));
    expect(tester.widget<FilledButton>(go).onPressed, isNull);
    await tester.tap(find.byKey(const Key('analysis-window-pick-$press')));
    await tester.tap(find.byKey(const Key('analysis-window-pick-$zonal')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 min'));
    await tester.pumpAndSettle();
    await tester.tap(go);
    await tester.pumpAndSettle();

    final window = server.items.values.singleWhere(
      (item) => item['kind'] == 'window',
    );
    final id = window['id'] as String;
    expect(window['status'], 'open');
    expect((window['detail'] as Map)['keys'], [press, zonal]);
    expect((window['detail'] as Map)['minutes'], 5);
    expect(find.byKey(const Key('analysis-window-start')), findsNothing);
    expect(find.textContaining('5:00 kvar'), findsOneWidget);

    // Every situation is one tap on the window's own buttons.
    for (final key in [press, press, zonal]) {
      await tester.tap(find.byKey(Key('analysis-window-tap-$key')));
      await tester.pumpAndSettle();
    }
    expect(
      server.items.values.where((item) => item['kind'] == 'observation'),
      hasLength(3),
    );
    expect(find.textContaining('3 situationer'), findsOneWidget);

    await tester.tap(find.byKey(Key('analysis-window-close-$id')));
    await tester.pumpAndSettle();
    expect(window['status'], 'closed');
    expect(find.byKey(Key('analysis-window-$id')), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('analysis-view')),
        matching: find.text('Matchbild'),
      ),
    );
    await tester.pumpAndSettle();
    final result = find.byKey(Key('analysis-window-result-$id'));
    await tester.scrollUntilVisible(
      result,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('analysis-picture')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(
      tester.widget<Text>(result).data,
      'Manorienterad press 2 (67 %) · Zonorienterad press 1 (33 %) · '
      '3 situationer · få situationer, osäkert',
    );
  });

  testWidgets('the head coach sets the play idea; Taktik uses it', (
    tester,
  ) async {
    final server = _SeasonServer()
      ..canDecide = true
      ..profile = {
        'favorites': [press],
      };
    await openLive(tester, server);
    await openAnalysis(tester);
    await showPart(tester, 'Taktik');
    await tester.tap(find.byKey(const Key('analysis-play-idea-open')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('play-idea-base')), '1-4-3-3');
    await tester.enterText(
      find.byKey(const Key('play-idea-formation-our_attack')),
      '3-2-5',
    );
    // A command.
    await tester.tap(find.byKey(const Key('play-idea-command-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('play-idea-ask-0')), 'Sex hög');
    await tester.enterText(
      find.byKey(const Key('play-idea-ask-1')),
      'Sexan kliver upp',
    );
    await tester.tap(find.byKey(const Key('play-idea-ask-ok')));
    await tester.pumpAndSettle();
    // A press trap.
    final trap = find.byKey(const Key('play-idea-prepared-add-press_trap'));
    await tester.scrollUntilVisible(
      trap,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('play-idea')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(trap);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('play-idea-ask-0')),
      'Kantfällan',
    );
    await tester.enterText(
      find.byKey(const Key('play-idea-ask-1')),
      'Fälla kant',
    );
    await tester.enterText(
      find.byKey(const Key('play-idea-ask-2')),
      'Styr ut mot kanten och kliv',
    );
    await tester.tap(find.byKey(const Key('play-idea-ask-ok')));
    await tester.pumpAndSettle();
    // Principles from Säsongsplanering, linked.
    final season = find.byKey(const Key('play-idea-season'));
    await tester.scrollUntilVisible(
      season,
      -200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('play-idea')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(season);
    await tester.pumpAndSettle();
    expect(find.text('Kontrollera tempot'), findsOneWidget);

    await tester.tap(find.byKey(const Key('play-idea-save')));
    await tester.pumpAndSettle();
    final profile = server.profile;
    expect(profile['favorites'], [press]);
    expect(profile['base_formation'], '1-4-3-3');
    expect(profile['formations'], {
      'our_attack': {'formation': '3-2-5'},
    });
    expect(
      (profile['commands'] as List).single,
      containsPair('text', 'Sex hög'),
    );
    expect(
      (profile['principles'] as List).single,
      containsPair('team_principle_id', 'tp1'),
    );
    expect(find.byKey(const Key('play-idea')), findsNothing);

    // Taktik: the press trap, a tap from an instruction with the command.
    final prepared = (profile['prepared'] as List).single as Map;
    await tester.tap(find.byKey(Key('analysis-prepared-${prepared['id']}')));
    await tester.pumpAndSettle();
    final instruction = find.byKey(
      const Key('analysis-adjustment-instruction'),
    );
    expect(
      tester.widget<TextField>(instruction).controller!.text,
      'Fälla kant: Styr ut mot kanten och kliv',
    );
    final command = (profile['commands'] as List).single as Map;
    await tester.tap(
      find.byKey(Key('analysis-adjustment-command-${command['id']}')),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(instruction).controller!.text,
      'Fälla kant: Styr ut mot kanten och kliv · Sex hög',
    );
  });

  testWidgets('an analyst reads the play idea', (tester) async {
    final server = FakeAnalysisServer()
      ..profile = {
        'base_formation': '1-4-3-3',
        'commands': [
          {'id': 'c1', 'text': 'Sex hög'},
        ],
      };
    await openLive(tester, server);
    await openAnalysis(tester);
    await showPart(tester, 'Taktik');
    await tester.tap(find.byKey(const Key('analysis-play-idea-open')));
    await tester.pumpAndSettle();
    expect(find.text('Sex hög'), findsOneWidget);
    expect(find.byKey(const Key('play-idea-save')), findsNothing);
    expect(
      tester.widget<TextField>(find.byKey(const Key('play-idea-base'))).enabled,
      isFalse,
    );
    expect(find.byKey(const Key('play-idea-season')), findsNothing);
  });

  testWidgets('an analyst reads the summary; the head coach saves it', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester);
    await showPart(tester, 'Taktik');
    await tester.tap(find.byKey(const Key('analysis-summary-open')));
    await tester.pumpAndSettle();
    // Not at a break: the match so far.
    expect(find.text('Sammanställning hittills'), findsOneWidget);
    expect(find.byKey(const Key('analysis-summary-empty')), findsOneWidget);
    expect(find.byKey(const Key('analysis-summary-save')), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('analysis-summary-keep')))
          .enabled,
      isFalse,
    );
  });
}

class _Match extends UnconfiguredMatchServices {
  @override
  Future<MatchSnapshot> getSnapshot(String eventId) async => MatchSnapshot(
    eventId: eventId,
    state: 'live',
    revision: 1,
    rosterRevision: 1,
    scoreUs: 2,
    scoreOpponent: 1,
    cursor: '',
    // Paused 32:10 into the first of two 30-minute halves: "30+3".
    clock: const {
      'started_at': '2026-12-04T18:00:00Z',
      'paused_at': '2026-12-04T18:32:10Z',
      'paused_seconds': 0,
      'current_period': 1,
      'period_minutes': [30, 30],
    },
    canManage: true,
    roster: const [],
    people: const {},
    facts: const [],
  );
}

/// No answer from the server until [online]; remembers each command id.
/// The first half has just ended: paused, with its period end.
class _HalfTime extends _Match {
  @override
  Future<MatchSnapshot> getSnapshot(String eventId) async {
    final match = await super.getSnapshot(eventId);
    return MatchSnapshot(
      eventId: match.eventId,
      state: match.state,
      revision: match.revision,
      rosterRevision: match.rosterRevision,
      scoreUs: match.scoreUs,
      scoreOpponent: match.scoreOpponent,
      cursor: match.cursor,
      clock: match.clock,
      canManage: match.canManage,
      roster: match.roster,
      people: match.people,
      facts: const [
        {
          'id': 'f1',
          'fact_type': 'period_end',
          'state': 'active',
          'detail': {'period': 1},
        },
      ],
    );
  }
}

class _OfflineMatch extends _Match {
  bool online = false;
  final sent = <String>[];

  @override
  Future<void> transition(String commandId, String eventId, String a) async {
    sent.add(commandId);
    if (!online) throw Exception('ClientException: Failed host lookup');
  }
}

class _Plans extends UnconfiguredMatchPlanServices {
  @override
  Future<List<ModuleMatch>> listMatches({
    required String teamId,
    required DateTime from,
    required DateTime to,
  }) async {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1, 12);
    return [
      if (!yesterday.isBefore(from) && yesterday.isBefore(to))
        ModuleMatch(
          eventId: 'played',
          title: 'Yesterday United',
          opponentName: 'Yesterday United',
          startsAt: yesterday,
          state: 'completed',
          plan: 'none',
          lineup: 'none',
        ),
    ];
  }
}

class _Calendar extends UnconfiguredCalendarServices
    implements MatchAnalysisProvider {
  _Calendar(this.matchAnalysis);
  @override
  final MatchAnalysisServices matchAnalysis;
  @override
  final MatchPlanServices matchPlans = _Plans();
}

class _Modules implements ModuleServices {
  @override
  TeamDevelopmentServices get teamDevelopment =>
      const UnconfiguredTeamDevelopmentServices();
  @override
  Future<TeamModules> getTeamModules({required String teamId}) async =>
      TeamModules.fromJson(const {
        'modules': [
          {
            'key': 'module.match_workspace',
            'title': 'Match',
            'description': 'Matchplan',
            'beta': true,
            'access': 'write',
          },
        ],
      });
}

class _Identity implements IdentityServices {
  @override
  SessionStatus get sessionStatus => SessionStatus.authenticated;
  @override
  Stream<SessionStatus> get sessionChanges => const Stream.empty();
  @override
  Future<List<TeamZoneContext>> getContexts() async => const [
    TeamZoneContext(
      id: 'leader',
      clubId: 'club',
      clubName: 'Testklubben',
      teamId: 'team',
      teamName: 'P2012',
      rolePackage: 'leader',
      capabilities: {'event.manage'},
    ),
  ];
  @override
  Future<TeamZoneProfile> getProfile() async => const TeamZoneProfile(
    id: 'profile',
    displayName: 'Testare',
    locale: 'sv',
  );
  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}
  @override
  Future<void> signOut() async {}
}

/// Analysis services that can read Säsongsplanering's principles.
class _SeasonServer extends FakeAnalysisServer implements TeamPrincipleSource {
  @override
  Future<List<({String id, String area, String title})>> teamPrinciples(
    String teamId,
  ) async => const [(id: 'tp1', area: 'build_up', title: 'Kontrollera tempot')];
}

/// A match under way for the screenshots: behaviours seen twice (a
/// recommendation), the structure, and an instruction in force.
void _seed(FakeAnalysisServer server) {
  final content = validateContent(
    jsonDecode(File(bundledContentAsset).readAsStringSync()),
  ).content!;
  server.canDecide = true;
  var n = 0;
  String stamp() => DateTime.utc(2026, 12, 4, 18, 10, ++n).toIso8601String();
  void answer(String question, List<String> values) {
    final id = 's${++n}'.padRight(8, '0');
    final at = stamp();
    server.items[id] = {
      'id': id,
      'kind': 'answer',
      'definition_key': question,
      'definition_snapshot': {'sv': question, 'en': question},
      'recorded_at': at,
      'updated_at': at,
      'detail': {
        'values': values,
        'content': content.versionKey,
        if (server.items.values.any((i) => i['definition_key'] == question))
          'again': true,
      },
      'related_ids': <String>[],
      'status': 'current',
      'state': 'active',
      'revision': 1,
    };
  }

  answer('q.shape.formation', ['4-4-2']);
  answer('q.press.height', ['high']);
  answer('q.build_up.type', ['short']);
  for (var i = 0; i < 2; i++) {
    answer('q.bu.route', ['wide']);
    answer('q.wide.path', ['inside']);
  }
  final at = stamp();
  server.items['d1'] = {
    'id': 'd1',
    'kind': 'decision',
    'definition_key': 'own',
    'definition_snapshot': {
      'sv': 'FÄLLA KANT',
      'en': 'WIDE TRAP',
      'command': {'sv': 'FÄLLA KANT', 'en': 'WIDE TRAP'},
    },
    'recorded_at': at,
    'updated_at': at,
    'detail': {
      'area': 'press',
      'instruction': 'Styr deras uppspel ut mot kanten och pressa där.',
      'own': true,
      'active_minute': 23,
    },
    'related_ids': <String>[],
    'status': 'active',
    'state': 'active',
    'revision': 1,
  };
}
