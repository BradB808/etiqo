// Maps each official language to its writing system(s) and emits the app's shared
// script data. Scripts are stored once and referenced by id, never duplicated per country.
import fs from 'fs';
import { SCRIPTS, LATIN_EXTRAS, LATIN_BASE_ROW } from './scripts_data.mjs';

const ROOT = '/Users/bradb/Coding/Cultra';

/// language name (as it appears in the manifest) -> { scripts, latin, note }
/// `latin` keys into LATIN_EXTRAS. `note` covers the differences between languages that
/// share a script, which is exactly where a shared table would otherwise be wrong.
const MAP = {
  // --- Latin, with language-specific additions ---
  English: { latin: 'eng' }, Spanish: { latin: 'spa' }, French: { latin: 'fra' },
  Portuguese: { latin: 'por' }, German: { latin: 'deu' }, Italian: { latin: 'ita' },
  Dutch: { latin: 'nld' }, Polish: { latin: 'pol' }, Turkish: { latin: 'tur' },
  Vietnamese: { latin: 'vie' }, Danish: { latin: 'dan' }, Swedish: { latin: 'swe' },
  Finnish: { latin: 'fin' }, Icelandic: { latin: 'isl' }, Czech: { latin: 'ces' },
  Slovak: { latin: 'slk' }, Hungarian: { latin: 'hun' }, Romanian: { latin: 'ron' },
  Croatian: { latin: 'hrv' }, Slovene: { latin: 'slv' }, Lithuanian: { latin: 'lit' },
  Latvian: { latin: 'lav' }, Estonian: { latin: 'est' }, Albanian: { latin: 'sqi' },
  Maltese: { latin: 'mlt' }, Azerbaijani: { latin: 'aze' }, Afrikaans: { latin: 'afr' },
  Indonesian: { latin: 'ind' }, Malay: { latin: 'msa' }, Swahili: { latin: 'swa' },
  Filipino: { latin: 'tgl' },
  'Norwegian Bokmål': { latin: 'nor' }, 'Norwegian Nynorsk': { latin: 'nor' },
  Bosnian: { latin: 'hrv' }, Montenegrin: { latin: 'hrv' }, Moldavian: { latin: 'ron' },
  Catalan: { latin: 'spa', note: 'Catalan also uses the interpunct in l·l, as in "paral·lel".' },
  Luxembourgish: { latin: 'deu' },
  'Swiss German': { latin: 'deu', note: 'Written German in Switzerland drops ß entirely and writes ss.' },
  'Austro-Bavarian German': { latin: 'deu' },
  Uzbek: { latin: 'eng', note: 'Uzbek switched from Cyrillic to a Latin alphabet, and adds oʻ and gʻ.' },
  Turkmen: { latin: 'tur', note: 'Turkmen uses a Latin alphabet with ä, ž, ň, ö, ş, ü and ý.' },
  Somali: { latin: 'eng', note: 'Somali uses the Latin alphabet, with c and x standing for throat sounds.' },
  Irish: { latin: 'eng', note: 'Irish marks long vowels with a fada: á, é, í, ó, ú.' },
  Māori: { latin: 'eng', note: 'A macron marks a long vowel: ā, ē, ī, ō, ū. It changes the word.' },
  Samoan: { latin: 'eng', note: 'The ʻokina (ʻ) is a real consonant, a glottal stop.' },
  Tongan: { latin: 'eng', note: 'The fakauʻa (ʻ) is a glottal stop and counts as a letter.' },
  Guaraní: { latin: 'spa', note: 'Guaraní marks nasal vowels with a tilde: ã, ẽ, ĩ, õ, ũ, ỹ.' },
  Quechua: { latin: 'spa' }, Aymara: { latin: 'spa' },
  'Haitian Creole': { latin: 'fra', note: 'Spelling is fully phonetic, unlike French.' },

  // --- Cyrillic. One table, with the per-language differences called out. ---
  Russian: { scripts: ['cyrillic_ru'] },
  Ukrainian: { scripts: ['cyrillic_ru'], note: 'Ukrainian adds і, ї, є and ґ, and does not use ы, э or ъ.' },
  Belarusian: { scripts: ['cyrillic_ru'], note: 'Belarusian uses і instead of и, and adds ў.' },
  Bulgarian: { scripts: ['cyrillic_ru'], note: 'Bulgarian drops ы and э, and ъ is a full vowel rather than a silent sign.' },
  Serbian: { scripts: ['cyrillic_ru'], note: 'Serbian adds ј, љ, њ, ћ, ђ and џ, and drops й, щ, ы, э, ю, я. Latin is used just as widely.' },
  Macedonian: { scripts: ['cyrillic_ru'], note: 'Macedonian adds ј, љ, њ, ѓ, ќ, џ and ѕ.' },
  Kazakh: { scripts: ['cyrillic_ru'], note: 'Kazakh adds nine letters for its own vowels, and is moving to a Latin alphabet.' },
  Kyrgyz: { scripts: ['cyrillic_ru'], note: 'Kyrgyz adds ң, ө and ү.' },
  Tajik: { scripts: ['cyrillic_ru'], note: 'Tajik adds ғ, ӣ, қ, ӯ, ҳ and ҷ, and drops ц, щ, ы and ь.' },
  Mongolian: { scripts: ['mongolian_cyr'] },

  // --- Other scripts ---
  Japanese: { scripts: ['hiragana', 'katakana', 'kanji'] },
  Korean: { scripts: ['hangul'] },
  Chinese: { scripts: ['hanzi'] },
  Greek: { scripts: ['greek'] },
  Hebrew: { scripts: ['hebrew'] },
  Thai: { scripts: ['thai'] },
  Khmer: { scripts: ['khmer'] },
  Lao: { scripts: ['lao'] },
  Burmese: { scripts: ['burmese'] },
  Sinhala: { scripts: ['sinhala'] },
  Tamil: { scripts: ['tamil'] },
  Bengali: { scripts: ['bengali'] },
  Georgian: { scripts: ['georgian'] },
  Armenian: { scripts: ['armenian'] },
  Amharic: { scripts: ['amharic'] },
  Tigrinya: { scripts: ['amharic'] },
  Hindi: { scripts: ['devanagari'] },
  Nepali: { scripts: ['devanagari'], note: 'Nepali uses Devanagari, the same script as Hindi.' },
  Arabic: { scripts: ['arabic'] },
  'Persian (Farsi)': { scripts: ['arabic'], note: 'Persian adds four letters to the Arabic set: پ, چ, ژ and گ.' },
  Dari: { scripts: ['arabic'], note: 'Dari is a variety of Persian and adds پ, چ, ژ and گ.' },
  Pashto: { scripts: ['arabic'], note: 'Pashto adds retroflex letters such as ټ, ډ, ړ and ږ.' },
  Urdu: { scripts: ['arabic'], note: 'Urdu is written in the flowing Nastaliq style, which slopes down to the left.' },
  Sorani: { scripts: ['arabic'], note: 'Sorani Kurdish writes its vowels out in full, unlike Arabic.' },
  Berber: { scripts: [], note: 'Tamazight is written in Tifinagh (ⵜⵉⴼⵉⵏⴰⵖ), and also in Latin and Arabic letters.' },

  // --- Languages that are not Latin, and must not be shown a Latin table ---
  Dzongkha: { scripts: [], note: 'Dzongkha uses the Tibetan script (ཇོང་ཁ), written left to right with letters hanging from a headline.' },
  Maldivian: { scripts: [], note: 'Dhivehi uses Thaana (ދިވެހި), written right to left, with letters derived from Arabic and Indic numerals.' },
  Aramaic: { scripts: [], note: 'Written in the Syriac script (ܣܘܪܝܝܐ), right to left.' },
  'New Zealand Sign Language': { scripts: [], note: 'A signed language with no written form. It is one of New Zealand’s three official languages.' },
  'Zimbabwean Sign Language': { scripts: [], note: 'A signed language with no written form, and officially recognised in Zimbabwe.' },
  Khoisan: { scripts: [], note: 'Click consonants are written with ǀ, ǁ, ǂ and ǃ.' },
  Khoekhoe: { scripts: [], note: 'Written in Latin letters, with ǀ, ǁ, ǂ and ǃ for the four click consonants.' },

  // --- Latin, but with a quirk worth flagging ---
  Zulu: { latin: 'eng', note: 'The letters c, q and x stand for three different click consonants, not English sounds.' },
  Xhosa: { latin: 'eng', note: 'c, q and x are clicks. Xhosa has fifteen click sounds in total.' },
  'Southern Ndebele': { latin: 'eng', note: 'c, q and x are click consonants.' },
  'Northern Ndebele': { latin: 'eng', note: 'c, q and x are click consonants.' },
  Malagasy: { latin: 'eng', note: 'Written in Latin letters. The final syllable is often barely voiced.' },
  'Tok Pisin': { latin: 'eng', note: 'Spelled phonetically, and much of the vocabulary is recognisably English underneath.' },
  Bislama: { latin: 'eng', note: 'Spelled phonetically from English roots: "tankyu tumas" is thank you very much.' },
  'Jamaican Patois': { latin: 'eng', note: 'Mostly spoken rather than written, and spelling varies.' },
  Fijian: { latin: 'eng', note: 'b, d, q and c are pronounced mb, nd, ngg and th.' },
};

/// The source data lists official languages alphabetically by ISO code, which makes the
/// "first" language essentially arbitrary: Argentina leads with Guaraní, Belgium with German,
/// Israel with Arabic. These overrides put the language a visitor will actually hear first.
/// Countries not listed keep the source order, which is already sensible for them.
const LANGUAGE_ORDER = {
  ar: ['Spanish', 'Guaraní'],
  py: ['Spanish', 'Guaraní'],
  bo: ['Spanish', 'Quechua', 'Aymara', 'Guaraní'],
  pe: ['Spanish', 'Quechua', 'Aymara'],
  pr: ['Spanish', 'English'],
  gq: ['Spanish', 'French', 'Portuguese'],
  il: ['Hebrew', 'Arabic'],
  be: ['Dutch', 'French', 'German'],
  lu: ['Luxembourgish', 'French', 'German'],
  ch: ['Swiss German', 'French', 'Italian'],
  no: ['Norwegian Bokmål', 'Norwegian Nynorsk', 'Sami'],
  mt: ['Maltese', 'English'],
  hk: ['Chinese', 'English'],
  mo: ['Chinese', 'Portuguese'],
  in: ['Hindi', 'English', 'Tamil'],
  pk: ['Urdu', 'English'],
  my: ['Malay', 'English'],
  ph: ['Filipino', 'English'],
  sg: ['English', 'Malay', 'Chinese', 'Tamil'],
  so: ['Somali', 'Arabic'],
  er: ['Tigrinya', 'Arabic', 'English'],
  iq: ['Arabic', 'Sorani', 'Aramaic'],
  km: ['Comorian', 'Arabic', 'French'],
  mg: ['Malagasy', 'French'],
  ht: ['Haitian Creole', 'French'],
  rw: ['Kinyarwanda', 'English', 'French'],
  bi: ['Kirundi', 'French'],
  cf: ['Sango', 'French'],
  cd: ['French', 'Lingala', 'Swahili', 'Kikongo', 'Tshiluba'],
  cg: ['French', 'Lingala', 'Kikongo'],
  mw: ['Chewa', 'English'],
  ls: ['Sotho', 'English'],
  sz: ['Swazi', 'English'],
  bw: ['Tswana', 'English'],
  ke: ['Swahili', 'English'],
  mu: ['Mauritian Creole', 'English', 'French'],
  za: ['English', 'Zulu', 'Xhosa', 'Afrikaans'],
  na: ['English', 'Afrikaans', 'German'],
  bz: ['English', 'Belizean Creole', 'Spanish'],
  ki: ['Gilbertese', 'English'],
  nr: ['Nauru', 'English'],
  mh: ['Marshallese', 'English'],
  pw: ['Palauan', 'English'],
  ws: ['Samoan', 'English'],
  to: ['Tongan', 'English'],
  tv: ['Tuvaluan', 'English'],
  pg: ['Tok Pisin', 'English', 'Hiri Motu'],
  vu: ['Bislama', 'English', 'French'],
  cm: ['French', 'English'],
};

/// Returns a country's official languages with the most useful one first.
export function orderLanguages(countryId, languages) {
  const wanted = LANGUAGE_ORDER[countryId];
  if (!wanted) return languages;
  const ranked = wanted.filter(l => languages.includes(l));
  const rest = languages.filter(l => !ranked.includes(l));
  return [...ranked, ...rest];
}

/// Latin-script languages we have no specific additions for.
const DEFAULT_LATIN = { latin: 'eng' };

export function languageInfo(name) {
  const m = MAP[name] ?? DEFAULT_LATIN;
  return {
    name,
    // Strip diacritics before slugging, so "Māori" becomes maori rather than m-ori.
    code: name.normalize('NFD').replace(/[\u0300-\u036f]/g, '')
      .toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, ''),
    scriptIds: m.scripts ?? [],
    latinKey: m.latin ?? null,
    note: m.note ?? '',
  };
}

// --- emit the shared script bundle -----------------------------------------

if (import.meta.url === `file://${process.argv[1]}`) {
  const manifest = JSON.parse(fs.readFileSync(`${ROOT}/Research/manifest.json`, 'utf8'));

  // Normalise the Latin extras into the same {c, r} shape the scripts use.
  const latinExtras = Object.fromEntries(Object.entries(LATIN_EXTRAS).map(([k, v]) => [k, {
    name: v.name,
    note: v.note ?? '',
    chars: (v.chars ?? []).map(([c, r]) => ({ c, r })),
  }]));

  const bundle = {
    scripts: SCRIPTS,
    latinBase: LATIN_BASE_ROW.map(([c, r]) => ({ c, r })),
    latinExtras,
  };
  fs.mkdirSync(`${ROOT}/Etiqo/Resources`, { recursive: true });
  fs.writeFileSync(`${ROOT}/Etiqo/Resources/scripts.json`, JSON.stringify(bundle));

  // Coverage report + the language list the lexicon workflow needs.
  const all = new Set();
  const primary = new Set();
  for (const c of manifest) {
    const ordered = orderLanguages(c.id, c.languages);
    ordered.forEach(l => all.add(l));
    // The first two matter: many countries have a local language plus a lingua franca,
    // and a traveller wants words for both.
    ordered.slice(0, 2).forEach(l => primary.add(l));
  }
  const unmapped = [...all].filter(l => !MAP[l]);
  const nonLatinCovered = Object.values(MAP).filter(m => m.scripts?.length).length;

  fs.writeFileSync(`${ROOT}/Research/lexicon_languages.json`,
    JSON.stringify([...primary].sort().map(languageInfo), null, 2));

  const bytes = fs.statSync(`${ROOT}/Etiqo/Resources/scripts.json`).size;
  console.log(`scripts bundled : ${Object.keys(SCRIPTS).length} non-Latin + ${Object.keys(LATIN_EXTRAS).length} Latin variants (${(bytes / 1024).toFixed(0)} KB)`);
  console.log(`languages mapped: ${Object.keys(MAP).length} explicitly, ${nonLatinCovered} with a non-Latin script`);
  console.log(`primary languages needing a word list: ${primary.size}`);
  console.log(`falling back to plain Latin: ${unmapped.length}`);
  if (unmapped.length) console.log('  ' + unmapped.join(', '));
}
