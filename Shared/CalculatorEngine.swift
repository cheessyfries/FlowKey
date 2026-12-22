import Foundation

/// Small recursive-descent arithmetic evaluator. It supports + - * /,
/// parentheses, decimals, unary signs, and postfix percent. No third-party
/// expression parser or NSExpression format string is used.
enum CalculatorEngine {
    static func evaluate(_ expression: String) -> Double? {
        var parser = Parser(normalized: normalize(expression))
        guard let value = parser.parseExpression(), parser.isAtEnd, value.isFinite else {
            return nil
        }
        return value
    }

    static func format(_ value: Double) -> String {
        guard value.isFinite else { return "" }
        if value == 0 { return "0" }

        let rounded = value.rounded()
        if abs(value - rounded) < 1e-9, abs(value) < 1e15 {
            return String(format: "%.0f", locale: Locale(identifier: "en_US_POSIX"), rounded)
        }
        return String(format: "%.10g", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    private static func normalize(_ expression: String) -> String {
        var text = expression
        text = text.replacingOccurrences(of: "×", with: "*")
        text = text.replacingOccurrences(of: "÷", with: "/")
        text = text.replacingOccurrences(of: "−", with: "-")
        text = text.replacingOccurrences(of: "–", with: "-")
        text = text.replacingOccurrences(of: ",", with: "")
        text = text.filter { !$0.isWhitespace }
        return text
    }

    private struct Parser {
        let characters: [Character]
        var index = 0

        init(normalized: String) {
            characters = Array(normalized)
        }

        var isAtEnd: Bool { index >= characters.count }

        mutating func parseExpression() -> Double? {
            guard var value = parseTerm() else { return nil }
            while let op = peek(), op == "+" || op == "-" {
                index += 1
                guard let rhs = parseTerm() else { return nil }
                value = op == "+" ? value + rhs : value - rhs
            }
            return value
        }

        private mutating func parseTerm() -> Double? {
            guard var value = parseFactor() else { return nil }
            while let op = peek(), op == "*" || op == "/" {
                index += 1
                guard let rhs = parseFactor() else { return nil }
                if op == "*" {
                    value *= rhs
                } else {
                    guard rhs != 0 else { return nil }
                    value /= rhs
                }
            }
            return value
        }

        private mutating func parseFactor() -> Double? {
            guard var value = parseUnary() else { return nil }
            while peek() == "%" {
                index += 1
                value /= 100
            }
            return value
        }

        private mutating func parseUnary() -> Double? {
            if let op = peek(), op == "+" || op == "-" {
                index += 1
                guard let value = parseUnary() else { return nil }
                return op == "-" ? -value : value
            }
            return parsePrimary()
        }

        private mutating func parsePrimary() -> Double? {
            guard let character = peek() else { return nil }

            if character == "(" {
                index += 1
                guard let value = parseExpression(), peek() == ")" else { return nil }
                index += 1
                return value
            }

            return parseNumber()
        }

        private mutating func parseNumber() -> Double? {
            let start = index
            var sawDigit = false
            var sawDot = false

            while index < characters.count {
                let character = characters[index]
                if character.isNumber {
                    sawDigit = true
                    index += 1
                } else if character == ".", !sawDot {
                    sawDot = true
                    index += 1
                } else {
                    break
                }
            }

            guard sawDigit, start < index else { return nil }
            return Double(String(characters[start..<index]))
        }

        private func peek() -> Character? {
            index < characters.count ? characters[index] : nil
        }
    }
}
