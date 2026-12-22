import SwiftUI

struct KeyboardRootView: View {
    @ObservedObject var viewModel: KeyboardViewModel

    var body: some View {
        ZStack(alignment: .top) {
            LiquidGlassBackground()

            VStack(spacing: KeyboardMetrics.spacing) {
                UtilityStripView(viewModel: viewModel)
                    .frame(height: KeyboardMetrics.utilityHeight)

                if let panel = viewModel.activePanel {
                    panelView(panel)
                        .frame(height: KeyboardMetrics.panelHeight)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                PredictiveBar(viewModel: viewModel)
                    .frame(height: KeyboardMetrics.predictiveHeight)

                KeyboardGrid(viewModel: viewModel)
            }
            .padding(.horizontal, 4)
            .padding(.top, KeyboardMetrics.verticalPadding)
            .padding(.bottom, KeyboardMetrics.verticalPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if let status = viewModel.statusMessage {
                Text(status)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .glassSurface(cornerRadius: 14, tint: FlowTheme.accent.opacity(0.18))
                    .padding(.top, KeyboardMetrics.utilityHeight + 12)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: 0.16), value: viewModel.activePanel)
        .animation(.easeOut(duration: 0.18), value: viewModel.statusMessage)
    }

    @ViewBuilder
    private func panelView(_ panel: UtilityPanel) -> some View {
        switch panel {
        case .clipboard:
            ClipboardPanel(viewModel: viewModel)
        case .voice:
            VoiceDraftPanel(viewModel: viewModel)
        case .translator:
            TranslatorPanel(viewModel: viewModel)
        case .calculator:
            CalculatorPanel(viewModel: viewModel)
        }
    }
}
