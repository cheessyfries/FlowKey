import SwiftUI
import SwiftData
import UIKit
import Combine

enum UtilityPanel: String, CaseIterable, Identifiable {
    case clipboard
    case voice
    case translator
    case calculator

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clipboard: return "Clipboard Vault"
        case .voice: return "Smart Voice"
        case .translator: return "Instant Translator"
        case .calculator: return "Calculator & Macros"
        }
    }

    var shortTitle: String {
        switch self {
        case .clipboard: return "Clips"
        case .voice: return "Voice"
        case .translator: return "Translate"
        case .calculator: return "Calc"
        }
    }

    var iconName: String {
        switch self {
        case .clipboard: return "doc.on.clipboard"
        case .voice: return "waveform"
        case .translator: return "character.bubble"
        case .calculator: return "function"
        }
    }
}

enum TranslationTarget: String, CaseIterable, Identifiable {
    case spanish = "es"
    case french = "fr"
    case japanese = "ja"
    case german = "de"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .spanish: return "Spanish"
        case .french: return "French"
        case .japanese: return "Japanese"
        case .german: return "German"
        }
    }

    var language: Locale.Language {
        Locale.Language(identifier: rawValue)
    }
}

enum TextEntryTarget: Equatable {
    case document
    case translator
    case calculator
}

struct AlternatePopup: Identifiable, Equatable {
    let id = UUID()
    let keyID: String
    let title: String
    let options: [String]
    let anchor: CGRect
}

struct KeyboardTextActions {
    var insertText: (String) -> Void
    var deleteBackward: () -> Void
    var adjustCursor: (Int) -> Void
    var contextBeforeInput: () -> String?
    var advanceInputMode: () -> Void
    var openDictation: () -> Void
}

private struct PendingAutocorrection {
    let original: String
    let corrected: String
    let delimiter: String
}

@MainActor
final class KeyboardViewModel: ObservableObject {
    // MARK: - Published UI state

    @Published var mode: KeyboardMode = .letters
    @Published var isShifted = false
    @Published var activePanel: UtilityPanel?
    @Published var inputTarget: TextEntryTarget = .document
    @Published var suggestions: [KeyboardSuggestion] = []
    @Published var pressedKeyID: String?
    @Published var alternates: AlternatePopup?
    @Published var statusMessage: String?

    @Published var clipboardItems: [ClipboardItem] = []
    @Published var snippets: [QuickSnippet] = []
    @Published var latestDictation: DictationDraft?

    @Published var translationInput = ""
    @Published var translationTarget: TranslationTarget = .spanish
    @Published var translationOutput = ""
    @Published var isTranslating = false
    @Published var translationError: String?

    @Published var calculatorExpression = ""
    @Published var calculatorResult: String?

    // MARK: - Private state

    var textActions: KeyboardTextActions?

    /// Replaced with a fresh context on each refresh so the extension reads
    /// the latest rows written by the companion app through the shared store.
    private var modelContext: ModelContext
    private let suggestionProvider = SuggestionProvider.shared

    private var currentWord = ""
    private var pendingAutocorrection: PendingAutocorrection?
    private var statusTask: Task<Void, Never>?

    // Touch tracking
    private var activeKey: KeySpec?
    private var initialKey: KeySpec?
    private var activeFrames: [String: CGRect] = [:]
    private var touchStart: CGPoint = .zero
    private var spaceCursorOffset = 0
    private var backspaceWordCount = 0
    private var backspaceSwipeHandled = false
    private var didLongPress = false

    private static let sentencePunctuation: Set<String> = [".", ",", "!", "?", ";", ":"]

    // MARK: - Lifecycle

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        self.suggestions = suggestionProvider.suggestions(for: "", previousWord: nil)
    }

    func refreshSharedData(captureClipboard: Bool) {
        modelContext = Persistence.makeContext()
        ClipboardVault.seedDefaultSnippetsIfNeeded(context: modelContext)
        if captureClipboard {
            _ = ClipboardVault.capturePasteboardIfNeeded(context: modelContext)
        }
        clipboardItems = ClipboardVault.fetchItems(context: modelContext)
        snippets = ClipboardVault.fetchSnippets(context: modelContext)
        latestDictation = DictationInbox.latest()
        updateSuggestions()
    }

    func refreshClipboard(capture: Bool) {
        modelContext = Persistence.makeContext()
        if capture {
            _ = ClipboardVault.capturePasteboardIfNeeded(context: modelContext)
        }
        clipboardItems = ClipboardVault.fetchItems(context: modelContext)
    }

    func refreshDictation() {
        latestDictation = DictationInbox.latest()
    }

    func flashStatus(_ text: String) {
        statusMessage = text
        statusTask?.cancel()
        statusTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            self?.statusMessage = nil
        }
    }

    // MARK: - Panels

    func togglePanel(_ panel: UtilityPanel) {
        alternates = nil
        if activePanel == panel {
            closeActivePanel()
            return
        }

        if activePanel == .translator, panel != .translator {
            isTranslating = false
        }

        activePanel = panel
        switch panel {
        case .clipboard:
            inputTarget = .document
            refreshClipboard(capture: true)
        case .voice:
            inputTarget = .document
            refreshDictation()
        case .translator:
            inputTarget = .translator
            isTranslating = false
        case .calculator:
            inputTarget = .calculator
            evaluateCalculator()
        }
        updateSuggestions()
        KeyboardHaptics.tap()
    }

    func closeActivePanel() {
        alternates = nil
        activePanel = nil
        inputTarget = .document
        isTranslating = false
        updateSuggestions()
    }

    func beginEditingTranslator() {
        inputTarget = .translator
    }

    func beginEditingCalculator() {
        inputTarget = .calculator
    }

    func openDictationInApp() {
        alternates = nil
        textActions?.openDictation()
    }

    // MARK: - Clipboard vault

    func insertVaultItem(_ item: ClipboardItem) {
        pendingAutocorrection = nil
        textActions?.insertText(item.content)
        updateSuggestions()
        KeyboardHaptics.tap()
        flashStatus("Inserted from vault")
    }

    // MARK: - Voice draft

    func insertLatestDictation() {
        guard let draft = latestDictation ?? DictationInbox.latest() else { return }
        pendingAutocorrection = nil
        textActions?.insertText(draft.text)
        DictationInbox.clear(id: draft.id)
        latestDictation = nil
        updateSuggestions()
        KeyboardHaptics.tap()
        flashStatus("Dictation inserted")
    }

    func clearLatestDictation() {
        DictationInbox.clear(id: latestDictation?.id)
        latestDictation = nil
        KeyboardHaptics.tap()
    }

    // MARK: - Translator

    func pasteIntoTranslator() {
        guard let raw = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            flashStatus("Clipboard has no text")
            return
        }
        translationInput = raw
        translationOutput = ""
        translationError = nil
        inputTarget = .translator
        KeyboardHaptics.tap()
    }

    func clearTranslator() {
        translationInput = ""
        translationOutput = ""
        translationError = nil
        inputTarget = .translator
        KeyboardHaptics.tap()
    }

    func markTranslationStarted() {
        isTranslating = true
        translationError = nil
        translationOutput = ""
    }

    func finishTranslation(_ text: String) {
        isTranslating = false
        translationOutput = text
        translationError = nil
    }

    func failTranslation(_ message: String) {
        isTranslating = false
        translationError = message
    }

    func insertTranslation() {
        let text = translationOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        pendingAutocorrection = nil
        textActions?.insertText(text)
        translationInput = ""
        translationOutput = ""
        translationError = nil
        closeActivePanel()
        KeyboardHaptics.tap()
        flashStatus("Translation inserted")
    }

    // MARK: - Calculator

    func appendCalculatorToken(_ token: String) {
        inputTarget = .calculator
        calculatorExpression += token
        evaluateCalculator()
        KeyboardHaptics.tap()
    }

    func clearCalculator() {
        calculatorExpression = ""
        calculatorResult = nil
        inputTarget = .calculator
        KeyboardHaptics.tap()
    }

    func evaluateCalculator() {
        let expression = calculatorExpression.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !expression.isEmpty else {
            calculatorResult = nil
            return
        }
        if let value = CalculatorEngine.evaluate(expression) {
            calculatorResult = CalculatorEngine.format(value)
        } else {
            calculatorResult = nil
        }
    }

    func insertCalculatorResult() {
        guard let result = calculatorResult, !result.isEmpty else { return }
        pendingAutocorrection = nil
        textActions?.insertText(result)
        calculatorExpression = ""
        calculatorResult = nil
        closeActivePanel()
        KeyboardHaptics.tap()
        flashStatus("Result inserted")
    }

    /// Macro pills insert their saved expansion straight into the active field
    /// and return the keyboard to the normal QWERTY view.
    func insertSnippet(_ snippet: QuickSnippet) {
        let text = snippet.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        pendingAutocorrection = nil
        textActions?.insertText(text)
        closeActivePanel()
        KeyboardHaptics.tap()
        flashStatus("Inserted macro")
    }

    // MARK: - Key taps

    func handleTap(on key: KeySpec) {
        alternates = nil
        switch key.kind {
        case .character, .number, .symbol:
            typeKey(key)
        case .shift:
            isShifted.toggle()
        case .backspace:
            handleBackspace()
        case .mode:
            mode = mode == .letters ? .symbols : .letters
            isShifted = false
        case .globe:
            textActions?.advanceInputMode()
        case .space:
            handleSpace()
        case .returnKey:
            handleReturn()
        }
    }

    private func typeKey(_ key: KeySpec) {
        let isShiftedLetter = key.kind == .character && mode == .letters && isShifted
        let output = isShiftedLetter ? key.output.uppercased() : key.output

        if key.kind == .symbol, inputTarget == .document, Self.sentencePunctuation.contains(key.output) {
            handleDocumentPunctuation(key.output)
        } else {
            insertIntoTarget(output)
        }

        if isShiftedLetter {
            isShifted = false
        }
    }

    private func insertIntoTarget(_ text: String) {
        switch inputTarget {
        case .document:
            pendingAutocorrection = nil
            textActions?.insertText(text)
            updateSuggestions()
        case .translator:
            translationInput += text
            translationOutput = ""
            translationError = nil
        case .calculator:
            calculatorExpression += text
            evaluateCalculator()
        }
    }

    private func handleSpace() {
        switch inputTarget {
        case .translator:
            translationInput += " "
            translationOutput = ""
            translationError = nil
        case .calculator:
            evaluateCalculator()
        case .document:
            pendingAutocorrection = nil
            let before = contextBefore()
            let word = Self.trailingWord(in: before)

            if let expansion = snippetExpansion(for: word) {
                replace(word: word, with: expansion, suffix: " ")
            } else if let corrected = suggestionProvider.correction(for: word) {
                replace(word: word, with: corrected, suffix: " ")
                pendingAutocorrection = PendingAutocorrection(
                    original: word,
                    corrected: corrected,
                    delimiter: " "
                )
            } else {
                textActions?.insertText(" ")
            }
            updateSuggestions()
        }
    }

    private func handleDocumentPunctuation(_ punctuation: String) {
        pendingAutocorrection = nil
        let before = contextBefore()
        let word = Self.trailingWord(in: before)

        if let expansion = snippetExpansion(for: word) {
            replace(word: word, with: expansion, suffix: punctuation)
        } else if let corrected = suggestionProvider.correction(for: word) {
            replace(word: word, with: corrected, suffix: punctuation)
            pendingAutocorrection = PendingAutocorrection(
                original: word,
                corrected: corrected,
                delimiter: punctuation
            )
        } else {
            textActions?.insertText(punctuation)
        }
        updateSuggestions()
    }

    private func handleBackspace() {
        switch inputTarget {
        case .translator:
            if !translationInput.isEmpty {
                translationInput.removeLast()
            }
            translationOutput = ""
            translationError = nil

        case .calculator:
            if !calculatorExpression.isEmpty {
                calculatorExpression.removeLast()
            }
            evaluateCalculator()

        case .document:
            if let pending = pendingAutocorrection {
                let expectedEnding = pending.corrected + pending.delimiter
                if contextBefore().hasSuffix(expectedEnding) {
                    pendingAutocorrection = nil
                    for _ in 0..<(pending.corrected.count + pending.delimiter.count) {
                        textActions?.deleteBackward()
                    }
                    textActions?.insertText(pending.original)
                    updateSuggestions()
                    return
                }
                pendingAutocorrection = nil
            }

            textActions?.deleteBackward()
            updateSuggestions()
        }
    }

    private func handleReturn() {
        switch inputTarget {
        case .document:
            pendingAutocorrection = nil
            textActions?.insertText("\n")
            updateSuggestions()
        case .translator:
            translationInput += "\n"
            translationOutput = ""
            translationError = nil
        case .calculator:
            evaluateCalculator()
        }
    }

    // MARK: - Suggestions and autocorrection

    func acceptSuggestion(_ suggestion: KeyboardSuggestion) {
        guard inputTarget == .document else { return }
        pendingAutocorrection = nil

        switch suggestion.action {
        case .replaceWord(let word):
            let wordBeforeCursor = Self.trailingWord(in: contextBefore())
            replace(word: wordBeforeCursor, with: word, suffix: " ")

        case .append(let addition):
            let before = contextBefore()
            let needsLeadingSpace = !(before.isEmpty || before.last?.isWhitespace == true)
            textActions?.insertText((needsLeadingSpace ? " " : "") + addition + " ")
        }

        updateSuggestions()
        KeyboardHaptics.tap()
    }

    private func updateSuggestions() {
        guard inputTarget == .document else {
            suggestions = []
            return
        }
        let before = contextBefore()
        let context = Self.parseContext(before)
        currentWord = context.current
        suggestions = suggestionProvider.suggestions(for: context.current, previousWord: context.previous)
    }

    private func contextBefore() -> String {
        textActions?.contextBeforeInput() ?? ""
    }

    private func snippetExpansion(for word: String) -> String? {
        let key = word.lowercased()
        guard !key.isEmpty else { return nil }
        return snippets.first(where: { !$0.trigger.isEmpty && $0.trigger.lowercased() == key })?.content
    }

    private func replace(word: String, with replacement: String, suffix: String) {
        guard let actions = textActions else { return }
        for _ in 0..<word.count {
            actions.deleteBackward()
        }
        actions.insertText(replacement + suffix)
    }

    /// Returns the letters/apostrophes directly before the cursor and the word
    /// before that one (used for next-word predictions).
    static func parseContext(_ before: String) -> (current: String, previous: String?) {
        let current = trailingWord(in: before)
        let prefix = current.isEmpty ? before : String(before.dropLast(current.count))
        let previousRaw = prefix.split(whereSeparator: { $0.isWhitespace }).last.map(String.init) ?? ""
        let previous = previousRaw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet.letters.inverted)
        return (current, previous.isEmpty ? nil : previous)
    }

    static func trailingWord(in text: String) -> String {
        let allowed = CharacterSet.letters.union(CharacterSet(charactersIn: "'’"))
        var characters: [Character] = []
        for character in text.reversed() {
            if character.unicodeScalars.allSatisfy({ allowed.contains($0) }) {
                characters.append(character)
            } else {
                break
            }
        }
        return String(characters.reversed())
    }

    // MARK: - Dynamic hit-box weights

    var hitTestPrefix: String {
        switch inputTarget {
        case .document: return currentWord
        case .translator: return Self.trailingWord(in: translationInput)
        case .calculator: return ""
        }
    }

    func predictionWeight(for key: KeySpec) -> Double {
        guard mode == .letters, key.kind == .character, let letter = key.output.lowercased().first else {
            return 0
        }
        return KeyboardLanguageModel.expansionWeight(for: hitTestPrefix, letter: letter)
    }

    // MARK: - Touch events from the UIKit capture layer

    func beganTouch(at point: CGPoint, layout: KeyboardLayout) {
        alternates = nil
        didLongPress = false
        touchStart = point
        spaceCursorOffset = 0
        backspaceWordCount = 0
        backspaceSwipeHandled = false
        activeFrames = layout.frames

        let key = layout.key(at: point, prefix: hitTestPrefix)
        initialKey = key
        activeKey = key
        pressedKeyID = key?.id
        if key != nil {
            KeyboardHaptics.tap()
        }
    }

    func movedTouch(to point: CGPoint, layout: KeyboardLayout) {
        guard alternates == nil, !didLongPress, let startKey = initialKey else {
            return
        }

        if startKey.kind == .space {
            let deltaX = point.x - touchStart.x
            let step: CGFloat = 12
            let offset = Int((deltaX / step).rounded(.towardZero))
            let change = offset - spaceCursorOffset
            if change != 0 {
                pendingAutocorrection = nil
                textActions?.adjustCursor(change)
                spaceCursorOffset = offset
                KeyboardHaptics.tap()
            }
            return
        }

        if startKey.kind == .backspace {
            let deltaX = point.x - touchStart.x
            let targetWordCount = deltaX <= -28 ? max(1, Int((-deltaX - 28) / 42) + 1) : 0
            while backspaceWordCount < targetWordCount {
                pendingAutocorrection = nil
                deleteWordBackward()
                backspaceWordCount += 1
                backspaceSwipeHandled = true
                KeyboardHaptics.tap()
            }
            return
        }

        // Normal keys: the key under the finger can change while sliding.
        let key = layout.key(at: point, prefix: hitTestPrefix)
        if let key {
            if key.id != activeKey?.id {
                activeKey = key
                pressedKeyID = key.id
                KeyboardHaptics.tap()
            }
        } else {
            activeKey = nil
            pressedKeyID = nil
        }
    }

    func endedTouch(at point: CGPoint, layout: KeyboardLayout) {
        defer {
            pressedKeyID = nil
            activeKey = nil
            initialKey = nil
            spaceCursorOffset = 0
            backspaceWordCount = 0
            backspaceSwipeHandled = false
            didLongPress = false
        }

        guard alternates == nil, !didLongPress, let startKey = initialKey else { return }

        if startKey.kind == .space {
            if abs(point.x - touchStart.x) >= 8 {
                return
            }
            handleTap(on: startKey)
            return
        }

        if startKey.kind == .backspace {
            if !backspaceSwipeHandled {
                handleTap(on: startKey)
            }
            return
        }

        if let finalKey = layout.key(at: point, prefix: hitTestPrefix) ?? activeKey {
            handleTap(on: finalKey)
        }
    }

    func cancelledTouch() {
        pressedKeyID = nil
        activeKey = nil
        initialKey = nil
        didLongPress = false
        spaceCursorOffset = 0
        backspaceWordCount = 0
        backspaceSwipeHandled = false
    }

    func handleLongPress() {
        guard alternates == nil, !didLongPress, let key = activeKey, let frame = activeFrames[key.id] else {
            return
        }
        let options = KeyboardAlternates.options(for: key)
        guard !options.isEmpty else { return }

        didLongPress = true
        pressedKeyID = nil
        alternates = AlternatePopup(keyID: key.id, title: key.label, options: options, anchor: frame)
        KeyboardHaptics.longPress()
    }

    func chooseAlternate(_ option: String) {
        alternates = nil
        let shouldUppercase = mode == .letters && isShifted
        let text = shouldUppercase
            ? String(option.prefix(1)).uppercased() + String(option.dropFirst())
            : option

        if inputTarget == .document {
            pendingAutocorrection = nil
            textActions?.insertText(text)
            updateSuggestions()
        } else {
            insertIntoTarget(text)
        }

        if shouldUppercase {
            isShifted = false
        }
        KeyboardHaptics.tap()
    }

    private func deleteWordBackward() {
        let before = contextBefore()
        guard !before.isEmpty else { return }

        var deleteCount = 0
        for character in before.reversed() {
            if character.isWhitespace {
                deleteCount += 1
            } else {
                break
            }
        }

        let withoutTrailingSpaces = String(before.dropLast(deleteCount))
        for character in withoutTrailingSpaces.reversed() {
            if character.isWhitespace { break }
            deleteCount += 1
        }

        if deleteCount == 0 {
            textActions?.deleteBackward()
        } else {
            for _ in 0..<deleteCount {
                textActions?.deleteBackward()
            }
        }
        updateSuggestions()
    }
}

enum KeyboardHaptics {
    static func tap() {
        guard AppGroup.hapticsEnabled else { return }
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.55)
    }

    static func longPress() {
        guard AppGroup.hapticsEnabled else { return }
        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.prepare()
        generator.impactOccurred(intensity: 0.8)
    }
}
