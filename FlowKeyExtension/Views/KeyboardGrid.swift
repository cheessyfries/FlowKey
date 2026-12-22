import SwiftUI

struct KeyboardGrid: View {
    @ObservedObject var viewModel: KeyboardViewModel

    var body: some View {
        GeometryReader { proxy in
            let layout = KeyboardLayout.build(size: proxy.size, mode: viewModel.mode)

            ZStack(alignment: .topLeading) {
                ForEach(layout.keys) { key in
                    if let frame = layout.frames[key.id] {
                        KeyCapView(
                            key: key,
                            isPressed: viewModel.pressedKeyID == key.id,
                            isShifted: viewModel.isShifted,
                            predictionWeight: viewModel.predictionWeight(for: key)
                        )
                        .frame(width: frame.width, height: frame.height)
                        .position(x: frame.midX, y: frame.midY)
                    }
                }

                TouchCaptureView(
                    onBegan: { point in
                        viewModel.beganTouch(at: point, layout: layout)
                    },
                    onMoved: { point in
                        viewModel.movedTouch(to: point, layout: layout)
                    },
                    onEnded: { point in
                        viewModel.endedTouch(at: point, layout: layout)
                    },
                    onCancelled: {
                        viewModel.cancelledTouch()
                    },
                    onLongPress: {
                        viewModel.handleLongPress()
                    }
                )
                .frame(width: proxy.size.width, height: proxy.size.height)

                if let popup = viewModel.alternates, let anchor = layout.frames[popup.keyID] {
                    AlternatePopupView(
                        popup: popup,
                        anchor: anchor,
                        containerWidth: proxy.size.width
                    ) { option in
                        viewModel.chooseAlternate(option)
                    }
                    .zIndex(20)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .frame(height: KeyboardLayout.gridHeight)
    }
}

private struct KeyCapView: View {
    let key: KeySpec
    let isPressed: Bool
    let isShifted: Bool
    let predictionWeight: Double

    private var cornerRadius: CGFloat {
        switch key.kind {
        case .character, .number, .symbol: return 9
        default: return 11
        }
    }

    private var isHighlighted: Bool {
        isPressed || key.kind == .returnKey || (key.kind == .shift && isShifted)
    }

    private var fillTint: Color {
        if isPressed { return FlowTheme.accent.opacity(0.80) }
        if key.kind == .returnKey { return FlowTheme.accent.opacity(0.72) }
        if key.kind == .shift && isShifted { return FlowTheme.accent.opacity(0.62) }
        if predictionWeight > 0.50 { return FlowTheme.accent.opacity(0.12 + predictionWeight * 0.10) }
        switch key.kind {
        case .shift, .backspace, .globe, .mode:
            return Color.primary.opacity(0.08)
        case .space:
            return FlowTheme.violet.opacity(0.10)
        default:
            return Color.white.opacity(0.03)
        }
    }

    var body: some View {
        ZStack {
            keyBackground
            keyLabel
        }
        .scaleEffect(isPressed ? 0.93 : 1)
        .animation(.easeOut(duration: 0.08), value: isPressed)
        .accessibilityHidden(true)
    }

    private var keyBackground: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return ZStack {
            shape.fill(.ultraThinMaterial)
            shape.fill(fillTint)
            shape.fill(
                LinearGradient(
                    colors: [Color.white.opacity(0.30), Color.white.opacity(0.01)],
                    startPoint: .top,
                    endPoint: .center
                )
            )
            shape.strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(0.68), Color.white.opacity(0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.8
            )
            if predictionWeight > 0.50, !isHighlighted {
                shape.strokeBorder(FlowTheme.accent.opacity(0.55), lineWidth: 1.1)
            }
        }
        .compositingGroup()
        .shadow(
            color: Color.black.opacity(isPressed ? 0.06 : 0.16),
            radius: isPressed ? 1 : 3,
            x: 0,
            y: isPressed ? 1 : 2
        )
    }

    @ViewBuilder
    private var keyLabel: some View {
        switch key.kind {
        case .shift:
            Image(systemName: isShifted ? "shift.fill" : "shift")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(labelColor)

        case .backspace, .globe, .returnKey:
            Image(systemName: key.label)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(labelColor)

        case .space:
            Text("space")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(labelColor.opacity(0.8))

        case .mode:
            Text(key.label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(labelColor)

        case .number:
            Text(key.label)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(labelColor)

        case .symbol:
            Text(key.label)
                .font(.system(size: 18, weight: .medium))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .foregroundStyle(labelColor)

        case .character:
            Text(key.label)
                .font(.system(size: 21, weight: .regular))
                .minimumScaleFactor(0.65)
                .lineLimit(1)
                .foregroundStyle(labelColor)
        }
    }

    private var labelColor: Color {
        isHighlighted ? Color.white : Color.primary
    }
}

private struct AlternatePopupView: View {
    let popup: AlternatePopup
    let anchor: CGRect
    let containerWidth: CGFloat
    let onSelect: (String) -> Void

    private let optionWidth: CGFloat = 36
    private let spacing: CGFloat = 2

    var body: some View {
        let popupWidth = CGFloat(popup.options.count) * optionWidth
            + CGFloat(max(0, popup.options.count - 1)) * spacing
            + 8
        let safeHalf = min(popupWidth / 2, max(0, containerWidth / 2 - 2))
        let centerX = min(max(anchor.midX, safeHalf + 2), containerWidth - safeHalf - 2)
        let centerY = max(anchor.minY - 44, 22)

        HStack(spacing: spacing) {
            ForEach(Array(popup.options.enumerated()), id: \.offset) { _, option in
                Button {
                    onSelect(option)
                } label: {
                    Text(option)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.primary)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .frame(width: optionWidth, height: 36)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.50), lineWidth: 0.6)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.white.opacity(0.55), lineWidth: 0.8)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 8, x: 0, y: 4)
        .position(x: centerX, y: centerY)
    }
}
