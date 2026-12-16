// T3.1 and T3.5 (2026-12-16): the core's Matchläge at the sizes of spec
// §15 F, with bigger text and a window resized mid-analysis; and D4 – the
// match's own content read, parked registrations sent again under its
// version, and content this build cannot read refused, not replaced.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_merge.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';

import 'support/core_content.dart';
import 'support/core_match_harness.dart';

void main() {
  final content = coreContent(eksjo: true);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('F – sizes', () {
    const sizes = {
      'compact': [Size(360, 640), Size(390, 844)],
      'short': [Size(844, 390)],
      'medium': [Size(600, 960), Size(768, 1024)],
      'wide': [Size(1024, 768), Size(1366, 768), Size(1920, 1080)],
    };
    for (final entry in sizes.entries) {
      for (final size in entry.value) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()}', (
          tester,
        ) async {
          final run = CoreRun(tester, content, size: size);
          await run.open();
          expect(find.byKey(Key('core-layout-${entry.key}')), findsOneWidget);
          // Work at every size: a ground answer, then an instruction.
          await run.tapKey('core-ground-q_a_base_formation-3-4-3');
          await run.tapKey('core-activate-us');
          expect(run.kind('decision'), hasLength(1));
          expect(find.byKey(const Key('core-instructions')), findsOneWidget);
          // Both tracks side by side from a tablet; a phone switches.
          final both = entry.key == 'medium' || entry.key == 'wide';
          expect(
            find.byKey(const Key('core-ground-them')),
            both ? findsOneWidget : findsNothing,
          );
          // Tidigare beslut as a column only where there is room.
          expect(
            find.byKey(const Key('core-past-button')),
            size.width >= 1100 ? findsNothing : findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    for (final size in const [Size(390, 844), Size(1366, 768)]) {
      testWidgets('bigger text at ${size.width.toInt()}', (tester) async {
        final run = CoreRun(tester, content, size: size, textScale: 1.3);
        await run.open();
        await run.tapKey('core-ground-q_a_base_formation-3-4-3');
        await run.tapKey('core-ground-q_a_base_type-man');
        await run.tapKey('core-activate-us');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('turning and resizing mid-analysis keeps everything', (
      tester,
    ) async {
      final run = CoreRun(tester, content);
      await run.open();
      await run.tapKey('core-ground-q_a_base_formation-3-4-3');
      await run.tapKey('core-ground-q_a_base_type-man');
      await run.tapKey('core-activate-us');
      await run.tap(find.byKey(const Key('core-more-us')));
      for (final size in const [
        Size(844, 390),
        Size(768, 1024),
        Size(1920, 1080),
        Size(360, 640),
      ]) {
        tester.view.physicalSize = size;
        await run.settle();
        expect(tester.takeException(), isNull, reason: '$size');
        final value = find.byKey(const Key('core-ground-value-q_a_base_type'));
        await tester.ensureVisible(value);
        expect(tester.widget<Text>(value).data, 'Man', reason: '$size');
        expect(find.byKey(const Key('core-instructions')), findsOneWidget);
      }
      // Mer info is still open where it was opened.
      await tester.scrollUntilVisible(
        find.text('Mindre'),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('core-body')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Mindre'), findsOneWidget);
      expect(run.kind('answer'), hasLength(2));
    });
  });

  group('D4 – the match\'s own content', () {
    late LiveAnalysisContentSource before;
    setUp(() => before = LiveAnalysisContentFeature.source);
    tearDown(() => LiveAnalysisContentFeature.source = before);

    Map<String, dynamic> row(String scope, Map<String, dynamic> json) => {
      'scope': scope,
      'key': (json['package'] as Map)['key'],
      'version': (json['package'] as Map)['version'],
      'content': json,
    };

    testWidgets('offline first, parked, then sent again under the lock', (
      tester,
    ) async {
      final source = _Source();
      LiveAnalysisContentFeature.source = source;
      final run = CoreRun(tester, null);
      await run.open();
      // Offline: the app's core, said to be unconfirmed.
      expect(find.byKey(const Key('core-status')), findsOneWidget);
      // The match turns out to be locked to Eksjö's version: parked.
      run.server.rejectWith = 'content_version_conflict';
      await run.tapKey('core-ground-q_a_base_formation-3-4-3');
      await run.sync.flush();
      await run.settle();
      expect(run.sync.parked, hasLength(1));
      expect(run.kind('answer'), isEmpty);
      // Online, and the server names the lock: Hämta igen.
      run.server.rejectWith = null;
      final locked = layerContent(coreJson(), [eksjoJson()]).content;
      source.value = MatchContentAnswer(
        locked: locked.versionKey,
        packages: [row('global', coreJson()), row('team', eksjoJson())],
      );
      await run.tapKey('core-reload');
      await run.sync.flush();
      await run.settle();
      expect(run.sync.parked, isEmpty);
      final sent = run.kind('answer').single;
      expect(sent['detail']['content'], locked.versionKey);
      expect(find.byKey(const Key('core-status')), findsNothing);
    });

    testWidgets('content this build cannot read is refused, not replaced', (
      tester,
    ) async {
      final future = coreJson();
      (future['settings'] as Map)['engine'] = 99;
      LiveAnalysisContentFeature.source = _Source()
        ..value = MatchContentAnswer(packages: [row('global', future)]);
      final run = CoreRun(tester, null);
      await run.open();
      expect(find.byKey(const Key('core-refused')), findsOneWidget);
      expect(find.byKey(const Key('core-ground-us')), findsNothing);
    });

    testWidgets('a match begun the old way keeps the old view', (tester) async {
      LiveAnalysisContentFeature.source = _Source()
        ..value = const MatchContentAnswer();
      final run = CoreRun(tester, null);
      run.server.items['old'] = {
        'id': 'old',
        'kind': 'flag',
        'definition_snapshot': {'sv': 'Press', 'en': 'Press'},
        'recorded_at': '2026-12-04T17:00:00.000Z',
        'updated_at': '2026-12-04T17:00:00.000Z',
        'detail': {
          'type': 'problem',
          'area': 'press',
          'content': 'teamzone.example@0.7.0',
        },
        'related_ids': <String>[],
        'status': 'resolved',
        'state': 'active',
        'revision': 1,
      };
      await run.open();
      expect(find.byKey(const Key('core-ground-us')), findsNothing);
      expect(find.byKey(const Key('mm-track-us')), findsOneWidget);
    });
  });
}

/// The server's answer about the match's content; offline until given.
class _Source implements LiveAnalysisContentSource {
  MatchContentAnswer? value;

  @override
  Future<MatchContentAnswer> answer(String eventId) async =>
      value ?? (throw Exception('offline'));
}
