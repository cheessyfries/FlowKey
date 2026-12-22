import Foundation
import SwiftData
import UIKit

/// Shared clipboard vault operations. The keyboard calls `capturePasteboardIfNeeded`
/// whenever it opens; the companion app reads and edits the same SwiftData store.
@MainActor
enum ClipboardVault {
    @discardableResult
    static func capturePasteboardIfNeeded(context: ModelContext) -> Bool {
        let pasteboard = UIPasteboard.general
        guard pasteboard.hasStrings, let raw = pasteboard.string else { return false }

        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return false }

        let existing = fetchItems(context: context)
        guard !existing.contains(where: { $0.content == text }) else { return false }

        let item = ClipboardItem(content: text, kind: .clip)
        context.insert(item)
        do {
            try context.save()
            AppGroup.defaults.set(text, forKey: AppGroup.Keys.lastPasteboardCapture)
            return true
        } catch {
            context.rollback()
            print("FlowKey: could not save clipboard item: \(error)")
            return false
        }
    }

    static func fetchItems(context: ModelContext) -> [ClipboardItem] {
        let descriptor = FetchDescriptor<ClipboardItem>(
            sortBy: [SortDescriptor(\ClipboardItem.createdAt, order: .reverse)]
        )
        let items = (try? context.fetch(descriptor)) ?? []
        return items.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    static func fetchSnippets(context: ModelContext) -> [QuickSnippet] {
        let descriptor = FetchDescriptor<QuickSnippet>(
            sortBy: [SortDescriptor(\QuickSnippet.createdAt, order: .forward)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Seeds a few quick-reply snippets once so the keyboard's macro pills work
    /// on first use. The user can edit or delete them in Settings.
    static func seedDefaultSnippetsIfNeeded(context: ModelContext) {
        guard !AppGroup.defaults.bool(forKey: AppGroup.Keys.didSeedSnippets) else { return }

        if fetchSnippets(context: context).isEmpty {
            let defaults: [(String, String)] = [
                ("omw", "On my way!"),
                ("brb", "Be right back."),
                ("onit", "On it!"),
                ("ty", "Thank you!"),
                ("np", "No problem.")
            ]
            for (trigger, content) in defaults {
                context.insert(QuickSnippet(trigger: trigger, content: content))
            }
            do {
                try context.save()
            } catch {
                context.rollback()
                print("FlowKey: could not seed default snippets: \(error)")
                return
            }
        }

        AppGroup.defaults.set(true, forKey: AppGroup.Keys.didSeedSnippets)
    }
}
