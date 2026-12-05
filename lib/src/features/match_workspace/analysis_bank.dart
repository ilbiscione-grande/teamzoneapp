/// The general observation bank for tactical live analysis: every
/// observation in the specification, with stable keys that never change
/// meaning. Texts live here in both languages, so the bank works offline
/// and a registration can store the text it was made with. Teams add their
/// own observations in their profile (step 1c); this list is a start, not a
/// limit.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/match_formations.dart';

/// Bumped when a text changes; stored with each registration.
const analysisBankVersion = 1;

/// A phase of play, always named from our side with the opponent as the
/// subject, so it is never unclear which team is analysed.
class AnalysisPhase {
  const AnalysisPhase(this.key, this.label, this.ours);
  final String key;
  final AnalysisLabel label;

  /// Our phase it belongs to, e.g. "Vårt uppspel" for their press.
  final AnalysisLabel ours;
}

const analysisPhases = [
  AnalysisPhase(
    'opp_press',
    AnalysisLabel('Deras press', 'Their press'),
    AnalysisLabel('Vårt uppspel', 'Our build-up'),
  ),
  AnalysisPhase(
    'opp_defence',
    AnalysisLabel('Deras försvar', 'Their defence'),
    AnalysisLabel('Vårt anfall', 'Our attack'),
  ),
  AnalysisPhase(
    'opp_attack',
    AnalysisLabel('Deras uppspel och anfall', 'Their build-up and attack'),
    AnalysisLabel('Vårt försvar', 'Our defence'),
  ),
  AnalysisPhase(
    'after_our_win',
    AnalysisLabel('Efter vår bollvinst', 'After we win the ball'),
    AnalysisLabel('Vår offensiva omställning', 'Our attacking transition'),
  ),
  AnalysisPhase(
    'after_our_loss',
    AnalysisLabel('Efter vår bollförlust', 'After we lose the ball'),
    AnalysisLabel('Vår defensiva omställning', 'Our defensive transition'),
  ),
  AnalysisPhase(
    'set_pieces_theirs',
    AnalysisLabel('Fasta – deras', 'Set pieces – theirs'),
    AnalysisLabel('Vårt försvar vid fasta', 'Defending set pieces'),
  ),
  AnalysisPhase(
    'set_pieces_ours',
    AnalysisLabel('Fasta – våra', 'Set pieces – ours'),
    AnalysisLabel('Vårt anfall vid fasta', 'Attacking set pieces'),
  ),
];

/// Where an opponent structure is registered (spec 5.1).
const analysisStructurePhases = [
  AnalysisPhase(
    'opp_build_up',
    AnalysisLabel('Deras uppspel', 'Their build-up'),
    AnalysisLabel('Vårt försvar', 'Our defence'),
  ),
  AnalysisPhase(
    'opp_established',
    AnalysisLabel('Deras etablerade anfall', 'Their established attack'),
    AnalysisLabel('Vårt försvar', 'Our defence'),
  ),
  AnalysisPhase(
    'opp_high_press',
    AnalysisLabel('Deras höga press', 'Their high press'),
    AnalysisLabel('Vårt uppspel', 'Our build-up'),
  ),
  AnalysisPhase(
    'opp_mid_block',
    AnalysisLabel('Deras mellanhöga block', 'Their mid block'),
    AnalysisLabel('Vårt anfall', 'Our attack'),
  ),
  AnalysisPhase(
    'opp_low_block',
    AnalysisLabel('Deras låga block', 'Their low block'),
    AnalysisLabel('Vårt anfall', 'Our attack'),
  ),
];

/// Opponent formations offered for a format. 11v11 has the
/// specification's list; smaller formats use the line-up's formations. Free
/// text is always allowed besides these.
List<String> analysisFormationsFor(String? format) =>
    format == null || format == '11v11'
    ? const [
        '4-4-2',
        '4-3-3',
        '4-2-3-1',
        '4-1-4-1',
        '4-5-1',
        '3-5-2',
        '3-4-3',
        '5-3-2',
        '5-4-1',
        '3-2-5',
        '2-3-5',
        '3-1-6',
      ]
    : formationsFor(format);

/// One observation a leader can register with a tap.
class ObservationDefinition {
  const ObservationDefinition(
    this.key,
    this.phase,
    this.label, {
    this.source = 'general',
  });
  final String key, phase;
  final AnalysisLabel label;

  /// `general` (this bank) or `team` (the team's own, in its profile).
  final String source;

  /// Stored with each registration, so history keeps today's text.
  Map<String, dynamic> snapshot() => {
    'sv': label.sv,
    'en': label.en,
    'source': source,
    'version': analysisBankVersion,
  };
}

/// The set-piece types an observation in a set-piece phase can be about
/// (stored in its detail as `set_piece`).
const analysisSetPieceTypes = {
  'goal_kick': AnalysisLabel('Inspark', 'Goal kick'),
  'corner': AnalysisLabel('Hörna', 'Corner'),
  'free_kick': AnalysisLabel('Frispark', 'Free kick'),
  'throw_in': AnalysisLabel('Inkast', 'Throw-in'),
  'kick_off': AnalysisLabel('Avspark', 'Kick-off'),
};

ObservationDefinition _o(String phase, String key, String sv, String en) =>
    ObservationDefinition('$phase.$key', phase, AnalysisLabel(sv, en));

List<ObservationDefinition> _setPieces(String phase) => [
  _o(phase, 'short_or_long', 'Kort eller lång variant', 'Short or long'),
  _o(phase, 'near_zone', 'Främre yta', 'Near zone'),
  _o(phase, 'central_zone', 'Central yta', 'Central zone'),
  _o(phase, 'far_zone', 'Bortre yta', 'Far zone'),
  _o(
    phase,
    'outside_box',
    'Spelare utanför straffområdet',
    'Players outside the box',
  ),
  _o(phase, 'blocks', 'Blockeringar', 'Blocks'),
  _o(phase, 'set_runs', 'Förutbestämda löpmönster', 'Rehearsed runs'),
  _o(phase, 'zonal', 'Zonmarkering', 'Zonal marking'),
  _o(phase, 'man', 'Manmarkering', 'Man marking'),
  _o(phase, 'mixed', 'Kombinerad markering', 'Mixed marking'),
  _o(
    phase,
    'weak_second_ball',
    'Svag andrabollsorganisation',
    'Weak second-ball organisation',
  ),
  _o(phase, 'weak_rest_defence', 'Bristande restförsvar', 'Poor rest defence'),
];

/// Every observation in the general bank, phase by phase.
final List<ObservationDefinition> generalObservations = List.unmodifiable([
  // 5.2 Our build-up – their press.
  _o(
    'opp_press',
    'first_line_one',
    'En spelare i första presslinjen',
    'One player in the first pressing line',
  ),
  _o(
    'opp_press',
    'first_line_two',
    'Två spelare i första presslinjen',
    'Two players in the first pressing line',
  ),
  _o(
    'opp_press',
    'first_line_three',
    'Tre spelare i första presslinjen',
    'Three players in the first pressing line',
  ),
  _o(
    'opp_press',
    'first_line_four',
    'Fyra eller fler i första presslinjen',
    'Four or more in the first pressing line',
  ),
  _o('opp_press', 'man_oriented', 'Manorienterad press', 'Man-oriented press'),
  _o('opp_press', 'zonal', 'Zonorienterad press', 'Zonal press'),
  _o('opp_press', 'aggressive', 'Aggressiv press', 'Aggressive press'),
  _o('opp_press', 'passive', 'Passiv press', 'Passive press'),
  _o(
    'opp_press',
    'closes_centre',
    'Stänger centrala passningsvägar',
    'Closes central passing lanes',
  ),
  _o('opp_press', 'forces_wide', 'Styr spelet mot kanten', 'Forces play wide'),
  _o(
    'opp_press',
    'forces_inside',
    'Styr spelet centralt',
    'Forces play inside',
  ),
  _o(
    'opp_press',
    'trigger_back_pass',
    'Press vid bakåtpassning',
    'Presses on a back pass',
  ),
  _o(
    'opp_press',
    'trigger_full_back',
    'Press vid passning till ytterback',
    'Presses on a pass to the full-back',
  ),
  _o(
    'opp_press',
    'trigger_poor_touch',
    'Press vid dålig mottagning',
    'Presses on a poor touch',
  ),
  _o(
    'opp_press',
    'trigger_facing_back',
    'Press vid felvänd mottagare',
    'Presses a receiver facing their own goal',
  ),
  _o(
    'opp_press',
    'trigger_keeper',
    'Press vid passning till målvakt',
    'Presses on a pass to the goalkeeper',
  ),
  _o(
    'opp_press',
    'gaps_between_lines',
    'Stora avstånd mellan presslinjerna',
    'Big gaps between the pressing lines',
  ),
  _o(
    'opp_press',
    'unsynchronised',
    'Osynkroniserad press',
    'Unsynchronised press',
  ),
  // 5.3 Our established attack – their defence.
  _o(
    'opp_defence',
    'narrow_compact',
    'Smalt och kompakt försvar',
    'Narrow and compact defence',
  ),
  _o('opp_defence', 'wide', 'Brett försvar', 'Wide defence'),
  _o('opp_defence', 'high_line', 'Hög backlinje', 'High defensive line'),
  _o('opp_defence', 'low_line', 'Låg backlinje', 'Low defensive line'),
  _o(
    'opp_defence',
    'gaps_between_units',
    'Stora avstånd mellan lagdelarna',
    'Big gaps between the units',
  ),
  _o(
    'opp_defence',
    'gaps_in_back_line',
    'Stora avstånd mellan försvarsspelarna',
    'Big gaps between the defenders',
  ),
  _o(
    'opp_defence',
    'full_back_steps_out',
    'Aggressivt klivande ytterback',
    'Full-back steps out aggressively',
  ),
  _o(
    'opp_defence',
    'centre_back_follows',
    'Mittback följer mötande anfallare',
    'Centre-back follows a dropping striker',
  ),
  _o(
    'opp_defence',
    'holding_mid_leaves',
    'Defensiv mittfältare lämnar sin position',
    'Holding midfielder leaves their position',
  ),
  _o('opp_defence', 'slow_shift', 'Långsam överflyttning', 'Slow shift'),
  _o(
    'opp_defence',
    'over_shift',
    'Överdriven överflyttning mot bollsidan',
    'Over-shifts to the ball side',
  ),
  _o(
    'opp_defence',
    'weak_far_side',
    'Svag bevakning av bortre ytan',
    'Far side poorly covered',
  ),
  _o(
    'opp_defence',
    'weak_defender',
    'Svag individuell försvarare',
    'Weak individual defender',
  ),
  _o(
    'opp_defence',
    'weak_half_space',
    'Svagt försvar av ytan mellan ytterback och mittback',
    'Gap between full-back and centre-back poorly defended',
  ),
  _o(
    'opp_defence',
    'weak_zone_14',
    'Svagt försvar av ytan framför backlinjen',
    'Space in front of the back line poorly defended',
  ),
  _o(
    'opp_defence',
    'weak_cut_back',
    'Svagt försvar av tillbakaspel från kortlinjen',
    'Cut-backs poorly defended',
  ),
  _o(
    'opp_defence',
    'poor_communication',
    'Bristande kommunikation vid positionsbyten',
    'Poor communication when we rotate',
  ),
  // 5.4 Our defence – their build-up and attack.
  _o('opp_attack', 'short_build_up', 'Kort uppspel', 'Short build-up'),
  _o('opp_attack', 'long_build_up', 'Långt uppspel', 'Long build-up'),
  _o(
    'opp_attack',
    'two_at_back',
    'Uppspel med två backar',
    'Builds up with two at the back',
  ),
  _o(
    'opp_attack',
    'three_at_back',
    'Uppspel med tre backar',
    'Builds up with three at the back',
  ),
  _o(
    'opp_attack',
    'keeper_involved',
    'Målvakt aktiv i uppspel',
    'Goalkeeper active in build-up',
  ),
  _o(
    'opp_attack',
    'seeks_holding_mid',
    'Söker defensiv mittfältare',
    'Looks for the holding midfielder',
  ),
  _o(
    'opp_attack',
    'seeks_striker',
    'Söker central anfallare',
    'Looks for the centre-forward',
  ),
  _o(
    'opp_attack',
    'seeks_full_back',
    'Söker ytterback',
    'Looks for the full-back',
  ),
  _o(
    'opp_attack',
    'seeks_winger',
    'Söker ytterforward',
    'Looks for the winger',
  ),
  _o(
    'opp_attack',
    'early_balls_behind',
    'Tidiga djupledsbollar',
    'Early balls in behind',
  ),
  _o(
    'opp_attack',
    'quick_switches',
    'Snabba spelvändningar',
    'Quick switches of play',
  ),
  _o(
    'opp_attack',
    'overload_one_side',
    'Överbelastning på ena sidan',
    'Overloads one side',
  ),
  _o(
    'opp_attack',
    'overlapping_full_back',
    'Överlappande ytterback',
    'Overlapping full-back',
  ),
  _o(
    'opp_attack',
    'underlapping_full_back',
    'Underlappande ytterback',
    'Underlapping full-back',
  ),
  _o(
    'opp_attack',
    'inverted_full_back',
    'Inverterad ytterback',
    'Inverted full-back',
  ),
  _o(
    'opp_attack',
    'striker_drops',
    'Anfallare möter mellan lagdelarna',
    'Striker drops between the lines',
  ),
  _o(
    'opp_attack',
    'third_man',
    'Återkommande tredjemansspel',
    'Repeated third-man combinations',
  ),
  _o(
    'opp_attack',
    'rotations',
    'Återkommande positionsrotationer',
    'Repeated positional rotations',
  ),
  _o(
    'opp_attack',
    'playmaker',
    'Tydlig central spelfördelare',
    'Clear central playmaker',
  ),
  _o(
    'opp_attack',
    'keeper_weak_feet',
    'Osäker målvakt med fötterna',
    'Goalkeeper uncomfortable with the ball at their feet',
  ),
  _o(
    'opp_attack',
    'weak_foot_defender',
    'Försvarare med tydligt svagare fot',
    'Defender with a clearly weaker foot',
  ),
  _o('opp_attack', 'prefers_crosses', 'Prioriterar inlägg', 'Prefers crosses'),
  _o(
    'opp_attack',
    'prefers_cut_backs',
    'Prioriterar tillbakaspel från kortlinjen',
    'Prefers cut-backs',
  ),
  // 5.5 Our attacking transition – their reaction to losing the ball.
  _o(
    'after_our_win',
    'counter_press',
    'Aggressiv direkt återerövring',
    'Aggressive counter-press',
  ),
  _o(
    'after_our_win',
    'quick_retreat',
    'Omedelbar defensiv reträtt',
    'Retreats at once',
  ),
  _o(
    'after_our_win',
    'slow_retreat',
    'Långsam defensiv reträtt',
    'Slow retreat',
  ),
  _o('after_our_win', 'high_full_backs', 'Höga ytterbackar', 'High full-backs'),
  _o(
    'after_our_win',
    'weak_central_rest',
    'Svagt centralt restförsvar',
    'Weak central rest defence',
  ),
  _o(
    'after_our_win',
    'weak_wide_rest',
    'Svagt restförsvar i ytterzonerna',
    'Weak rest defence out wide',
  ),
  _o(
    'after_our_win',
    'outnumbered_rest',
    'Numerärt svagt restförsvar',
    'Outnumbered rest defence',
  ),
  _o(
    'after_our_win',
    'gaps_in_rest',
    'Stora avstånd i restförsvaret',
    'Big gaps in the rest defence',
  ),
  _o(
    'after_our_win',
    'crowd_the_ball',
    'Många spelare samlade runt bollen',
    'Many players around the ball',
  ),
  _o('after_our_win', 'free_far_side', 'Fri bortre sida', 'Free far side'),
  _o('after_our_win', 'free_centre', 'Fri central yta', 'Free central space'),
  _o('after_our_win', 'free_depth', 'Fri djupledsyta', 'Free space in behind'),
  // 5.6 Our defensive transition – their reaction to winning the ball.
  _o(
    'after_our_loss',
    'first_pass_forward',
    'Första passningen direkt framåt',
    'First pass straight forward',
  ),
  _o(
    'after_our_loss',
    'first_pass_safe',
    'Första passningen bakåt eller i sidled',
    'First pass back or sideways',
  ),
  _o(
    'after_our_loss',
    'seeks_striker',
    'Söker central anfallare',
    'Looks for the centre-forward',
  ),
  _o(
    'after_our_loss',
    'seeks_winger',
    'Söker ytterforward',
    'Looks for the winger',
  ),
  _o(
    'after_our_loss',
    'wingers_run_in_behind',
    'Ytterforwards attackerar direkt i djupled',
    'Wingers run in behind at once',
  ),
  _o(
    'after_our_loss',
    'counter_central',
    'Kontring centralt',
    'Counters through the middle',
  ),
  _o(
    'after_our_loss',
    'counter_wide',
    'Kontring längs kanten',
    'Counters down the wing',
  ),
  _o(
    'after_our_loss',
    'counter_carry',
    'Kontring genom bolltransport',
    'Counters by carrying the ball',
  ),
  _o(
    'after_our_loss',
    'counter_long_pass',
    'Kontring genom längre passning',
    'Counters with a longer pass',
  ),
  _o(
    'after_our_loss',
    'many_join',
    'Många spelare följer med i omställningen',
    'Many players join the counter',
  ),
  _o(
    'after_our_loss',
    'few_join',
    'Få spelare följer med i omställningen',
    'Few players join the counter',
  ),
  _o(
    'after_our_loss',
    'key_counter_player',
    'Tydlig individuell kontringsspelare',
    'Clear individual counter threat',
  ),
  _o(
    'after_our_loss',
    'keeps_ball',
    'Prioriterar att behålla bollen',
    'Prefers to keep the ball',
  ),
  // 5.7 Set pieces, theirs and ours apart.
  ..._setPieces('set_pieces_theirs'),
  ..._setPieces('set_pieces_ours'),
]);

/// The general bank's observations in one phase, in bank order.
List<ObservationDefinition> observationsIn(String phase) =>
    generalObservations.where((item) => item.phase == phase).toList();

/// A general observation by its key, or null (a team's own, or removed).
ObservationDefinition? observationByKey(String key) {
  for (final item in generalObservations) {
    if (item.key == key) return item;
  }
  return null;
}
