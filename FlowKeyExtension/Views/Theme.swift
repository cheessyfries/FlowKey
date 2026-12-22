import SwiftUI
import UIKit

enum FlowTheme {
    static let accent = Color(red: 0.14, green: 0.52, blue: 1.0)
    static let accentBright = Color(red: 0.36, green: 0.80, blue: 1.0)
    static let violet = Color(red: 0.52, green: 0.36, blue: 1.0)
}

enum KeyboardMetrics {
    static let utilityHeight: CGFloat = 38
    static let predictiveHeight: CGFloat = 38
    static let panelHeight: CGFloat = 168
    static let spacing: CGFloat = 6
    static let verticalPadding: CGFloat = 4

    static var keyboardHeight: CGFloat {
        verticalPadding * 2
            + utilityHeight
            + spacing
            + predictiveHeight
            + spacing
            + KeyboardLayout.gridHeight
    }

    static var panelKeyboardHeight: CGFloat {
        keyboardHeight + spacing + panelHeight
    }
}

struct LiquidGlassBackground: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)

            LinearGradient(
                colors: [
                    FlowTheme.accent.opacity(0.18),
                    FlowTheme.violet.opacity(0.10),
                    Color.clear
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(FlowTheme.accentBright.opacity(0.20))
                .frame(width: 250, height: 250)
                .blur(radius: 70)
                .offset(x: -150, y: -100)

            Circle()
                .fill(FlowTheme.violet.opacity(0.18))
                .frame(width: 280, height: 280)
                .blur(radius: 80)
                .offset(x: 160, y: 120)
        }
        .clipped()
    }
}

extension View {
    /// Reusable translucent keycap / panel surface.
    func glassSurface(cornerRadius: CGFloat = 12, tint: Color = .clear) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(tint)
                shape.fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), Color.white.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.58), Color.white.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
            }
            .compositingGroup()
            .shadow(color: Color.black.opacity(0.14), radius: 4, x: 0, y: 2)
        }
    }
}

struct CompactPillButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .background {
                Capsule().fill(.ultraThinMaterial)
                if prominent {
                    Capsule().fill(FlowTheme.accent.opacity(configuration.isPressed ? 0.7 : 0.92))
                }
                Capsule().strokeBorder(Color.white.opacity(0.42), lineWidth: 0.6)
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
