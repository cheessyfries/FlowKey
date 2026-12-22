import SwiftUI
import UIKit

enum AppTheme {
    static let accent = Color(red: 0.14, green: 0.52, blue: 1.0)
    static let accentBright = Color(red: 0.36, green: 0.80, blue: 1.0)
    static let violet = Color(red: 0.52, green: 0.36, blue: 1.0)
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)

            LinearGradient(
                colors: [
                    AppTheme.accent.opacity(0.17),
                    AppTheme.violet.opacity(0.11),
                    Color.clear
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(AppTheme.accentBright.opacity(0.22))
                .frame(width: 300, height: 300)
                .blur(radius: 80)
                .offset(x: -150, y: -210)

            Circle()
                .fill(AppTheme.violet.opacity(0.20))
                .frame(width: 320, height: 320)
                .blur(radius: 90)
                .offset(x: 170, y: 250)
        }
        .ignoresSafeArea()
    }
}

extension View {
    func appGlassCard(cornerRadius: CGFloat = 20, tint: Color = .clear) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(tint)
                shape.fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.22), Color.white.opacity(0.01)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.55), Color.white.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
            }
            .compositingGroup()
            .shadow(color: Color.black.opacity(0.10), radius: 10, x: 0, y: 5)
        }
    }
}

struct AppPillButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .background {
                Capsule().fill(.ultraThinMaterial)
                if prominent {
                    Capsule().fill(AppTheme.accent.opacity(configuration.isPressed ? 0.72 : 0.95))
                }
                Capsule().strokeBorder(Color.white.opacity(0.40), lineWidth: 0.7)
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
