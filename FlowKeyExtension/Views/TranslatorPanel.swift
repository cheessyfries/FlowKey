import SwiftUI
import Translation

struct TranslatorPanel: View {
    @ObservedObject var viewModel: KeyboardViewModel

    @State private var configuration: TranslationSession.Configuration?
    @State private var requestText = ""

    private var trimmedInput: String {
        viewModel.translationInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedOutput: String {
        viewModel.translationOutput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            languageRow
            scratchpad
            actionRow
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassSurface(cornerRadius: 14, tint: FlowTheme.violet.opacity(0.06))
        .translationTask(configuration) { session in
            let text = requestText
            guard !text.isEmpty else { return }

            await MainActor.run {
                viewModel.markTranslationStarted()
            }

            do {
                let response = try await session.translate(text)
                let translated = response.targetText
                await MainActor.run {
                    if requestText == text {
                        viewModel.finishTranslation(translated)
                    }
                }
            } catch {
                let detail = error.localizedDescription
                await MainActor.run {
                    if requestText == text {
                        viewModel.failTranslation(
                            "Could not translate. Download the language in the Translate app or try again. \(detail)"
                        )
                    }
                }
            }
        }
    }

    private var languageRow: some View {
        HStack(spacing: 4) {
            ForEach(TranslationTarget.allCases) { target in
                Button(target.title) {
                    selectTarget(target)
                }
                .buttonStyle(CompactPillButtonStyle(prominent: viewModel.translationTarget == target))
            }

            Spacer(minLength: 2)

            Button("Paste") {
                viewModel.pasteIntoTranslator()
            }
            .buttonStyle(CompactPillButtonStyle())

            Button {
                viewModel.clearTranslator()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 14, height: 14)
            }
            .buttonStyle(CompactPillButtonStyle())
            .accessibilityLabel("Clear translator")
        }
    }

    private var scratchpad: some View {
        Button {
            viewModel.beginEditingTranslator()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(FlowTheme.accent)

                Text(viewModel.translationInput.isEmpty ? "Tap here, then type with the keyboard below…" : viewModel.translationInput)
                    .font(.system(size: 12.5, weight: viewModel.translationInput.isEmpty ? .regular : .medium))
                    .foregroundStyle(viewModel.translationInput.isEmpty ? Color.secondary : Color.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity, minHeight: 42, maxHeight: 42, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.ultraThinMaterial))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        viewModel.inputTarget == .translator
                            ? FlowTheme.accent.opacity(0.85)
                            : Color.white.opacity(0.28),
                        lineWidth: viewModel.inputTarget == .translator ? 1.3 : 0.6
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Translator scratchpad")
    }

    private var actionRow: some View {
        HStack(alignment: .center, spacing: 6) {
            resultView
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 4) {
                Button {
                    startTranslation()
                } label: {
                    Text(viewModel.isTranslating ? "Working…" : "Translate")
                }
                .buttonStyle(CompactPillButtonStyle(prominent: true))
                .disabled(viewModel.isTranslating || trimmedInput.isEmpty)
                .opacity(trimmedInput.isEmpty ? 0.55 : 1)

                Button("Insert") {
                    viewModel.insertTranslation()
                }
                .buttonStyle(CompactPillButtonStyle())
                .disabled(trimmedOutput.isEmpty)
                .opacity(trimmedOutput.isEmpty ? 0.55 : 1)
            }
            .frame(width: 86)
        }
    }

    @ViewBuilder
    private var resultView: some View {
        if viewModel.isTranslating {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                    .tint(FlowTheme.accent)
                Text("Translating…")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .frame(height: 48)
        } else if let error = viewModel.translationError {
            ScrollView(.vertical, showsIndicators: false) {
                Text(error)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 48)
        } else if !viewModel.translationOutput.isEmpty {
            ScrollView(.vertical, showsIndicators: false) {
                Text(viewModel.translationOutput)
                    .font(.system(size: 13, weight: .medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 48)
        } else {
            Text("Translation appears here. Insert drops it into the active chat field.")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 48)
        }
    }

    private func selectTarget(_ target: TranslationTarget) {
        guard viewModel.translationTarget != target else { return }
        viewModel.translationTarget = target
        viewModel.translationOutput = ""
        viewModel.translationError = nil
    }

    private func startTranslation() {
        let text = trimmedInput
        guard !text.isEmpty, !viewModel.isTranslating else { return }

        viewModel.beginEditingTranslator()
        requestText = text
        viewModel.markTranslationStarted()

        let targetLanguage = viewModel.translationTarget.language
        if configuration == nil || configuration?.target != targetLanguage {
            configuration = TranslationSession.Configuration(source: nil, target: targetLanguage)
        } else {
            configuration?.invalidate()
        }
    }
}
