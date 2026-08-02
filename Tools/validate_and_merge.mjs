// Validates every researched country file against the Cultra content contract and merges
// them (plus manifest metadata and flag-derived theme colors) into the app's bundled data.
// Usage: node Tools/validate_and_merge.mjs [--report-only]
import fs from 'fs';
import { languageInfo, orderLanguages } from './build_language_data.mjs';

const ROOT = '/Users/bradb/Coding/Cultra';
const REPORT_ONLY = process.argv.includes('--report-only');

const CATEGORIES = ['greetings', 'dining', 'giftsHospitality', 'communication', 'dressAppearance', 'businessWork', 'publicLife', 'beliefsTaboos'];
const SEVERITIES = ['essential', 'important', 'good-to-know'];

// Minimum acceptable counts (deep, core). Authors are asked for more; these are the floors
// below which a country would feel thin in the UI.
const MIN = {
  deep: { rulesPerModule: 4, quiz: 12, phrases: 6, checklist: 6, taboos: 5, gestures: 4, facts: 5 },
  core: { rulesPerModule: 3, quiz: 8, phrases: 5, checklist: 5, taboos: 3, gestures: 3, facts: 3 },
};

const manifest = JSON.parse(fs.readFileSync(`${ROOT}/Research/manifest.json`, 'utf8'));
const themes = JSON.parse(fs.readFileSync(`${ROOT}/Research/flag_themes.json`, 'utf8'));
const byId = Object.fromEntries(manifest.map(c => [c.id, c]));

const str = v => typeof v === 'string' && v.trim().length > 0;

/// Normalises whitespace and removes em dashes, which the app's voice doesn't use.
/// An em dash almost always stands in for a comma here, so that's the substitution.
const clean = s => String(s ?? '')
  .replace(/\s+/g, ' ')
  .replace(/\s*—\s*/g, ', ')
  .replace(/,\s*,/g, ',')
  .replace(/\s+,/g, ',')
  .replace(/,\s*([.!?;:])/g, '$1')
  .replace(/,\s*$/, '')
  .trim();

const results = [];
const merged = [];

for (const meta of manifest) {
  const p = `${ROOT}/Research/countries/${meta.id}.json`;
  const r = { id: meta.id, name: meta.name, tier: meta.tier, errors: [], warnings: [] };

  if (!fs.existsSync(p)) { r.errors.push('FILE MISSING'); results.push(r); continue; }

  let d;
  try {
    let raw = fs.readFileSync(p, 'utf8').trim();
    // Tolerate an author wrapping output in a markdown fence.
    raw = raw.replace(/^```(?:json)?\s*/i, '').replace(/```\s*$/, '').trim();
    d = JSON.parse(raw);
  } catch (e) { r.errors.push(`INVALID JSON: ${e.message.slice(0, 90)}`); results.push(r); continue; }

  const min = MIN[meta.tier];

  if (d.id !== meta.id) r.warnings.push(`id mismatch (${d.id})`);
  for (const f of ['tagline', 'overview', 'bestPhrase']) if (!str(d[f])) r.errors.push(`missing ${f}`);

  // cultureProfile
  const cp = d.cultureProfile || {};
  const dims = ['formality', 'punctuality', 'directness', 'personalSpace', 'hierarchy', 'expressiveness'];
  for (const k of dims) {
    const v = cp[k];
    if (!Number.isFinite(v) || v < 1 || v > 5) r.errors.push(`cultureProfile.${k} invalid (${v})`);
  }

  // greeting
  const g = d.greeting || {};
  for (const f of ['native', 'roman', 'english']) if (!str(g[f])) r.errors.push(`greeting.${f} missing`);

  // modules
  const mods = Array.isArray(d.modules) ? d.modules : [];
  if (mods.length !== 8) r.errors.push(`modules=${mods.length} (need 8)`);
  const gotCats = mods.map(m => m && m.category);
  for (const c of CATEGORIES) if (!gotCats.includes(c)) r.errors.push(`module missing: ${c}`);
  for (const m of mods) {
    if (!m || !CATEGORIES.includes(m.category)) { r.errors.push(`bad module category: ${m && m.category}`); continue; }
    const rules = Array.isArray(m.rules) ? m.rules : [];
    if (rules.length < min.rulesPerModule) r.warnings.push(`${m.category}: ${rules.length} rules (< ${min.rulesPerModule})`);
    if (rules.length === 0) r.errors.push(`${m.category}: no rules`);
    for (const ru of rules) {
      if (!str(ru?.title) || !str(ru?.body)) r.errors.push(`${m.category}: rule missing title/body`);
      if (!SEVERITIES.includes(ru?.severity)) r.errors.push(`${m.category}: bad severity "${ru?.severity}"`);
      if (!str(ru?.do) || !str(ru?.dont)) r.warnings.push(`${m.category}: rule missing do/dont`);
    }
    const titles = rules.map(x => clean(x?.title).toLowerCase());
    if (new Set(titles).size !== titles.length) r.warnings.push(`${m.category}: duplicate rule titles`);
  }

  // quiz
  const quiz = Array.isArray(d.quiz) ? d.quiz : [];
  if (quiz.length < min.quiz) r.warnings.push(`quiz=${quiz.length} (< ${min.quiz})`);
  if (quiz.length < 5) r.errors.push(`quiz too short (${quiz.length})`);
  quiz.forEach((q, i) => {
    if (!str(q?.q)) r.errors.push(`quiz[${i}] no question`);
    if (!Array.isArray(q?.options) || q.options.length !== 4 || !q.options.every(str)) r.errors.push(`quiz[${i}] needs 4 non-empty options`);
    if (!Number.isInteger(q?.answer) || q.answer < 0 || q.answer > 3) r.errors.push(`quiz[${i}] bad answer index (${q?.answer})`);
    if (!CATEGORIES.includes(q?.category)) r.errors.push(`quiz[${i}] bad category "${q?.category}"`);
    if (!str(q?.explain)) r.warnings.push(`quiz[${i}] no explanation`);
    if (Array.isArray(q?.options) && new Set(q.options.map(o => clean(o).toLowerCase())).size !== q.options.length) r.errors.push(`quiz[${i}] duplicate options`);
  });
  const spread = new Set(quiz.map(q => q?.answer));
  if (quiz.length >= 8 && spread.size < 3) r.warnings.push(`answer indices not varied (${[...spread].join('/')})`);

  const arrCheck = (key, floor) => {
    const a = Array.isArray(d[key]) ? d[key] : [];
    if (a.length < floor) r.warnings.push(`${key}=${a.length} (< ${floor})`);
    return a;
  };
  const phrases = arrCheck('phrases', min.phrases);
  const checklist = arrCheck('etiquetteChecklist', min.checklist);
  const taboos = arrCheck('taboos', min.taboos);
  const gestures = arrCheck('gestures', min.gestures);
  const funFacts = arrCheck('funFacts', min.facts);
  if (phrases.length === 0) r.errors.push('no phrases');
  phrases.forEach((ph, i) => { if (!str(ph?.native) || !str(ph?.english)) r.errors.push(`phrases[${i}] incomplete`); });
  taboos.forEach((t, i) => { if (!str(t?.title) || !str(t?.why)) r.errors.push(`taboos[${i}] incomplete`); });
  gestures.forEach((t, i) => { if (!str(t?.gesture) || !str(t?.meaning)) r.errors.push(`gestures[${i}] incomplete`); });

  const tip = d.tipping || {};
  if (!str(tip.summary)) r.warnings.push('tipping.summary missing');

  results.push(r);
  if (r.errors.length) continue;

  // ---- merge into app shape ------------------------------------------------
  const theme = themes[meta.id] || {};
  const orderedModules = CATEGORIES.map(cat => {
    const m = mods.find(x => x.category === cat);
    return {
      id: `${meta.id}-${cat}`,
      category: cat,
      intro: clean(m.intro),
      rules: (m.rules || []).map((ru, i) => ({
        id: `${meta.id}-${cat}-r${i + 1}`,
        title: clean(ru.title),
        body: clean(ru.body),
        severity: ru.severity,
        doThis: clean(ru.do),
        dontDo: clean(ru.dont),
      })),
    };
  });

  const orderedLanguages = orderLanguages(meta.id, meta.languages);

  merged.push({
    id: meta.id,
    name: meta.name,
    officialName: meta.officialName,
    capital: meta.capital,
    region: meta.region,
    subregion: meta.subregion,
    languages: orderedLanguages,
    // Up to three official languages, each with its writing system and word-list reference.
    // Scripts and lexicons are bundled once and referenced by id, never inlined per country.
    languageRefs: orderedLanguages.slice(0, 3).map(languageInfo),
    currencyCode: meta.currencyCode,
    currencyName: meta.currencyName,
    currencySymbol: meta.currencySymbol,
    demonym: meta.demonym,
    emojiFlag: meta.emojiFlag,
    callingCode: meta.callingCode,
    tier: meta.tier,
    latitude: meta.latlng?.[0] ?? 0,
    longitude: meta.latlng?.[1] ?? 0,
    tagline: clean(d.tagline),
    overview: clean(d.overview),
    bestPhrase: clean(d.bestPhrase),
    theme: {
      primary: theme.primary || '#5A6B85',
      secondary: theme.secondary || '#3D4A5E',
      accent: theme.accent || '#8A97AC',
      deep: theme.deep || '#1A2030',
      onPrimary: theme.onPrimary || '#FFFFFF',
    },
    cultureProfile: Object.fromEntries(dims.map(k => [k, Math.round(cp[k])])),
    greeting: { native: clean(g.native), roman: clean(g.roman), english: clean(g.english), note: clean(g.note) },
    modules: orderedModules,
    quiz: quiz.map((q, i) => ({
      id: `${meta.id}-q${i + 1}`,
      question: clean(q.q),
      options: q.options.map(clean),
      answer: q.answer,
      explanation: clean(q.explain),
      difficulty: Math.min(3, Math.max(1, Math.round(q.difficulty || 1))),
      category: q.category,
    })),
    phrases: phrases.map(ph => ({ native: clean(ph.native), roman: clean(ph.roman || ph.native), english: clean(ph.english), context: clean(ph.context) })),
    etiquetteChecklist: checklist.map(clean),
    taboos: taboos.map(t => ({ title: clean(t.title), why: clean(t.why) })),
    gestures: gestures.map(t => ({ gesture: clean(t.gesture), meaning: clean(t.meaning), warning: !!t.warning })),
    funFacts: funFacts.map(clean),
    tipping: {
      summary: clean(tip.summary), restaurant: clean(tip.restaurant), taxi: clean(tip.taxi),
      hotel: clean(tip.hotel), cafeBar: clean(tip.cafeBar),
    },
  });
}

// ---- report ----------------------------------------------------------------
const broken = results.filter(r => r.errors.length);
const warned = results.filter(r => !r.errors.length && r.warnings.length);
const missing = results.filter(r => r.errors.includes('FILE MISSING'));

console.log(`\n=== CULTRA CONTENT VALIDATION ===`);
console.log(`present : ${results.length - missing.length}/${manifest.length}`);
console.log(`clean   : ${results.length - broken.length - warned.length}`);
console.log(`warnings: ${warned.length}`);
console.log(`ERRORS  : ${broken.length}`);
if (broken.length) {
  console.log('\n--- files with hard errors ---');
  for (const b of broken.slice(0, 60)) console.log(` ${b.id} (${b.name}): ${b.errors.slice(0, 4).join(' | ')}`);
  if (broken.length > 60) console.log(` … and ${broken.length - 60} more`);
}
if (warned.length) {
  console.log('\n--- warnings (still usable) ---');
  for (const w of warned.slice(0, 25)) console.log(` ${w.id}: ${w.warnings.slice(0, 3).join(' | ')}`);
  if (warned.length > 25) console.log(` … and ${warned.length - 25} more`);
}

fs.writeFileSync(`${ROOT}/Research/validation_report.json`, JSON.stringify(results, null, 2));
fs.writeFileSync(`${ROOT}/Research/broken_ids.txt`, broken.map(b => b.id).join(','));

if (!REPORT_ONLY && merged.length) {
  fs.mkdirSync(`${ROOT}/Etiqo/Resources`, { recursive: true });
  fs.writeFileSync(`${ROOT}/Etiqo/Resources/countries.json`, JSON.stringify(merged));
  const bytes = fs.statSync(`${ROOT}/Etiqo/Resources/countries.json`).size;
  const rules = merged.reduce((n, c) => n + c.modules.reduce((m, x) => m + x.rules.length, 0), 0);
  const quizzes = merged.reduce((n, c) => n + c.quiz.length, 0);
  console.log(`\nBUNDLED: ${merged.length} countries · ${rules} rules · ${quizzes} quiz questions · ${(bytes / 1024 / 1024).toFixed(2)} MB`);
}
