import SwiftUI

struct VoiceDraftPanel: View {
    @ObservedObject var viewModel: KeyboardViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FlowTheme.accent)

                Text("Smart Voice Dictation")
                    .font(.system(size: 12, weight: .semibold))

                Spacer()

                Button {
                    viewModel.refreshDictation()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(FlowTheme.accent)
                        .frame(width: 24, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Refresh dictation draft")
            }

            if let draft = viewModel.latestDictation {
                draftView(draft)
            } else {
                emptyView
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassSurface(cornerRadius: 14, tint: FlowTheme.accent.opacity(0.06))
    }

    private func draftView(_ draft: DictationDraft) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            ScrollView(.vertical, showsIndicators: false) {
                Text(draft.text)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 48)

            HStack(spacing: 6) {
                Button {
                    viewModel.insertLatestDictation()
                } label: {
                    Label("Insert latest", systemImage: "arrow.down.doc.fill")
                }
                .buttonStyle(CompactPillButtonStyle(prominent: true))

                Button("Clear") {
                    viewModel.clearLatestDictation()
                }
                .buttonStyle(CompactPillButtonStyle())

                Spacer(minLength: 2)

                Button {
                    viewModel.openDictationInApp()
                } label: {
                    Label("Record", systemImage: "mic.fill")
                }
                .buttonStyle(CompactPillButtonStyle())
            }
        }
    }

    private var emptyView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [FlowTheme.accent, FlowTheme.violet],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 46, height: 46)
                    Image(systemName: "mic.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Dictate in FlowKey")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Tap Record. FlowKey opens, records, cleans filler words, and sends the text back here.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 2)

                Button {
                    viewModel.openDictationInApp()
                } label: {
                    Label("Open", systemImage: "arrow.up.right")
                }
                .buttonStyle(CompactPillButtonStyle(prominent: true))
            }

            Text("The keyboard cannot use the microphone directly. Allow Full Access is needed to open FlowKey.")
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }
}
