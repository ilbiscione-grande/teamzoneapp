// Builds the tactical core 1.0 from core_content.mjs:
//   assets/live_analysis/teamzone_core.json       the global package
//   docs/content/eksjo-a-core.json                IF Eksjö A's team layer
//   docs/implementation/live-analysis-tactical-core-package.md  readable
// Run: node tool/live_analysis/core_package.mjs
import fs from 'fs';
import { ACTIVATIONS, BASE, DEEP, DEPRIORITIZE, EKSJO, GROUPS, SOLUTIONS, SUGGEST } from './core_content.mjs';

const VERSION = '1.0.0';
const t = (sv) => ({ sv, en: sv }); // English to be written

// Links ----------------------------------------------------------------------

const baseLinks = {};
for (const [question, answer, solution, weight, type] of ACTIVATIONS) {
  (baseLinks[question] ??= []).push({ solution, type: type ?? 'activates', on: [answer], weight });
}

function deepLink(code) {
  const [head, note] = code.split('=');
  const [kind, target] = head.split(':');
  const [solution, variant] = target.split('/');
  const yes = ['yes', 'sometimes'];
  const link = (type, rank, extra = {}) => ({ solution, type, on: yes, rank, ...(variant ? { variant } : {}), ...extra, ...(note ? { note: t(note) } : {}) });
  switch (kind) {
    case 'p': return link('supports', 'primary');
    case 's': return link('supports', 'secondary');
    case 'pv': return link('variant', 'primary');
    case 'sv': return link('variant', 'secondary');
    case 'pre': return { ...link('prerequisite', 'primary'), on: ['yes'] };
    case 'lim': return { ...link('limits', 'primary'), on: ['yes'] };
    case 'risk': return link('risk', 'primary');
    case 'ctx': return link('context', 'secondary');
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
  ...(s.variants ? { variants: s.variants.map((x) => ({ id: x.id, command: t(x.command), instruction: t(x.instruction), ...(x.sometimes ? { sometimes: t(x.sometimes) } : {}) })) } : {}),
}));

const pkg = {
  schema_version: 1,
  package: { key: 'teamzone.core', version: VERSION, scope: 'global',
    title: t('TeamZone taktisk kärna'),
    description: t('Speluppbyggnad och press: grundobservationer, riktad fördjupning och lösningar (taktisk kärna 1.0).') },
  settings: { method: 'core', max_solutions: 3 },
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
  adaptations: Object.entries(EKSJO).map(([id, text]) => ({ id, instruction: t(text) })),
};

fs.writeFileSync('assets/live_analysis/teamzone_core.json', JSON.stringify(pkg, null, 1) + '\n');
fs.writeFileSync('docs/content/eksjo-a-core.json', JSON.stringify(eksjo, null, 1) + '\n');

// Readable --------------------------------------------------------------------

const label = (id) => {
  const s = SOLUTIONS.find((x) => x.id === id);
  return s ? `${id.toUpperCase()} ${s.command}` : id;
};
const variantName = (id, variant) => SOLUTIONS.find((x) => x.id === id)?.variants?.find((x) => x.id === variant)?.command ?? variant;
const answerLabel = (q, a) => BASE[q]?.answers.find(([x]) => x === a)?.[1] ?? a;
const linkText = (l) => {
  const target = l.variant ? `${label(l.solution)} → ${variantName(l.solution, l.variant)}` : label(l.solution);
  const kind = { supports: l.rank === 'primary' ? 'stöd (primär)' : 'stöd (sekundär)',
    variant: l.rank === 'primary' ? 'variant (primär)' : 'variant (sekundär)',
    prerequisite: 'bekräftar förutsättningen', limits: 'hinder (motsäger förutsättningen)',
    risk: 'risk', context: 'sammanhang', activates: 'aktiverar' }[l.type];
  return `${kind}: ${target}${l.note ? ` – ${l.note.sv}` : ''}`;
};

const md = [];
md.push(`# Taktisk kärna ${VERSION} – innehållspaketet i läsbar form`, '',
  'Genererat av `tool/live_analysis/core_package.mjs` från `core_content.mjs`. Ändra där, inte här.',
  'Paketet: `assets/live_analysis/teamzone_core.json`. Lagnivå för IF Eksjö A: `docs/content/eksjo-a-core.json`.', '',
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
for (const [q, a, targets, w] of SUGGEST) md.push(`| ${BASE[q].label} = ${answerLabel(q, a)} | ${targets.map((x) => x.toUpperCase()).join(', ')}${w ? ` (vikt ${w})` : ''} |`);
md.push('', 'Nedprioriteras (−10):', '');
for (const [q, a, targets] of DEPRIORITIZE) md.push(`- ${BASE[q].label} = ${answerLabel(q, a)}: ${targets.map((x) => x.toUpperCase()).join(', ')}`);
md.push('');

for (const track of ['a', 'b']) {
  md.push(`## Fördjupningsfrågor – ${track === 'a' ? 'Vi har bollen' : 'De har bollen'}`, '',
    'Svar: Ja, Ibland, Nej, Oklart. Kopplingar gäller Ja och Ibland, utom bekräftar förutsättningen och hinder som bara gäller Ja.', '');
  let group = null;
  for (const [id, g, text, links, ifNo] of DEEP.filter(([id]) => id.startsWith(`q_${track}`))) {
    if (g !== group) { md.push(`### ${GROUPS[g]}`, ''); group = g; }
    md.push(`**${id.toUpperCase()}** ${text}`);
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
  for (const x of s.variants ?? []) md.push(`- Variant **${x.command}** (\`${x.id}\`): ${x.instruction}${x.sometimes ? ` Ibland: ${x.sometimes}` : ''}`);
  const from = DEEP.flatMap(([id, , , links]) => links.map(deepLink).filter((l) => l.solution === s.id).map((l) => `${id.toUpperCase()} (${linkText(l).split(':')[0]}${l.variant ? ` ${variantName(s.id, l.variant)}` : ''})`));
  md.push(`- Påverkas av: ${from.join(', ') || '–'}`, '');
}
fs.writeFileSync('docs/implementation/live-analysis-tactical-core-package.md', md.join('\n'));
console.log(`questions ${questions.length} (deep ${DEEP.length}), solutions ${responses.length}, rules ${rules.length}, links ${questions.reduce((n, q) => n + (q.links?.length ?? 0), 0)}`);
