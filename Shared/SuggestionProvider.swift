import Foundation
import UIKit

struct KeyboardSuggestion: Identifiable, Equatable {
    enum Action: Equatable {
        /// Replace the word before the cursor, then add a space.
        case replaceWord(String)
        /// Add these words after the cursor, with correct spacing.
        case append(String)
    }

    let title: String
    let action: Action

    var id: String {
        switch action {
        case .replaceWord(let word): return "replace-\(word)"
        case .append(let word): return "append-\(word)"
        }
    }
}

/// Native predictive bar, completions, and autocorrection powered by UITextChecker.
final class SuggestionProvider {
    static let shared = SuggestionProvider()

    private let language = "en_US"
    private init() {}

    /// Always returns three suggestions for the predictive bar.
    func suggestions(for word: String, previousWord: String?) -> [KeyboardSuggestion] {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            return emptyWordSuggestions(previousWord: previousWord)
        }

        let checker = UITextChecker()
        let fullRange = NSRange(location: 0, length: (trimmed as NSString).length)
        var replacementCandidates: [String] = []

        let misspelledRange = checker.rangeOfMisspelledWord(
            in: trimmed,
            range: fullRange,
            startingAt: 0,
            wrap: false,
            language: language
        )
        if misspelledRange.location != NSNotFound,
           let guesses = checker.guesses(forWordRange: misspelledRange, in: trimmed, language: language) {
            replacementCandidates.append(contentsOf: guesses.filter { !$0.contains(" ") && !$0.isEmpty })
        }

        if let completions = checker.completions(
            forPartialWordRange: fullRange,
            in: trimmed,
            language: language
        ) {
            // UITextChecker does not guarantee a useful order, so prefer shorter
            // completions first. They are usually the more common words.
            let ranked = completions.sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count < rhs.count }
                return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
            }
            replacementCandidates.append(contentsOf: ranked)
        }

        if replacementCandidates.isEmpty,
           let guesses = checker.guesses(forWordRange: fullRange, in: trimmed, language: language) {
            replacementCandidates.append(contentsOf: guesses.filter { !$0.contains(" ") && !$0.isEmpty })
        }

        var result: [KeyboardSuggestion] = []
        var seen = Set<String>()
        seen.insert(trimmed.lowercased())

        for rawCandidate in replacementCandidates where result.count < 3 {
            let candidate = matchCase(rawCandidate, to: trimmed)
            guard seen.insert(candidate.lowercased()).inserted else { continue }
            result.append(KeyboardSuggestion(title: candidate, action: .replaceWord(candidate)))
        }

        if result.count < 3 {
            for rawNext in KeyboardLanguageModel.nextWords(after: trimmed) where result.count < 3 {
                let next = formatAppend(rawNext, after: trimmed)
                guard !next.isEmpty, seen.insert(next.lowercased()).inserted else { continue }
                result.append(KeyboardSuggestion(title: next, action: .append(next)))
            }
        }

        return result
    }

    /// Returns a correction when the whole word is misspelled, or nil when the
    /// word is valid (or too short / all caps) and should be left alone.
    func correction(for word: String) -> String? {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else { return nil }
        guard trimmed.rangeOfCharacter(from: .letters) != nil else { return nil }
        if trimmed.count > 1, trimmed == trimmed.uppercased(), trimmed != trimmed.lowercased() {
            return nil
        }

        let checker = UITextChecker()
        let fullRange = NSRange(location: 0, length: (trimmed as NSString).length)
        let misspelledRange = checker.rangeOfMisspelledWord(
            in: trimmed,
            range: fullRange,
            startingAt: 0,
            wrap: false,
            language: language
        )
        guard misspelledRange.location != NSNotFound, misspelledRange.length == fullRange.length else {
            return nil
        }

        guard let guesses = checker.guesses(forWordRange: misspelledRange, in: trimmed, language: language),
              let first = guesses.first(where: { !$0.contains(" ") && !$0.isEmpty }) else {
            return nil
        }

        let corrected = matchCase(first, to: trimmed)
        guard corrected.caseInsensitiveCompare(trimmed) != .orderedSame else { return nil }
        return corrected
    }

    // MARK: - Helpers

    private func emptyWordSuggestions(previousWord: String?) -> [KeyboardSuggestion] {
        var result: [KeyboardSuggestion] = []
        var seen = Set<String>()
        let context = previousWord?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        for rawNext in KeyboardLanguageModel.nextWords(after: previousWord) where result.count < 3 {
            let next = formatAppend(rawNext, after: context)
            guard !next.isEmpty, seen.insert(next.lowercased()).inserted else { continue }
            result.append(KeyboardSuggestion(title: next, action: .append(next)))
        }
        return result
    }

    private func matchCase(_ candidate: String, to word: String) -> String {
        guard let first = word.first else { return candidate }
        if word.count > 1, word == word.uppercased(), word != word.lowercased() {
            return candidate.uppercased()
        }
        if first.isUppercase {
            return String(candidate.prefix(1)).uppercased() + String(candidate.dropFirst())
        }
        return candidate
    }

    /// Formats a next-word prediction for the context. A word after an existing
    /// word stays lowercase unless it is "I" or already an acronym.
    private func formatAppend(_ candidate: String, after context: String) -> String {
        let trimmed = context.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            if candidate == "I" { return candidate }
            return String(candidate.prefix(1)).uppercased() + String(candidate.dropFirst())
        }
        if candidate == "I" { return candidate }
        if candidate.count > 1, candidate == candidate.uppercased(), candidate != candidate.lowercased() {
            return candidate.lowercased()
        }
        return String(candidate.prefix(1)).lowercased() + String(candidate.dropFirst())
    }
}
