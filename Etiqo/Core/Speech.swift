import AVFoundation
import Foundation
import Observation
#if DEBUG
import OSLog

// Diagnostics go through the unified log rather than print, so they survive a launch we are not
// attached to and can be read back with `log stream --predicate 'subsystem == "com.etiqo.speech"'`.
private let speechLog = Logger(subsystem: "com.etiqo.speech", category: "pronunciation")
#endif

// MARK: - Speaker

/// Pronunciation playback, entirely on device. Nothing is fetched and nothing is recorded.
///
/// The speaker is a singleton rather than an environment object because the app's root view is
/// owned elsewhere. Views read `Speaker.shared` directly, and Observation still tracks the reads.
@MainActor
@Observable
final class Speaker {

    static let shared = Speaker()

    struct Utterance: Equatable {
        let text: String
        let languageCode: String
        let slow: Bool
    }

    /// What is being said right now, so a row can show an active state and a second tap on the
    /// same row can stop it.
    private(set) var playing: Utterance?

    /// Pronunciation has its own switch. `soundEnabled` in ProgressStore is labelled "audio cues
    /// in quizzes" and nothing in the app currently reads it, so folding speech into it would
    /// silently redefine a setting the user may already have turned off for a different reason.
    /// Hearing a word is content, not chrome, and it deserves its own line in Settings.
    var isEnabled: Bool {
        didSet {
            guard isEnabled != oldValue else { return }
            if !isEnabled { stop() }
            settings.write(isEnabled)
        }
    }

    // None of the machinery below is worth observing, and the delegate must not be rewritten into
    // a computed property by the macro.
    @ObservationIgnored private let synth = AVSpeechSynthesizer()
    @ObservationIgnored private let settings = PronunciationSetting()
    @ObservationIgnored private var forwarder: SynthForwarder?
    @ObservationIgnored private var current: AVSpeechUtterance?
    @ObservationIgnored private var sessionActive = false
    @ObservationIgnored private var idleTimer: DispatchWorkItem?

    private init() {
        isEnabled = settings.read()
        // AVSpeechSynthesizer holds its delegate weakly, so we keep the forwarder alive here.
        let forwarder = SynthForwarder(owner: self)
        self.forwarder = forwarder
        synth.delegate = forwarder
        #if DEBUG
        Self.auditVoices()
        #endif
    }

    // MARK: Speaking

    /// Says `text` in `languageCode`. The code must be one the device actually has, which is what
    /// `Speech.code(...)` hands back. If it is not, nothing happens: we never substitute a voice
    /// from another language.
    func speak(_ text: String, languageCode: String, slow: Bool = false) {
        guard isEnabled else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let voice = VoiceCatalog.voice(for: languageCode) else { return }

        // Utterances queue rather than replace, so a second tap without this would play both.
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }

        activateSession()

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = voice
        utterance.rate = slow ? AVSpeechUtteranceDefaultSpeechRate * 0.55 : AVSpeechUtteranceDefaultSpeechRate
        // A beat of silence before and after so the first syllable is not clipped by the session
        // ramping up, which is audible on a phrase you are trying to copy.
        utterance.preUtteranceDelay = 0.05
        utterance.postUtteranceDelay = 0.05

        current = utterance
        playing = Utterance(text: trimmed, languageCode: voice.language, slow: slow)
        synth.speak(utterance)
    }

    func stop() {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        current = nil
        playing = nil
        scheduleDeactivation()
    }

    /// True when this exact text is the thing currently being said.
    func isSpeaking(_ text: String, languageCode: String, slow: Bool) -> Bool {
        guard let playing else { return false }
        return playing.slow == slow
            && playing.languageCode == languageCode
            && playing.text == text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Audio session
    //
    // .playback so pronunciation still plays with the ring switch flipped, which is where a phone
    // lives on a plane or in a restaurant. .duckOthers plus .mixWithOthers means we dip someone's
    // podcast for two seconds instead of stopping it. Mode stays .default on purpose: .spokenAudio
    // tells the system this is long-form speech, and other spoken audio gets paused rather than
    // ducked, which is not the deal we want for a single word.

    private func activateSession() {
        idleTimer?.cancel()
        idleTimer = nil
        guard !sessionActive else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.duckOthers, .mixWithOthers])
            try session.setActive(true)
            sessionActive = true
        } catch {
            // Speech usually still plays on the default session. Never worth an alert.
            #if DEBUG
            speechLog.notice("audio session activation failed: \(error.localizedDescription, privacy: .public)")
            #endif
        }
    }

    /// Deactivating the instant a word ends would pump the other app's volume up and down on every
    /// row of a word list, so we wait to see whether another tap is coming.
    private func scheduleDeactivation() {
        idleTimer?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.sessionActive, !self.synth.isSpeaking else { return }
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            self.sessionActive = false
        }
        idleTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    // MARK: Synthesiser callbacks

    fileprivate func didStart(_ utterance: AVSpeechUtterance) {
        #if DEBUG
        speechLog.notice("started \(utterance.voice?.language ?? "?", privacy: .public) rate \(utterance.rate, privacy: .public): \(utterance.speechString, privacy: .public)")
        #endif
    }

    fileprivate func didEnd(_ utterance: AVSpeechUtterance) {
        // A late callback from an utterance we already replaced must not clear the new one.
        guard utterance === current else { return }
        current = nil
        playing = nil
        scheduleDeactivation()
    }
}

// MARK: - Delegate forwarding
//
// Kept off the Speaker so the @Observable class does not have to be an NSObject.

private final class SynthForwarder: NSObject, AVSpeechSynthesizerDelegate {
    private weak var owner: Speaker?
    init(owner: Speaker) { self.owner = owner }

    // AVSpeechSynthesizer does not promise which thread these arrive on, so everything hops to the
    // main actor rather than assuming.
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let owner = self.owner
        Task { @MainActor in owner?.didStart(utterance) }
    }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let owner = self.owner
        Task { @MainActor in owner?.didEnd(utterance) }
    }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let owner = self.owner
        Task { @MainActor in owner?.didEnd(utterance) }
    }
}

// MARK: - The setting
//
// One Bool, stored the way the rest of Etiqo stores state: a small JSON file in the app's own
// container. The privacy manifest states in writing that the app does not use UserDefaults, so
// reaching for @AppStorage would quietly make that claim false.

private struct PronunciationSetting {
    private struct Payload: Codable { var pronunciationEnabled: Bool }

    private let url: URL

    init(filename: String = "etiqo-audio.json") {
        let dir = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                appropriateFor: nil, create: true)) ?? URL.documentsDirectory
        url = dir.appendingPathComponent(filename)
    }

    func read() -> Bool {
        guard let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return true }
        return payload.pronunciationEnabled
    }

    func write(_ enabled: Bool) {
        guard let data = try? JSONEncoder().encode(Payload(pronunciationEnabled: enabled)) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func erase() {
        try? FileManager.default.removeItem(at: url)
    }
}

extension Speaker {
    /// Called by "Delete all my data". Stops anything mid-sentence, drops the file and returns the
    /// switch to its shipped default rather than to whatever the user last chose.
    func forgetPreference() {
        stop()
        // The setter writes the file, so the erase comes last: a wiped app should have no file at
        // all, not a file that happens to say true.
        isEnabled = true
        settings.erase()
    }
}

// MARK: - What can be spoken

@MainActor
enum Speech {

    /// The verified voice code for a language, or nil when this device cannot say it honestly.
    /// The code that comes back is the installed voice's own code, so ar-SA answers as ar-001.
    static func code(slug: String, country: String? = nil) -> String? {
        guard let requested = VoiceMap.code(for: slug, country: country) else { return nil }
        return VoiceCatalog.voice(for: requested)?.language
    }

    /// The voice code for a country's phrase list as a whole, used for section level copy.
    static func code(for country: Country, content: ContentStore) -> String? {
        guard let slug = PhraseLanguage.slug(for: country, content: content) else { return nil }
        return code(slug: slug, country: country.id)
    }

    /// The voice code for one phrase. A phrase the bundled lexicons can positively identify speaks
    /// in its own language, even when that differs from the rest of the list: Singapore's "谢谢" is
    /// Mandarin sitting between two Malay phrases. Identification wins outright, so a phrase we know
    /// to be Quechua stays silent rather than being read by Peru's Spanish voice.
    static func code(for country: Country, text: String, content: ContentStore) -> String? {
        if let identified = PhraseLanguage.slug(for: text, in: country, content: content) {
            return code(slug: identified, country: country.id)
        }
        return code(for: country, content: content)
    }

    /// Whether to offer a speaker for this particular string. The code is resolved per screen, but
    /// the text is checked per row, because a country's phrase list is not always one language.
    static func canSpeak(_ text: String, in code: String?) -> Bool {
        guard Speaker.shared.isEnabled, let code, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return false }
        return TextScript.isReadable(text, by: code)
    }

    /// The display name of the language a country's phrases are written in, whether or not iOS can
    /// speak it. `languageName(_:)` cannot answer this, because it takes a voice code and the whole
    /// point here is the case where there is no voice.
    ///
    /// Exists so a screen with no speakers can say WHICH language iOS has no voice for. A tester
    /// reported "some of the places don't have the spoken translation", which is the absence being
    /// read as a missing feature rather than a platform limit. Roughly 79 of the 119 languages are
    /// in this state and no amount of work here will change that, so the fix is to name it.
    static func phraseLanguageName(for country: Country, content: ContentStore) -> String? {
        guard let slug = PhraseLanguage.slug(for: country, content: content) else { return nil }
        return content.lexicon(slug)?.language
    }

    /// "Japanese", "Brazilian Portuguese" and so on, for accessibility labels.
    static func languageName(_ code: String) -> String? {
        Locale.current.localizedString(forIdentifier: code)
            ?? Locale.current.localizedString(forLanguageCode: VoiceCatalog.primarySubtag(of: code))
    }
}

// MARK: - Which language is a country's phrase list actually in
//
// The content has no per-phrase language tag, and for a multilingual country the phrase list is
// not always the first language listed: South Africa's phrases are Zulu, New Zealand's are Māori,
// Canada's are French. Reading those aloud in English would be exactly the mistake this feature
// exists to avoid.
//
// So we let the data vote. Every phrase that matches a word in one of the country's own bundled
// lexicons identifies itself, and those votes decide the language of the phrases we cannot place.
// Countries whose phrases turn out to be in a language with no voice go silent, which is the right
// answer rather than a disappointing one.

@MainActor
enum PhraseLanguage {

    /// countryId to normalised word to language slug. Built once per country, on demand.
    private static var indexes: [String: [String: String]] = [:]
    /// countryId to single token to language slug, for phrases no whole lexicon entry matches.
    private static var tokenIndexes: [String: [String: String]] = [:]
    private static var dominant: [String: String?] = [:]

    /// The language most of a country's phrases are written in.
    static func slug(for country: Country, content: ContentStore) -> String? {
        if let hit = dominant[country.id] { return hit }
        let answer = computeDominant(for: country, content: content)
        dominant[country.id] = answer
        return answer
    }

    /// The language of one phrase, but only when a bundled lexicon proves it. nil means "we cannot
    /// tell", which is different from "no voice" and is why this returns an optional slug rather
    /// than a decision.
    static func slug(for text: String, in country: Country, content: ContentStore) -> String? {
        let index = wordIndex(for: country, content: content)
        guard !index.isEmpty else { return nil }
        if let hit = index[normalise(text)] { return hit }
        // "Goedendag / Bonjour" is one phrase in two languages. The first half decides, here and
        // in the token vote below: counting the whole string would hand that phrase to French on
        // the strength of a word the user is not being shown first.
        let head = text.split(separator: "/").first.map(String.init) ?? text
        if let hit = index[normalise(head)] { return hit }
        return tokenVote(head, in: country, content: content)
    }

    /// Last resort for a phrase no lexicon entry matches whole. Canada's list is seven French
    /// phrases and "A double-double, please", and the Unicode guard cannot separate them because
    /// both are Latin. Individual words can: "please" is in the English fifty and nothing in the
    /// French fifty is. A single language has to win outright, so "Goedendag / Bonjour", which
    /// scores one apiece, stays unclaimed rather than being guessed at.
    private static func tokenVote(_ text: String, in country: Country, content: ContentStore) -> String? {
        let index = tokenIndex(for: country, content: content)
        guard !index.isEmpty else { return nil }

        var votes: [String: Int] = [:]
        var counted: Set<String> = []
        for token in normalise(text).split(separator: " ") {
            let key = String(token)
            guard key.count >= 3, !counted.contains(key), let slug = index[key] else { continue }
            counted.insert(key)
            votes[slug, default: 0] += 1
        }

        let ranked = votes.sorted { $0.value > $1.value }
        guard let best = ranked.first else { return nil }
        if ranked.count > 1, ranked[1].value == best.value { return nil }
        return best.key
    }

    /// A token claimed by more than one of the country's languages is claimed by none of them:
    /// a word both lexicons share proves nothing about which language the phrase is in.
    private static func tokenIndex(for country: Country, content: ContentStore) -> [String: String] {
        if let hit = tokenIndexes[country.id] { return hit }
        var owners: [String: Set<String>] = [:]
        for ref in country.languageList.map(\.code) {
            guard let lexicon = content.lexicon(ref) else { continue }
            for word in lexicon.words {
                for token in normalise(word.native).split(separator: " ") where token.count >= 3 {
                    owners[String(token), default: []].insert(ref)
                }
            }
        }
        let index = owners.compactMapValues { $0.count == 1 ? $0.first : nil }
        tokenIndexes[country.id] = index
        return index
    }

    private static func wordIndex(for country: Country, content: ContentStore) -> [String: String] {
        if let hit = indexes[country.id] { return hit }
        var index: [String: String] = [:]
        // Refs in order, first one to claim a word keeps it. "Uxolo" is both Zulu and Xhosa.
        for ref in country.languageList.map(\.code) {
            guard let lexicon = content.lexicon(ref) else { continue }
            for word in lexicon.words {
                let key = normalise(word.native)
                if index[key] == nil { index[key] = ref }
            }
        }
        indexes[country.id] = index
        return index
    }

    private static func computeDominant(for country: Country, content: ContentStore) -> String? {
        let refs = country.languageList.map(\.code)
        guard let first = refs.first else { return nil }
        guard refs.count > 1 else { return first }

        var votes: [String: Int] = [:]
        for phrase in country.phrases {
            guard let identified = slug(for: phrase.native, in: country, content: content) else { continue }
            votes[identified, default: 0] += 1
        }
        // Ties go to the country's first listed language, which is also the fallback when no phrase
        // matched anything.
        return votes.max { a, b in
            a.value != b.value ? a.value < b.value
                : (refs.firstIndex(of: a.key) ?? 0) > (refs.firstIndex(of: b.key) ?? 0)
        }?.key ?? first
    }

    private static func normalise(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .unicodeScalars
            .map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
            .reduce(into: "") { $0.append($1) }
            .split(separator: " ")
            .joined(separator: " ")
    }
}

// MARK: - Debug audit

#if DEBUG
extension Speaker {
    /// Prints, once per launch, exactly which of the 119 lexicon languages this device can speak.
    /// The count in the release notes comes from this, not from guessing at Apple's voice list.
    static func auditVoices() {
        // 119 is the number of keys in lexicons.json. Every one is either mapped or deliberately
        // silent, and this catches a language being added to the bundle without a decision here.
        assert(VoiceMap.preferred.count + VoiceMap.deliberatelySilent.count == 119,
               "Every lexicon language needs either a voice code or a place in deliberatelySilent")

        var spoken: [String] = []
        var silent: [String] = []
        for (slug, requested) in VoiceMap.preferred.sorted(by: { $0.key < $1.key }) {
            if let voice = VoiceCatalog.voice(for: requested) {
                spoken.append("\(slug) [\(requested)] -> \(voice.language) \(voice.name)")
            } else {
                silent.append("\(slug) [\(requested)]")
            }
        }
        speechLog.notice("\(spoken.count, privacy: .public) of 119 lexicon languages have a verified voice on this device")
        for line in spoken { speechLog.notice("  speaks \(line, privacy: .public)") }
        speechLog.notice("\(silent.count, privacy: .public) mapped languages have no voice installed: \(silent.joined(separator: ", "), privacy: .public)")
        speechLog.notice("\(VoiceMap.deliberatelySilent.count, privacy: .public) left silent by choice: \(VoiceMap.deliberatelySilent.sorted().joined(separator: ", "), privacy: .public)")
        speechLog.notice("device voice codes: \(VoiceCatalog.installedCodes.sorted().joined(separator: " "), privacy: .public)")
    }
}
#endif
