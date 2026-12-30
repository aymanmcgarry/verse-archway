import AVFoundation
import Observation

/// Reads a verse aloud with the iPhone's own voice.
@MainActor @Observable
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var isSpeaking = false
    @ObservationIgnored private lazy var voice: AVSpeechSynthesizer = {
        let voice = AVSpeechSynthesizer()
        voice.delegate = self
        return voice
    }()
    /// Preparing the sound can block for a while, so never on the main thread.
    @ObservationIgnored private let sound = DispatchQueue(label: "sound")

    func read(_ content: VerseContent) {
        // The voice would spell a word in capitals.
        let words = content.verse.text(content.bible).replacingOccurrences(of: "LORD", with: "Lord").replacingOccurrences(of: "GOD", with: "God")
        let text = "\(words) \(content.verse.ref)"
        isSpeaking = true
        sound.async {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
            try? AVAudioSession.sharedInstance().setActive(true)
            DispatchQueue.main.async { [weak self] in self?.start(text) }
        }
    }

    private func start(_ text: String) {
        guard isSpeaking else { return finished() }
        let speech = AVSpeechUtterance(string: text)
        speech.voice = AVSpeechSynthesisVoice(language: "en-US")
        speech.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        voice.speak(speech)
    }

    func stop() {
        guard isSpeaking else { return }
        if voice.isSpeaking { voice.stopSpeaking(at: .immediate) }
        finished()
    }

    private func finished() {
        isSpeaking = false
        // Music that was playing gets louder again.
        sound.async { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in if !self.voice.isSpeaking { self.finished() } }
    }
}
