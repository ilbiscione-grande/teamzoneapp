// The tactical core 1.0 (spec "TeamZone – Live Analysis: Ny taktisk
// kärna 1.0", 2026-12-14, approved with changes the same day): the bank as
// plain data. core_package.mjs turns it into the content package.
//
// Ids: lower case (the database takes only lower case keys); Q_A01 in the
// spec is q_a01 here, S_A01 is s_a01. English texts are still to be
// written: en = sv for now.

export const FORMATIONS = ['4-4-2', '4-3-3', '4-2-3-1', '4-1-4-1', '4-4-1-1',
  '4-5-1', '3-4-3', '3-5-2', '3-4-2-1', '5-3-2', '5-4-1'];

// Ground questions (block 1) ------------------------------------------------

export const BASE = {
  q_base_formation: { label: 'Grundformation', short: 'Grundform.', track: null,
    answers: [...FORMATIONS.map((f) => [f, f]), ['other', 'Annan']] },
  q_a_base_formation: { label: 'Pressformation', short: 'Pressform.', track: 'us',
    answers: [...FORMATIONS.map((f) => [f, f]), ['other', 'Annan']] },
  q_a_base_type: { label: 'Presstyp', short: 'Presstyp', track: 'us',
    answers: [['man', 'Man'], ['zone', 'Zon'], ['mixed', 'Blandad']] },
  q_a_base_height: { label: 'Presshöjd', short: 'Presshöjd', track: 'us',
    answers: [['high', 'Hög'], ['mid', 'Mellan'], ['low', 'Låg'], ['mixed', 'Blandad']] },
  q_b_base_structure: { label: 'Antal i speluppbyggnad', short: 'Uppspel',
    track: 'them', hint: 'Första siffran: spelare i första uppspelslinjen. Målvakten räknas inte.',
    answers: [['2_1', '2+1'], ['2_2', '2+2'], ['2_3', '2+3'], ['3_1', '3+1'],
      ['3_2', '3+2'], ['3_3', '3+3'], ['4_1', '4+1'], ['4_2', '4+2'], ['other', 'Annan']] },
  q_b_base_type: { label: 'Typ av speluppbyggnad', short: 'Typ', track: 'them',
    answers: [['short', 'Kort'], ['long', 'Lång'], ['varied', 'Varierad']] },
  q_b_base_area: { label: 'Spelyta som söks', short: 'Spelyta', track: 'them',
    answers: [['wide', 'Kant'], ['central', 'Centralt'], ['varied', 'Varierat']] },
};

// Ground observation → solution (§14 matrix weight 2; what only §12
// names, weight 1). [question, answer, solution, weight, type?]
export const ACTIVATIONS = [
  // Spår A – presstyp
  ...['s_a01', 's_a04', 's_a03'].map((s) => ['q_a_base_type', 'man', s, 2]),
  ...['s_a11', 's_a08', 's_a12'].map((s) => ['q_a_base_type', 'zone', s, 2]),
  ...['s_a01', 's_a04', 's_a10'].map((s) => ['q_a_base_type', 'mixed', s, 2]),
  ['q_a_base_type', 'man', 's_a10', 1],
  ['q_a_base_type', 'mixed', 's_a11', 1],
  ['q_a_base_type', 'man', 's_a02', 1, 'supports'],
  // Spår A – presshöjd
  ...['s_a02', 's_a07', 's_a08', 's_a09'].map((s) => ['q_a_base_height', 'high', s, 2]),
  ...['s_a05', 's_a06', 's_a08'].map((s) => ['q_a_base_height', 'mid', s, 2]),
  ...['s_a11', 's_a12', 's_a05'].map((s) => ['q_a_base_height', 'low', s, 2]),
  ...['s_a06', 's_a03'].map((s) => ['q_a_base_height', 'mixed', s, 2]),
  ['q_a_base_height', 'high', 's_a03', 1],
  ['q_a_base_height', 'high', 's_a10', 1],
  ['q_a_base_height', 'mid', 's_a03', 1],
  ['q_a_base_height', 'mid', 's_a07', 1],
  ['q_a_base_height', 'mid', 's_a12', 1],
  // Spår A – pressformation
  ...Object.entries({
    '4-4-2': ['s_a07', 's_a08'], '4-3-3': ['s_a03', 's_a07'],
    '4-2-3-1': ['s_a08', 's_a11'], '4-1-4-1': ['s_a08', 's_a11'],
    '4-4-1-1': ['s_a07', 's_a08'], '4-5-1': ['s_a05', 's_a12'],
    '3-4-3': ['s_a10', 's_a07'], '3-5-2': ['s_a07', 's_a10'],
    '3-4-2-1': ['s_a07', 's_a10'], '5-3-2': ['s_a07', 's_a12'],
    '5-4-1': ['s_a11', 's_a12'],
  }).flatMap(([f, ss]) => ss.map((s) => ['q_a_base_formation', f, s, 2])),
  // Spår B – typ
  ...['s_b09', 's_b07'].map((s) => ['q_b_base_type', 'short', s, 2]),
  ...['s_b10', 's_b11', 's_b12'].map((s) => ['q_b_base_type', 'long', s, 2]),
  ...['s_b09', 's_b06'].map((s) => ['q_b_base_type', 'varied', s, 2]),
  ...['s_b01', 's_b02', 's_b03', 's_b04', 's_b05', 's_b06', 's_b08']
    .map((s) => ['q_b_base_type', 'short', s, 1]),
  ...['s_b02', 's_b07', 's_b10', 's_b11', 's_b12']
    .map((s) => ['q_b_base_type', 'varied', s, 1]),
  // Spår B – sökt spelyta
  ...['s_b02', 's_b04'].map((s) => ['q_b_base_area', 'wide', s, 2]),
  ...['s_b01', 's_b05'].map((s) => ['q_b_base_area', 'central', s, 2]),
  ...['s_b02', 's_b01'].map((s) => ['q_b_base_area', 'varied', s, 2]),
  ['q_b_base_area', 'wide', 's_b03', 1],
  // Spår B – uppspelsstruktur
  ...Object.entries({
    '2_1': ['s_b08', 's_b01'], '2_2': ['s_b01', 's_b02'], '2_3': ['s_b01', 's_b09'],
    '3_1': ['s_b09', 's_b08'], '3_2': ['s_b09', 's_b02'], '3_3': ['s_b01', 's_b09'],
    '4_1': ['s_b08', 's_b04'], '4_2': ['s_b01', 's_b02'],
  }).flatMap(([v, ss]) => ss.map((s) => ['q_b_base_structure', v, s, 2])),
];

// §10: which deepening questions each ground observation brings forward.
const range = (p, a, b) => Array.from({ length: b - a + 1 }, (_, i) =>
  `${p}${String(a + i).padStart(2, '0')}`);
export const SUGGEST = [
  ['q_a_base_type', 'man', [...range('q_a', 1, 6), 'q_a16']],
  ['q_a_base_type', 'zone', [...range('q_a', 7, 12), 'q_a17', 'q_a18', 'q_a21', 'q_a31']],
  ['q_a_base_type', 'mixed', ['q_a01', 'q_a03', 'q_a06', ...range('q_a', 13, 16), 'q_a31']],
  ...Object.entries({
    '4-4-2': [10, 17, 18, 25], '4-3-3': [4, 17, 18, 25], '4-2-3-1': [7, 17, 18, 21, 31],
    '4-1-4-1': [7, 17, 21, 28, 31], '4-4-1-1': [10, 17, 18, 25], '4-5-1': [10, 25, 27, 29],
    '3-4-3': [2, 18, 19, 20], '3-5-2': [17, 18, 19, 20], '3-4-2-1': [18, 19, 20, 25],
    '5-3-2': [18, 19, 20, 29], '5-4-1': [19, 27, 28, 29],
  }).map(([f, n]) => ['q_a_base_formation', f, n.map((x) => range('q_a', x, x)[0])]),
  ...Object.entries({
    high: [4, 17, 24, 25], mid: [10, 17, 26, 28], low: [10, 27, 28, 29], mixed: [15, 26, 30],
  }).map(([h, n]) => ['q_a_base_height', h, n.map((x) => range('q_a', x, x)[0])]),
  ...Object.entries({
    '2_1': [1, 2, 3, 13], '2_2': [1, 4, 6, 28], '2_3': [1, 28, 29, 31], '3_1': [1, 2, 4, 5],
    '3_2': [1, 4, 5, 28], '3_3': [1, 28, 30, 31], '4_1': [2, 8, 13, 23], '4_2': [1, 8, 23, 24],
  }).map(([v, n]) => ['q_b_base_structure', v, n.map((x) => range('q_b', x, x)[0])]),
  ['q_b_base_type', 'short', range('q_b', 9, 13)],
  ['q_b_base_type', 'long', range('q_b', 14, 18), 20],
  ['q_b_base_type', 'varied', range('q_b', 19, 22), 15],
  ['q_b_base_area', 'wide', ['q_b08', ...range('q_b', 23, 27)]],
  ['q_b_base_area', 'central', ['q_b02', 'q_b09', ...range('q_b', 28, 32), 'q_b37']],
  // §13: Varierat – first understand what drives the variation.
  ['q_b_base_area', 'varied', range('q_b', 33, 36), 20],
  // T2.1 §11–12: an answer can bring a more specific question forward.
  ['q_a01', 'no', ['q_a31']],
  ['q_b09', 'yes', ['q_b37']],
  ['q_b09', 'sometimes', ['q_b37']],
];

// §10: "Frågor som saknar relevans för aktuell uppspelstyp ska
// nedprioriteras" and, at long build-up, receivers, depth and second
// balls weigh more than details of short build-up (the long row above
// weighs 20).
export const DEPRIORITIZE = [
  ['q_b_base_type', 'long', [...range('q_b', 9, 13), 'q_b02', 'q_b06', 'q_b37']],
  ['q_b_base_type', 'short', range('q_b', 14, 18)],
];

// Deepening questions (block 2) ----------------------------------------------
// [id, group, question, links, ifNo?]. A link: 'p:s_a01' primary support,
// 's:s_a04' secondary, 'pv:s_a10/behind_cb' primary variant, 'sv:…'
// secondary variant, 'pre:s_a12' confirms the prerequisite (optionally
// '/variant'; Ja confirms, Ibland makes it situational), 'lim:s_b05'
// contradicts it on Ja ('limn:' on Nej), 'risk:s_b04' risk, 'ctx:s_a03'
// context, 'neg:s_a01' lowers on Ja (T2.1 §14), each optionally '=note'.
// Modifiers after the kind (T2.1 §7–9, §15): the question's function for
// that solution (identify, deepen, opportunity, prerequisite, risk,
// variant), a risk's severity (manageable, situational, critical) and the
// instruction's intent (change, reinforce, maintain, exploit), e.g.
// 'p.identify.exploit:s_b05' or 'risk.critical:s_b06'.

export const GROUPS = {
  a_man: 'Man-orienterad press', a_zone: 'Zonpress', a_mixed: 'Blandad press',
  a_form: 'Formationsspecifikt', a_height: 'Presshöjd och ytor',
  b_struct: 'Uppspelsstruktur', b_short: 'Kort speluppbyggnad', b_long: 'Lång speluppbyggnad',
  b_varied: 'Varierad speluppbyggnad', b_wide: 'Kantorienterat uppspel',
  b_central: 'Centralt orienterat uppspel', b_area: 'Varierad spelyta',
};

export const DEEP = [
  ['q_a01', 'a_man', 'Följer de våra centrala mittfältare vid positionsbyten?', ['p:s_a01', 's:s_a04'], 'Lokala numerära överlägen centralt'],
  ['q_a02', 'a_man', 'Följer deras mittbackar våra mötande forwards?', ['pv:s_a10/behind_cb'], 'Spel på mötande forward'],
  ['q_a03', 'a_man', 'Följer deras kantspelare våra ytterbackar när de ändrar position?', ['pv:s_a10/behind_winger']],
  ['q_a04', 'a_man', 'Kan vi skapa en fri uppspelare genom att använda målvakten?', ['p:s_a02', 'pre:s_a02', 's:s_a03'], 'Alternativa uppspelsvägar utan aktiv målvakt'],
  ['q_a05', 'a_man', 'Kan våra spelare vända bort sina direkta motståndare?', ['s:s_a03', 'ctx:s_a03=Individuell pressbrytning']],
  ['q_a06', 'a_man', 'Uppstår fria spelare genom väggspel eller tredjemansspel?', ['p:s_a04', 'pre:s_a04', 's:s_a03']],
  ['q_a07', 'a_zone', 'Finns det spelbar yta mellan deras lagdelar?', ['p:s_a08', 'sv:s_a11/between_lines']],
  ['q_a08', 'a_zone', 'Finns det yta utanför deras pressorganisation?', ['p:s_a07', 's:s_a03']],
  ['q_a09', 'a_zone', 'Öppnas bortre sidan när de flyttar mot bollen?', ['p:s_a12', 'sv:s_a11/one_side']],
  ['q_a10', 'a_zone', 'Kan våra mittbackar driva framåt utan att bli pressade?', ['p:s_a05', 's:s_a06'], 'Bollcirkulation och alternativa passningsvägar'],
  ['q_a11', 'a_zone', 'Uppstår luckor mellan deras spelare när de flyttar över?', ['p:s_a08', 's:s_a12']],
  ['q_a12', 'a_zone', 'Kan vi skapa numerärt överläge på ena kanten?', ['pv:s_a11/wide', 's:s_a07']],
  ['q_a13', 'a_mixed', 'Bevakar de vår 6:a individuellt?', ['p.identify:s_a01', 's:s_a04']],
  ['q_a14', 'a_mixed', 'Överlämnar de spelare vid positionsbyten?', ['neg:s_a01', 'ctx:s_a01=Undersök ytor och osäkerhet vid överlämningar']],
  ['q_a15', 'a_mixed', 'Övergår de till man-man när bollen spelas ut på kanten?', ['p:s_a06', 's:s_a04']],
  ['q_a16', 'a_mixed', 'Kliver spelare ur sin zon för att följa våra rörelser?', ['p:s_a10', 's:s_a01']],
  ['q_a17', 'a_form', 'Finns det spelbar yta bakom deras första presslinje?', ['p:s_a08', 's:s_a03', 's:s_a04'], 'Spel utanför första presslinjen'],
  ['q_a18', 'a_form', 'Finns det yta utanför deras centrala mittfält?', ['p:s_a07', 's:s_a11']],
  ['q_a19', 'a_form', 'Kliver deras wingbacks upp på våra ytterbackar?', ['pv:s_a10/behind_wb'], 'Spel via ytterback eller andra frigjorda ytor'],
  ['q_a20', 'a_form', 'Kliver deras yttre mittbackar långt ut mot kanten?', ['pv:s_a10/between_cbs']],
  ['q_a21', 'a_form', 'Finns det yta på sidorna om deras defensiva mittfältare?', ['p:s_a08', 'sv:s_a11/between_lines']],
  ['q_a22', 'a_form', 'Kliver deras ytterbackar ur backlinjen för att pressa?', ['pv:s_a10/behind_fb']],
  ['q_a23', 'a_form', 'Finns det yta mellan deras ytterback och mittback?', ['pv:s_a10/inner_channel']],
  ['q_a24', 'a_height', 'Finns det spelbar yta bakom deras backlinje?', ['p:s_a09', 'sv:s_a10/behind_line']],
  ['q_a25', 'a_height', 'Har våra ytterbackar tid och yta med bollen?', ['p:s_a07', 's:s_a03'], 'Centrala uppspelsalternativ'],
  ['q_a26', 'a_height', 'Kan vi locka fram deras första presslinje genom att hålla bollen?', ['p:s_a06', 's:s_a05']],
  ['q_a27', 'a_height', 'Försvarar de smalt?', ['p:s_a12', 'p:s_a07', 'sv:s_a11/wide'], 'Centrala luckor och mellanrum'],
  ['q_a28', 'a_height', 'Finns det yta mellan deras mittfält och backlinje?', ['p:s_a08', 'sv:s_a11/between_lines']],
  ['q_a29', 'a_height', 'Flyttar de över långsamt vid spelvändningar?', ['p:s_a12'], 'Lokala kombinationer och överlägen'],
  ['q_a30', 'a_height', 'Kliver de upp i hög press vid tillbakaspel?', ['p:s_a06', 's:s_a09']],
  ['q_a31', 'a_zone', 'Kan vi skapa ett numerärt överläge centralt genom att flytta in ytterligare en spelare?', ['pv:s_a11/central'], 'Överläge på kanten eller i mellanytan'],

  ['q_b01', 'b_struct', 'Använder de målvakten aktivt i uppbyggnaden?', ['pv:s_b09/gk_active']],
  ['q_b02', 'b_struct', 'Söker de sin defensiva mittfältare tidigt?', ['p:s_b08', 's:s_b01', 's:s_b05'], 'Andra återkommande uppspelspunkter'],
  ['q_b03', 'b_struct', 'Faller en central mittfältare ner i backlinjen?', ['pv:s_b09/mid_drops']],
  ['q_b04', 'b_struct', 'Driver deras mittbackar framåt med boll?', ['pv:s_b09/lure_cb']],
  ['q_b05', 'b_struct', 'Söker deras yttre mittbackar spel längs kanten?', ['p:s_b02', 's:s_b04']],
  ['q_b06', 'b_struct', 'Spelar de ofta i sidled mellan sina uppspelare?', ['p:s_b02', 's:s_b09']],
  ['q_b07', 'b_struct', 'Har deras centrala mittfältare svårt att bli spelbara?', ['p.maintain:s_b01', 'pre:s_b09', 'ctx:s_b01=Behåll fungerande organisation']],
  ['q_b08', 'b_struct', 'Blir deras ytterbackar isolerade när de får bollen?', ['p:s_b04', 's:s_b02'], 'Kontroll av kantspelarens understöd'],
  ['q_b09', 'b_short', 'Tar deras centrala mottagare ofta emot bollen felvända?', ['p.identify.exploit:s_b05', 's:s_b03', 's:s_b01'], 'Förhindra central passning eller begränsa mottagaren'],
  ['q_b10', 'b_short', 'Spelar de ofta tillbaka till målvakten under press?', ['p:s_b07', 's:s_b06']],
  ['q_b11', 'b_short', 'Har deras uppspelare svårt att hantera aggressiv press?', ['pv:s_b09/trigger', 's:s_b06']],
  ['q_b12', 'b_short', 'Spelar de kort även när vi pressar högt?', ['p.deepen:s_b09', 's:s_b07']],
  ['q_b13', 'b_short', 'Söker de ofta samma spelare i uppbyggnaden?', ['p:s_b08', 's:s_b05']],
  ['q_b14', 'b_long', 'Söker de en tydlig targetspelare?', ['p:s_b10', 's:s_b11'], 'Alternativa mottagare och nedfallsytor'],
  ['q_b15', 'b_long', 'Söker de ytan bakom vår backlinje?', ['p:s_b12', 'risk.critical:s_b06=De söker ytan bakom vår backlinje'], 'Kontroll framför backlinjen'],
  ['q_b16', 'b_long', 'Fyller deras mittfält på aggressivt runt mottagaren?', ['p:s_b11', 's:s_b10'], 'Möjlighet till snabb omställning efter bollvinst'],
  ['q_b17', 'b_long', 'Söker de långa bollar mot våra kanter?', ['s:s_b10', 's:s_b12']],
  ['q_b18', 'b_long', 'Slår de långt även när bollhållaren inte är pressad?', ['p:s_b10', 's:s_b11'], 'Möjlighet att påverka deras val av uppspel'],
  ['q_b19', 'b_varied', 'Spelar de långt när vi stänger centrala alternativ?', ['p:s_b06', 's:s_b01']],
  ['q_b20', 'b_varied', 'Spelar de kort när vi avvaktar?', ['p:s_b09', 's:s_b04', 's:s_b05']],
  ['q_b21', 'b_varied', 'Söker de långt när målvakten blir pressad?', ['p:s_b07', 's:s_b06']],
  ['q_b22', 'b_varied', 'Söker de snabbt djupled när vi flyttar upp?', ['p:s_b12', 'risk:s_b09/add_presser=De söker djupled när vi flyttar upp – backlinjen följer upp och säkrar djupled', 'risk:s_b09/trigger=De söker djupled när vi flyttar upp – backlinjen följer upp och säkrar djupled']],
  ['q_b23', 'b_wide', 'Söker de tidigt sin ytterback eller wingback?', ['p:s_b04', 's:s_b02'], 'Identifiera annan primär uppspelspunkt'],
  ['q_b24', 'b_wide', 'Söker kantspelaren passningar in centralt?', ['pv:s_b01/close_inside', 's:s_b03', 's:s_b05'], 'Kontrollera spel längs kanten'],
  ['q_b25', 'b_wide', 'Söker de ofta spel längs sidlinjen?', ['p:s_b04', 'ctx:s_b04=Kontrollera nästa mottagare']],
  ['q_b26', 'b_wide', 'Använder de ofta tillbakaspel från kanten?', ['p:s_b07', 's:s_b04'], 'Kontrollera nästa passning framåt'],
  ['q_b27', 'b_wide', 'Vänder de snabbt spelet när vi pressar på kanten?', ['risk:s_b04=Snabb spelvändning – bortre ytterbacken säkrar bortre sidan']],
  ['q_b28', 'b_central', 'Söker de spelare bakom vår första presslinje?', ['p:s_b01', 's:s_b09']],
  ['q_b29', 'b_central', 'Blir deras centrala mottagare ofta rättvända?', ['p:s_b01', 'lim:s_b05=Mottagaren vänder upp', 'lim:s_b03=Mottagaren vänder upp']],
  ['q_b30', 'b_central', 'Använder de ofta tredjemansspel centralt?', ['p:s_b01', 's:s_b09', 'ctx:s_b01=Stäng nästa passningsalternativ']],
  ['q_b31', 'b_central', 'Överbelastar de centrala ytor med flera spelare?', ['p:s_b01', 's:s_b09']],
  ['q_b32', 'b_central', 'Söker de ofta en mötande central forward?', ['p:s_b08', 's:s_b12']],
  ['q_b37', 'b_central', 'Kan vi sätta omedelbar press på deras felvända centrala mottagare?', ['pre:s_b05', 'pre:s_b03', 'limn:s_b05=Vi hinner inte pressa den felvända mottagaren', 'limn:s_b03=Vi hinner inte pressa den felvända mottagaren'], 'Förhindra den centrala passningen i stället'],
  ['q_b33', 'b_area', 'Söker de kanten när vi stänger mitten?', ['p:s_b02', 's:s_b04']],
  ['q_b34', 'b_area', 'Söker de centralt när vi pressar brett?', ['p:s_b03', 's:s_b05']],
  ['q_b35', 'b_area', 'Föredrar de en viss sida i uppbyggnaden?', ['ctx:s_b02=Rikta pressen mot vald sida']],
  ['q_b36', 'b_area', 'Använder de spelvändningar för att undvika vår press?', ['p:s_b09', 'risk:s_b04=Snabb spelvändning – bortre ytterbacken säkrar bortre sidan']],
];

// Solutions (block 3) -------------------------------------------------------

const v = (id, command, instruction, sometimes) => ({ id, command, instruction, sometimes });

export const SOLUTIONS = [
  { id: 's_a01', track: 'us', command: 'ROTERA', name: 'Rotera centralt',
    instruction: 'Dra med bevakaren ur sin position och låt en annan spelare söka den frigjorda ytan.',
    prerequisite: 'Den frigjorda ytan är spelbar.', risk: 'Förlorad central balans.',
    evaluation: 'Skapar vi fria spelare centralt?' },
  { id: 's_a02', track: 'us', command: 'ANVÄND MV', name: 'Använd målvakten',
    instruction: 'Använd målvakten som extra uppspelare för att skapa numerärt överläge.',
    prerequisite: 'Målvakten har kontrollerade passningsalternativ.', risk: 'Bollförlust nära eget mål.',
    evaluation: 'Skapar målvaktens deltagande en fri uppspelare?' },
  { id: 's_a03', track: 'us', command: 'HITTA FRIA', name: 'Hitta fri spelare',
    instruction: 'Identifiera den fria spelaren och flytta bollen dit innan motståndaren hinner ställa om.',
    prerequisite: 'Den fria mottagaren har en användbar nästa aktion.', risk: 'Passning till en fri men isolerad spelare.',
    evaluation: 'Hittar vi fria spelare som kan föra spelet framåt?' },
  { id: 's_a04', track: 'us', command: 'TREDJE MAN', name: 'Tredjemansspel',
    instruction: 'Spela via en mötande spelare till en tredje spelare med bättre position.',
    prerequisite: 'Understöd och tajming finns.', risk: 'Dålig tajming och bristande understöd.',
    evaluation: 'Spelar vi förbi deras individuella bevakning?' },
  { id: 's_a05', track: 'us', command: 'DRIV', name: 'Driv framåt',
    instruction: 'Driv med bollen tills en motståndare tvingas lämna sin position.',
    prerequisite: 'Defensiv balans och passningsalternativ finns.', risk: 'Bollförlust när uppspelaren lämnat sin position.',
    evaluation: 'Tvingar vi motståndare att kliva och öppna passningsvägar?' },
  { id: 's_a06', track: 'us', command: 'LOCKA', name: 'Locka fram pressen',
    instruction: 'Behåll bollen kontrollerat tills motståndaren kliver fram. Spela därefter förbi pressen.',
    prerequisite: 'En förberedd väg ut ur pressen finns.', risk: 'Vi lockar fram press utan att kunna spela förbi.',
    evaluation: 'Skapar vi större spelbara ytor bakom pressen?' },
  { id: 's_a07', track: 'us', command: 'RUNT', name: 'Spela runt pressen',
    instruction: 'Använd bredden och spela utanför deras presslinje.',
    prerequisite: 'Mottagaren på kanten har understöd.', risk: 'Isolering mot sidlinjen.',
    evaluation: 'Spelar vi förbi pressen kontrollerat via kanten?' },
  { id: 's_a08', track: 'us', command: 'IGENOM', name: 'Spela genom pressen',
    instruction: 'Sök spelbara mottagare mellan eller bakom deras presslinjer.',
    prerequisite: 'Den centrala mottagaren kan kontrollera bollen och spela vidare.', risk: 'Central bollförlust.',
    evaluation: 'Bryter vi deras linjer med bibehållen kontroll?' },
  { id: 's_a09', track: 'us', command: 'ÖVER', name: 'Spela över pressen',
    instruction: 'Spela en riktad längre boll bakom pressen eller backlinjen.',
    prerequisite: 'Mottagare, djupledslöpning eller förberett andrabollsspel finns.', risk: 'Okontrollerad bollförlust.',
    evaluation: 'Kan vi etablera kontrollerat spel efter den längre passningen?' },
  { id: 's_a10', track: 'us', command: 'BAKOM', name: 'Attackera frigjord yta',
    instruction: 'Attackera ytan som en motståndare lämnar när denne kliver fram eller följer en spelare ur sin position.',
    prerequisite: 'Ytan är spelbar och kan nås innan motståndaren hinner täcka den.',
    risk: 'Ytan täcks av en annan försvarare eller löpningen sker för tidigt.',
    evaluation: 'Kan vi utnyttja den frigjorda ytan?',
    variants: [
      v('behind_wb', 'BAKOM WINGBACK', 'Locka fram deras wingback med vår ytterback. Låt ytterforwarden attackera ytan bakom.',
        'Attackera bakom wingback när denne kliver fram på vår ytterback.'),
      v('behind_fb', 'BAKOM YTTERBACK', 'Dra fram deras ytterback och attackera ytterkorridoren bakom honom.',
        'Attackera bakom ytterbacken när denne kliver ur backlinjen.'),
      v('inner_channel', 'INRE KORRIDOR', 'Attackera ytan mellan deras ytterback och mittback med en tajmad löpning.'),
      v('behind_cb', 'BAKOM MITTBACK', 'Använd en mötande forward för att dra ur mittbacken och låt en annan spelare attackera ytan.',
        'Dra ur mittbacken med en mötande forward när denne följer.'),
      v('between_cbs', 'MELLAN MITTBACKAR', 'Utnyttja avståndet som uppstår när en yttre mittback kliver ut mot kanten.'),
      v('behind_winger', 'BAKOM KANTSPELARE', 'Låt ytterbacken dra med sig deras kantspelare och spela in i ytan han lämnar.'),
      v('behind_line', 'BAKOM BACKLINJEN', 'Utnyttja djupledsytan bakom backlinjen med tajmade löpningar.'),
    ] },
  { id: 's_a11', track: 'us', command: 'ÖVERBELASTA', name: 'Skapa lokalt numerärt överläge',
    instruction: 'Samla fler spelare än motståndaren i en utvald yta för att skapa ett lokalt numerärt överläge.',
    prerequisite: 'Överläget kan utnyttjas utan att laget förlorar nödvändig bredd, djup eller defensiv balans.',
    risk: 'För många spelare samlas i samma yta utan att skapa användbara passningsalternativ.',
    evaluation: 'Skapar överläget fria spelare och möjlighet att avancera?',
    variants: [
      v('central', 'ÖVERBELASTA CENTRALT', 'Flytta in ytterligare en spelare centralt för att skapa ett numerärt överläge eller en fri spelare. Behåll tillräcklig bredd och balans.'),
      v('wide', 'ÖVERBELASTA KANTEN', 'Skapa överläge på kanten med ytterback, ytterforward och närmaste mittfältare.'),
      v('between_lines', 'ÖVERBELASTA MELLANYTAN', 'Fyll mellanytan med fler spelare än de kan bevaka.'),
      v('one_side', 'ÖVERBELASTA EN SIDA', 'Överbelasta ena sidan för att frigöra bortre sidan.'),
    ] },
  { id: 's_a12', track: 'us', command: 'VÄND', name: 'Vänd spelet',
    instruction: 'Locka motståndaren mot ena sidan och flytta därefter snabbt bollen till bortre sidan.',
    prerequisite: 'Bortre sidan har spelbara mottagare.', risk: 'Spelvändningen går för långsamt och motståndaren hinner flytta över.',
    evaluation: 'Får vi tid och yta på bortre sidan?' },

  { id: 's_b01', track: 'them', command: 'STÄNG MITTEN', name: 'Begränsa centralt uppspel',
    instruction: 'Prioritera centrala passningsvägar och tvinga motståndaren att söka alternativa spelvägar.',
    prerequisite: 'Laget behåller tillräcklig kontroll över kanterna.',
    risk: 'Motståndaren får för mycket tid och yta utanför vår centrala organisation.',
    evaluation: 'Minskar deras kontrollerade centrala uppspel?',
    variants: [v('close_inside', 'STÄNG INSIDAN', 'Ytterforwarden styr utåt. Närmaste centrala mittfältare stänger passningen in centralt.')] },
  { id: 's_b02', track: 'them', command: 'STYR UT', name: 'Styr uppspelet mot kanten',
    instruction: 'Pressa med en vinkel som begränsar centrala alternativ och leder bollen mot önskad kant.',
    prerequisite: 'Laget är förberett på nästa aktion när bollen når kanten.', risk: 'Motståndaren kan avancera obehindrat längs kanten.',
    evaluation: 'Kan vi styra deras uppspel mot önskad sida?' },
  { id: 's_b03', track: 'them', command: 'STYR IN', name: 'Styr uppspelet centralt',
    instruction: 'Begränsa spelet längs kanten och styr bollen mot en förberedd central pressyta.',
    prerequisite: 'Vi kan kontrollera den centrala mottagaren.',
    risk: 'Motståndaren får en rättvänd central mottagare och spelar förbi vår press.',
    evaluation: 'Kan vi styra in bollen till en kontrollerad central pressituation?' },
  { id: 's_b04', track: 'them', command: 'LÅS KANT', name: 'Lås kanten',
    instruction: 'Pressa bollhållaren och samordna stängning av insida, tillbakaspel och nästa passningsalternativ längs kanten.',
    prerequisite: 'Ytan bakom pressen och bortre sidan kan kontrolleras.',
    risk: 'Motståndaren spelar bakom vår ytterback eller vänder spelet till en fri bortre sida.',
    evaluation: 'Vinner vi bollen eller tvingar fram ett okontrollerat uppspel?' },
  { id: 's_b05', track: 'them', command: 'FÄLLA MITTEN', name: 'Skapa central pressfälla',
    instruction: 'Locka fram en central passning till en mottagare som vi kan pressa från flera håll.',
    prerequisite: 'Vi kan förhindra att mottagaren vänder upp eller spelar förbi pressen med nästa aktion.',
    risk: 'Motståndaren spelar förbi flera av våra spelare genom en central mottagning.',
    evaluation: 'Vinner vi bollen eller förhindrar fortsatt centralt spel?' },
  { id: 's_b06', track: 'them', command: 'TVINGA LÅNGT', name: 'Tvinga fram långt uppspel',
    instruction: 'Stäng korta passningsalternativ och pressa bollhållaren så att denne tvingas spela långt.',
    prerequisite: 'Vi har kontroll över förstabollar, andrabollar och djupled.',
    risk: 'Motståndaren är bättre på långt spel eller utnyttjar ytan bakom vår backlinje.',
    evaluation: 'Tvingar vi fram långa bollar som vi sedan kan kontrollera?' },
  { id: 's_b07', track: 'them', command: 'KLIV', name: 'Pressa vid tillbakaspel',
    instruction: 'Använd tillbakaspel som signal för en gemensam pressaktion.',
    prerequisite: 'Närliggande spelare är redo att följa pressen och kontrollera nästa passningsalternativ.',
    risk: 'Enskilda spelare kliver utan att övriga laget följer.',
    evaluation: 'Leder tillbakaspelen till bollvinster eller stressade uppspel?' },
  { id: 's_b08', track: 'them', command: 'LÅS SPELARE', name: 'Begränsa viktig uppspelare',
    instruction: 'Begränsa en återkommande och viktig uppspelspunkt genom positionering, press eller individuell bevakning.',
    prerequisite: 'Vi kan begränsa spelaren utan att öppna en viktigare spelväg.',
    risk: 'Motståndaren utnyttjar ytan som vår bevakande spelare lämnar.',
    evaluation: 'Försämras motståndarens uppspel när nyckelspelaren begränsas?' },
  { id: 's_b09', track: 'them', command: 'ANPASSA PRESS', name: 'Anpassa första presslinjen',
    instruction: 'Anpassa antalet pressande spelare, deras positioner och presstriggers efter motståndarens uppspelsstruktur.',
    prerequisite: 'Laget behåller kontroll över centrala passningsvägar och ytor bakom första presslinjen.',
    risk: 'Ytterligare pressande spelare öppnar centrala ytor.',
    evaluation: 'Begränsar vi deras uppspel utan att tappa central kontroll?',
    variants: [
      v('add_presser', 'EN PRESSARE TILL', 'Lägg till en aktiv pressande spelare i första linjen.'),
      v('fewer_pressers', 'FÄRRE PRESSARE', 'Minska antalet aktiva pressande spelare och skydda ytan bakom.'),
      v('steer', 'STYR, PRESSA INTE', 'Låt en spelare styra med vinkel snarare än att pressa direkt.'),
      v('mid_drops', 'MITTFÄLTARE NER', 'Anpassa pressen när en mittfältare faller ner i backlinjen: följ inte med en extra spelare utan styr.'),
      v('gk_active', 'MÅLVAKTEN MED', 'Anpassa pressen när målvakten används aktivt: välj vem som pressar målvakten och vem som stänger närmaste passning.',
        'Pressa målvakten när denne används i uppspelet.'),
      v('trigger', 'TRIGGA PRESS', 'Aktivera högre press vid en förutbestämd trigger.'),
      v('lure_cb', 'LOCKA MITTBACK', 'Locka fram den bollförande mittbacken och pressa när denne lämnat sin position.',
        'Pressa mittbacken när denne driver upp och lämnat sin position.'),
    ] },
  { id: 's_b10', track: 'them', command: 'FÖRSTABOLL', name: 'Kontrollera förstabollen',
    instruction: 'Utse vem som utmanar mottagaren och vem som säkrar bakom.',
    prerequisite: 'Försvararna har tydlig ansvarsfördelning för duell och säkring.',
    risk: 'Flera försvarare går på samma boll och lämnar andra ytor.',
    evaluation: 'Vinner vi eller kontrollerar motståndarens första mottagning?' },
  { id: 's_b11', track: 'them', command: 'ANDRABOLL', name: 'Kontrollera andrabollen',
    instruction: 'Komprimera runt den förväntade nedfallsytan och förbered nästa aktion.',
    prerequisite: 'Laget kan samla tillräckligt många spelare runt nedfallsytan utan att förlora djupledskontroll.',
    risk: 'För många spelare samlas runt bollen och lämnar andra ytor.',
    evaluation: 'Vinner vi andrabollar och kan vi spela vidare kontrollerat?' },
  { id: 's_b12', track: 'them', command: 'SÄKRA DJUP', name: 'Kontrollera djupled',
    instruction: 'Anpassa backlinjens höjd efter pressen på bollhållaren och kontrollera löpningar bakom backlinjen.',
    prerequisite: 'Backlinjen agerar samordnat.', risk: 'Vi faller för tidigt och öppnar stora mellanytor.',
    evaluation: 'Förhindrar vi kontrollerade mottagningar bakom vår backlinje?' },
];

// IF Eksjö Fotboll A (§21): the team's way, laid over the general bank.
export const EKSJO = {
  s_a01: '6:an drar bort sin bevakare, 8:an eller 10:an fyller ytan.',
  s_a02: 'Målvakten används tillsammans med mittbackarna och 6:an.',
  s_a03: 'Hitta den fria mittbacken, ytterbacken eller centrala mittfältaren.',
  s_a04: 'Använd en mötande 6:a eller 9:a för att hitta nästa spelare.',
  s_a05: 'Den fria mittbacken driver tills motståndaren kliver.',
  s_a06: 'Behåll ett kontrollerat uppspel tills en presslinje öppnas.',
  s_a07: 'Hitta ytterbacken med understöd från CM och YF.',
  s_a08: 'Hitta 6:an, 8:an, 10:an eller en mötande 9:a bakom presslinjen.',
  s_a09: 'Sök 9:an med understöd eller YF i djupled.',
  s_a10: 'Använd rörelser från YB, YF och 9:an för att frigöra ytor.',
  s_a11: 'Skapa lokalt överläge med närmaste spelare utan att förlora bredd, djupled eller balans.',
  s_a12: 'Behåll bredd på bortre sidan och flytta bollen snabbt.',
  s_b01: '9:an och de centrala mittfältarna begränsar centrala alternativ.',
  s_b02: 'Första presslinjen styr mot en förberedd kant.',
  s_b03: 'Styr mot en central yta där närmaste CM och 6:an kan agera.',
  s_b04: 'YF, CM och YB samverkar. Bortre YB säkrar tillsammans med mittbackarna, och ytan bakom pressen hålls under kontroll.',
  s_b05: 'Locka fram en passning till en kontrollerbar central mottagare.',
  s_b06: 'Stäng korta alternativ med förberedd kontroll av nedfallsytorna.',
  s_b07: 'Gemensam pressaktion vid tillbakaspel.',
  s_b08: 'Begränsa nyckelspelaren utan att förlora central balans.',
  s_b09: 'Dynamisk övergång mellan 2+1 och tre aktiva pressare.',
  s_b10: 'Närmaste försvarare utmanar, övriga säkrar.',
  s_b11: '6:an, 8:an och 10:an anpassar positionerna runt nedfallsytan.',
  s_b12: 'Backlinjens höjd anpassas efter pressen på bollhållaren.',
};

// T2.1 ------------------------------------------------------------------------

// Questions that in the main look into the same thing (§9.3): once one has
// a current Ja or Nej, the other tells little more.
export const TOPICS = {
  q_a07: 'between_lines', q_a28: 'between_lines',
  q_a08: 'outside_press', q_a18: 'outside_press',
  q_a09: 'far_side', q_a29: 'far_side',
  q_b15: 'depth', q_b22: 'depth',
};

// Contextual relevance (§4–5): the match pictures a solution is primarily
// for, made weak by, or contradicted by. [question, answers, fit].
const TYPE = 'q_a_base_type', HEIGHT = 'q_a_base_height', FORM = 'q_a_base_formation';
const STRUCT = 'q_b_base_structure';
const BACK_THREE = ['3-4-3', '3-5-2', '3-4-2-1', '5-3-2', '5-4-1'];
const BTYPE = 'q_b_base_type', AREA = 'q_b_base_area';
export const FITS = {
  s_a01: [[TYPE, ['man', 'mixed'], 'primary'], [TYPE, ['zone'], 'weak']],
  s_a02: [[HEIGHT, ['high'], 'primary'], [HEIGHT, ['low'], 'contradicts']],
  s_a03: [[TYPE, ['man'], 'primary'], [HEIGHT, ['high'], 'primary']],
  s_a04: [[TYPE, ['man', 'mixed'], 'primary']],
  s_a05: [[HEIGHT, ['mid', 'low'], 'primary'], [HEIGHT, ['high'], 'weak']],
  s_a06: [[HEIGHT, ['mid', 'mixed'], 'primary'], [HEIGHT, ['low'], 'weak']],
  // RUNT is the zone-press answer: a man press follows our players, so
  // there is no organisation to play around (T2.2).
  s_a07: [[HEIGHT, ['high', 'mid'], 'primary'], [TYPE, ['zone'], 'primary'], [TYPE, ['man'], 'weak']],
  s_a08: [[TYPE, ['zone'], 'primary'], [HEIGHT, ['mid'], 'primary']],
  // A back three or five covers the depth a ball over the press needs.
  s_a09: [[HEIGHT, ['high'], 'primary'], [HEIGHT, ['low'], 'weak'], [FORM, BACK_THREE, 'counter']],
  s_a10: [[TYPE, ['man'], 'primary'], [HEIGHT, ['high'], 'primary'], [HEIGHT, ['low'], 'weak']],
  s_a11: [[TYPE, ['zone'], 'primary'], [HEIGHT, ['low'], 'primary']],
  s_a12: [[TYPE, ['zone'], 'primary'], [HEIGHT, ['low'], 'primary']],
  s_b01: [[BTYPE, ['short'], 'primary'], [AREA, ['central'], 'primary'], [BTYPE, ['long'], 'weak']],
  s_b02: [[BTYPE, ['short'], 'primary'], [BTYPE, ['long'], 'weak']],
  s_b03: [[BTYPE, ['short'], 'primary'], [BTYPE, ['long'], 'weak']],
  s_b04: [[BTYPE, ['short'], 'primary'], [AREA, ['wide'], 'primary'], [BTYPE, ['long'], 'weak']],
  s_b05: [[BTYPE, ['short'], 'primary'], [AREA, ['central'], 'primary'], [BTYPE, ['long'], 'weak']],
  s_b06: [[BTYPE, ['short', 'varied'], 'primary'], [BTYPE, ['long'], 'weak']],
  s_b07: [[BTYPE, ['short'], 'primary'], [BTYPE, ['long'], 'weak']],
  s_b08: [[BTYPE, ['short'], 'primary'], [BTYPE, ['long'], 'weak']],
  s_b09: [[BTYPE, ['short', 'varied'], 'primary'], [BTYPE, ['long'], 'weak']],
  s_b10: [[BTYPE, ['long'], 'primary'], [BTYPE, ['short'], 'weak']],
  s_b11: [[BTYPE, ['long'], 'primary'], [BTYPE, ['short'], 'weak']],
  s_b12: [[BTYPE, ['long'], 'primary']],
};

// How much each ground observation matters to a solution (T2.2): 3
// decisive, 2 important, 1 (left out) normal. A ground link counts its
// weight times this, so the observation that decides a solution carries
// it: press type for ROTERA, press height for ANVÄND MV and ÖVER, the
// formation for RUNT and BAKOM, the build-up type for the long answers.
export const DIMENSIONS = {
  s_a01: { [TYPE]: 3 },
  s_a02: { [HEIGHT]: 3 },
  s_a03: { [TYPE]: 2 },
  s_a04: { [TYPE]: 2 },
  s_a05: { [HEIGHT]: 3 },
  s_a06: { [HEIGHT]: 3 },
  s_a07: { [FORM]: 3, [TYPE]: 2 },
  s_a08: { [FORM]: 2, [TYPE]: 2 },
  s_a09: { [HEIGHT]: 3 },
  s_a10: { [FORM]: 3 },
  s_a11: { [FORM]: 2, [TYPE]: 2 },
  s_a12: { [TYPE]: 2 },
  s_b01: { [AREA]: 3 },
  s_b02: { [AREA]: 3 },
  s_b03: { [AREA]: 2 },
  s_b04: { [AREA]: 3 },
  s_b05: { [AREA]: 3, [BTYPE]: 2 },
  s_b06: { [BTYPE]: 2 },
  s_b07: { [BTYPE]: 2 },
  s_b08: { [STRUCT]: 2 },
  s_b09: { [STRUCT]: 3 },
  s_b10: { [BTYPE]: 3 },
  s_b11: { [BTYPE]: 3 },
  s_b12: { [BTYPE]: 3 },
};

// Questions a solution needs answered Ja before it is recommended (§6.5):
// one observation of the behaviour is not enough for these.
export const RECOMMEND = { s_b05: ['q_b37'], s_b03: ['q_b37'] };

// What to check when the critical prerequisite is not confirmed (§7).
export const CHECKS = {
  s_a10: 'Kontrollera att vi når ytan innan den täcks.',
  s_b03: 'Kontrollera att vi kan sätta omedelbar press på den centrala mottagaren.',
  s_b04: 'Kontrollera att vi kan säkra ytan bakom vår ytterback och bortre sidan.',
  s_b05: 'Kontrollera att vi kan sätta omedelbar press på den felvända mottagaren.',
  s_b06: 'Kontrollera att vi vinner förstabollar och kontrollerar djupled.',
};

// IF Eksjö per variant (§16).
export const EKSJO_VARIANTS = {
  s_b09: {
    add_presser: '9:an kliver fram mellan våra två ytterforwards. Närmaste 8/10 kontrollerar det centrala passningsalternativet och 6:an säkrar bakom.',
    fewer_pressers: 'Återgå till 2+1. Ytterforwards styr uppspelet och 9:an prioriterar centrala passningsvägar.',
    steer: 'Närmaste ytterforward styr bollhållaren mot önskad sida utan att öppna insidan. Övriga spelare behåller kontroll över sina prioriterade ytor.',
    mid_drops: 'Behåll central kontroll när deras mittfältare faller ner i uppspelsstrukturen. Anpassa pressen efter bollens position och motståndarens struktur i stället för att automatiskt följa spelaren.',
    trigger: 'Växla från styrande 2+1 till tre aktiva presspelare vid en identifierad presstrigger. Övriga spelare säkrar centrala alternativ och ytan bakom pressen.',
  },
  s_a11: {
    central: 'Använd en mötande 9:a, en inflyttande ytterforward eller en ytterback som går in centralt. Skapa en fri central spelare utan att förlora nödvändig bredd, djupled eller defensiv balans.',
    wide: 'Skapa lokalt överläge på kanten med YB, YF och närmaste CM. Bortre YF håller bredden.',
    between_lines: 'Fyll mellanytan med 8:an, 10:an och en mötande 9:a. Ytterforwards håller bredden.',
    one_side: 'Samla YB, YF och närmaste CM på ena sidan. Bortre YF håller bredd för spelvändningen.',
  },
};
