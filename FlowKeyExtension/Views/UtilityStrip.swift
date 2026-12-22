import SwiftUI

struct UtilityStripView: View {
    @ObservedObject var viewModel: KeyboardViewModel

    var body: some View {
        HStack(spacing: 5) {
            ForEach(UtilityPanel.allCases) { panel in
                panelButton(panel)
            }
            micButton
        }
    }

    private func panelButton(_ panel: UtilityPanel) -> some View {
        let isActive = viewModel.activePanel == panel
        return Button {
            viewModel.togglePanel(panel)
        } label: {
            VStack(spacing: 1) {
                Image(systemName: panel.iconName)
                    .font(.system(size: 13, weight: .semibold))
                Text(panel.shortTitle)
                    .font(.system(size: 9, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(isActive ? Color.white : Color.primary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isActive ? FlowTheme.accent : Color.clear)
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(isActive ? 0.55 : 0.30), lineWidth: 0.6)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(panel.title)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private var micButton: some View {
        Button {
            viewModel.openDictationInApp()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 12, weight: .bold))
                Text("Mic")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 11)
            .frame(maxHeight: .infinity)
            .background {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [FlowTheme.accent, FlowTheme.violet],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Capsule()
                    .strokeBorder(Color.white.opacity(0.45), lineWidth: 0.7)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start voice dictation in FlowKey")
    }
}
