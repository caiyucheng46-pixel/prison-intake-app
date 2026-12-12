import Foundation
import AVFoundation
import Combine

/// Speaks instructions live and produces audio files that are mixed into the
/// recorded video, so the guidance is audible on playback even offline.
/// Offline synthesis uses AVSpeechSynthesizer.write(_:toBufferCallback:),
/// capturing PCM buffers into a WAV file via AVAudioFile.
final class GuidanceManager: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {

    static let shared = GuidanceManager()
    private let liveSynthesizer = AVSpeechSynthesizer()
    private let storage = StorageManager.shared

    @Published var isSpeaking = false
    @Published var lastSpoken = ""

    private var voiceIdentifier: String?

    override init() {
        super.init()
        voiceIdentifier = UserDefaults.standard.string(forKey: "guidance.voice")
        liveSynthesizer.delegate = self
        configureAudioSession()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
        try? session.setActive(true)
    }

    func setVoice(_ identifier: String?) {
        voiceIdentifier = identifier
        UserDefaults.standard.set(identifier, forKey: "guidance.voice")
    }

    func currentVoiceIdentifier() -> String? {
        voiceIdentifier ?? UserDefaults.standard.string(forKey: "guidance.voice")
    }

    /// All installed Chinese voices. iOS ships several (Tingting / Ting-Ting /
    /// Mei-Jia / Sin-ji ...) and enhanced voices may need downloading in
    /// Settings; this list reflects what is actually available on-device.
    func availableVoices() -> [(identifier: String, name: String, quality: String)] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("zh") }
            .map { (identifier: $0.identifier, name: $0.name, quality: voiceQuality($0.quality)) }
            .sorted { $0.name < $1.name }
    }

    private func voiceQuality(_ q: AVSpeechSynthesisVoiceQuality) -> String {
        switch q {
        case .enhanced: return "增强"
        case .premium: return "高品质"
        default: return "标准"
        }
    }

    private func makeUtterance(_ text: String) -> AVSpeechUtterance {
        let u = AVSpeechUtterance(string: text)
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        u.pitchMultiplier = 1.0
        u.volume = 1.0
        u.postUtteranceDelay = 0.35
        if let id = currentVoiceIdentifier(), let v = AVSpeechSynthesisVoice(identifier: id) {
            u.voice = v
        } else {
            u.voice = AVSpeechSynthesisVoice(language: "zh-CN") ?? AVSpeechSynthesisVoice(language: "zh")
        }
        return u
    }

    // MARK: - Live speech

    func speak(_ text: String) {
        guard !text.isEmpty else { return }
        pendingScript = []
        sequenceToken += 1
        currentToken = sequenceToken
        lastSpoken = text
        isSpeaking = true
        let u = makeUtterance(text)
        currentUtterance = u
        liveSynthesizer.speak(u)
    }

    func stop() {
        sequenceToken += 1
        currentToken = 0
        pendingScript = []
        currentUtterance = nil
        liveSynthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    /// Speaks a script serially using the speech engine's own delegate, so a
    /// later `speak()` or `stop()` cannot leave half-sentences hanging. Each
    /// new sequence invalidates the previous one via `sequenceToken`.
    private var sequenceToken = 0
    func speakSequence(_ lines: [String], interval: TimeInterval = 0.4) {
        let token = sequenceToken + 1
        sequenceToken = token
        liveSynthesizer.stopSpeaking(at: .immediate)
        let script = lines.filter { !$0.isEmpty }
        guard !script.isEmpty else { return }
        isSpeaking = true
        pendingScript = script
        pendingIndex = 0
        currentToken = token
        speakPending(interval: interval)
    }

    /// Speak the current pending line and remember which utterance belongs to
    /// this sequence. Delegate callbacks from older utterances are ignored.
    private func speakPending(interval: TimeInterval = 0.4) {
        guard pendingIndex < pendingScript.count else { return }
        let u = makeUtterance(pendingScript[pendingIndex])
        u.postUtteranceDelay = interval
        currentUtterance = u
        liveSynthesizer.speak(u)
    }

    private var pendingScript: [String] = []
    private var pendingIndex = 0
    private var currentUtterance: AVSpeechUtterance?
    private var currentToken = 0

    // MARK: - Speech delegate (sequence progression)
    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        // Ignore callbacks for utterances from a superseded sequence.
        guard utterance === currentUtterance, currentToken == sequenceToken else { return }
        currentUtterance = nil
        guard pendingIndex < pendingScript.count else {
            isSpeaking = false
            return
        }
        pendingIndex += 1
        guard pendingIndex < pendingScript.count else {
            pendingScript = []
            isSpeaking = false
            return
        }
        speakPending()
    }

    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        guard utterance === currentUtterance, currentToken == sequenceToken else { return }
        currentUtterance = nil
        if pendingScript.isEmpty { isSpeaking = false }
    }
    // MARK: - Offline synthesis into a file

    /// Writes each guidance line into a WAV audio file using the system speech
    /// engine, then merges them into one track. The result is a temporary
    /// plaintext file used only during video composition and wiped afterwards.
    func synthesizeToFile(lines: [String], name: String) async -> URL? {
        var segments: [URL] = []
        for (i, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let url = storage.tempURL(for: "tts-\(name)-\(i)-\(UUID().uuidString).wav")
            if await SpeechFileWriter.write(makeUtterance(trimmed), to: url) { segments.append(url) }
        }
        guard !segments.isEmpty else { return nil }
        let merged = storage.tempURL(for: "tts-merged-\(name)-\(UUID().uuidString).m4a")
        mergeAudioFiles(segments, to: merged)
        for s in segments { try? FileManager.default.removeItem(at: s) }
        return merged
    }

    private func mergeAudioFiles(_ inputs: [URL], to output: URL) {
        let composition = AVMutableComposition()
        guard let audioTrack = composition.addMutableTrack(
            withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
        ) else { return }
        var cursor = CMTime.zero
        for input in inputs {
            let asset = AVAsset(url: input)
            guard let track = asset.tracks(withMediaType: .audio).first else { continue }
            let range = CMTimeRange(start: .zero, duration: track.timeRange.duration)
            try? audioTrack.insertTimeRange(range, of: track, at: cursor)
            cursor = CMTimeAdd(cursor, range.duration)
        }
        guard let exporter = AVAssetExportSession(
            asset: composition, presetName: AVAssetExportPresetAppleM4A
        ) else { return }
        exporter.outputURL = output
        exporter.outputFileType = .m4a
        exporter.shouldOptimizeForNetworkUse = false
        let done = DispatchSemaphore(value: 0)
        exporter.exportAsynchronously { done.signal() }
        done.wait()
    }
}

// MARK: - Offline PCM writer

private final class SpeechFileWriter: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var audioFile: AVAudioFile?
    private var finished = false
    private let lock = NSLock()
    private var completion: ((Bool) -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    static func write(_ utterance: AVSpeechUtterance, to url: URL) async -> Bool {
        await withCheckedContinuation { cont in
            let writer = SpeechFileWriter()
            let lock = NSLock()
            var resumed = false
            writer.completion = { ok in
                lock.lock()
                if resumed { lock.unlock(); return }
                resumed = true
                lock.unlock()
                cont.resume(returning: ok)
            }
            writer.start(utterance, url: url)
            // Safety: never hang the pipeline if the delegate callback is missed.
            DispatchQueue.global().asyncAfter(deadline: .now() + 30) {
                lock.lock()
                if resumed { lock.unlock(); return }
                resumed = true
                lock.unlock()
                cont.resume(returning: false)
            }
        }
    }

    private func start(_ utterance: AVSpeechUtterance, url: URL) {
        synthesizer.write(utterance) { [weak self] buffer in
            guard let self else { return }
            self.lock.lock()
            defer { self.lock.unlock() }
            do {
                if self.audioFile == nil {
                    let settings: [String: Any] = [
                        AVSampleRateKey: buffer.format.sampleRate,
                        AVNumberOfChannelsKey: buffer.format.channelCount,
                        AVLinearPCMBitDepthKey: 16,
                        AVLinearPCMIsFloatKey: false,
                        AVLinearPCMIsBigEndianKey: false,
                        AVFormatIDKey: kAudioFormatLinearPCM,
                    ]
                    self.audioFile = try AVAudioFile(forWriting: url, settings: settings)
                }
                try self.audioFile?.write(from: buffer as! AVAudioPCMBuffer)
            } catch {
                // Keep going; partial audio is still usable.
            }
        }
    }

    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        lock.lock()
        finished = true
        audioFile = nil
        lock.unlock()
        completion?(true)
        completion = nil
    }

    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        lock.lock()
        audioFile = nil
        lock.unlock()
        completion?(false)
        completion = nil
    }
}
