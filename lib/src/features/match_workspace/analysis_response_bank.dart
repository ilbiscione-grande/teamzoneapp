/// TeamZone's general tactical responses (step 2b): the specification's
/// examples and a few more, each linked to the observations that make it
/// relevant. Possible solutions, not universally right decisions: clubs and
/// teams copy and adapt them (the original never changes) or write their
/// own. Keys are stable and language-free; texts live here in both
/// languages, so the bank works offline.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_profile.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_responses.dart';

/// Bumped when a text changes; stored with each verdict on a suggestion.
const responseBankVersion = 1;

TacticalResponse _r(
  String key, {
  required String phase,
  required List<String> triggers,
  required AnalysisLabel name,
  required AnalysisLabel command,
  required AnalysisLabel action,
  AnalysisLabel? effect,
  AnalysisLabel? risks,
  AnalysisLabel? evaluate,
  AnalysisLabel? positions,
  String insight = ResponseInsight.opportunity,
  String combination = ResponseCombination.all,
  int? minCount,
}) => TacticalResponse(
  key: 'resp.$key',
  source: ResponseSource.general,
  phase: phase,
  triggers: triggers,
  combination: combination,
  // One observation alone suggests nothing; two different ones together
  // already say something.
  minCount: minCount ?? (triggers.length > 1 ? 1 : 2),
  insight: insight,
  name: name,
  command: command,
  action: action,
  effect: effect,
  risks: risks,
  evaluate: evaluate,
  positions: positions,
);

const _l = AnalysisLabel.new;

final List<TacticalResponse> generalResponses = List.unmodifiable([
  // Their press – our build-up.
  _r(
    'press_one_up',
    phase: 'opp_press',
    triggers: ['opp_press.first_line_one'],
    name: _l('Två mot en i första linjen', 'Two against one in the first line'),
    command: _l('Två bak', 'Two back'),
    action: _l(
      'Behåll numerärt överläge med två mittbackar och låt den defensiva '
          'mittfältaren positionera sig högre.',
      'Keep the extra player with two centre-backs and let the holding '
          'midfielder take up a higher position.',
    ),
    effect: _l(
      'En spelare mer i nästa linje.',
      'One more player in the next line.',
    ),
    risks: _l(
      'Kräver att mittbackarna vågar driva in i ytan.',
      'Needs centre-backs who dare to carry the ball forward.',
    ),
    evaluate: _l(
      'Kommer vi förbi första presslinjen oftare?',
      'Do we get past the first pressing line more often?',
    ),
    positions: _l('Mittbackar, sexa', 'Centre-backs, holding midfielder'),
  ),
  _r(
    'press_two_up',
    phase: 'opp_press',
    triggers: ['opp_press.first_line_two'],
    name: _l('Uppspel med tre', 'Build up with three'),
    command: _l('Sex låg', 'Six low'),
    action: _l(
      'Skapa vid behov en uppspelsstruktur med tre spelare för att etablera '
          'numerärt överläge.',
      'If needed, build up with three players to create an extra man.',
    ),
    effect: _l(
      'Tre mot två i första linjen.',
      'Three against two in the first line.',
    ),
    risks: _l(
      'Färre spelare framåt; mittfältet kan bli tunt.',
      'Fewer players forward; midfield can get thin.',
    ),
    evaluate: _l(
      'Spelar vi oss ur pressen utan långa bollar?',
      'Do we play out of the press without long balls?',
    ),
    positions: _l(
      'Sexa eller ytterback faller ned',
      'Holding midfielder or full-back drops',
    ),
  ),
  _r(
    'press_three_up',
    phase: 'opp_press',
    triggers: ['opp_press.first_line_three'],
    name: _l('Målvakten med eller bakom linjen', 'Keeper in, or play behind'),
    command: _l('Bakom', 'Behind'),
    action: _l(
      'Involvera målvakten eller utnyttja ytorna bakom första presslinjen.',
      'Involve the keeper or use the spaces behind the first pressing line.',
    ),
    effect: _l(
      'Spelaren över eller en fri spelare mellan linjerna.',
      'An extra man or a free player between the lines.',
    ),
    risks: _l(
      'Målvaktens fötter; en förlorad boll nära eget mål.',
      "The keeper's feet; a ball lost close to our goal.",
    ),
    evaluate: _l('Hittar vi den fria spelaren?', 'Do we find the free player?'),
  ),
  _r(
    'press_man',
    phase: 'opp_press',
    triggers: ['opp_press.man_oriented'],
    name: _l('Rotera och tredjemansspel', 'Rotate and play the third man'),
    command: _l('Rotera', 'Rotate'),
    action: _l(
      'Använd rotationer, positionsbyten och tredjemansspel.',
      'Use rotations, position swaps and third-man combinations.',
    ),
    effect: _l(
      'Markeringarna dras isär och ytor öppnas.',
      'The markers are pulled apart and spaces open.',
    ),
    risks: _l(
      'Kräver att alla vet vem som fyller vilken yta.',
      'Everyone must know who fills which space.',
    ),
    evaluate: _l(
      'Blir någon spelbar rättvänd?',
      'Does someone get the ball facing forward?',
    ),
  ),
  _r(
    'press_two_man_six',
    phase: 'opp_press',
    triggers: ['opp_press.first_line_two', 'opp_press.man_oriented'],
    name: _l('Sexan drar, en annan går in', 'The six pulls, another goes in'),
    command: _l('Vänd', 'Turn'),
    action: _l(
      'Använd den defensiva mittfältarens rörelse för att frigöra en yta som '
          'en annan mittfältare kan söka sig in i.',
      "Use the holding midfielder's movement to free a space another "
          'midfielder can move into.',
    ),
    effect: _l(
      'En yta bakom första presslinjen.',
      'A space behind the first pressing line.',
    ),
    risks: _l(
      'Fungerar bara om deras mittfältare följer med.',
      'Only works if their midfielder follows.',
    ),
    evaluate: _l(
      'Följer deras mittfältare, och hittar vi ytan?',
      'Does their midfielder follow, and do we find the space?',
    ),
  ),
  _r(
    'press_gaps',
    phase: 'opp_press',
    triggers: ['opp_press.gaps_between_lines'],
    name: _l('Spela mellan presslinjerna', 'Play between the pressing lines'),
    command: _l('Mellan', 'Between'),
    action: _l(
      'Sök spelaren mellan linjerna direkt när första linjen kliver.',
      'Find the player between the lines as soon as the first line steps.',
    ),
    evaluate: _l(
      'Når vi spelaren mellan linjerna?',
      'Do we reach the player between the lines?',
    ),
  ),
  // Their defence – our attack.
  _r(
    'narrow_block',
    phase: 'opp_defence',
    triggers: ['opp_defence.narrow_compact'],
    name: _l('Bredd och snabba vändningar', 'Width and quick switches'),
    command: _l('Vänd', 'Switch'),
    action: _l(
      'Skapa bredd och utnyttja snabba spelvändningar.',
      'Create width and use quick switches of play.',
    ),
    effect: _l(
      'En-mot-en på kanten innan blocket hinner flytta.',
      'One against one out wide before the block shifts.',
    ),
    risks: _l(
      'Långsamma vändningar ger dem tid att flytta.',
      'Slow switches give them time to shift.',
    ),
    evaluate: _l(
      'Får yttern bollen med tid?',
      'Does the winger get the ball with time?',
    ),
  ),
  _r(
    'full_back_steps_out',
    phase: 'opp_defence',
    triggers: ['opp_defence.full_back_steps_out'],
    name: _l(
      'Locka fram ytterbacken, attackera bakom',
      'Draw the full-back out, attack behind',
    ),
    command: _l('Locka', 'Lure'),
    action: _l(
      'Locka fram ytterbacken och attackera ytan bakom.',
      'Draw the full-back out and attack the space behind.',
    ),
    effect: _l(
      'Löpning i djupled bakom ytterbacken.',
      'A run in behind the full-back.',
    ),
    risks: _l(
      'Kräver timing mellan den som lockar och den som löper.',
      'Needs timing between the one who lures and the one who runs.',
    ),
    evaluate: _l(
      'Kommer vi in bakom ytterbacken?',
      'Do we get in behind the full-back?',
    ),
  ),
  _r(
    'centre_back_follows',
    phase: 'opp_defence',
    triggers: ['opp_defence.centre_back_follows'],
    name: _l('Attackera ytan mittbacken lämnar', 'Attack the space he leaves'),
    command: _l('Bakom', 'Behind'),
    action: _l(
      'Låt en annan spelare attackera den frigjorda ytan när mittbacken följer '
          'den mötande anfallaren.',
      'Let another player attack the space left when the centre-back '
          'follows the striker coming short.',
    ),
    evaluate: _l(
      'Når vi ytan bakom mittbacken?',
      'Do we reach the space behind the centre-back?',
    ),
  ),
  _r(
    'high_line',
    phase: 'opp_defence',
    triggers: ['opp_defence.high_line'],
    name: _l('Hota i djupled', 'Threaten in behind'),
    command: _l('Djup', 'Deep'),
    action: _l(
      'Hota i djupled och kombinera mötande och djupledslöpande spelare.',
      'Threaten in behind and combine players coming short with runners in '
          'behind.',
    ),
    risks: _l(
      'Offside; långa bollar som bara ger bort bollen.',
      'Offside; long balls that only give the ball away.',
    ),
    evaluate: _l(
      'Kommer vi fria bakom backlinjen?',
      'Do we get free behind the back line?',
    ),
  ),
  _r(
    'slow_shift',
    phase: 'opp_defence',
    triggers: ['opp_defence.slow_shift'],
    name: _l('Överbelasta och isolera', 'Overload one side, isolate the other'),
    command: _l('Isolera', 'Isolate'),
    action: _l(
      'Överbelasta ena sidan och isolera en spelare på motsatt sida.',
      'Overload one side and isolate a player on the other.',
    ),
    evaluate: _l(
      'Får den isolerade spelaren en-mot-en?',
      'Does the isolated player get one against one?',
    ),
  ),
  _r(
    'high_line_slow_shift',
    phase: 'opp_defence',
    triggers: ['opp_defence.high_line', 'opp_defence.slow_shift'],
    name: _l('Diagonalt bakom backlinjen', 'Diagonal in behind'),
    command: _l('Bakom', 'Behind'),
    action: _l(
      'Vänd spelet och spela diagonalt bakom backlinjen på bortre sidan.',
      'Switch play and go diagonally in behind on the far side.',
    ),
    evaluate: _l(
      'Kommer vi bakom på bortre sidan?',
      'Do we get in behind on the far side?',
    ),
  ),
  // Their build-up and attack – our defence.
  _r(
    'long_to_striker',
    phase: 'opp_attack',
    triggers: ['opp_attack.long_build_up', 'opp_attack.seeks_striker'],
    name: _l('Första- och andraboll', 'First and second ball'),
    command: _l('Andraboll', 'Second ball'),
    action: _l(
      'Organisera för första- och andraboll.',
      'Organise for the first and the second ball.',
    ),
    effect: _l(
      'Vi vinner bollen efter deras långa uppspel.',
      'We win the ball after their long balls.',
    ),
    evaluate: _l('Vem vinner andrabollarna?', 'Who wins the second balls?'),
    insight: ResponseInsight.threat,
  ),
  _r(
    'quick_switches',
    phase: 'opp_attack',
    triggers: ['opp_attack.quick_switches'],
    name: _l('Stäng vändningen', 'Shut the switch'),
    command: _l('Säkra', 'Secure'),
    action: _l(
      'Kortare avstånd i laget och en bortre ytter som tar hand om ytan.',
      'Shorter distances in the team and a far-side winger who covers the '
          'space.',
    ),
    evaluate: _l(
      'Kommer de fortfarande fria på bortre sidan?',
      'Do they still get free on the far side?',
    ),
    insight: ResponseInsight.threat,
  ),
  // After we win the ball – our attacking transition.
  _r(
    'high_full_backs',
    phase: 'after_our_win',
    triggers: ['after_our_win.high_full_backs'],
    name: _l('Attackera bakom ytterbackarna', 'Attack behind the full-backs'),
    command: _l('Bakom', 'Behind'),
    action: _l(
      'Attackera ytorna bakom ytterbackarna vid bollvinst.',
      'Attack the spaces behind the full-backs when we win the ball.',
    ),
    evaluate: _l(
      'Når första passet ytan bakom ytterbacken?',
      'Does the first pass reach the space behind the full-back?',
    ),
  ),
  _r(
    'counter_press',
    phase: 'after_our_win',
    triggers: ['after_our_win.counter_press'],
    name: _l(
      'Kontrollerat förbi återerövringen',
      'Controlled past the counter-press',
    ),
    command: _l('Säkra', 'Secure'),
    action: _l(
      'Spela kontrollerat förbi första återerövringspressen.',
      'Play past the first counter-press in a controlled way.',
    ),
    evaluate: _l(
      'Behåller vi bollen efter vår bollvinst?',
      'Do we keep the ball after we win it?',
    ),
  ),
  // After we lose the ball – our defensive transition.
  _r(
    'key_counter_player',
    phase: 'after_our_loss',
    triggers: ['after_our_loss.key_counter_player'],
    name: _l('Stäng kontringsspelaren', 'Shut down the counter player'),
    command: _l('Säkra', 'Secure'),
    action: _l(
      'Begränsa spelarens möjlighet att bli rättvänd efter bollvinst.',
      'Stop the player from turning after they win the ball.',
    ),
    evaluate: _l(
      'Blir spelaren rättvänd i omställningen?',
      'Does the player turn in transition?',
    ),
    insight: ResponseInsight.threat,
  ),
  _r(
    'counter_runs',
    phase: 'after_our_loss',
    triggers: [
      'after_our_loss.first_pass_forward',
      'after_our_loss.wingers_run_in_behind',
    ],
    name: _l('Restförsvar mot djupledslöpningar', 'Rest defence against runs'),
    command: _l('Säkra', 'Secure'),
    action: _l(
      'Håll en spelare mer i restförsvaret och stör första passet framåt.',
      'Keep one more player back and press the first forward pass.',
    ),
    evaluate: _l(
      'Kommer deras ytterforwards fria i djupled?',
      'Do their wingers get free in behind?',
    ),
    insight: ResponseInsight.threat,
  ),
]);

/// Every response the team of [analysis] uses: the general bank, the
/// club's and the team's own, copies in place of their originals.
List<TacticalResponse> responsesFor(MatchAnalysis analysis) => responseBank(
  general: generalResponses,
  club: [
    for (final json in analysis.clubResponses)
      TacticalResponse.fromJson(json, source: ResponseSource.club),
  ],
  team: AnalysisProfile(analysis.profile).responses,
);
