import Foundation
import CoreGraphics

/// Embedded English letter-bigram and word-prefix frequency tables.
///
/// The keyboard engine uses these tables to give likely next letters a larger
/// touch target. Counts are relative frequencies shaped for English typing,
/// not absolute corpus totals. They are intentionally bundled so the keyboard
/// works fully offline and without any third-party package.
enum KeyboardLanguageModel {
    /// Maximum extra touch radius as a fraction of the smaller key dimension.
    static let expansionStrength: CGFloat = 0.36

    // MARK: - Lookup

    /// Returns a 0...1 score for `letter` as the next letter after `prefix`.
    static func expansionWeight(for prefix: String, letter: Character) -> Double {
        let row = distribution(for: prefix)
        guard let maximum = row.values.max(), maximum > 0 else { return 0 }
        let value = row[String(letter).lowercased()] ?? 0
        return min(1, value / maximum)
    }

    /// Returns the relative frequency row for the longest matching word prefix.
    static func distribution(for prefix: String) -> [String: Double] {
        let cleaned = letterPrefix(prefix)
        guard !cleaned.isEmpty else { return [:] }

        let maximumLength = min(4, cleaned.count)
        for length in stride(from: maximumLength, through: 1, by: -1) {
            let suffix = String(cleaned.suffix(length))
            if let row = prefixTable[suffix] {
                return row
            }
        }

        if let last = cleaned.last, let row = bigramTable[String(last)] {
            return row
        }
        return [:]
    }

    /// Three next-word predictions for the predictive bar.
    static func nextWords(after word: String?) -> [String] {
        let key = (word ?? "")
            .lowercased()
            .trimmingCharacters(in: CharacterSet.letters.inverted)
        if let next = nextWordTable[key], !next.isEmpty {
            return next
        }
        return defaultNextWords
    }

    static let defaultNextWords = ["I", "The", "And", "You", "It"]

    private static func letterPrefix(_ text: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyz")
        let lowered = text.lowercased()
        let letters = lowered.filter { allowed.contains($0) }
        return String(letters.suffix(24))
    }

    // MARK: - Prefix table
    // Keys are lowercase word prefixes. Values are relative counts for the
    // letter that follows the prefix inside the same word.

    private static let prefixTable: [String: [String: Double]] = [
        "t": ["h": 35, "o": 18, "i": 14, "e": 10, "a": 8, "r": 6, "w": 4, "u": 3, "y": 2],
        "th": ["e": 60, "a": 14, "i": 12, "o": 9, "r": 8, "u": 5, "y": 4, "s": 2],
        "the": ["r": 10, "n": 8, "s": 5, "m": 4, "i": 3, "y": 3, "o": 2, "a": 2],
        "ther": ["e": 10, "a": 4, "m": 3, "o": 2],
        "a": ["n": 25, "r": 18, "t": 15, "l": 12, "b": 10, "c": 8, "s": 8, "f": 5, "g": 5, "i": 5, "d": 4, "m": 4, "p": 4, "v": 3, "w": 3, "y": 2, "u": 2, "k": 2],
        "an": ["d": 30, "t": 12, "s": 10, "c": 8, "o": 7, "a": 6, "i": 6, "n": 5, "g": 4, "k": 3, "y": 3],
        "in": ["g": 30, "t": 24, "s": 10, "c": 8, "d": 8, "f": 6, "n": 5, "e": 4, "a": 3, "o": 3, "v": 3, "k": 2, "h": 2],
        "ing": ["s": 10, "t": 6, "l": 3, "e": 2, "r": 2, "i": 1],
        "i": ["n": 30, "t": 18, "c": 12, "o": 10, "s": 10, "r": 8, "l": 8, "d": 7, "m": 6, "e": 6, "a": 5, "g": 5, "v": 4, "f": 4, "p": 3, "b": 3, "k": 3, "q": 2, "u": 2],
        "re": ["a": 14, "s": 12, "t": 10, "c": 9, "p": 8, "f": 7, "l": 6, "m": 6, "n": 5, "d": 5, "g": 4, "i": 4, "v": 3, "e": 3],
        "rea": ["l": 12, "c": 8, "d": 6, "s": 5, "r": 4, "t": 3, "n": 3],
        "e": ["r": 28, "n": 22, "s": 20, "d": 18, "a": 14, "l": 12, "c": 12, "m": 9, "v": 9, "x": 8, "p": 8, "t": 8, "f": 6, "g": 6, "w": 5, "i": 5, "y": 5, "o": 4, "b": 4, "h": 3, "u": 3],
        "er": ["s": 14, "e": 10, "a": 8, "i": 8, "o": 7, "y": 6, "r": 5, "t": 5, "n": 4, "c": 4, "m": 4, "v": 3],
        "s": ["t": 28, "e": 18, "a": 15, "i": 14, "o": 12, "h": 10, "u": 9, "s": 8, "p": 7, "c": 6, "y": 6, "k": 5, "m": 5, "l": 4, "n": 4, "w": 4, "f": 3, "r": 3, "d": 3, "b": 3],
        "st": ["a": 16, "e": 12, "i": 10, "o": 10, "r": 8, "u": 6, "y": 5, "h": 4, "s": 3, "l": 3],
        "c": ["o": 24, "a": 18, "e": 14, "h": 12, "i": 10, "l": 9, "r": 8, "u": 7, "k": 6, "y": 4, "t": 5, "s": 3],
        "co": ["n": 16, "m": 12, "u": 9, "l": 8, "r": 8, "o": 6, "v": 5, "d": 5, "s": 4, "p": 4, "a": 4, "i": 4],
        "com": ["e": 12, "m": 10, "p": 8, "i": 6, "a": 4, "o": 3, "u": 3, "f": 2, "b": 2],
        "b": ["e": 26, "a": 15, "o": 15, "i": 12, "u": 12, "l": 11, "r": 9, "y": 7, "s": 4, "t": 4],
        "p": ["e": 22, "a": 16, "o": 16, "i": 14, "r": 14, "l": 10, "u": 9, "h": 9, "t": 7, "y": 5, "s": 5, "n": 3],
        "pre": ["s": 12, "v": 10, "f": 7, "d": 6, "c": 5, "t": 5, "p": 4, "m": 4],
        "f": ["o": 24, "i": 17, "a": 14, "e": 12, "r": 11, "u": 9, "t": 9, "f": 6, "l": 5, "y": 4, "s": 3, "h": 2],
        "w": ["a": 22, "i": 20, "e": 18, "h": 17, "o": 15, "n": 8, "s": 7, "r": 7, "d": 6, "t": 5],
        "wh": ["a": 16, "e": 14, "i": 12, "o": 10, "y": 8, "r": 3],
        "o": ["f": 24, "n": 21, "r": 21, "u": 19, "t": 18, "w": 15, "m": 14, "l": 12, "d": 11, "s": 10, "c": 9, "p": 8, "v": 7, "g": 5, "b": 6, "k": 5, "i": 4, "a": 4, "y": 3],
        "ou": ["t": 14, "r": 12, "l": 9, "n": 8, "s": 7, "g": 6, "c": 5, "d": 5, "b": 4, "a": 3],
        "m": ["e": 26, "a": 18, "i": 15, "o": 14, "u": 8, "p": 9, "b": 6, "y": 6, "s": 5, "m": 4],
        "n": ["d": 22, "t": 19, "e": 16, "a": 12, "i": 11, "o": 11, "s": 10, "g": 8, "c": 7, "u": 6, "y": 6, "n": 4, "k": 4, "f": 3],
        "h": ["e": 30, "i": 17, "a": 17, "o": 15, "u": 10, "y": 6, "r": 6, "t": 4, "s": 3, "m": 2],
        "d": ["e": 28, "i": 19, "a": 16, "o": 14, "u": 9, "r": 7, "s": 6, "y": 6, "l": 4, "n": 3, "g": 2],
        "de": ["s": 14, "a": 10, "c": 9, "f": 8, "t": 7, "p": 6, "l": 5, "m": 5, "n": 5, "d": 4, "r": 4, "v": 4, "b": 3, "e": 3],
        "l": ["e": 24, "i": 21, "a": 18, "o": 16, "y": 13, "u": 10, "l": 8, "d": 9, "t": 7, "s": 5, "c": 4, "v": 3, "p": 3, "m": 3],
        "g": ["o": 20, "e": 14, "a": 13, "i": 13, "h": 12, "r": 11, "u": 9, "n": 7, "s": 6, "t": 6, "y": 5],
        "y": ["o": 22, "e": 14, "a": 11, "i": 10, "s": 9, "t": 8, "m": 7, "p": 5, "r": 3, "l": 3],
        "u": ["n": 20, "r": 18, "t": 17, "s": 16, "l": 15, "a": 10, "p": 11, "e": 11, "d": 9, "i": 9, "m": 8, "c": 7, "g": 6, "b": 6],
        "un": ["d": 20, "t": 16, "i": 13, "c": 10, "a": 8, "e": 7, "f": 6, "s": 6, "p": 5, "l": 5, "m": 5, "n": 5, "g": 5, "b": 4, "k": 4, "w": 4, "r": 3, "o": 3],
        "v": ["e": 32, "i": 22, "a": 15, "o": 14, "y": 7, "u": 6, "r": 4, "s": 2],
        "k": ["e": 28, "i": 15, "a": 12, "n": 11, "o": 9, "s": 10, "y": 4, "l": 4, "u": 3, "r": 3, "t": 3],
        "j": ["o": 16, "u": 13, "a": 12, "e": 12, "i": 6],
        "q": ["u": 40],
        "x": ["t": 18, "i": 15, "p": 13, "e": 10, "a": 9, "c": 6],
        "z": ["e": 24, "i": 14, "a": 11, "o": 9, "y": 7],
        "yo": ["u": 20, "r": 6],
        "you": ["r": 10],
        "pl": ["e": 12, "a": 10, "i": 9, "o": 8, "u": 7, "r": 4],
        "pro": ["b": 10, "v": 8, "j": 6, "c": 5, "d": 5, "f": 4, "g": 4, "m": 4, "p": 4, "t": 4, "u": 4],
        "wor": ["k": 14, "d": 8, "l": 6, "t": 5, "s": 4, "n": 4],
        "work": ["i": 10, "e": 7, "s": 6, "f": 5, "p": 4],
        "hel": ["l": 14, "p": 10, "m": 5, "i": 3],
        "hell": ["o": 16],
        "be": ["a": 20, "e": 12, "i": 11, "o": 10, "t": 9, "c": 8, "f": 7, "g": 6, "h": 5, "l": 5, "n": 5, "r": 5, "s": 5, "v": 5, "y": 4],
        "bea": ["u": 12, "r": 8, "t": 7, "c": 6, "n": 5, "s": 4],
        "pe": ["o": 14, "r": 12, "a": 10, "n": 8, "c": 7, "d": 6, "t": 4]
    ]

    // MARK: - Common English bigram counts
    // Each row lists the most common followers for the given last letter.

    private static let bigramTable: [String: [String: Double]] = [
        "a": ["n": 90, "r": 55, "t": 50, "l": 45, "c": 40, "s": 38, "b": 32, "d": 30, "m": 28, "f": 25, "g": 24, "p": 22, "i": 18],
        "b": ["e": 85, "a": 48, "o": 48, "i": 40, "u": 38, "l": 35, "r": 30, "y": 25, "s": 12, "t": 10],
        "c": ["o": 75, "a": 55, "e": 42, "h": 40, "i": 32, "l": 28, "r": 26, "u": 22, "k": 20, "t": 15],
        "d": ["e": 90, "i": 60, "a": 50, "o": 45, "u": 28, "r": 22, "s": 18, "y": 18, "l": 12, "n": 10],
        "e": ["r": 80, "n": 55, "s": 52, "d": 50, "a": 42, "l": 38, "c": 35, "t": 30, "v": 28, "m": 28, "x": 25, "p": 24],
        "f": ["o": 80, "i": 55, "a": 45, "e": 38, "r": 35, "u": 30, "t": 28, "f": 20, "l": 15, "y": 12],
        "g": ["o": 60, "e": 42, "a": 40, "i": 38, "h": 35, "r": 32, "u": 28, "n": 22, "s": 18, "t": 18],
        "h": ["e": 100, "i": 55, "a": 55, "o": 50, "u": 32, "r": 20, "y": 18, "t": 14, "s": 10],
        "i": ["n": 110, "t": 55, "c": 45, "o": 40, "s": 38, "r": 35, "l": 35, "d": 32, "m": 28, "e": 28],
        "j": ["o": 50, "u": 40, "a": 35, "e": 35, "i": 18],
        "k": ["e": 85, "i": 45, "a": 35, "n": 32, "s": 30, "o": 28, "y": 12, "l": 12],
        "l": ["e": 75, "i": 65, "a": 55, "o": 48, "y": 40, "u": 32, "d": 28, "l": 25, "t": 22, "s": 15],
        "m": ["e": 95, "a": 65, "i": 55, "o": 50, "p": 32, "u": 30, "b": 22, "y": 20, "s": 18, "m": 15],
        "n": ["d": 80, "t": 70, "e": 60, "a": 45, "i": 42, "o": 42, "s": 35, "g": 28, "c": 25, "u": 22],
        "o": ["f": 75, "n": 65, "r": 65, "u": 60, "t": 55, "w": 45, "m": 42, "l": 38, "d": 35, "s": 32],
        "p": ["e": 70, "a": 52, "o": 52, "i": 45, "r": 45, "l": 32, "h": 30, "u": 28, "t": 22, "y": 16],
        "q": ["u": 120],
        "r": ["e": 95, "a": 65, "i": 60, "o": 55, "t": 42, "s": 32, "n": 28, "r": 25, "d": 25, "y": 22],
        "s": ["t": 85, "e": 65, "a": 55, "i": 50, "o": 48, "h": 42, "u": 38, "s": 30, "p": 28, "c": 25],
        "t": ["h": 140, "e": 75, "i": 70, "o": 65, "a": 55, "r": 52, "s": 38, "u": 36, "y": 32, "t": 25],
        "u": ["n": 60, "r": 55, "t": 52, "s": 48, "l": 45, "p": 32, "e": 32, "a": 30, "d": 28, "i": 28],
        "v": ["e": 95, "i": 65, "a": 45, "o": 40, "y": 22, "u": 18, "r": 12, "s": 6],
        "w": ["a": 70, "i": 65, "e": 60, "h": 55, "o": 48, "n": 25, "s": 22, "r": 22, "d": 18, "t": 14],
        "x": ["t": 55, "i": 45, "p": 40, "e": 32, "a": 28, "c": 18],
        "y": ["o": 70, "e": 45, "a": 35, "i": 32, "s": 30, "t": 25, "m": 22, "p": 15, "r": 10, "l": 8],
        "z": ["e": 80, "i": 45, "a": 35, "o": 30, "y": 22, "z": 10]
    ]

    // MARK: - Next-word table

    private static let nextWordTable: [String: [String]] = [
        "i": ["am", "have", "will", "can", "was", "just", "think", "need"],
        "thank": ["you", "goodness", "you so much"],
        "thanks": ["for", "again", "so much"],
        "how": ["are", "is", "do", "did", "can"],
        "you": ["are", "can", "have", "will", "know", "were"],
        "we": ["are", "can", "will", "have", "need"],
        "they": ["are", "were", "have", "will", "can"],
        "he": ["is", "was", "has", "will", "can"],
        "she": ["is", "was", "has", "will", "can"],
        "it": ["is", "was", "will", "has", "looks"],
        "that": ["is", "was", "will", "would", "sounds"],
        "this": ["is", "was", "will", "looks", "should"],
        "there": ["is", "are", "was", "will", "you"],
        "what": ["is", "are", "was", "do", "time"],
        "when": ["are", "is", "will", "do", "you"],
        "where": ["are", "is", "did", "can", "you"],
        "who": ["is", "are", "was", "will", "did"],
        "why": ["is", "are", "did", "do", "not"],
        "can": ["you", "we", "i", "it", "be"],
        "could": ["you", "be", "we", "i", "have"],
        "would": ["you", "be", "like", "have", "love"],
        "should": ["be", "we", "i", "have", "not"],
        "will": ["be", "you", "have", "need", "send"],
        "do": ["you", "not", "we", "it", "that"],
        "did": ["you", "not", "we", "it", "that"],
        "are": ["you", "we", "they", "there", "not"],
        "is": ["it", "that", "this", "there", "not"],
        "was": ["it", "that", "this", "not", "a"],
        "have": ["a", "to", "you", "been", "not"],
        "has": ["been", "a", "to", "not", "the"],
        "need": ["to", "a", "you", "help", "more"],
        "want": ["to", "a", "you", "some", "more"],
        "going": ["to", "back", "home", "out"],
        "let": ["me", "us", "you", "them", "it"],
        "see": ["you", "if", "what", "the", "how"],
        "love": ["you", "it", "this", "that", "to"],
        "good": ["morning", "afternoon", "evening", "luck", "idea"],
        "nice": ["to", "work", "job", "idea", "day"],
        "sorry": ["for", "about", "to", "i"],
        "please": ["let", "send", "check", "confirm", "call"],
        "talk": ["to", "soon", "later", "about"],
        "back": ["to", "soon", "home", "in"],
        "on": ["my", "the", "a", "your", "it"],
        "at": ["the", "a", "least", "home", "work"],
        "in": ["the", "a", "my", "your", "this"],
        "to": ["the", "be", "do", "get", "see"],
        "for": ["the", "you", "a", "me", "your"],
        "and": ["I", "the", "then", "we", "it"],
        "but": ["I", "the", "it", "we", "you"],
        "so": ["I", "we", "you", "it", "that"],
        "no": ["problem", "worries", "way", "thanks", "need"],
        "yes": ["I", "please", "that", "of"],
        "hey": ["there", "team", "everyone"],
        "hi": ["there", "team", "everyone"],
        "time": ["to", "for", "and", "is"],
        "meeting": ["at", "today", "tomorrow", "is"],
        "today": ["at", "is", "we", "I"],
        "tomorrow": ["at", "morning", "is", "we"]
    ]
}
