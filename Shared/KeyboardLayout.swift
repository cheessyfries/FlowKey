import Foundation
import CoreGraphics

enum KeyboardMode: String {
    case letters
    case symbols
}

enum KeyKind: Equatable {
    case character
    case number
    case symbol
    case shift
    case backspace
    case mode
    case globe
    case space
    case returnKey
}

struct KeySpec: Identifiable, Equatable {
    let id: String
    let label: String
    let output: String
    let kind: KeyKind
    /// Width in layout units. The row is scaled to the available width.
    let width: CGFloat
}

/// Pure layout and hit-testing model for the FlowKey QWERTY grid.
///
/// Keys are drawn from `frames`, and touches are resolved through
/// `key(at:prefix:)`. That function does not use rigid button bounds: letter
/// frames grow with a weight from the embedded English prefix/bigram table.
struct KeyboardLayout {
    let size: CGSize
    let mode: KeyboardMode
    let keys: [KeySpec]
    let frames: [String: CGRect]

    static let numberRowHeight: CGFloat = 34
    static let rowHeight: CGFloat = 44
    static let rowSpacing: CGFloat = 5
    static let horizontalSpacing: CGFloat = 5
    static let touchPadding: CGFloat = 2.25
    static var gridHeight: CGFloat {
        numberRowHeight + rowHeight * 4 + rowSpacing * 4
    }

    static func build(size: CGSize, mode: KeyboardMode) -> KeyboardLayout {
        let rows = keys(for: mode)
        var allKeys: [KeySpec] = []
        var frames: [String: CGRect] = [:]

        let usableWidth = max(0, size.width)
        var y: CGFloat = 0

        for (rowIndex, row) in rows.enumerated() {
            let height = rowIndex == 0 ? numberRowHeight : rowHeight
            let totalWeight = row.reduce(CGFloat.zero) { $0 + $1.width }
            let gapsWidth = horizontalSpacing * CGFloat(max(0, row.count - 1))
            let unit = totalWeight > 0 ? max(0, (usableWidth - gapsWidth) / totalWeight) : 0

            var x: CGFloat = 0
            for key in row {
                let width = key.width * unit
                frames[key.id] = CGRect(x: x, y: y, width: width, height: height)
                allKeys.append(key)
                x += width + horizontalSpacing
            }
            y += height + rowSpacing
        }

        return KeyboardLayout(size: size, mode: mode, keys: allKeys, frames: frames)
    }

    /// Resolves a touch at an exact coordinate to the most likely key.
    /// Letters that are likely next after `prefix` get an expanded radius and
    /// a small tie-break bias. Special keys use only a small gap padding.
    func key(at point: CGPoint, prefix: String, expansionEnabled: Bool = true) -> KeySpec? {
        guard size.width > 0, size.height > 0 else { return nil }

        var bestKey: KeySpec?
        var bestScore = CGFloat.greatestFiniteMagnitude
        let cleanedPrefix = prefix

        for key in keys {
            guard let frame = frames[key.id] else { continue }

            var weight: CGFloat = 0
            if expansionEnabled, mode == .letters, key.kind == .character,
               let letter = key.output.lowercased().first {
                weight = CGFloat(KeyboardLanguageModel.expansionWeight(for: cleanedPrefix, letter: letter))
            }

            let boost = weight * KeyboardLanguageModel.expansionStrength * min(frame.width, frame.height)
            let halfWidth = frame.width / 2 + Self.touchPadding + boost
            let halfHeight = frame.height / 2 + Self.touchPadding + boost
            guard halfWidth > 0, halfHeight > 0 else { continue }

            let dx = abs(point.x - frame.midX)
            let dy = abs(point.y - frame.midY)
            guard dx <= halfWidth, dy <= halfHeight else { continue }

            let normalizedX = dx / halfWidth
            let normalizedY = dy / halfHeight
            let distance = (normalizedX * normalizedX + normalizedY * normalizedY).squareRoot()
            let score = distance - weight * 0.05

            if score < bestScore {
                bestScore = score
                bestKey = key
            }
        }

        return bestKey
    }

    // MARK: - Key rows

    private struct DraftKey {
        let label: String
        let output: String
        let kind: KeyKind
        let width: CGFloat
    }

    private static func keys(for mode: KeyboardMode) -> [[KeySpec]] {
        let draftRows = draftRows(for: mode)
        return draftRows.enumerated().map { rowIndex, row in
            row.enumerated().map { keyIndex, draft in
                KeySpec(
                    id: "\(mode.rawValue)-\(rowIndex)-\(keyIndex)-\(draft.label)",
                    label: draft.label,
                    output: draft.output,
                    kind: draft.kind,
                    width: draft.width
                )
            }
        }
    }

    private static func draftRows(for mode: KeyboardMode) -> [[DraftKey]] {
        let numberRow: [DraftKey] = "1234567890".map { character in
            let value = String(character)
            return DraftKey(label: value, output: value, kind: .number, width: 1)
        }

        let backspace = DraftKey(label: "delete.left", output: "", kind: .backspace, width: 1.3)
        let globe = DraftKey(label: "globe", output: "", kind: .globe, width: 0.9)
        let space = DraftKey(label: "space", output: " ", kind: .space, width: 4.2)
        let period = DraftKey(label: ".", output: ".", kind: .symbol, width: 1.0)
        let returnKey = DraftKey(label: "return", output: "\n", kind: .returnKey, width: 1.55)

        switch mode {
        case .letters:
            let row1 = characters("qwertyuiop", kind: .character)
            var row2 = characters("asdfghjkl", kind: .character)
            row2.append(DraftKey(label: "delete.left", output: "", kind: .backspace, width: 1.45))
            var row3: [DraftKey] = [
                DraftKey(label: "shift", output: "", kind: .shift, width: 1.25)
            ]
            row3.append(contentsOf: characters("zxcvbnm", kind: .character))
            row3.append(backspace)
            let row4: [DraftKey] = [
                DraftKey(label: "123", output: "123", kind: .mode, width: 1.35),
                globe,
                space,
                period,
                returnKey
            ]
            return [numberRow, row1, row2, row3, row4]

        case .symbols:
            let row1 = characters("[]{}#%^*+=", kind: .symbol)
            let row2 = characters("-/:;()$&@\"", kind: .symbol)
            var row3 = characters("_,?!'~\\|<>", kind: .symbol)
            row3.append(backspace)
            let row4: [DraftKey] = [
                DraftKey(label: "ABC", output: "ABC", kind: .mode, width: 1.35),
                globe,
                space,
                period,
                returnKey
            ]
            return [numberRow, row1, row2, row3, row4]
        }
    }

    private static func characters(_ string: String, kind: KeyKind) -> [DraftKey] {
        string.map { character in
            let value = String(character)
            return DraftKey(label: value, output: value, kind: kind, width: 1)
        }
    }
}

/// Long-press alternate characters and punctuation for keys.
enum KeyboardAlternates {
    static func options(for key: KeySpec) -> [String] {
        if key.kind == .character {
            switch key.output.lowercased() {
            case "a": return ["à", "á", "â", "ä", "å", "æ"]
            case "e": return ["é", "è", "ê", "ë"]
            case "i": return ["í", "ì", "î", "ï"]
            case "o": return ["ó", "ò", "ô", "ö", "õ", "ø"]
            case "u": return ["ú", "ù", "û", "ü"]
            case "n": return ["ñ"]
            case "c": return ["ç"]
            case "s": return ["ß", "š"]
            case "y": return ["ÿ"]
            case "z": return ["ž"]
            case "l": return ["ł"]
            default: return []
            }
        }

        if key.kind == .symbol {
            switch key.output {
            case ".": return ["…", "—", "–"]
            case ",": return [";", ":", "…"]
            case "-": return ["–", "—", "−"]
            case "'": return ["’", "‘"]
            case "\"": return ["“", "”"]
            default: return []
            }
        }

        return []
    }
}
