// Writing-system data for Cultra.
//
// Authored by hand rather than generated, because a hallucinated character table is worse
// than no character table. Anything not confidently known is omitted, never guessed.
// Each script is stored once and referenced by the countries that use it.

const row = (label, pairs, note) => ({ label, note: note || '', chars: pairs.map(([c, r]) => ({ c, r })) });

// ---------------------------------------------------------------------------
// Latin: one shared base, plus the letters each language adds on top.
// ---------------------------------------------------------------------------

const LATIN_BASE = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('').map(c => [c, c.toLowerCase()]);

/// Extra letters beyond the basic 26. These are the ones that change how a word sounds
/// or sorts, which is what actually trips travellers up.
export const LATIN_EXTRAS = {
  spa: { name: 'Spanish', chars: [['Ñ ñ', 'enye, "ny" as in canyon'], ['Á á', 'stressed a'], ['É é', 'stressed e'], ['Í í', 'stressed i'], ['Ó ó', 'stressed o'], ['Ú ú', 'stressed u'], ['Ü ü', 'u is pronounced in güe/güi']] },
  deu: { name: 'German', chars: [['Ä ä', '"e" as in bed'], ['Ö ö', 'like French eu'], ['Ü ü', 'tight "ew"'], ['ß', 'eszett, a sharp s']] },
  fra: { name: 'French', chars: [['É é', 'closed "ay"'], ['È è', 'open "eh"'], ['Ê ê', 'open "eh"'], ['À à', 'a'], ['Ç ç', 'c as "s"'], ['Ô ô', 'long o'], ['Î î', 'i'], ['Ù ù', 'u'], ['Œ œ', 'o-e ligature']] },
  por: { name: 'Portuguese', chars: [['Ã ã', 'nasal a'], ['Õ õ', 'nasal o'], ['Ç ç', 'c as "s"'], ['Á á', 'stressed a'], ['Â â', 'closed a'], ['Ê ê', 'closed e'], ['Ó ó', 'open o'], ['Ô ô', 'closed o']] },
  ita: { name: 'Italian', chars: [['À à', 'stressed a'], ['È è', 'open e'], ['É é', 'closed e'], ['Ì ì', 'stressed i'], ['Ò ò', 'open o'], ['Ù ù', 'stressed u']] },
  pol: { name: 'Polish', chars: [['Ą ą', 'nasal on'], ['Ć ć', 'soft ch'], ['Ę ę', 'nasal en'], ['Ł ł', 'like English w'], ['Ń ń', 'soft n'], ['Ó ó', 'like oo'], ['Ś ś', 'soft sh'], ['Ź ź', 'soft zh'], ['Ż ż', 'hard zh']] },
  tur: { name: 'Turkish', chars: [['Ç ç', 'ch'], ['Ğ ğ', 'silent, lengthens the vowel'], ['I ı', 'dotless i, like "uh"'], ['İ i', 'dotted i, like "ee"'], ['Ö ö', 'like German ö'], ['Ş ş', 'sh'], ['Ü ü', 'tight "ew"']] },
  vie: { name: 'Vietnamese', chars: [['Ă ă', 'short a'], ['Â â', 'like "uh"'], ['Đ đ', 'hard d'], ['Ê ê', 'ay'], ['Ô ô', 'oh'], ['Ơ ơ', 'ur'], ['Ư ư', 'oo with spread lips']], note: 'Six tones are marked with additional accents above or below the vowel.' },
  dan: { name: 'Danish', chars: [['Æ æ', '"a" as in cat'], ['Ø ø', 'like German ö'], ['Å å', '"o" as in for']] },
  nor: { name: 'Norwegian', chars: [['Æ æ', '"a" as in cat'], ['Ø ø', 'like German ö'], ['Å å', '"o" as in for']] },
  swe: { name: 'Swedish', chars: [['Å å', '"o" as in for'], ['Ä ä', '"e" as in bed'], ['Ö ö', 'like German ö']] },
  fin: { name: 'Finnish', chars: [['Ä ä', '"a" as in cat'], ['Ö ö', 'like German ö']] },
  isl: { name: 'Icelandic', chars: [['Þ þ', 'thorn, "th" in thing'], ['Ð ð', 'eth, "th" in this'], ['Æ æ', 'like "eye"'], ['Ö ö', 'like German ö'], ['Á á', 'ow'], ['Í í', 'ee'], ['Ú ú', 'oo']] },
  ces: { name: 'Czech', chars: [['Č č', 'ch'], ['Ř ř', 'rolled r plus zh'], ['Š š', 'sh'], ['Ž ž', 'zh'], ['Ď ď', 'soft d'], ['Ť ť', 'soft t'], ['Ň ň', 'soft n'], ['Ů ů', 'long oo']] },
  slk: { name: 'Slovak', chars: [['Č č', 'ch'], ['Š š', 'sh'], ['Ž ž', 'zh'], ['Ľ ľ', 'soft l'], ['Ô ô', 'uo'], ['Ä ä', 'e']] },
  hun: { name: 'Hungarian', chars: [['Á á', 'long a'], ['É é', 'long e'], ['Í í', 'long i'], ['Ó ó', 'long o'], ['Ö ö', 'like German ö'], ['Ő ő', 'long ö'], ['Ú ú', 'long u'], ['Ü ü', 'tight ew'], ['Ű ű', 'long ü']] },
  ron: { name: 'Romanian', chars: [['Ă ă', 'uh'], ['Â â', 'central i'], ['Î î', 'central i'], ['Ș ș', 'sh'], ['Ț ț', 'ts']] },
  hrv: { name: 'Croatian', chars: [['Č č', 'ch'], ['Ć ć', 'soft ch'], ['Đ đ', 'soft j'], ['Š š', 'sh'], ['Ž ž', 'zh']] },
  slv: { name: 'Slovene', chars: [['Č č', 'ch'], ['Š š', 'sh'], ['Ž ž', 'zh']] },
  lit: { name: 'Lithuanian', chars: [['Ą ą', 'long a'], ['Č č', 'ch'], ['Ę ę', 'long e'], ['Ė ė', 'closed e'], ['Į į', 'long i'], ['Š š', 'sh'], ['Ų ų', 'long u'], ['Ū ū', 'long u'], ['Ž ž', 'zh']] },
  lav: { name: 'Latvian', chars: [['Ā ā', 'long a'], ['Č č', 'ch'], ['Ē ē', 'long e'], ['Ģ ģ', 'soft g'], ['Ī ī', 'long i'], ['Ķ ķ', 'soft k'], ['Ļ ļ', 'soft l'], ['Ņ ņ', 'soft n'], ['Š š', 'sh'], ['Ū ū', 'long u'], ['Ž ž', 'zh']] },
  est: { name: 'Estonian', chars: [['Ä ä', '"a" as in cat'], ['Ö ö', 'like German ö'], ['Õ õ', 'unrounded o'], ['Ü ü', 'tight ew'], ['Š š', 'sh'], ['Ž ž', 'zh']] },
  nld: { name: 'Dutch', chars: [['IJ ij', 'treated as one letter, like "ay"']] },
  sqi: { name: 'Albanian', chars: [['Ç ç', 'ch'], ['Ë ë', 'uh'], ['Dh dh', '"th" in this'], ['Th th', '"th" in thing'], ['Xh xh', '"j" in jam'], ['Zh zh', 'zh']] },
  mlt: { name: 'Maltese', chars: [['Ċ ċ', 'ch'], ['Ġ ġ', 'soft j'], ['Ħ ħ', 'strong h'], ['Ż ż', 'z'], ['Għ għ', 'silent, lengthens the vowel']] },
  aze: { name: 'Azerbaijani', chars: [['Ə ə', '"a" as in cat'], ['Ç ç', 'ch'], ['Ğ ğ', 'soft g'], ['I ı', 'dotless i'], ['Ö ö', 'like German ö'], ['Ş ş', 'sh'], ['Ü ü', 'tight ew']] },
  afr: { name: 'Afrikaans', chars: [['Ê ê', 'long e'], ['Ë ë', 'separate vowel'], ['Ô ô', 'long o'], ['Û û', 'long u']] },
  ind: { name: 'Indonesian', chars: [], note: 'Uses the 26 Latin letters with no additions, and is spelled close to how it sounds.' },
  msa: { name: 'Malay', chars: [], note: 'Uses the 26 Latin letters with no additions.' },
  swa: { name: 'Swahili', chars: [], note: 'Uses the 26 Latin letters. Stress lands on the second-to-last syllable, almost always.' },
  tgl: { name: 'Filipino', chars: [['Ñ ñ', 'from Spanish, "ny"'], ['Ng ng', 'treated as one letter']] },
  eng: { name: 'English', chars: [], note: 'The plain 26-letter alphabet.' },
};

// ---------------------------------------------------------------------------
// Non-Latin scripts
// ---------------------------------------------------------------------------

export const SCRIPTS = {

  hiragana: {
    id: 'hiragana', name: 'Hiragana', nativeName: 'ひらがな', kind: 'Syllabary', direction: 'ltr',
    summary: 'The rounded, flowing script. Used for Japanese grammar, word endings and any native word without a kanji.',
    learnFirst: 'Learn hiragana first. It unlocks pronunciation of everything else.',
    rows: [
      row('Vowels', [['あ','a'],['い','i'],['う','u'],['え','e'],['お','o']]),
      row('K', [['か','ka'],['き','ki'],['く','ku'],['け','ke'],['こ','ko']]),
      row('S', [['さ','sa'],['し','shi'],['す','su'],['せ','se'],['そ','so']]),
      row('T', [['た','ta'],['ち','chi'],['つ','tsu'],['て','te'],['と','to']]),
      row('N', [['な','na'],['に','ni'],['ぬ','nu'],['ね','ne'],['の','no']]),
      row('H', [['は','ha'],['ひ','hi'],['ふ','fu'],['へ','he'],['ほ','ho']]),
      row('M', [['ま','ma'],['み','mi'],['む','mu'],['め','me'],['も','mo']]),
      row('Y', [['や','ya'],['ゆ','yu'],['よ','yo']]),
      row('R', [['ら','ra'],['り','ri'],['る','ru'],['れ','re'],['ろ','ro']]),
      row('W and N', [['わ','wa'],['を','wo'],['ん','n']]),
    ],
  },

  katakana: {
    id: 'katakana', name: 'Katakana', nativeName: 'カタカナ', kind: 'Syllabary', direction: 'ltr',
    summary: 'The angular script. Used for foreign words, names and menus, so it is the one that turns "コーヒー" back into "coffee".',
    learnFirst: 'Worth learning second: most of what a visitor needs to read is a borrowed English word.',
    rows: [
      row('Vowels', [['ア','a'],['イ','i'],['ウ','u'],['エ','e'],['オ','o']]),
      row('K', [['カ','ka'],['キ','ki'],['ク','ku'],['ケ','ke'],['コ','ko']]),
      row('S', [['サ','sa'],['シ','shi'],['ス','su'],['セ','se'],['ソ','so']]),
      row('T', [['タ','ta'],['チ','chi'],['ツ','tsu'],['テ','te'],['ト','to']]),
      row('N', [['ナ','na'],['ニ','ni'],['ヌ','nu'],['ネ','ne'],['ノ','no']]),
      row('H', [['ハ','ha'],['ヒ','hi'],['フ','fu'],['ヘ','he'],['ホ','ho']]),
      row('M', [['マ','ma'],['ミ','mi'],['ム','mu'],['メ','me'],['モ','mo']]),
      row('Y', [['ヤ','ya'],['ユ','yu'],['ヨ','yo']]),
      row('R', [['ラ','ra'],['リ','ri'],['ル','ru'],['レ','re'],['ロ','ro']]),
      row('W and N', [['ワ','wa'],['ヲ','wo'],['ン','n']]),
    ],
  },

  kanji: {
    id: 'kanji', name: 'Kanji', nativeName: '漢字', kind: 'Logographic', direction: 'ltr',
    summary: 'Chinese characters used for meaning. There are thousands, but a visitor only needs the handful that appear on signs.',
    learnFirst: 'Do not try to learn these systematically. Learn these twenty and you can navigate.',
    rows: [
      row('Getting around', [['出口','exit'],['入口','entrance'],['駅','station'],['空港','airport'],['地下鉄','subway'],['切符','ticket']]),
      row('Finding things', [['お手洗い','toilet'],['男','men'],['女','women'],['病院','hospital'],['交番','police box'],['銀行','bank']]),
      row('Signs that matter', [['危険','danger'],['禁煙','no smoking'],['立入禁止','no entry'],['非常口','emergency exit'],['注意','caution']]),
      row('Shops and money', [['営業中','open'],['準備中','closed'],['無料','free'],['現金','cash'],['円','yen']]),
    ],
  },

  hangul: {
    id: 'hangul', name: 'Hangul', nativeName: '한글', kind: 'Featural alphabet', direction: 'ltr',
    summary: 'Designed from scratch in 1443 to be learnable in a morning, and it genuinely is. Letters stack into square syllable blocks.',
    learnFirst: 'The most learnable script on this list. A couple of hours gets you reading signs.',
    rows: [
      row('Basic consonants', [['ㄱ','g / k'],['ㄴ','n'],['ㄷ','d / t'],['ㄹ','r / l'],['ㅁ','m'],['ㅂ','b / p'],['ㅅ','s'],['ㅇ','ng, silent at the start'],['ㅈ','j'],['ㅊ','ch'],['ㅋ','k'],['ㅌ','t'],['ㅍ','p'],['ㅎ','h']]),
      row('Basic vowels', [['ㅏ','a'],['ㅑ','ya'],['ㅓ','eo'],['ㅕ','yeo'],['ㅗ','o'],['ㅛ','yo'],['ㅜ','u'],['ㅠ','yu'],['ㅡ','eu'],['ㅣ','i']]),
      row('Signs worth knowing', [['출구','exit'],['입구','entrance'],['화장실','toilet'],['역','station'],['병원','hospital'],['경찰','police']]),
    ],
  },

  hanzi: {
    id: 'hanzi', name: 'Chinese characters', nativeName: '汉字 / 漢字', kind: 'Logographic', direction: 'ltr',
    summary: 'Mainland China and Singapore use simplified characters; Taiwan, Hong Kong and Macau use traditional. Pinyin spells the sounds in Latin letters.',
    learnFirst: 'Learn pinyin and the four tones first, then the signage characters below.',
    rows: [
      row('Getting around', [['出口','exit'],['入口','entrance'],['车站','station'],['机场','airport'],['地铁','subway'],['公交','bus']]),
      row('Finding things', [['厕所','toilet'],['卫生间','washroom'],['男','men'],['女','women'],['医院','hospital'],['警察','police']]),
      row('Signs that matter', [['危险','danger'],['禁止吸烟','no smoking'],['禁止入内','no entry'],['小心','careful'],['安全出口','emergency exit']]),
      row('Shops and money', [['营业中','open'],['关门','closed'],['免费','free'],['现金','cash'],['元','yuan']]),
      row('The four tones', [['ā','high and flat'],['á','rising'],['ǎ','dipping then rising'],['à','falling sharply'],['a','neutral, unstressed']]),
    ],
  },

  cyrillic_ru: {
    id: 'cyrillic_ru', name: 'Cyrillic', nativeName: 'Кириллица', kind: 'Alphabet', direction: 'ltr',
    summary: 'Thirty-three letters. Several look like Latin letters but sound completely different, which is the main trap.',
    learnFirst: 'Watch the false friends: В is "v", Р is "r", С is "s", Н is "n", У is "u", Х is "kh".',
    rows: [
      row('A to I', [['А а','a'],['Б б','b'],['В в','v'],['Г г','g'],['Д д','d'],['Е е','ye'],['Ё ё','yo'],['Ж ж','zh'],['З з','z'],['И и','ee'],['Й й','y']]),
      row('K to U', [['К к','k'],['Л л','l'],['М м','m'],['Н н','n'],['О о','o'],['П п','p'],['Р р','r, rolled'],['С с','s'],['Т т','t'],['У у','oo']]),
      row('F to Ya', [['Ф ф','f'],['Х х','kh'],['Ц ц','ts'],['Ч ч','ch'],['Ш ш','sh'],['Щ щ','shch'],['Ъ ъ','hard sign'],['Ы ы','hard i'],['Ь ь','soft sign'],['Э э','e'],['Ю ю','yu'],['Я я','ya']]),
    ],
  },

  greek: {
    id: 'greek', name: 'Greek', nativeName: 'Ελληνικό αλφάβητο', kind: 'Alphabet', direction: 'ltr',
    summary: 'Twenty-four letters, and the ancestor of the Latin alphabet. Signs in Greece are very often bilingual.',
    learnFirst: 'Σ is written ς at the end of a word. Η sounds like "ee", not "h".',
    rows: [
      row('Alpha to Mu', [['Α α','a'],['Β β','v'],['Γ γ','gh / y'],['Δ δ','th in this'],['Ε ε','e'],['Ζ ζ','z'],['Η η','ee'],['Θ θ','th in thing'],['Ι ι','ee'],['Κ κ','k'],['Λ λ','l'],['Μ μ','m']]),
      row('Nu to Omega', [['Ν ν','n'],['Ξ ξ','x'],['Ο ο','o'],['Π π','p'],['Ρ ρ','r'],['Σ σ ς','s'],['Τ τ','t'],['Υ υ','ee'],['Φ φ','f'],['Χ χ','kh'],['Ψ ψ','ps'],['Ω ω','o']]),
    ],
  },

  arabic: {
    id: 'arabic', name: 'Arabic', nativeName: 'الأبجدية العربية', kind: 'Abjad', direction: 'rtl',
    summary: 'Written right to left. Twenty-eight letters, each changing shape depending on where it sits in the word. Short vowels are usually not written.',
    learnFirst: 'Read right to left, and expect the same letter to look different at the start, middle and end of a word.',
    rows: [
      row('Alif to Dhal', [['ا','alif, long a'],['ب','ba, b'],['ت','ta, t'],['ث','tha, th'],['ج','jim, j'],['ح','ha, breathy h'],['خ','kha, kh'],['د','dal, d'],['ذ','dhal, th']]),
      row('Ra to Dad', [['ر','ra, r'],['ز','zay, z'],['س','sin, s'],['ش','shin, sh'],['ص','sad, heavy s'],['ض','dad, heavy d']]),
      row('Ta to Qaf', [['ط','ta, heavy t'],['ظ','za, heavy z'],['ع','ayn, from the throat'],['غ','ghayn, gargled g'],['ف','fa, f'],['ق','qaf, deep k']]),
      row('Kaf to Ya', [['ك','kaf, k'],['ل','lam, l'],['م','mim, m'],['ن','nun, n'],['ه','ha, h'],['و','waw, w / oo'],['ي','ya, y / ee']]),
      row('Numbers', [['٠','0'],['١','1'],['٢','2'],['٣','3'],['٤','4'],['٥','5'],['٦','6'],['٧','7'],['٨','8'],['٩','9']]),
    ],
  },

  hebrew: {
    id: 'hebrew', name: 'Hebrew', nativeName: 'האלף־בית העברי', kind: 'Abjad', direction: 'rtl',
    summary: 'Written right to left. Twenty-two letters, five of which take a different form at the end of a word.',
    learnFirst: 'Vowels are usually left out in everyday writing, so words are read from context.',
    rows: [
      row('Alef to Yod', [['א','alef, silent'],['ב','bet, b / v'],['ג','gimel, g'],['ד','dalet, d'],['ה','he, h'],['ו','vav, v / o / u'],['ז','zayin, z'],['ח','het, throaty ch'],['ט','tet, t'],['י','yod, y']]),
      row('Kaf to Tav', [['כ ך','kaf, k / kh'],['ל','lamed, l'],['מ ם','mem, m'],['נ ן','nun, n'],['ס','samekh, s'],['ע','ayin, silent'],['פ ף','pe, p / f'],['צ ץ','tsadi, ts'],['ק','qof, k'],['ר','resh, r'],['ש','shin, sh / s'],['ת','tav, t']]),
    ],
  },

  thai: {
    id: 'thai', name: 'Thai', nativeName: 'อักษรไทย', kind: 'Abugida', direction: 'ltr',
    summary: 'Forty-four consonants and a tone system. Written with no spaces between words, which is the hardest part for a newcomer.',
    learnFirst: 'Thai is tonal: the same syllable said at a different pitch is a different word entirely.',
    rows: [
      row('Common consonants', [['ก','k'],['ข','kh'],['ค','kh'],['ง','ng'],['จ','j'],['ฉ','ch'],['ช','ch'],['ซ','s'],['ด','d'],['ต','t'],['ถ','th'],['ท','th'],['น','n']]),
      row('More consonants', [['บ','b'],['ป','p'],['ผ','ph'],['ฝ','f'],['พ','ph'],['ฟ','f'],['ม','m'],['ย','y'],['ร','r'],['ล','l'],['ว','w'],['ส','s'],['ห','h'],['อ','silent carrier']]),
      row('The five tones', [['สามัญ','mid, flat'],['เอก','low'],['โท','falling'],['ตรี','high'],['จัตวา','rising']]),
    ],
  },

  devanagari: {
    id: 'devanagari', name: 'Devanagari', nativeName: 'देवनागरी', kind: 'Abugida', direction: 'ltr',
    summary: 'Used for Hindi, Nepali and Marathi. Letters hang from a horizontal line, and each consonant carries a built-in "a" sound.',
    learnFirst: 'Every consonant already contains a short "a". Marks around it change the vowel.',
    rows: [
      row('Vowels', [['अ','a'],['आ','aa'],['इ','i'],['ई','ee'],['उ','u'],['ऊ','oo'],['ए','e'],['ऐ','ai'],['ओ','o'],['औ','au']]),
      row('Consonants 1', [['क','ka'],['ख','kha'],['ग','ga'],['घ','gha'],['च','cha'],['छ','chha'],['ज','ja'],['झ','jha']]),
      row('Consonants 2', [['ट','ta'],['ठ','tha'],['ड','da'],['ढ','dha'],['ण','na'],['त','ta'],['थ','tha'],['द','da'],['ध','dha'],['न','na']]),
      row('Consonants 3', [['प','pa'],['फ','pha'],['ब','ba'],['भ','bha'],['म','ma'],['य','ya'],['र','ra'],['ल','la'],['व','va'],['श','sha'],['ष','sha'],['स','sa'],['ह','ha']]),
      row('Numbers', [['०','0'],['१','1'],['२','2'],['३','3'],['४','4'],['५','5'],['६','6'],['७','7'],['८','8'],['९','9']]),
    ],
  },

  georgian: {
    id: 'georgian', name: 'Georgian', nativeName: 'ქართული დამწერლობა', kind: 'Alphabet', direction: 'ltr',
    summary: 'Thirty-three letters with no capitals at all, and a near-perfect one-sound-per-letter fit.',
    learnFirst: 'There are no capital letters, and spelling is entirely phonetic.',
    rows: [
      row('A to M', [['ა','a'],['ბ','b'],['გ','g'],['დ','d'],['ე','e'],['ვ','v'],['ზ','z'],['თ','t'],['ი','i'],['კ','k'],['ლ','l'],['მ','m']]),
      row('N to Sh', [['ნ','n'],['ო','o'],['პ','p'],['ჟ','zh'],['რ','r'],['ს','s'],['ტ','t'],['უ','u'],['ფ','p'],['ქ','k'],['ღ','gh'],['ყ','q'],['შ','sh']]),
      row('Ch to H', [['ჩ','ch'],['ც','ts'],['ძ','dz'],['წ','ts'],['ჭ','ch'],['ხ','kh'],['ჯ','j'],['ჰ','h']]),
    ],
  },

  armenian: {
    id: 'armenian', name: 'Armenian', nativeName: 'Հայոց այբուբեն', kind: 'Alphabet', direction: 'ltr',
    summary: 'Created in 405 AD and barely changed since. Thirty-eight letters, each with an upper and lower case.',
    learnFirst: 'The alphabet is its own cultural landmark here, and saying so is a genuine compliment.',
    rows: [
      row('A to L', [['Ա ա','a'],['Բ բ','b'],['Գ գ','g'],['Դ դ','d'],['Ե ե','ye'],['Զ զ','z'],['Է է','e'],['Ը ը','uh'],['Թ թ','t'],['Ժ ժ','zh'],['Ի ի','i'],['Լ լ','l']]),
      row('Kh to Ch', [['Խ խ','kh'],['Ծ ծ','ts'],['Կ կ','k'],['Հ հ','h'],['Ձ ձ','dz'],['Ղ ղ','gh'],['Ճ ճ','ch'],['Մ մ','m'],['Յ յ','y'],['Ն ն','n'],['Շ շ','sh'],['Ո ո','vo'],['Չ չ','ch']]),
      row('P to F', [['Պ պ','p'],['Ջ ջ','j'],['Ռ ռ','rr'],['Ս ս','s'],['Վ վ','v'],['Տ տ','t'],['Ր ր','r'],['Ց ց','ts'],['Ւ ւ','w'],['Փ փ','p'],['Ք ք','k'],['Օ օ','o'],['Ֆ ֆ','f']]),
    ],
  },

  amharic: {
    id: 'amharic', name: 'Ge’ez script', nativeName: 'ግዕዝ', kind: 'Abugida', direction: 'ltr',
    summary: 'Used for Amharic and Tigrinya. Each of the 33 base characters has seven forms, one per vowel, giving 231 in total.',
    learnFirst: 'The base characters below all carry an "ä" sound. Small changes to the shape swap the vowel.',
    rows: [
      row('Base characters', [['ሀ','hä'],['ለ','lä'],['ሐ','hä'],['መ','mä'],['ሠ','sä'],['ረ','rä'],['ሰ','sä'],['ሸ','shä'],['ቀ','qä'],['በ','bä'],['ተ','tä'],['ቸ','chä'],['ኀ','hä'],['ነ','nä'],['ኘ','nyä'],['አ','ä'],['ከ','kä']]),
      row('Continued', [['ኸ','khä'],['ወ','wä'],['ዐ','ä'],['ዘ','zä'],['ዠ','zhä'],['የ','yä'],['ደ','dä'],['ጀ','jä'],['ገ','gä'],['ጠ','tä'],['ጨ','chä'],['ጰ','pä'],['ጸ','tsä'],['ፀ','tsä'],['ፈ','fä'],['ፐ','pä']]),
    ],
  },

  khmer: {
    id: 'khmer', name: 'Khmer', nativeName: 'អក្សរខ្មែរ', kind: 'Abugida', direction: 'ltr',
    summary: 'The longest alphabet in the world by letter count. Written without spaces between words.',
    learnFirst: 'Consonants come in two series that change the vowel sound that follows them.',
    rows: [
      row('Common consonants', [['ក','k'],['ខ','kh'],['គ','k'],['ង','ng'],['ច','ch'],['ឆ','chh'],['ជ','ch'],['ញ','nh'],['ដ','d'],['ត','t'],['ថ','th'],['ទ','t'],['ន','n'],['ប','b'],['ព','p'],['ម','m'],['យ','y'],['រ','r'],['ល','l'],['វ','v'],['ស','s'],['ហ','h'],['អ','a']]),
    ],
  },

  lao: {
    id: 'lao', name: 'Lao', nativeName: 'ອັກສອນລາວ', kind: 'Abugida', direction: 'ltr',
    summary: 'Closely related to Thai and also tonal, but with fewer letters and more regular spelling.',
    learnFirst: 'Lao is tonal, and like Thai it is written without spaces between words.',
    rows: [
      row('Common consonants', [['ກ','k'],['ຂ','kh'],['ຄ','kh'],['ງ','ng'],['ຈ','j'],['ຊ','s'],['ດ','d'],['ຕ','t'],['ຖ','th'],['ທ','th'],['ນ','n'],['ບ','b'],['ປ','p'],['ຜ','ph'],['ພ','ph'],['ມ','m'],['ຢ','y'],['ຣ','r'],['ລ','l'],['ວ','w'],['ສ','s'],['ຫ','h'],['ອ','silent carrier']]),
    ],
  },

  burmese: {
    id: 'burmese', name: 'Burmese', nativeName: 'မြန်မာအက္ခရာ', kind: 'Abugida', direction: 'ltr',
    summary: 'Round letters, historically because writing on palm leaves would tear if you drew straight lines.',
    learnFirst: 'The circular shapes are a practical inheritance from palm-leaf manuscripts.',
    rows: [
      row('Common consonants', [['က','k'],['ခ','kh'],['ဂ','g'],['င','ng'],['စ','s'],['ဆ','hs'],['ဇ','z'],['ည','ny'],['တ','t'],['ထ','ht'],['ဒ','d'],['န','n'],['ပ','p'],['ဖ','hp'],['ဗ','b'],['မ','m'],['ယ','y'],['ရ','y'],['လ','l'],['ဝ','w'],['သ','th'],['ဟ','h'],['အ','a']]),
    ],
  },

  sinhala: {
    id: 'sinhala', name: 'Sinhala', nativeName: 'සිංහල අක්ෂර මාලාව', kind: 'Abugida', direction: 'ltr',
    summary: 'Famously rounded and looping. Used only in Sri Lanka, alongside Tamil.',
    learnFirst: 'Sri Lanka is officially bilingual, so most signs also appear in Tamil and English.',
    rows: [
      row('Common consonants', [['ක','ka'],['ග','ga'],['ච','cha'],['ජ','ja'],['ට','ta'],['ඩ','da'],['ණ','na'],['ත','tha'],['ද','dha'],['න','na'],['ප','pa'],['බ','ba'],['ම','ma'],['ය','ya'],['ර','ra'],['ල','la'],['ව','wa'],['ස','sa'],['හ','ha']]),
    ],
  },

  tamil: {
    id: 'tamil', name: 'Tamil', nativeName: 'தமிழ் அரிச்சுவடி', kind: 'Abugida', direction: 'ltr',
    summary: 'One of the oldest writing systems still in everyday use, with a strikingly small consonant set.',
    learnFirst: 'Tamil has far fewer consonants than other Indian scripts, which makes the alphabet quick to scan.',
    rows: [
      row('Vowels', [['அ','a'],['ஆ','aa'],['இ','i'],['ஈ','ee'],['உ','u'],['ஊ','oo'],['எ','e'],['ஏ','ae'],['ஐ','ai'],['ஒ','o'],['ஓ','oh'],['ஔ','au']]),
      row('Consonants', [['க','ka'],['ங','nga'],['ச','cha'],['ஞ','nya'],['ட','ta'],['ண','na'],['த','tha'],['ந','na'],['ப','pa'],['ம','ma'],['ய','ya'],['ர','ra'],['ல','la'],['வ','va'],['ழ','zha'],['ள','la'],['ற','ra'],['ன','na']]),
    ],
  },

  bengali: {
    id: 'bengali', name: 'Bengali', nativeName: 'বাংলা লিপি', kind: 'Abugida', direction: 'ltr',
    summary: 'Used for Bengali and Assamese. Like Devanagari it hangs from a top line, with rounder letterforms.',
    learnFirst: 'Each consonant carries a built-in "o" sound rather than "a".',
    rows: [
      row('Vowels', [['অ','o'],['আ','a'],['ই','i'],['ঈ','ee'],['উ','u'],['ঊ','oo'],['এ','e'],['ঐ','oi'],['ও','o'],['ঔ','ou']]),
      row('Consonants', [['ক','ko'],['খ','kho'],['গ','go'],['ঘ','gho'],['চ','cho'],['ছ','chho'],['জ','jo'],['ট','to'],['ড','do'],['ত','to'],['থ','tho'],['দ','do'],['ন','no'],['প','po'],['ফ','pho'],['ব','bo'],['ম','mo'],['য','jo'],['র','ro'],['ল','lo'],['শ','sho'],['স','so'],['হ','ho']]),
    ],
  },

  mongolian_cyr: {
    id: 'mongolian_cyr', name: 'Mongolian Cyrillic', nativeName: 'Монгол кирилл үсэг', kind: 'Alphabet', direction: 'ltr',
    summary: 'Cyrillic plus two extra vowels. The older vertical Mongolian script is still used ceremonially.',
    learnFirst: 'Ө and Ү are the two letters Russian does not have.',
    rows: [
      row('Extra letters', [['Ө ө','like German ö'],['Ү ү','tight ew']]),
      row('Shared with Russian', [['А а','a'],['Б б','b'],['В в','v'],['Г г','g'],['Д д','d'],['Е е','ye'],['Ж ж','zh'],['З з','z'],['И и','ee'],['К к','k'],['Л л','l'],['М м','m'],['Н н','n'],['О о','o'],['П п','p'],['Р р','r'],['С с','s'],['Т т','t'],['У у','oo'],['Ф ф','f'],['Х х','kh'],['Ц ц','ts'],['Ч ч','ch'],['Ш ш','sh'],['Э э','e'],['Ю ю','yu'],['Я я','ya']]),
    ],
  },
};

export const LATIN_BASE_ROW = LATIN_BASE;
