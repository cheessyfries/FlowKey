import SwiftUI
import SwiftData
import UIKit

struct VoiceStudioView: View {
    let launchToken: Int

    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @StateObject private var speech = SpeechRecognizer()

    @AppStorage(AppGroup.Keys.aiProvider, store: AppGroup.defaults)
    private var aiProviderRaw = AIProvider.off.rawValue

    @AppStorage(AppGroup.Keys.aiAPIKey, store: AppGroup.defaults)
    private var aiAPIKey = ""

    @State private var finalTranscript = ""
    @State private var rawTranscript = ""
    @State private var isPreparing = false
    @State private var isStopping = false
    @State private var isProcessing = false
    @State private var errorMessage: String?
    @State private var infoMessage: String?
    @State private var lastPublishedText = ""
    @State private var lastHandledLaunchToken = 0
    @State private var showRawTranscript = false

    private var trimmedFinal: String {
        finalTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isBusy: Bool {
        isPreparing || isStopping || isProcessing
    }

    private var isPublished: Bool {
        !lastPublishedText.isEmpty && lastPublishedText == trimmedFinal
    }

    private var wordCount: Int {
        let source = speech.isRecording ? speech.transcript : finalTranscript
        return source.split(whereSeparator: { $0.isWhitespace }).count
    }

    private var statusTitle: String {
        if isPreparing { return "Getting ready…" }
        if isProcessing { return "Cleaning up your words…" }
        if speech.isRecording { return "Listening…" }
        if !trimmedFinal.isEmpty { return "Transcript ready" }
        return "Tap to dictate"
    }

    private var statusSubtitle: String {
        if isPreparing { return "Waiting for microphone and speech permission." }
        if isProcessing { return "Removing filler words and adding punctuation." }
        if speech.isRecording { return "Speak naturally. Tap the stop button when you finish." }
        if !trimmedFinal.isEmpty { return "Edit the text, copy it, or send it to the FlowKey keyboard." }
        return "Opened from the keyboard's Mic button. Speak naturally and FlowKey cleans up your words."
    }

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(spacing: 18) {
                    header
                    orbSection
                    transcriptCard

                    if !rawTranscript.isEmpty, rawTranscript != trimmedFinal {
                        rawTranscriptCard
                    }

                    if let errorMessage {
                        messageBanner(
                            errorMessage,
                            systemImage: "exclamationmark.triangle.fill",
                            tint: .orange
                        )
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        } label: {
                            Label("Open FlowKey Settings", systemImage: "gear")
                        }
                        .buttonStyle(AppPillButtonStyle())
                    }

                    if let infoMessage {
                        messageBanner(
                            infoMessage,
                            systemImage: isPublished ? "checkmark.circle.fill" : "sparkles",
                            tint: isPublished ? .green : AppTheme.accent
                        )
                    }

                    if !trimmedFinal.isEmpty {
                        actionButtons
                    }

                    Text("Speech uses Apple's Speech framework. FlowKey does not store audio recordings.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 10)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .task(id: launchToken) {
            guard launchToken > 0, launchToken != lastHandledLaunchToken else { return }
            lastHandledLaunchToken = launchToken
            if !speech.isRecording {
                startRecording()
            }
        }
        .onChange(of: speech.isRecording) { oldValue, newValue in
            guard oldValue, !newValue, !isStopping, !isProcessing else { return }
            // Recognition ended on its own (final result or error). Finalize the
            // text that is already on screen instead of dropping it.
            isProcessing = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 350_000_000)
                await finalizeRecognizedSpeech()
            }
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(spacing: 4) {
            Text("Voice Studio")
                .font(.system(size: 32, weight: .bold, design: .rounded))
            Text("Wispr-style dictation, cleaned and ready to send.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }

    private var orbSection: some View {
        VStack(spacing: 6) {
            RecordingOrb(
                isRecording: speech.isRecording,
                isBusy: isBusy
            ) {
                if speech.isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            }

            Text(statusTitle)
                .font(.headline)

            Text(statusSubtitle)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
    }

    private var transcriptCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label(
                    speech.isRecording ? "Live transcript" : "Transcript",
                    systemImage: "text.quote"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.accent)

                Spacer()

                if isProcessing {
                    ProgressView()
                        .controlSize(.small)
                        .tint(AppTheme.accent)
                    Text("Cleaning up…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if wordCount > 0 {
                    Text("\(wordCount) words")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if !trimmedFinal.isEmpty {
                TextEditor(text: $finalTranscript)
                    .font(.system(size: 17, weight: .medium))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 132, maxHeight: 176)
                    .disabled(isBusy || speech.isRecording)
            } else if speech.isRecording || isStopping {
                ScrollView {
                    Text(speech.transcript.isEmpty ? "Start speaking…" : speech.transcript)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(speech.transcript.isEmpty ? Color.secondary : Color.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                }
                .frame(minHeight: 120, maxHeight: 160)
            } else {
                Text("Your cleaned transcript will appear here. Filler words like “um”, “uh”, and “like” are removed, and punctuation is added automatically.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appGlassCard()
    }

    private var rawTranscriptCard: some View {
        DisclosureGroup(isExpanded: $showRawTranscript) {
            Text(rawTranscript)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
        } label: {
            Text("Raw transcript")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .appGlassCard(cornerRadius: 16)
    }

    private var actionButtons: some View {
        HStack(spacing: 10) {
            Button {
                copyTranscript()
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(AppPillButtonStyle())

            Button {
                sendToKeyboard()
            } label: {
                Label(isPublished ? "Send Again" : "Send to Keyboard", systemImage: "keyboard")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(AppPillButtonStyle(prominent: true))
        }
        .disabled(isBusy)
    }

    private func messageBanner(_ text: String, systemImage: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .appGlassCard(cornerRadius: 16, tint: tint.opacity(0.10))
    }

    // MARK: - Recording flow

    private func startRecording() {
        guard !isBusy, !speech.isRecording else { return }

        errorMessage = nil
        infoMessage = nil
        rawTranscript = ""
        finalTranscript = ""
        lastPublishedText = ""
        showRawTranscript = false
        isPreparing = true

        Task { @MainActor in
            let granted = await speech.requestPermissions()
            guard granted else {
                isPreparing = false
                errorMessage = "Microphone and Speech Recognition access are needed. Enable both in Settings, then try again."
                return
            }

            guard !speech.isRecording else {
                isPreparing = false
                return
            }

            do {
                try speech.start()
            } catch {
                errorMessage = "Could not start the microphone. \(error.localizedDescription)"
            }
            isPreparing = false
        }
    }

    private func stopRecording() {
        guard speech.isRecording else { return }
        isStopping = true
        isProcessing = true
        errorMessage = nil
        speech.stop()

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            await finalizeRecognizedSpeech()
            isStopping = false
        }
    }

    private func finalizeRecognizedSpeech() async {
        let raw = speech.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            isProcessing = false
            errorMessage = speech.errorMessage ?? "No speech was recognized. Tap the mic and try again."
            return
        }

        rawTranscript = raw

        var result = TextCleaner.clean(raw)
        finalTranscript = result

        let provider = AIProvider(rawValue: aiProviderRaw) ?? .off
        if AICleanupService.isConfigured(provider: provider, apiKey: aiAPIKey) {
            do {
                result = try await AICleanupService.clean(raw, provider: provider, apiKey: aiAPIKey)
                finalTranscript = result
            } catch {
                infoMessage = "AI cleanup was unavailable, so FlowKey used its local cleanup."
            }
        }

        let final = result.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !final.isEmpty else {
            isProcessing = false
            errorMessage = "The transcript was empty after cleanup. Tap the mic and try again."
            return
        }

        finalTranscript = final
        persistTranscript(final)
        isProcessing = false
    }

    private func persistTranscript(_ text: String) {
        let item = ClipboardItem(
            content: text,
            kind: .dictation,
            category: "Dictation"
        )
        modelContext.insert(item)
        do {
            try modelContext.save()
        } catch {
            errorMessage = "The transcript was sent to the keyboard, but it could not be saved to your vault: \(error.localizedDescription)"
        }

        DictationInbox.publish(text)
        lastPublishedText = text
        let savedMessage = "Saved and sent to the FlowKey keyboard. Return to your app, open the Voice panel, and tap Insert latest."
        if let existing = infoMessage {
            infoMessage = "\(existing) \(savedMessage)"
        } else {
            infoMessage = savedMessage
        }
    }

    private func copyTranscript() {
        guard !trimmedFinal.isEmpty else { return }
        UIPasteboard.general.string = trimmedFinal
        infoMessage = "Copied to the clipboard."
    }

    private func sendToKeyboard() {
        guard !trimmedFinal.isEmpty else { return }
        DictationInbox.publish(trimmedFinal)
        lastPublishedText = trimmedFinal
        infoMessage = "Ready in the keyboard. Switch back to your app, open the Voice panel, and tap Insert latest."
        if AppGroup.hapticsEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.6)
        }
    }
}

private struct RecordingOrb: View {
    let isRecording: Bool
    let isBusy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isRecording {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        let phase = context.date
                            .timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: 1.6) / 1.6
                        ZStack {
                            Circle()
                                .stroke(AppTheme.accent.opacity(0.55 * (1 - phase)), lineWidth: 2)
                                .frame(width: 136, height: 136)
                                .scaleEffect(CGFloat(1 + 0.55 * phase))
                            Circle()
                                .stroke(AppTheme.violet.opacity(0.38 * (1 - phase)), lineWidth: 1.5)
                                .frame(width: 136, height: 136)
                                .scaleEffect(CGFloat(1 + 0.85 * phase))
                        }
                    }
                } else {
                    Circle()
                        .fill(AppTheme.accent.opacity(0.10))
                        .frame(width: 172, height: 172)
                    Circle()
                        .strokeBorder(AppTheme.accent.opacity(0.18), lineWidth: 1)
                        .frame(width: 172, height: 172)
                }

                Circle()
                    .fill(
                        LinearGradient(
                            colors: isRecording
                                ? [Color(red: 0.95, green: 0.25, blue: 0.30), Color(red: 1.0, green: 0.50, blue: 0.22)]
                                : [AppTheme.accent, AppTheme.violet],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 116, height: 116)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.40), lineWidth: 1))
                    .shadow(
                        color: (isRecording ? Color.red : AppTheme.accent).opacity(0.42),
                        radius: 18,
                        x: 0,
                        y: 9
                    )

                Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 38, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 210, height: 210)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .opacity(isBusy ? 0.65 : 1)
        .accessibilityLabel(isRecording ? "Stop recording" : "Start recording")
    }
}
