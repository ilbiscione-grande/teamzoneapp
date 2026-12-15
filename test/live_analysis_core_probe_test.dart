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

    const reasonSv = {
      'ground_only': 'bara grundobservationer',
      'deep_support': 'stöd i fördjupningen',
      'identify_only': 'beteendet sett, möjligheten inte ännu',
      'situational': 'Ibland',
      'requires_missing': 'saknar Ja på \${missing}',
      'obstacle': 'hinder',
      'critical_risk': 'kritisk risk',
      'contradicted_picture': 'matchbilden motsäger',
      'concrete_yes': 'ett Ja visar möjligheten',
      'requires_met': 'kraven uppfyllda',
    };
    const fitSv = {
      CoreFit.primary: 'avsedd för matchbilden',
      CoreFit.neutral: '',
      CoreFit.weak: 'svag i matchbilden',
      CoreFit.contradicts: 'matchbilden motsäger',
    };
    const dimensionSv = {
      'q_a_base_formation': 'pressformation',
      'q_a_base_type': 'presstyp',
      'q_a_base_height': 'presshöjd',
      'q_b_base_structure': 'struktur',
      'q_b_base_type': 'uppspelstyp',
      'q_b_base_area': 'spelyta',
    };
    const intentSv = {
      'change': 'förändra',
      'reinforce': 'förstärka',
      'maintain': 'bibehålla',
      'exploit': 'utnyttja',
    };
    const questionSv = {
      'picture': 'matchbild',
      'useful': 'kan ge lösning',
      'complement': 'kompletterar',
      'check': 'kontroll',
      'no_decision': 'ändrar inget beslut',
      'overlap': 'överlappar',
      'lowered': 'lösning sänkt',
      'deprioritized': 'nedprioriterad',
    };

    String card(CoreSolution s) {
      final why = reasonSv[s.levelReason]!.replaceAll(
        r'${missing}',
        s.missing.map(label).join(', '),
      );
      final flags = [
        switch (s.level) {
          CoreLevel.recommended => 'Rekommenderad',
          CoreLevel.supported => 'Stöds',
          CoreLevel.suggestion => 'Grundförslag',
        },
        why,
        if (s.level == CoreLevel.suggestion && s.hypothesis.isNotEmpty)
          'grund: ${[for (final MapEntry(:key, :value) in s.hypothesis.entries) '${dimensionSv[key] ?? key} ${value > 0 ? '+' : ''}$value'].join(' ')}',
        if (fitSv[s.fit]!.isNotEmpty) fitSv[s.fit]!,
        if (s.situational && s.levelReason != 'situational')
          'situationsberoende',
        for (final risk in s.risks)
          '${risk.severity == 'critical' ? 'kritisk risk' : 'risk'}: '
              '${risk.label.sv}',
        if (s.obstacle) 'hinder',
        if (s.contradiction.isNotEmpty)
          'motsägelse: ${s.contradiction.map(label).join(' / ')}',
        if (s.check != null) 'kontrollera: ${s.check!.sv}',
        if (s.intent != null) 'avsikt: ${intentSv[s.intent]}',
      ];
      return '**${s.command.sv}** (${flags.join('; ')})';
    }

    String questions(EngineState state, String track) {
      final list = coreQuestions(content, state, track: track);
      if (list.isEmpty) return '–';
      return [
        for (final item in list)
          '${label(item.question.id)} '
              '(${item.reasons.map((r) => questionSv[r]).toSet().join(', ')})',
      ].join(', ');
    }

    String cardsOf(EngineState state, String track) {
      final all = coreSolutions(content, state, track: track);
      if (all.top.isEmpty) return '–';
      return [for (final s in all.top) card(s)].join(' · ');
    }

    String change(EngineState? before, EngineState after, String track) {
      final now = [
        for (final s in coreSolutions(content, after, track: track).top)
          s.command.sv,
      ];
      final then = before == null
          ? <String>[]
          : [
              for (final s in coreSolutions(content, before, track: track).top)
                s.command.sv,
            ];
      final parts = [
        for (final c in now)
          if (!then.contains(c)) '+$c',
        for (final c in then)
          if (!now.contains(c)) '−$c',
      ];
      return parts.isEmpty ? 'samma kort' : parts.join(', ');
    }

    void walk(String title, String track, List<(String, String)> steps) {
      out.writeln('### $title\n');
      out.writeln('| Svar | Föreslagna frågor | Lösningskort | Ändring |');
      out.writeln('|---|---|---|---|');
      final answers = <String, String>{};
      EngineState? before;
      for (final (short, value) in steps) {
        answers[short] = value;
        final state = match(answers);
        out.writeln(
          '| ${answerText(short, value)} | ${questions(state, track)} | '
          '${cardsOf(state, track)} | ${change(before, state, track)} |',
        );
        before = state;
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
      '4-1-4-1, zon, mellan – centralt överläge',
      'us',
      {'a_form': '4-1-4-1', 'a_type': 'zone', 'a_height': 'mid'},
      {'a31': 'sometimes', 'a28': 'yes'},
    );
    scenario(
      '4-4-1-1, blandad, hög – överlämningar',
      'us',
      {'a_form': '4-4-1-1', 'a_type': 'mixed', 'a_height': 'high'},
      {'a14': 'yes', 'a15': 'yes', 'a30': 'yes'},
    );
    scenario(
      '2+1, kort, kant – kantspelaren söker in',
      'them',
      {'b_struct': '2_1', 'b_type': 'short', 'b_area': 'wide'},
      {'b24': 'yes', 'b37': 'unclear', 'b36': 'yes'},
    );
    scenario(
      '3+1, lång, varierat – djupled',
      'them',
      {'b_struct': '3_1', 'b_type': 'long', 'b_area': 'varied'},
      {'b15': 'yes', 'b22': 'yes', 'b14': 'no'},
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
    out.writeln('## De nya obligatoriska scenarierna (T2.1 §23)\n');
    for (final structure in ['3_2', '4_1', '4_2']) {
      walk(
        'Test 1 – långt centralt uppspel i ${structure.replaceAll('_', '+')}',
        'them',
        [('b_struct', structure), ('b_type', 'long'), ('b_area', 'central')],
      );
    }
    walk('Test 2 – långt uppspel mot kanten', 'them', [
      ('b_type', 'long'),
      ('b_area', 'wide'),
      ('b14', 'yes'),
      ('b15', 'yes'),
    ]);
    walk('Test 3 – individuell bevakning av vår 6:a', 'us', [
      ('a_type', 'mixed'),
      ('a13', 'yes'),
      ('a01', 'yes'),
      ('a14', 'yes'),
    ]);
    walk('Test 4 – wingback kliver fram', 'us', [
      ('a_form', '3-4-3'),
      ('a_type', 'man'),
      ('a_height', 'high'),
      ('a19', 'yes'),
    ]);
    walk('Test 5–6 – felvänd mottagare, sedan omedelbar press', 'them', [
      ('b_type', 'short'),
      ('b_area', 'central'),
      ('b09', 'yes'),
      ('b37', 'yes'),
    ]);
    walk('Test 7 – felvänd mottagare utan omedelbar press', 'them', [
      ('b_type', 'short'),
      ('b_area', 'central'),
      ('b09', 'yes'),
      ('b37', 'no'),
    ]);
    walk('Test 8 – smalt lågt zonförsvar', 'us', [
      ('a_type', 'zone'),
      ('a_height', 'low'),
      ('a27', 'yes'),
    ]);
    walk('Test 9 – centralt numerärt överläge', 'us', [
      ('a_type', 'zone'),
      ('a31', 'yes'),
    ]);
    walk('Test 10 – varierat uppspel och varierad spelyta', 'them', [
      ('b_type', 'varied'),
      ('b_area', 'varied'),
      ('b33', 'yes'),
    ]);
    walk('Test 11 – hanterbar risk för LÅS KANT', 'them', [
      ('b_type', 'short'),
      ('b_area', 'wide'),
      ('b08', 'yes'),
      ('b27', 'yes'),
    ]);
    walk('Test 14 – enbart grundobservationer', 'us', [
      ('a_form', '4-4-2'),
      ('a_type', 'zone'),
      ('a_height', 'mid'),
    ]);
    walk('Test 17 – överlappande frågor (Q_A07 och Q_A28)', 'us', [
      ('a_type', 'zone'),
      ('a_height', 'low'),
      ('a07', 'yes'),
    ]);
    walk('Test 18 – motsägande observationer om central pressfälla', 'them', [
      ('b_type', 'short'),
      ('b_area', 'central'),
      ('b09', 'yes'),
      ('b37', 'yes'),
      ('b29', 'yes'),
    ]);
    out.writeln(
      'Test 12 (ändrad matchbild), 13 (registreringsordning), 15 '
      '(versionskonflikt) och 16 visas inte som tabeller: de prövar att '
      'resultatet *inte* ändras och finns som tester.\n',
    );

    out.writeln('## Fler varianter, nivåer och hinder\n');
    walk('FÄLLA MITTEN med rättvända mottagare: ett hinder', 'them', [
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
      '# Taktisk kärna ${content.info.version} (T2.2) – genomgång svar för svar\n\n'
      'Skapad av `flutter test test/live_analysis_core_probe_test.dart` '
      'från paketet teamzone.core ${content.info.version} med Eksjös '
      'lagpaket, direkt från motorn. Varje rad är läget efter svaret på '
      'raden: högst fyra föreslagna frågor (med varför de föreslås) och '
      'högst tre lösningskort för spåret (nivå, varför, för Grundförslag '
      'grundpoängen per observation – länkens vikt gånger hur viktig '
      'observationen är för lösningen –, kontextuell '
      'relevans, risker, hinder och vad som ska kontrolleras). Kolumnen '
      'Ändring visar kort som kom till (+) eller försvann (−).\n\n$out',
    );
  });
}
