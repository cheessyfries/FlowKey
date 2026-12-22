import Foundation
import AVFoundation
import AVFAudio
import Speech
import Combine

enum SpeechRecognizerError: LocalizedError {
    case recognizerUnavailable

    var errorDescription: String? {
        switch self {
        case .recognizerUnavailable:
            return "Speech recognition is not available right now. Check your connection and try again."
        }
    }
}

/// Native live dictation using SFSpeechRecognizer and AVAudioEngine.
final class SpeechRecognizer: NSObject, ObservableObject {
    @Published var transcript = ""
    @Published var isRecording = false
    @Published var errorMessage: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private var hasInstalledTap = false

    /// Requests Speech Recognition and microphone permission.
    func requestPermissions() async -> Bool {
        let speechStatus = await withCheckedContinuation { (continuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        guard speechStatus == .authorized else { return false }

        let microphoneGranted = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
        return microphoneGranted
    }

    func start() throws {
        cancelExistingRecognition()
        transcript = ""
        errorMessage = nil

        guard let recognizer, recognizer.isAvailable else {
            throw SpeechRecognizerError.recognizerUnavailable
        }

        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement, options: [])
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        removeTapIfNeeded()
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        hasInstalledTap = true

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            removeTapIfNeeded()
            try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
            recognitionRequest = nil
            throw error
        }

        isRecording = true

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil

            Task { @MainActor [weak self] in
                guard let self else { return }

                if let text {
                    self.transcript = text
                }

                if failed || isFinal {
                    let wasRecording = self.isRecording
                    if failed, wasRecording {
                        self.errorMessage = "Speech recognition stopped. Tap the mic to try again."
                    }
                    self.isRecording = false
                    self.finishRecognition(cancelTask: false)
                }
            }
        }
    }

    func stop() {
        guard isRecording else { return }
        isRecording = false
        stopEngineOnly()
        recognitionRequest?.endAudio()

        // Let the recognizer deliver a final result before the task is torn down.
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, !self.isRecording else { return }
            self.finishRecognition(cancelTask: true)
        }
    }

    // MARK: - Audio engine cleanup

    private func cancelExistingRecognition() {
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        stopEngineOnly()
    }

    private func finishRecognition(cancelTask: Bool) {
        if cancelTask {
            recognitionTask?.cancel()
        }
        recognitionTask = nil
        recognitionRequest = nil
        stopEngineOnly()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func stopEngineOnly() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        removeTapIfNeeded()
    }

    private func removeTapIfNeeded() {
        guard hasInstalledTap else { return }
        audioEngine.inputNode.removeTap(onBus: 0)
        hasInstalledTap = false
    }
}
