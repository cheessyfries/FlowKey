import SwiftUI
import SwiftData

struct ClipEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let item: ClipboardItem?

    @State private var content: String
    @State private var kind: ContentKind
    @State private var category: String
    @State private var isPinned: Bool
    @State private var saveError = ""
    @State private var showSaveError = false

    private let categorySuggestions = ["General", "Work", "Personal", "Prompts", "Dictation"]

    init(item: ClipboardItem?) {
        self.item = item
        _content = State(initialValue: item?.content ?? "")
        _kind = State(initialValue: item?.kind ?? .prompt)
        _category = State(initialValue: item?.category ?? "General")
        _isPinned = State(initialValue: item?.isPinned ?? false)
    }

    private var canSave: Bool {
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Content") {
                    TextEditor(text: $content)
                        .font(.body)
                        .frame(minHeight: 150)
                }

                Section("Organize") {
                    Picker("Type", selection: $kind) {
                        ForEach(ContentKind.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }

                    TextField("Category", text: $category)
                        .textInputAutocapitalization(.words)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(categorySuggestions, id: \.self) { suggestion in
                                Button(suggestion) {
                                    category = suggestion
                                }
                                .font(.caption.weight(.semibold))
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .tint(AppTheme.accent)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    Toggle("Pin to top", isOn: $isPinned)
                        .tint(AppTheme.accent)
                }

                if item != nil {
                    Section {
                        Button("Delete Item", role: .destructive) {
                            deleteItem()
                        }
                    }
                }
            }
            .navigationTitle(item == nil ? "New Item" : "Edit Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
            .alert("Could Not Save", isPresented: $showSaveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError)
            }
        }
        .tint(AppTheme.accent)
    }

    private func save() {
        let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedContent.isEmpty else { return }

        let trimmedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalCategory = trimmedCategory.isEmpty ? "General" : trimmedCategory

        if let item {
            item.content = trimmedContent
            item.kind = kind
            item.category = finalCategory
            item.isPinned = isPinned
            item.updatedAt = Date()
        } else {
            let newItem = ClipboardItem(
                content: trimmedContent,
                kind: kind,
                isPinned: isPinned,
                category: finalCategory
            )
            modelContext.insert(newItem)
        }

        do {
            try modelContext.save()
            dismiss()
        } catch {
            saveError = error.localizedDescription
            showSaveError = true
        }
    }

    private func deleteItem() {
        guard let item else { return }
        modelContext.delete(item)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            saveError = error.localizedDescription
            showSaveError = true
        }
    }
}
