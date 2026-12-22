import SwiftUI

struct CalculatorPanel: View {
    @ObservedObject var viewModel: KeyboardViewModel

    private let tokens = ["+", "-", "*", "/", "(", ")", "%"]

    private var hasExpression: Bool {
        !viewModel.calculatorExpression.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            expressionRow
            tokenRow
            macroRow
            resultRow
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassSurface(cornerRadius: 14, tint: FlowTheme.accent.opacity(0.06))
    }

    private var expressionRow: some View {
        HStack(spacing: 6) {
            Button {
                viewModel.beginEditingCalculator()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "function")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(FlowTheme.accent)

                    Text(viewModel.calculatorExpression.isEmpty ? "Type an expression, e.g. 45*1.2" : viewModel.calculatorExpression)
                        .font(.system(size: 13, weight: viewModel.calculatorExpression.isEmpty ? .regular : .semibold))
                        .foregroundStyle(viewModel.calculatorExpression.isEmpty ? Color.secondary : Color.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 9)
                .frame(maxWidth: .infinity, minHeight: 34, maxHeight: 34, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.ultraThinMaterial))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            viewModel.inputTarget == .calculator
                                ? FlowTheme.accent.opacity(0.85)
                                : Color.white.opacity(0.28),
                            lineWidth: viewModel.inputTarget == .calculator ? 1.3 : 0.6
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Calculator expression")

            Button("AC") {
                viewModel.clearCalculator()
            }
            .buttonStyle(CompactPillButtonStyle())
        }
    }

    private var tokenRow: some View {
        HStack(spacing: 5) {
            ForEach(tokens, id: \.self) { token in
                Button(displayToken(token)) {
                    viewModel.appendCalculatorToken(token)
                }
                .buttonStyle(CompactPillButtonStyle())
            }
        }
    }

    @ViewBuilder
    private var macroRow: some View {
        if !viewModel.snippets.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    Text("MACROS")
                        .font(.system(size: 8, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(.secondary)
                        .padding(.trailing, 1)

                    ForEach(viewModel.snippets) { snippet in
                        Button {
                            viewModel.insertSnippet(snippet)
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 8, weight: .bold))
                                Text(snippet.trigger.isEmpty ? snippet.content : snippet.trigger)
                            }
                        }
                        .buttonStyle(CompactPillButtonStyle())
                        .accessibilityLabel("Insert macro: \(snippet.content)")
                    }
                }
                .padding(.vertical, 1)
            }
            .frame(height: 27)
        }
    }

    private var resultRow: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("RESULT")
                    .font(.system(size: 8, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)

                resultText
            }

            Spacer(minLength: 4)

            Button {
                viewModel.insertCalculatorResult()
            } label: {
                Label("Insert result", systemImage: "arrow.down.doc.fill")
            }
            .buttonStyle(CompactPillButtonStyle(prominent: true))
            .disabled(viewModel.calculatorResult == nil)
            .opacity(viewModel.calculatorResult == nil ? 0.5 : 1)
        }
    }

    @ViewBuilder
    private var resultText: some View {
        if let result = viewModel.calculatorResult {
            Text("= \(result)")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(FlowTheme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        } else if hasExpression {
            Text("Check the expression")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        } else {
            Text("= —")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    private func displayToken(_ token: String) -> String {
        switch token {
        case "*": return "×"
        case "/": return "÷"
        case "-": return "−"
        default: return token
        }
    }
}
