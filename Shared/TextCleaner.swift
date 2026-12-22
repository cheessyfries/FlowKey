import Foundation

/// Local, offline cleanup for dictated text: removes common filler words,
/// tidies spacing, fixes the pronoun "I", capitalizes sentences, and adds
/// closing punctuation.
enum TextCleaner {
    static func clean(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }

        // Remove common spoken fillers, including a trailing comma and spaces.
        text = replacing(
            #"\b(?:um+|uh+|erm+|hmm+|you know|sort of|kind of|like)\b[,]?\s*"#,
            in: text,
            with: ""
        )

        text = replacing(#"\s+([,.!?;:])"#, in: text, with: "$1")
        text = replacing(#"\s{2,}"#, in: text, with: " ")
        text = replacing(#"\bi\b"#, in: text, with: "I")
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty else { return "" }

        text = capitalizeSentenceStarts(text)

        let terminals: Set<Character> = [".", "!", "?"]
        if let last = text.last, !terminals.contains(last) {
            if last == "," || last == ";" || last == ":" {
                text.removeLast()
                text = text.trimmingCharacters(in: .whitespaces)
            }
            text += "."
        }

        return text
    }

    private static func replacing(_ pattern: String, in text: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return text
        }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: template)
    }

    private static func capitalizeSentenceStarts(_ text: String) -> String {
        var result = ""
        var capitalizeNext = true

        for character in text {
            if capitalizeNext, character.isLetter {
                result += String(character).uppercased()
                capitalizeNext = false
            } else {
                result.append(character)
            }

            if character == "." || character == "!" || character == "?" {
                capitalizeNext = true
            }
        }

        return result
    }
}
