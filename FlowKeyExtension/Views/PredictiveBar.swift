import SwiftUI

struct PredictiveBar: View {
    @ObservedObject var viewModel: KeyboardViewModel

    private var visibleSuggestions: [KeyboardSuggestion] {
        Array(viewModel.suggestions.prefix(3))
    }

    var body: some View {
        Group {
            if viewModel.inputTarget == .document {
                if visibleSuggestions.isEmpty {
                    Text("Type to see suggestions")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    HStack(spacing: 0) {
                        ForEach(Array(visibleSuggestions.enumerated()), id: \.element.id) { index, suggestion in
                            Button {
                                viewModel.acceptSuggestion(suggestion)
                            } label: {
                                Text(suggestion.title)
                                    .font(.system(size: 16, weight: index == 0 ? .semibold : .regular))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.65)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if index < visibleSuggestions.count - 1 {
                                Rectangle()
                                    .fill(Color.primary.opacity(0.14))
                                    .frame(width: 0.7, height: 18)
                            }
                        }
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Image(systemName: viewModel.inputTarget == .translator ? "character.bubble" : "function")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(FlowTheme.accent)

                    Text(viewModel.inputTarget == .translator ? "Typing into translator scratchpad" : "Typing into calculator")
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: 4)

                    Button("Close panel") {
                        viewModel.closeActivePanel()
                    }
                    .buttonStyle(CompactPillButtonStyle())
                }
                .padding(.horizontal, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassSurface(cornerRadius: 12)
    }
}
