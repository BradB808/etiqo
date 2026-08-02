// Validates the researched word lists and bundles them into the app.
import fs from 'fs';

const ROOT = '/Users/bradb/Coding/Cultra';
const DIR = `${ROOT}/Research/lexicons`;
const CATS = ['greetings', 'survival', 'numbers', 'directions', 'food', 'shopping', 'time', 'emergency'];
const QUOTA = { greetings: 7, survival: 8, numbers: 10, directions: 6, food: 7, shopping: 5, time: 4, emergency: 3 };

const clean = s => String(s ?? '')
  .replace(/\s+/g, ' ').replace(/\s*—\s*/g, ', ')
  .replace(/,\s*,/g, ',').replace(/\s+,/g, ',').replace(/,\s*$/, '').trim();

fs.mkdirSync(DIR, { recursive: true });
const files = fs.readdirSync(DIR).filter(f => f.endsWith('.json'));
const out = {};
const problems = [];

for (const f of files) {
  const code = f.replace('.json', '');
  let d;
  try {
    let raw = fs.readFileSync(`${DIR}/${f}`, 'utf8').trim()
      .replace(/^```(?:json)?\s*/i, '').replace(/```\s*$/, '').trim();
    d = JSON.parse(raw);
  } catch (e) { problems.push(`${code}: invalid JSON`); continue; }

  const words = Array.isArray(d.words) ? d.words : [];
  const bad = words.filter(w => !w?.native || !w?.english || !CATS.includes(w?.category));
  if (bad.length) { problems.push(`${code}: ${bad.length} malformed words`); }

  const good = words.filter(w => w?.native && w?.english && CATS.includes(w?.category));
  if (good.length < 30) { problems.push(`${code}: only ${good.length} usable words, skipped`); continue; }

  const counts = Object.fromEntries(CATS.map(c => [c, good.filter(w => w.category === c).length]));
  const off = CATS.filter(c => counts[c] !== QUOTA[c]);
  if (off.length) problems.push(`${code}: quota off for ${off.map(c => `${c}(${counts[c]}/${QUOTA[c]})`).join(' ')}`);

  out[code] = {
    code,
    language: clean(d.language || code),
    note: clean(d.note),
    pronunciationTips: (Array.isArray(d.pronunciationTips) ? d.pronunciationTips : []).map(clean).filter(Boolean),
    words: good.map(w => ({
      native: clean(w.native),
      roman: clean(w.roman || w.native),
      english: clean(w.english),
      category: w.category,
    })),
  };
}

fs.mkdirSync(`${ROOT}/Etiqo/Resources`, { recursive: true });
fs.writeFileSync(`${ROOT}/Etiqo/Resources/lexicons.json`, JSON.stringify(out));
const bytes = fs.statSync(`${ROOT}/Etiqo/Resources/lexicons.json`).size;
const total = Object.values(out).reduce((n, l) => n + l.words.length, 0);
console.log(`lexicons bundled: ${Object.keys(out).length} languages, ${total} words, ${(bytes / 1024).toFixed(0)} KB`);
if (problems.length) {
  console.log(`\nissues (${problems.length}):`);
  problems.slice(0, 25).forEach(p => console.log('  ' + p));
}
