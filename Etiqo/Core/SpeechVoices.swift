import AVFoundation
import Foundation

// MARK: - Slug to BCP-47
//
// Etiqo's lexicons are keyed by slugs like "japanese", "fiji-hindi" and "norwegian-bokmal".
// AVSpeechSynthesis wants BCP-47. This table is the bridge, and it follows one rule:
// verified voice or nothing.
//
// An entry here is a request, never a promise. Nothing is ever spoken unless a matching voice is
// actually installed, checked against AVSpeechSynthesisVoice.speechVoices(). We never let
// AVSpeechSynthesisVoice(language:) decide, because its matching is loose enough to be dangerous:
// on iOS 26 a request for Kazakh (kk-KZ) comes back with a Russian voice, and a Russian voice
// reading Kazakh is worse than silence. Languages with no voice of their own show no speaker at
// all, which leaves those screens exactly as they were.
//
// Roughly 40 of the 119 languages have a voice today. When Apple ships more, the ones already
// mapped here light up on their own.

enum VoiceMap {

    /// The code we would like for each lexicon slug. Absence means no audio.
    static let preferred: [String: String] = [
        "afrikaans": "af-ZA",
        "albanian": "sq-AL",
        "amharic": "am-ET",
        // Etiqo's Arabic is Modern Standard, which is what Apple's Arabic voice speaks. Regional
        // spoken dialects differ a lot, so the audio is the formal register, not the street one.
        "arabic": "ar-SA",
        "armenian": "hy-AM",
        // Austria and Bavaria write standard German even when they speak dialect, so the German
        // voice reads these entries correctly. There is no de-AT voice.
        "austro-bavarian-german": "de-AT",
        "aymara": "ay-BO",
        "azerbaijani": "az-AZ",
        "belarusian": "be-BY",
        "bengali": "bn-IN",
        // Bosnian, Croatian and Montenegrin are one spoken language in three names, all written
        // here in Latin letters. Croatian is the only voice of the three, and it reads all of them.
        "bosnian": "hr-HR",
        "bulgarian": "bg-BG",
        "burmese": "my-MM",
        "catalan": "ca-ES",
        "chewa": "ny-MW",
        // Mandarin, mainland pronunciation. Taiwan and Hong Kong are handled in `byCountry`.
        "chinese": "zh-CN",
        "croatian": "hr-HR",
        "czech": "cs-CZ",
        "danish": "da-DK",
        "dari": "fa-AF",
        "dutch": "nl-NL",
        "dzongkha": "dz-BT",
        "english": "en-US",
        "estonian": "et-EE",
        "fijian": "fj-FJ",
        "filipino": "fil-PH",
        "finnish": "fi-FI",
        "french": "fr-FR",
        "georgian": "ka-GE",
        "german": "de-DE",
        "greek": "el-GR",
        "guarani": "gn-PY",
        "hebrew": "he-IL",
        "hindi": "hi-IN",
        "hungarian": "hu-HU",
        "icelandic": "is-IS",
        "indonesian": "id-ID",
        "irish": "ga-IE",
        "italian": "it-IT",
        "japanese": "ja-JP",
        // Requesting kk-KZ from AVSpeechSynthesisVoice(language:) returns a Russian voice. The
        // verified lookup in VoiceCatalog is what stops that reaching a traveller's ears.
        "kazakh": "kk-KZ",
        "khmer": "km-KH",
        "kinyarwanda": "rw-RW",
        "kirundi": "rn-BI",
        "korean": "ko-KR",
        "kyrgyz": "ky-KG",
        "lao": "lo-LA",
        "latvian": "lv-LV",
        "lingala": "ln-CD",
        "lithuanian": "lt-LT",
        "luxembourgish": "lb-LU",
        "macedonian": "mk-MK",
        "malagasy": "mg-MG",
        "malay": "ms-MY",
        "maldivian": "dv-MV",
        "maltese": "mt-MT",
        "maori": "mi-NZ",
        // Moldovan is Romanian, and Moldova's own voice does not exist, so Romanian it is.
        "moldavian": "ro-RO",
        "mongolian": "mn-MN",
        "montenegrin": "hr-HR",
        "nepali": "ne-NP",
        "norwegian-bokmal": "nb-NO",
        // Nynorsk is a written standard, not a separate spoken language. Norway's only voice is
        // the Bokmål one and it reads Nynorsk spelling correctly.
        "norwegian-nynorsk": "nb-NO",
        "pashto": "ps-AF",
        "persian-farsi": "fa-IR",
        "polish": "pl-PL",
        // European Portuguese is the default because most of the lusophone world outside Brazil
        // is taught it. Brazil is switched to pt-BR in `byCountry`.
        "portuguese": "pt-PT",
        "quechua": "qu-PE",
        "romanian": "ro-RO",
        "russian": "ru-RU",
        "sami": "se-NO",
        "samoan": "sm-WS",
        "serbian": "sr-RS",
        "sinhala": "si-LK",
        "slovak": "sk-SK",
        "slovene": "sl-SI",
        "somali": "so-SO",
        "sorani": "ckb-IQ",
        "sotho": "st-LS",
        // Castilian by default, Latin American Spanish for the Americas. See `byCountry`.
        "spanish": "es-ES",
        "swahili": "sw-KE",
        "swazi": "ss-SZ",
        "swedish": "sv-SE",
        // No Swiss German voice exists. Standard German reads the dialect spellings close enough
        // to be useful, and it is what a traveller hears on Swiss radio and station announcements.
        "swiss-german": "de-CH",
        "tajik": "tg-TJ",
        "tamil": "ta-IN",
        "thai": "th-TH",
        "tigrinya": "ti-ER",
        "tongan": "to-TO",
        "tswana": "tn-BW",
        "turkish": "tr-TR",
        "turkmen": "tk-TM",
        "ukrainian": "uk-UA",
        "urdu": "ur-PK",
        "uzbek": "uz-UZ",
        "vietnamese": "vi-VN",
        "xhosa": "xh-ZA",
        "zulu": "zu-ZA",
    ]

    /// Languages we will not speak even though a voice is a tempting near miss. Recorded here so
    /// the omission reads as a decision rather than an oversight.
    static let deliberatelySilent: Set<String> = [
        // English and French lexified creoles. The nearest voice would read them as English or
        // French and teach a traveller the wrong sounds, which is the thing we are trying to avoid.
        "belizean-creole", "bislama", "jamaican-patois", "mauritian-creole", "seychellois-creole",
        "tok-pisin", "upper-guinea-creole", "haitian-creole",
        // Etiqo writes Fiji Hindi in Latin letters, and the Hindi voice only reads Devanagari.
        "fiji-hindi",
        // Written in Tifinagh, Latin and Arabic depending on where you are. No voice fits.
        "berber",
        // Liturgical, and the only nearby voice would be an Italian one guessing.
        "latin",
        // Small Pacific and African languages with no voice on any Apple platform. Listed so a
        // future reader knows we looked rather than forgot.
        "chibarwe", "comorian", "gilbertese", "kikongo", "marshallese", "nauru", "palauan",
        "sango", "tetum", "tuvaluan",
    ]

    /// Where a language has more than one voice, the one a traveller in that country would
    /// actually hear. Anything not listed uses the default above.
    static let byCountry: [String: [String: String]] = [
        "english": [
            "gb": "en-GB", "ie": "en-IE",
            // No en-NZ voice exists, and Australian is far closer than American.
            "au": "en-AU", "nz": "en-AU",
            "in": "en-IN", "pk": "en-IN", "bd": "en-IN", "lk": "en-IN", "np": "en-IN",
            "za": "en-ZA", "bw": "en-ZA", "ls": "en-ZA", "na": "en-ZA", "sz": "en-ZA", "zw": "en-ZA",
            // Places where the English people speak, and are taught, is the British variety.
            "sg": "en-GB", "my": "en-GB", "hk": "en-GB", "mt": "en-GB", "cy": "en-GB",
            "ke": "en-GB", "ng": "en-GB", "gh": "en-GB", "ug": "en-GB", "tz": "en-GB",
        ],
        // The two Spanish voices are Castilian and Mexican. Mexican is the better ear for all of
        // Latin America, seseo included, than Madrid Spanish would be.
        "spanish": Dictionary(uniqueKeysWithValues: [
            "mx", "gt", "sv", "hn", "ni", "cr", "pa", "cu", "do", "co",
            "ve", "ec", "pe", "bo", "py", "uy", "ar", "cl",
        ].map { ($0, "es-MX") }),
        "portuguese": ["br": "pt-BR"],
        "french": ["ca": "fr-CA"],
        "dutch": ["be": "nl-BE"],
        // Cantonese is what you hear on the street in Hong Kong and Macau, and the yue voice reads
        // the same characters. Taiwan gets the Taiwanese Mandarin voice.
        "chinese": ["tw": "zh-TW", "hk": "yue-HK", "mo": "yue-HK"],
    ]

    /// The code to request for a language, optionally in a specific country.
    static func code(for slug: String, country: String? = nil) -> String? {
        guard !deliberatelySilent.contains(slug) else { return nil }
        if let country, let regional = byCountry[slug]?[country] { return regional }
        return preferred[slug]
    }
}

// MARK: - Verified voices

/// The device's installed voices, indexed once. `speechVoices()` walks every voice asset on the
/// system, so calling it per row while scrolling would be a real cost.
@MainActor
enum VoiceCatalog {

    private static var byPrimary: [String: [AVSpeechSynthesisVoice]] = [:]
    private static var loaded = false
    private static var cache: [String: AVSpeechSynthesisVoice?] = [:]

    private static func load() {
        guard !loaded else { return }
        loaded = true
        let usable = AVSpeechSynthesisVoice.speechVoices().filter { voice in
            // Novelty voices (Bells, Bubbles, Good News) are in the en-US list and sing rather than
            // speak. Personal Voice is the user's own recorded voice and is not a language at all.
            !voice.voiceTraits.contains(.isNoveltyVoice) && !voice.voiceTraits.contains(.isPersonalVoice)
        }
        byPrimary = Dictionary(grouping: usable) { primarySubtag(of: $0.language) }
    }

    /// Not isolated: the script guard needs this and has no business hopping actors for a substring.
    nonisolated static func primarySubtag(of code: String) -> String {
        code.split(separator: "-").first.map { $0.lowercased() } ?? code.lowercased()
    }

    /// The installed voice for a code, or nil. Falls back only within the same language: a request
    /// for pt-PT may answer with pt-BR, but never with English.
    static func voice(for code: String) -> AVSpeechSynthesisVoice? {
        load()
        if let hit = cache[code] { return hit }
        let pool = byPrimary[primarySubtag(of: code)] ?? []
        let exact = pool.filter { $0.language.caseInsensitiveCompare(code) == .orderedSame }
        let candidates = exact.isEmpty ? pool : exact
        // Enhanced and premium voices are downloads the user has already chosen to make, so prefer
        // them. Sorting the rest keeps the pick stable between launches.
        let best = candidates.sorted { a, b in
            if a.quality.rank != b.quality.rank { return a.quality.rank > b.quality.rank }
            if a.language != b.language { return a.language < b.language }
            return a.name < b.name
        }.first
        cache[code] = best
        return best
    }

    /// Every language code the device can actually speak, used by the debug audit.
    static var installedCodes: Set<String> {
        load()
        return Set(byPrimary.values.flatMap { $0 }.map(\.language))
    }
}

private extension AVSpeechSynthesisVoiceQuality {
    var rank: Int {
        switch self {
        case .premium:  return 3
        case .enhanced: return 2
        default:        return 1
        }
    }
}

// MARK: - Script guard
//
// A voice can only read the writing system it was trained on. Singapore's phrase list mixes Malay,
// Mandarin and Tamil in one array, so without this a Malay voice would be handed 谢谢 and produce
// nonsense. Cheap insurance, and it costs one pass over a short string.

enum TextScript {
    case latin, cyrillic, greek, arabic, hebrew, armenian, georgian, thaana, ethiopic
    case devanagari, bengali, tamil, telugu, kannada, sinhala
    case thai, lao, khmer, myanmar, tibetan
    case han, kana, hangul
    case unknown

    static func dominant(of text: String) -> TextScript {
        var tally: [TextScript: Int] = [:]
        for scalar in text.unicodeScalars {
            let script = classify(scalar.value)
            guard script != .unknown else { continue }
            tally[script, default: 0] += 1
        }
        return tally.max { $0.value < $1.value }?.key ?? .unknown
    }

    private static func classify(_ v: UInt32) -> TextScript {
        switch v {
        case 0x41...0x5A, 0x61...0x7A, 0xC0...0x24F, 0x1E00...0x1EFF: return .latin
        case 0x370...0x3FF, 0x1F00...0x1FFF:                          return .greek
        case 0x400...0x52F:                                           return .cyrillic
        case 0x530...0x58F:                                           return .armenian
        case 0x590...0x5FF:                                           return .hebrew
        case 0x600...0x6FF, 0x750...0x77F, 0x8A0...0x8FF,
             0xFB50...0xFDFF, 0xFE70...0xFEFF:                        return .arabic
        case 0x780...0x7BF:                                           return .thaana
        case 0x900...0x97F:                                           return .devanagari
        case 0x980...0x9FF:                                           return .bengali
        case 0xB80...0xBFF:                                           return .tamil
        case 0xC00...0xC7F:                                           return .telugu
        case 0xC80...0xCFF:                                           return .kannada
        case 0xD80...0xDFF:                                           return .sinhala
        case 0xE00...0xE7F:                                           return .thai
        case 0xE80...0xEFF:                                           return .lao
        case 0xF00...0xFFF:                                           return .tibetan
        case 0x1000...0x109F:                                         return .myanmar
        case 0x10A0...0x10FF:                                         return .georgian
        case 0x1200...0x137F:                                         return .ethiopic
        case 0x1780...0x17FF:                                         return .khmer
        case 0x1100...0x11FF, 0x3130...0x318F, 0xAC00...0xD7AF:       return .hangul
        case 0x3040...0x30FF, 0x31F0...0x31FF:                        return .kana
        case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF:       return .han
        default:                                                      return .unknown
        }
    }

    /// The scripts each language is written in. Anything unlisted is assumed Latin.
    private static let expected: [String: Set<TextScript>] = [
        "ar": [.arabic], "fa": [.arabic], "ur": [.arabic], "ps": [.arabic], "ckb": [.arabic],
        "ru": [.cyrillic], "uk": [.cyrillic], "bg": [.cyrillic], "sr": [.cyrillic],
        "mk": [.cyrillic], "be": [.cyrillic], "kk": [.cyrillic], "ky": [.cyrillic],
        "mn": [.cyrillic], "tg": [.cyrillic],
        "el": [.greek], "he": [.hebrew], "hy": [.armenian], "ka": [.georgian], "dv": [.thaana],
        "am": [.ethiopic], "ti": [.ethiopic],
        "hi": [.devanagari], "ne": [.devanagari], "mr": [.devanagari],
        "bn": [.bengali], "ta": [.tamil], "te": [.telugu], "kn": [.kannada], "si": [.sinhala],
        "th": [.thai], "lo": [.lao], "km": [.khmer], "my": [.myanmar],
        "bo": [.tibetan], "dz": [.tibetan],
        "ko": [.hangul, .han], "ja": [.kana, .han], "zh": [.han], "yue": [.han],
    ]

    /// True when a voice for this language can be expected to make sense of this text.
    static func isReadable(_ text: String, by languageCode: String) -> Bool {
        let script = dominant(of: text)
        // Digits and punctuation only. Nothing to get wrong.
        guard script != .unknown else { return true }
        let allowed = expected[VoiceCatalog.primarySubtag(of: languageCode)] ?? [.latin]
        return allowed.contains(script)
    }
}
