// Builds the tactical core (1.2.0: T2.2; 1.1.0: T2.1) from core_content.mjs:
//   assets/live_analysis/teamzone_core.json       the global package
//   docs/content/eksjo-a-core.json                IF Eksjö A's team layer
//   docs/implementation/live-analysis-tactical-core-package.md  readable
// Run: node tool/live_analysis/core_package.mjs
import fs from 'fs';
import { ACTIVATIONS, BASE, CHECKS, DEEP, DIMENSIONS, DEPRIORITIZE, EKSJO, EKSJO_VARIANTS, FITS, GROUPS, RECOMMEND,
  SOLUTIONS, SUGGEST, TOPICS } from './core_content.mjs';

// 1.0.0 was never locked to a match nor built into an app (T2.1 §21): 1.1.0
// replaces it. From 1.1.0 a released version is never changed: the test
// live_analysis_core_release_test.dart holds each released checksum.
const VERSION = '1.2.0';
// English is a draft (T2.1 §22): en = sv until translated; the package says
// so in settings.draft_languages.
const t = (sv) => ({ sv, en: sv });

const FUNCTIONS = new Set(['identify', 'deepen', 'opportunity', 'prerequisite', 'risk', 'variant']);
const SEVERITIES = new Set(['manageable', 'situational', 'critical']);
const INTENTS = new Set(['change', 'reinforce', 'maintain', 'exploit']);

// Links ----------------------------------------------------------------------

const baseLinks = {};
for (const [question, answer, solution, weight, type] of ACTIVATIONS) {
  (baseLinks[question] ??= []).push({ solution, type: type ?? 'activates', on: [answer], weight });
}

function deepLink(code) {
  const [head, note] = code.split('=');
  const [kinds, target] = head.split(':');
  const [kind, ...mods] = kinds.split('.');
  const [solution, variant] = target.split('/');
  const yes = ['yes', 'sometimes'];
  let fn = null, severity = null, intent = null;
  for (const m of mods) {
    if (FUNCTIONS.has(m)) fn = m;
    else if (SEVERITIES.has(m)) severity = m;
    else if (INTENTS.has(m)) intent = m;
    else throw new Error(`Unknown modifier ${m} in ${code}`);
  }
  const link = (type, rank, defaultFn, extra = {}) => ({
    solution, type, on: yes, rank, ...(variant ? { variant } : {}), function: fn ?? defaultFn,
    ...(intent ? { intent } : {}), ...extra, ...(note ? { note: t(note) } : {}),
  });
  switch (kind) {
    case 'p': return link('supports', 'primary', 'opportunity');
    case 's': return link('supports', 'secondary', 'deepen');
    // Lowers the solution on Ja; primary, since the answer can change the
    // decision about it (T2.1 §9.6).
    case 'neg': return link('supports', 'primary', 'deepen', { on: ['yes'], weight: -3 });
    case 'pv': return link('variant', 'primary', 'variant');
    case 'sv': return link('variant', 'secondary', 'variant');
    case 'pre': return link('prerequisite', 'primary', 'prerequisite');
    case 'lim': return link('limits', 'primary', 'risk', { on: ['yes'] });
    case 'limn': return link('limits', 'primary', 'risk', { on: ['no'] });
    case 'risk': return link('risk', 'primary', 'risk', { severity: severity ?? 'manageable' });
    case 'ctx': return link('context', 'secondary', 'deepen');
    default: throw new Error(`Unknown link ${code}`);
  }
}

// Package ----------------------------------------------------------------------

const questions = [
  ...Object.entries(BASE).map(([id, q]) => ({
    id, block: 'b1', area: q.track === 'them' ? 'build_up' : q.track === 'us' ? 'press' : 'opponent',
    type: 'single', label: t(q.label), short: t(q.short), suggested: true, priority: 90,
    ...(q.track ? { track: q.track } : {}), observes: 'state', group: 'base',
    ...(q.hint ? { hint: t(q.hint) } : {}),
    answers: q.answers.map(([aid, label]) => ({ id: aid, label: t(label), ...(aid === 'other' ? { meaning: 'other' } : {}) })),
    ...(baseLinks[id] ? { links: baseLinks[id] } : {}),
  })),
  ...DEEP.map(([id, group, label, links, ifNo]) => ({
    id, block: 'b2', area: id.startsWith('q_a') ? 'press' : 'build_up', type: 'yes_no_sometimes',
    track: id.startsWith('q_a') ? 'us' : 'them', label: t(label), group, observes: 'pattern',
    links: links.map(deepLink), ...(ifNo ? { if_no: t(ifNo) } : {}),
    ...(TOPICS[id] ? { topic: TOPICS[id] } : {}),
  })),
];

const rules = [
  ...SUGGEST.map(([question, answer, targets, weight]) => ({
    id: `r_${question.replace(/^q_/, '')}_${answer}`.replace(/-/g, '_'),
    type: 'activate', when: { answer: { question, in: [answer] } }, questions: targets, priority: weight ?? 10,
  })),
  ...DEPRIORITIZE.map(([question, answer, targets]) => ({
    id: `r_${question.replace(/^q_/, '')}_${answer}_down`,
    type: 'deprioritize', when: { answer: { question, in: [answer] } }, questions: targets, priority: 10,
  })),
];

const responses = SOLUTIONS.map((s) => ({
  id: s.id, version: 1, area: s.track === 'us' ? 'press' : 'build_up', track: s.track,
  name: t(s.name), command: t(s.command), instruction: t(s.instruction), requires: [],
  prerequisites: [t(s.prerequisite)], risks: [t(s.risk)], evaluation: t(s.evaluation),
  priority: 50,
  fits: (FITS[s.id] ?? []).map(([question, on, fit]) => ({ question, on, fit })),
  ...(DIMENSIONS[s.id] ? { dimensions: Object.entries(DIMENSIONS[s.id]).map(([question, weight]) => ({ question, weight })) } : {}),
  ...(RECOMMEND[s.id] ? { recommend_requires: RECOMMEND[s.id] } : {}),
  ...(CHECKS[s.id] ? { check: t(CHECKS[s.id]) } : {}),
  ...(s.variants ? { variants: s.variants.map((x) => ({ id: x.id, command: t(x.command), instruction: t(x.instruction), ...(x.sometimes ? { sometimes: t(x.sometimes) } : {}) })) } : {}),
}));

const pkg = {
  schema_version: 1,
  package: { key: 'teamzone.core', version: VERSION, scope: 'global',
    title: t('TeamZone taktisk kärna'),
    description: t('Speluppbyggnad och press: grundobservationer, riktad fördjupning och lösningar (taktisk kärna, T2.1).') },
  settings: { method: 'core', engine: 1, max_solutions: 3, draft_languages: ['en'] },
  blocks: [{ id: 'b1', label: t('Grundobservationer') }, { id: 'b2', label: t('Riktad fördjupning') }],
  areas: [{ id: 'opponent', label: t('Motståndaren') }, { id: 'press', label: t('Deras press') },
    { id: 'build_up', label: t('Deras speluppbyggnad') }],
  questions, rules, responses,
};

const eksjo = {
  schema_version: 1,
  package: { key: 'eksjo.a.core', version: VERSION, scope: 'team', extends: ['teamzone.core'],
    title: t('IF Eksjö Fotboll A – laganpassning'),
    description: t('Lagets sätt att genomföra den taktiska kärnans lösningar (A-laget 2027).') },
  adaptations: Object.entries(EKSJO).map(([id, text]) => ({ id, instruction: t(text),
    ...(EKSJO_VARIANTS[id] ? { variants: Object.fromEntries(Object.entries(EKSJO_VARIANTS[id]).map(([v, x]) => [v, t(x)])) } : {}) })),
};

fs.writeFileSync('assets/live_analysis/teamzone_core.json', JSON.stringify(pkg, null, 1) + '\n');
fs.writeFileSync('docs/content/eksjo-a-core.json', JSON.stringify(eksjo, null, 1) + '\n');

// Readable --------------------------------------------------------------------

const label = (id) => {
  const s = SOLUTIONS.find((x) => x.id === id);
  return s ? `${id.toUpperCase()} ${s.command}` : id;
};
const variantName = (id, variant) => SOLUTIONS.find((x) => x.id === id)?.variants?.find((x) => x.id === variant)?.command ?? variant;
const answerLabel = (q, a) => BASE[q]?.answers.find(([x]) => x === a)?.[1] ?? { yes: 'Ja', no: 'Nej', sometimes: 'Ibland' }[a] ?? a;
const qLabel = (q) => BASE[q]?.label ?? q.toUpperCase();
const linkText = (l) => {
  const target = l.variant ? `${label(l.solution)} → ${variantName(l.solution, l.variant)}` : label(l.solution);
  const kind = { supports: (l.weight ?? 0) < 0 ? 'sänker' : l.rank === 'primary' ? 'stöd (primär)' : 'stöd (sekundär)',
    variant: l.rank === 'primary' ? 'variant (primär)' : 'variant (sekundär)',
    prerequisite: 'bekräftar förutsättningen', limits: 'hinder (motsäger förutsättningen)',
    risk: 'risk', context: 'sammanhang', activates: 'aktiverar' }[l.type];
  const extra = [FN_SV[l.function], l.severity ? SEV_SV[l.severity] : null, l.intent ? `avsikt: ${INTENT_SV[l.intent]}` : null,
    l.on.length === 1 && l.type !== 'activates' ? `vid ${{ yes: 'Ja', no: 'Nej', sometimes: 'Ibland' }[l.on[0]]}` : null].filter(Boolean);
  return `${kind}: ${target}${extra.length ? ` (${extra.join(', ')})` : ''}${l.note ? ` – ${l.note.sv}` : ''}`;
};
const FN_SV = { identify: 'identifierande', deepen: 'fördjupande', opportunity: 'möjlighetsidentifierande',
  prerequisite: 'förutsättningsidentifierande', risk: 'riskidentifierande', variant: 'variantidentifierande' };
const SEV_SV = { manageable: 'hanterbar', situational: 'situationsberoende', critical: 'kritisk' };
const INTENT_SV = { change: 'förändra', reinforce: 'förstärka', maintain: 'bibehålla', exploit: 'utnyttja' };
const FIT_SV = { primary: 'avsedd för', weak: 'svag i', counter: 'talar emot vid', contradicts: 'motsägs av' };
const WEIGHT_SV = { 3: 'avgörande', 2: 'viktig', 1: 'normal' };

const md = [];
md.push(`# Taktisk kärna ${VERSION} (T2.1) – innehållspaketet i läsbar form`, '',
  'Genererat av `tool/live_analysis/core_package.mjs` från `core_content.mjs`. Ändra där, inte här.',
  'Paketet: `assets/live_analysis/teamzone_core.json`. Lagnivå för IF Eksjö A: `docs/content/eksjo-a-core.json`.', '',
  'Engelska texter är ett utkast (kopior av svenskan) och markeras så i paketet (`settings.draft_languages`).', '',
  `Innehåll: ${Object.keys(BASE).length} grundfrågor (varav grundformationen utanför spåren), ${DEEP.length} fördjupningsfrågor, ${SOLUTIONS.length} grundlösningar med ${SOLUTIONS.reduce((n, s) => n + (s.variants?.length ?? 0), 0)} varianter, ${rules.length} urvalsregler.`, '');

md.push('## Grundobservationer', '');
for (const [id, q] of Object.entries(BASE)) {
  md.push(`**${q.label}** (\`${id}\`, ${q.track === 'us' ? 'Vi har bollen' : q.track === 'them' ? 'De har bollen' : 'utanför spåren'}): ${q.answers.map(([, l]) => l).join(', ')}, Oklart`, '');
}

md.push('## Aktivering: grundobservation → lösning', '',
  'Vikt 2 = matrisen i §14. Vikt 1 = det som bara §12 nämner (lösningen blir relevant men väger lättare). Stöd = gör inte lösningen relevant ensam.', '',
  '| Observation | Lösningar |', '|---|---|');
for (const [q] of Object.entries(BASE)) {
  const byAnswer = {};
  for (const l of baseLinks[q] ?? []) (byAnswer[l.on[0]] ??= []).push(l);
  for (const [a, ls] of Object.entries(byAnswer)) {
    md.push(`| ${BASE[q].label} = ${answerLabel(q, a)} | ${ls.map((l) => `${label(l.solution)} (${l.type === 'supports' ? 'stöd ' : ''}${l.weight})`).join(', ')} |`);
  }
}
md.push('');

md.push('## Urval: grundobservation → fördjupningsfrågor (§10)', '', '| Observation | Frågor |', '|---|---|');
for (const [q, a, targets, w] of SUGGEST) md.push(`| ${qLabel(q)} = ${answerLabel(q, a)} | ${targets.map((x) => x.toUpperCase()).join(', ')}${w ? ` (vikt ${w})` : ''} |`);
md.push('', 'Nedprioriteras (−10):', '');
for (const [q, a, targets] of DEPRIORITIZE) md.push(`- ${qLabel(q)} = ${answerLabel(q, a)}: ${targets.map((x) => x.toUpperCase()).join(', ')}`);
md.push('');

for (const track of ['a', 'b']) {
  md.push(`## Fördjupningsfrågor – ${track === 'a' ? 'Vi har bollen' : 'De har bollen'}`, '',
    'Svar: Ja, Ibland, Nej, Oklart. Kopplingar gäller Ja och Ibland om inget annat anges. Ibland ger aldrig mer än Stöds (situationsberoende). Inom parentes: frågans taktiska funktion för just den lösningen.', '');
  let group = null;
  for (const [id, g, text, links, ifNo] of DEEP.filter(([id]) => id.startsWith(`q_${track}`))) {
    if (g !== group) { md.push(`### ${GROUPS[g]}`, ''); group = g; }
    md.push(`**${id.toUpperCase()}** ${text}${TOPICS[id] ? ` *(överlappar: ${Object.keys(TOPICS).filter((x) => x !== id && TOPICS[x] === TOPICS[id]).map((x) => x.toUpperCase()).join(', ')})*` : ''}`);
    for (const l of links.map(deepLink)) md.push(`- ${linkText(l)}`);
    if (ifNo) md.push(`- vid Nej, undersök i stället: ${ifNo}`);
    md.push('');
  }
}

md.push('## Lösningar', '');
for (const s of SOLUTIONS) {
  md.push(`### ${s.id.toUpperCase()} ${s.command} – ${s.name} (${s.track === 'us' ? 'Vi har bollen' : 'De har bollen'})`, '',
    `- Instruktion: ${s.instruction}`, `- Kritisk förutsättning: ${s.prerequisite}`, `- Risk: ${s.risk}`,
    `- Utvärdering: ${s.evaluation}`, `- IF Eksjö A: ${EKSJO[s.id]}`);
  const fits = (FITS[s.id] ?? []).map(([q, on, fit]) => `${FIT_SV[fit]} ${BASE[q].label.toLowerCase()} = ${on.map((a) => answerLabel(q, a)).join('/')}`);
  md.push(`- Kontextuell relevans: ${fits.join('; ') || 'neutral i alla matchbilder'}`);
  const dims = Object.entries(DIMENSIONS[s.id] ?? {}).map(([q, w]) => `${BASE[q].label.toLowerCase()} (${WEIGHT_SV[w]})`);
  if (dims.length) md.push(`- Viktigaste grundobservationer: ${dims.join(', ')}; övriga räknas normalt`);
  if (RECOMMEND[s.id]) md.push(`- Rekommenderas först när: ${RECOMMEND[s.id].map((x) => x.toUpperCase()).join(', ')} = Ja`);
  if (CHECKS[s.id]) md.push(`- Att kontrollera: ${CHECKS[s.id]}`);
  for (const x of s.variants ?? []) {
    const team = EKSJO_VARIANTS[s.id]?.[x.id];
    md.push(`- Variant **${x.command}** (\`${x.id}\`): ${x.instruction}${x.sometimes ? ` Ibland: ${x.sometimes}` : ''}${team ? ` IF Eksjö A: ${team}` : ''}`);
  }
  const from = DEEP.flatMap(([id, , , links]) => links.map(deepLink).filter((l) => l.solution === s.id).map((l) => `${id.toUpperCase()} (${linkText(l).split(':')[0]}${l.variant ? ` ${variantName(s.id, l.variant)}` : ''})`));
  md.push(`- Påverkas av: ${from.join(', ') || '–'}`, '');
}
fs.writeFileSync('docs/implementation/live-analysis-tactical-core-package.md', md.join('\n'));
console.log(`questions ${questions.length} (deep ${DEEP.length}), solutions ${responses.length}, rules ${rules.length}, links ${questions.reduce((n, q) => n + (q.links?.length ?? 0), 0)}`);
