import Foundation
import SwiftData

enum ContentKind: String, CaseIterable, Identifiable, Hashable {
    case clip
    case prompt
    case dictation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clip: return "Clip"
        case .prompt: return "Prompt"
        case .dictation: return "Dictation"
        }
    }

    var iconName: String {
        switch self {
        case .clip: return "doc.on.clipboard"
        case .prompt: return "text.bubble"
        case .dictation: return "waveform"
        }
    }
}

@Model
final class ClipboardItem {
    @Attribute(.unique) var id: UUID
    var content: String
    var kindRaw: String
    var isPinned: Bool
    var category: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        content: String,
        kind: ContentKind = .clip,
        isPinned: Bool = false,
        category: String = "General",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.content = content
        self.kindRaw = kind.rawValue
        self.isPinned = isPinned
        self.category = category
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var kind: ContentKind {
        get { ContentKind(rawValue: kindRaw) ?? .clip }
        set { kindRaw = newValue.rawValue }
    }
}

@Model
final class QuickSnippet {
    @Attribute(.unique) var id: UUID
    /// The short word typed before Space, for example "omw".
    var trigger: String
    /// The text that replaces the trigger, for example "On my way!".
    var content: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        trigger: String,
        content: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.trigger = trigger
        self.content = content
        self.createdAt = createdAt
    }
}
