// Writes what the core does, step by step, for the review
// (docs/implementation/live-analysis-tactical-core-walkthrough.md). A
// record, not a check: the checks are in live_analysis_core_test.dart.
// flutter test test/live_analysis_core_probe_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_questions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

import 'support/core_content.dart';

void main() {
  test('probe', () {
    final content = coreContent(eksjo: true);
    final out = StringBuffer();

    String label(String id) => id.toUpperCase().replaceFirst('_BASE_', '_');
    String answerText(String short, String value) {
      final question = content.question(q(short))!;
      return '${label(q(short))} = ${question.answer(value)?.label.sv ?? value}';
    }

    String card(CoreSolution s) {
      final flags = [
        switch (s.level) {
          CoreLevel.recommended => 'Rekommenderad',
          CoreLevel.supported => 'Stöds',
          CoreLevel.suggestion => 'Grundförslag',
        },
        if (s.situational) 'situationsberoende',
        if (s.conditional) 'villkorad',
        if (s.risks.isNotEmpty) 'risk',
        if (s.obstacle) 'hinder',
      ];
      return '${s.command.sv} (${flags.join(', ')})';
    }

    String questions(EngineState state, String track) {
      final list = coreQuestions(content, state, track: track);
      if (list.isEmpty) return '–';
      return [for (final item in list) label(item.question.id)].join(', ');
    }

    String cardsOf(EngineState state, String track) {
      final all = coreSolutions(content, state, track: track);
      if (all.top.isEmpty) return '–';
      return [for (final s in all.top) card(s)].join(' · ');
    }

    void walk(String title, String track, List<(String, String)> steps) {
      out.writeln('### $title\n');
      out.writeln('| Svar | Föreslagna frågor | Lösningskort |');
      out.writeln('|---|---|---|');
      final answers = <String, String>{};
      for (final (short, value) in steps) {
        answers[short] = value;
        final state = match(answers);
        out.writeln(
          '| ${answerText(short, value)} | ${questions(state, track)} | '
          '${cardsOf(state, track)} |',
        );
      }
      out.writeln();
    }

    void scenario(
      String title,
      String track,
      Map<String, String> base,
      Map<String, String> deep,
    ) => walk(title, track, [
      for (final entry in {...base, ...deep}.entries) (entry.key, entry.value),
    ]);

    out.writeln('## Scenarierna i §30, svar för svar\n');
    scenario(
      'Scenario 1 – hög man-man-press i 3-4-3',
      'us',
      {'a_form': '3-4-3', 'a_type': 'man', 'a_height': 'high'},
      {'a01': 'yes', 'a19': 'yes', 'a02': 'yes', 'a04': 'sometimes'},
    );
    scenario(
      'Scenario 2 – mellanhög zonpress i 4-4-2',
      'us',
      {'a_form': '4-4-2', 'a_type': 'zone', 'a_height': 'mid'},
      {'a10': 'yes', 'a17': 'yes', 'a25': 'no', 'a09': 'yes'},
    );
    scenario(
      'Scenario 3 – lågt zonförsvar i 5-4-1',
      'us',
      {'a_form': '5-4-1', 'a_type': 'zone', 'a_height': 'low'},
      {'a27': 'yes', 'a28': 'no', 'a19': 'sometimes', 'a29': 'yes'},
    );
    scenario(
      'Scenario 4 – kort centralt uppspel i 3+2',
      'them',
      {'b_struct': '3_2', 'b_type': 'short', 'b_area': 'central'},
      {'b02': 'no', 'b09': 'yes', 'b04': 'yes', 'b01': 'sometimes'},
    );
    scenario(
      'Scenario 5 – kort kantuppspel i 4+2',
      'them',
      {'b_struct': '4_2', 'b_type': 'short', 'b_area': 'wide'},
      {'b23': 'yes', 'b24': 'yes', 'b08': 'yes', 'b26': 'sometimes'},
    );
    scenario(
      'Scenario 6 – långt centralt uppspel i 4+1',
      'them',
      {'b_struct': '4_1', 'b_type': 'long', 'b_area': 'central'},
      {'b14': 'yes', 'b16': 'yes', 'b15': 'no', 'b18': 'yes'},
    );

    out.writeln(
      '## Matchbilder som inte användes för att ställa in vikterna\n',
    );
    scenario(
      '4-3-3, man, hög',
      'us',
      {'a_form': '4-3-3', 'a_type': 'man', 'a_height': 'high'},
      {'a06': 'yes', 'a05': 'no'},
    );
    scenario(
      '4-2-3-1, zon, mellan',
      'us',
      {'a_form': '4-2-3-1', 'a_type': 'zone', 'a_height': 'mid'},
      {'a07': 'yes', 'a21': 'yes', 'a11': 'no'},
    );
    scenario(
      '3-5-2, blandad, låg',
      'us',
      {'a_form': '3-5-2', 'a_type': 'mixed', 'a_height': 'low'},
      {'a19': 'no', 'a20': 'yes'},
    );
    scenario(
      '2+2, varierad, varierat',
      'them',
      {'b_struct': '2_2', 'b_type': 'varied', 'b_area': 'varied'},
      {'b19': 'yes', 'b33': 'yes'},
    );
    scenario(
      '4+2, lång, kant',
      'them',
      {'b_struct': '4_2', 'b_type': 'long', 'b_area': 'wide'},
      {'b17': 'yes', 'b15': 'yes'},
    );
    scenario(
      '3+3, kort, centralt – med rättvända mottagare',
      'them',
      {'b_struct': '3_3', 'b_type': 'short', 'b_area': 'central'},
      {'b09': 'yes', 'b29': 'yes'},
    );

    out.writeln('## Varianter, nivåer och hinder\n');
    walk('BAKOM byter variant', 'us', [
      ('a_type', 'man'),
      ('a_height', 'high'),
      ('a19', 'no'),
      ('a02', 'yes'),
      ('a23', 'yes'),
    ]);
    walk('FÄLLA MITTEN blir villkorad och sedan ett hinder', 'them', [
      ('b_type', 'short'),
      ('b_area', 'central'),
      ('b09', 'yes'),
      ('b29', 'yes'),
    ]);
    walk('LÅS KANT med risk för spelvändning', 'them', [
      ('b_type', 'short'),
      ('b_area', 'wide'),
      ('b08', 'yes'),
      ('b27', 'yes'),
    ]);
    walk('Ibland ger situationsberoende', 'us', [
      ('a_height', 'high'),
      ('a_type', 'man'),
      ('a04', 'sometimes'),
    ]);
    walk('Oklart ändrar ingenting', 'us', [
      ('a_type', 'zone'),
      ('a07', 'unclear'),
    ]);

    out.writeln('## Om Nej: undersök i stället (§17)\n');
    for (final (track, answers) in [
      ('us', {'a_type': 'man', 'a01': 'no', 'a02': 'no'}),
      ('them', {'b_type': 'long', 'b14': 'no', 'b16': 'no'}),
    ]) {
      final state = match(answers);
      for (final (id, text) in coreHypotheses(content, state, track: track)) {
        out.writeln('- ${label(id)} = Nej → ${text.sv}');
      }
    }
    out.writeln();

    File(
      'docs/implementation/live-analysis-tactical-core-walkthrough.md',
    ).writeAsStringSync(
      '# Taktisk kärna 1.0 – genomgång svar för svar\n\n'
      'Skapad av `flutter test test/live_analysis_core_probe_test.dart` '
      'från paketet teamzone.core 1.0.0 med Eksjös lagpaket. Varje rad är '
      'läget efter svaret på raden: högst fyra föreslagna frågor och högst '
      'tre lösningskort för spåret.\n\n$out',
    );
  });
}
