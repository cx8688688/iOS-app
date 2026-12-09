import AVFoundation
import Foundation

enum AudioCueMode: String, CaseIterable, Identifiable {
    case headphonesOnly
    case always
    case off

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .headphonesOnly: return "仅连接耳机时播报（推荐）"
        case .always: return "始终播报"
        case .off: return "关闭播报"
        }
    }
}

final class AudioCueService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    private enum StorageKey {
        static let mode = "trainlog.audioCue.mode"
        static let fiveSecondWarning = "trainlog.audioCue.fiveSecondWarning"
    }

    @Published var mode: AudioCueMode {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: StorageKey.mode) }
    }

    @Published var fiveSecondWarningEnabled: Bool {
        didSet { UserDefaults.standard.set(fiveSecondWarningEnabled, forKey: StorageKey.fiveSecondWarning) }
    }

    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        let savedMode = UserDefaults.standard.string(forKey: StorageKey.mode)
            .flatMap(AudioCueMode.init(rawValue:)) ?? .headphonesOnly
        self.mode = savedMode
        if UserDefaults.standard.object(forKey: StorageKey.fiveSecondWarning) == nil {
            self.fiveSecondWarningEnabled = true
        } else {
            self.fiveSecondWarningEnabled = UserDefaults.standard.bool(forKey: StorageKey.fiveSecondWarning)
        }
        super.init()
        synthesizer.delegate = self
    }

    var isHeadphonesConnected: Bool {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        let headphonePorts: Set<AVAudioSession.Port> = [
            .bluetoothA2DP,
            .bluetoothHFP,
            .bluetoothLE,
            .headphones,
            .usbAudio
        ]
        return outputs.contains { headphonePorts.contains($0.portType) }
    }

    func shouldSpeak() -> Bool {
        switch mode {
        case .off:
            return false
        case .always:
            return true
        case .headphonesOnly:
            return isHeadphonesConnected
        }
    }

    func announceFiveSecondsLeft() {
        guard fiveSecondWarningEnabled, shouldSpeak() else { return }
        speak("还有 5 秒")
    }

    func announceRestFinished(nextSet: NextSetInfo?) {
        guard shouldSpeak() else { return }
        let message = Self.formatNextSetAnnouncement(nextSet)
        speak(message)
    }

    func speak(_ text: String) {
        guard !text.isEmpty else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
            try session.setActive(true)
        } catch {
            return
        }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        synthesizer.speak(utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        deactivateAudioSession()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        deactivateAudioSession()
    }

    private func deactivateAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    static func formatNextSetAnnouncement(_ nextSet: NextSetInfo?) -> String {
        guard let nextSet else {
            return "休息结束，准备继续训练"
        }

        var parts = ["休息结束", "下一组", nextSet.exerciseName, nextSet.setType.displayName]

        if let weight = nextSet.weightKg {
            parts.append("\(formatWeight(weight)) 公斤")
        }
        if let reps = nextSet.reps {
            parts.append("\(reps) 次")
        }

        return parts.joined(separator: "，")
    }

    private static func formatWeight(_ weight: Double) -> String {
        if weight.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(weight))
        }
        return String(format: "%.1f", weight)
    }
}
