import AVFoundation
import Observation

/// Reads a verse aloud with the iPhone's own voice.
@MainActor @Observable
final class Speaker {
    private(set) var isSpeaking = false
    @ObservationIgnored private let voice = Voice()
    /// Which reading this is, so that the end of an old one can't end a new one.
    @ObservationIgnored private var reading = 0

    func read(_ content: VerseContent) {
        // The voice would spell a word in capitals.
        let words = content.verse.text(content.bible).replacingOccurrences(of: "LORD", with: "Lord").replacingOccurrences(of: "GOD", with: "God")
        isSpeaking = true; reading += 1
        let this = reading
        voice.say("\(words) \(content.verse.ref)") { [weak self] in if self?.reading == this { self?.isSpeaking = false } }
    }

    func stop() {
        guard isSpeaking else { return }
        isSpeaking = false
        voice.stop()
    }
}

/// Everything about sound happens on one queue of its own. On the main thread, looking for a voice can wait
/// for another thread that itself waits for the main thread, and then the app stands still for good.
private final class Voice: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    private let queue = DispatchQueue(label: "sound")
    // Only used on the queue.
    private var synthesizer: AVSpeechSynthesizer?
    private var speech: AVSpeechUtterance?
    private var atEnd: (@MainActor @Sendable () -> Void)?

    func say(_ text: String, atEnd: @escaping @MainActor @Sendable () -> Void) {
        queue.async { [self] in
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
            try? AVAudioSession.sharedInstance().setActive(true)
            let synthesizer = self.synthesizer ?? AVSpeechSynthesizer()
            synthesizer.delegate = self
            self.synthesizer = synthesizer
            let speech = AVSpeechUtterance(string: text)
            speech.voice = AVSpeechSynthesisVoice(language: "en-US")
            speech.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
            self.speech = speech; self.atEnd = atEnd
            if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
            synthesizer.speak(speech)
        }
    }

    func stop() {
        queue.async { [self] in
            speech = nil; atEnd = nil
            if let synthesizer = self.synthesizer, synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
            endSession()
        }
    }

    /// Music that was playing gets louder again.
    private func endSession() { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        queue.async { [self] in
            guard utterance === speech else { return }
            let tell = atEnd
            speech = nil; atEnd = nil
            endSession()
            DispatchQueue.main.async { tell?() }
        }
    }
}
