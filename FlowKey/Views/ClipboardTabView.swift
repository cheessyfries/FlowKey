import SwiftUI
import SwiftData
import UIKit

private enum ClipboardFilter: String, CaseIterable, Identifiable, Hashable {
    case all
    case pinned
    case clips
    case prompts
    case dictations

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .pinned: return "Pinned"
        case .clips: return "Clips"
        case .prompts: return "Prompts"
        case .dictations: return "Dictations"
        }
    }

    var iconName: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .pinned: return "pin"
        case .clips: return "doc.on.clipboard"
        case .prompts: return "text.bubble"
        case .dictations: return "waveform"
        }
    }
}

private struct EditorRoute: Identifiable {
    let id = UUID()
    let item: ClipboardItem?
}

struct ClipboardTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ClipboardItem.createdAt, order: .reverse) private var allItems: [ClipboardItem]

    @State private var searchText = ""
    @State private var filter: ClipboardFilter = .all
    @State private var selectedCategory: String?
    @State private var editorRoute: EditorRoute?
    @State private var copiedItemID: UUID?

    private var categories: [String] {
        Array(Set(allItems.map { normalizedCategory($0) })).sorted()
    }

    private var hasActiveFilters: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || filter != .all
            || selectedCategory != nil
    }

    private var filteredItems: [ClipboardItem] {
        var items = allItems

        switch filter {
        case .all:
            break
        case .pinned:
            items = items.filter { $0.isPinned }
        case .clips:
            items = items.filter { $0.kindRaw == ContentKind.clip.rawValue }
        case .prompts:
            items = items.filter { $0.kindRaw == ContentKind.prompt.rawValue }
        case .dictations:
            items = items.filter { $0.kindRaw == ContentKind.dictation.rawValue }
        }

        if let selectedCategory {
            items = items.filter { normalizedCategory($0) == selectedCategory }
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            items = items.filter {
                $0.content.localizedCaseInsensitiveContains(query)
                    || $0.category.localizedCaseInsensitiveContains(query)
            }
        }

        return items.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView {
                    VStack(spacing: 14) {
                        filterBar

                        if filteredItems.isEmpty {
                            emptyState
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(filteredItems) { item in
                                    itemCard(item)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Clipboard")
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search clips, prompts, and dictations"
            )
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    categoryMenu
                    Button {
                        editorRoute = EditorRoute(item: nil)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add clip or prompt")
                }
            }
            .sheet(item: $editorRoute) { route in
                ClipEditorView(item: route.item)
            }
        }
        .tint(AppTheme.accent)
    }

    // MARK: - Filter bar

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ClipboardFilter.allCases) { option in
                    let isSelected = filter == option
                    Button {
                        filter = option
                    } label: {
                        Label(option.title, systemImage: option.iconName)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .background {
                                Capsule().fill(.ultraThinMaterial)
                                Capsule().fill(isSelected ? AppTheme.accent : Color.clear)
                                Capsule().strokeBorder(Color.white.opacity(0.38), lineWidth: 0.6)
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var categoryMenu: some View {
        Menu {
            Button {
                selectedCategory = nil
            } label: {
                Label("All categories", systemImage: selectedCategory == nil ? "checkmark" : "folder")
            }

            ForEach(categories, id: \.self) { category in
                Button {
                    selectedCategory = category
                } label: {
                    Label(category, systemImage: selectedCategory == category ? "checkmark" : "folder")
                }
            }
        } label: {
            Image(systemName: selectedCategory == nil ? "folder" : "folder.fill")
        }
        .accessibilityLabel("Filter by category")
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: hasActiveFilters ? "magnifyingglass" : "doc.on.clipboard")
                .font(.system(size: 36, weight: .regular))
                .foregroundStyle(AppTheme.accent)

            Text(hasActiveFilters ? "No matches" : "Your vault is empty")
                .font(.headline)

            Text(
                hasActiveFilters
                    ? "Try a different word, category, or filter."
                    : "Copy text in any app, then open the FlowKey keyboard. Clips appear here automatically. You can also add prompts by hand."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)

            if hasActiveFilters {
                Button("Clear Filters") {
                    searchText = ""
                    filter = .all
                    selectedCategory = nil
                }
                .buttonStyle(AppPillButtonStyle(prominent: true))
            } else {
                Button {
                    editorRoute = EditorRoute(item: nil)
                } label: {
                    Label("Add a Prompt", systemImage: "plus")
                }
                .buttonStyle(AppPillButtonStyle(prominent: true))
            }
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .appGlassCard()
    }

    // MARK: - Cards

    private func itemCard(_ item: ClipboardItem) -> some View {
        let kind = ContentKind(rawValue: item.kindRaw) ?? .clip
        let category = normalizedCategory(item)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label(kind.title, systemImage: kind.iconName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)

                Text(category)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.primary.opacity(0.07), in: Capsule())

                Spacer(minLength: 4)

                Button {
                    togglePin(item)
                } label: {
                    Image(systemName: item.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(item.isPinned ? AppTheme.accent : Color.secondary)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.isPinned ? "Unpin" : "Pin")
            }

            Text(item.content)
                .font(.system(size: 15))
                .foregroundStyle(.primary)
                .lineLimit(8)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 10) {
                Text(item.updatedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Spacer(minLength: 4)

                Button {
                    copy(item)
                } label: {
                    Image(systemName: copiedItemID == item.id ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(copiedItemID == item.id ? Color.green : AppTheme.accent)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Copy content")

                Button("Edit") {
                    editorRoute = EditorRoute(item: item)
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(AppTheme.accent)

                Menu {
                    Button(role: .destructive) {
                        delete(item)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 30)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("More actions")
            }
        }
        .padding(16)
        .appGlassCard()
        .contextMenu {
            Button {
                copy(item)
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }
            Button {
                togglePin(item)
            } label: {
                Label(item.isPinned ? "Unpin" : "Pin", systemImage: item.isPinned ? "pin.slash" : "pin")
            }
            Button {
                editorRoute = EditorRoute(item: item)
            } label: {
                Label("Edit", systemImage: "square.and.pencil")
            }
            Button(role: .destructive) {
                delete(item)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    // MARK: - Actions

    private func normalizedCategory(_ item: ClipboardItem) -> String {
        let trimmed = item.category.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "General" : trimmed
    }

    private func togglePin(_ item: ClipboardItem) {
        item.isPinned.toggle()
        item.updatedAt = Date()
        try? modelContext.save()
    }

    private func delete(_ item: ClipboardItem) {
        modelContext.delete(item)
        try? modelContext.save()
        if selectedCategory != nil, !categories.contains(selectedCategory ?? "") {
            selectedCategory = nil
        }
    }

    private func copy(_ item: ClipboardItem) {
        UIPasteboard.general.string = item.content
        copiedItemID = item.id
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if copiedItemID == item.id {
                copiedItemID = nil
            }
        }
    }
}
