import AVFoundation
import Foundation
import Speech

@MainActor
final class SpeechRecognizerService: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var errorMessage: String?

    private let audioEngine = AVAudioEngine()
    private var attempt: UUID?
    private var installedTap = false
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))

    func toggleRecording(onTranscript: @escaping (String) -> Void) {
        guard attempt == nil else {
            stopRecording()
            return
        }
        let id = UUID()
        attempt = id
        Task { await startRecording(attemptID: id, onTranscript: onTranscript) }
    }

    func stopRecording() {
        attempt = nil
        guard recognitionRequest != nil else { return }
        audioEngine.stop()
        if installedTap {
            audioEngine.inputNode.removeTap(onBus: 0)
            installedTap = false
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startRecording(attemptID: UUID, onTranscript: @escaping (String) -> Void) async {
        guard attemptID == attempt else { return }
        defer { if !isRecording && attemptID == attempt { attempt = nil } }
        errorMessage = nil

        let speechAuth = await requestSpeechAuthorization()
        guard attemptID == attempt else { return }
        guard speechAuth == .authorized else {
            errorMessage = "请在系统设置中开启语音识别权限，或直接使用键盘自带听写麦克风。"
            return
        }

        let micGranted = await requestMicPermission()
        guard attemptID == attempt else { return }
        guard micGranted else {
            errorMessage = "请在系统设置中开启麦克风权限。"
            return
        }

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            errorMessage = "当前系统中文语音识别暂不可用，请改用键盘听写或文字输入。"
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            #if compiler(>=6.2)
            try audioSession.setCategory(.record, mode: .measurement, options: .allowBluetoothHFP)
            #else
            try audioSession.setCategory(.record, mode: .measurement, options: .allowBluetooth)
            #endif
            try audioSession.setActive(true)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                errorMessage = "没有可用的麦克风输入，请检查音频设备。"
                stopRecording()
                return
            }
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak request] buffer, _ in
                request?.append(buffer)
            }

            installedTap = true
            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self, self.attempt == attemptID, self.isRecording else { return }
                    if let result {
                        onTranscript(result.bestTranscription.formattedString)
                        if result.isFinal {
                            self.stopRecording()
                        }
                    } else if let error {
                        if self.isRecording {
                            self.errorMessage = "语音识别中断：\(error.localizedDescription)"
                            self.stopRecording()
                        }
                    }
                }
            }
        } catch {
            errorMessage = "启动语音录入失败：\(error.localizedDescription)"
            stopRecording()
        }
    }

    private func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    private func requestMicPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }
}
