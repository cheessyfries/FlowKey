import SwiftUI
import SwiftData

struct SnippetEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let snippet: QuickSnippet?

    @State private var trigger: String
    @State private var content: String
    @State private var saveError = ""
    @State private var showSaveError = false

    init(snippet: QuickSnippet?) {
        self.snippet = snippet
        _trigger = State(initialValue: snippet?.trigger ?? "")
        _content = State(initialValue: snippet?.content ?? "")
    }

    private var canSave: Bool {
        !cleanedTrigger.isEmpty && !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var cleanedTrigger: String {
        trigger
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .filter { !$0.isWhitespace }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Trigger (for example omw)", text: $trigger)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Trigger")
                } footer: {
                    Text("Type this word in FlowKey, then press Space. The trigger is stored in lowercase with no spaces.")
                }

                Section("Expansion") {
                    TextEditor(text: $content)
                        .font(.body)
                        .frame(minHeight: 110)
                }

                if snippet != nil {
                    Section {
                        Button("Delete Snippet", role: .destructive) {
                            deleteSnippet()
                        }
                    }
                }
            }
            .navigationTitle(snippet == nil ? "New Snippet" : "Edit Snippet")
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
        let triggerValue = cleanedTrigger
        let contentValue = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !triggerValue.isEmpty, !contentValue.isEmpty else { return }

        if let snippet {
            snippet.trigger = triggerValue
            snippet.content = contentValue
        } else {
            modelContext.insert(QuickSnippet(trigger: triggerValue, content: contentValue))
        }

        do {
            try modelContext.save()
            dismiss()
        } catch {
            saveError = error.localizedDescription
            showSaveError = true
        }
    }

    private func deleteSnippet() {
        guard let snippet else { return }
        modelContext.delete(snippet)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            saveError = error.localizedDescription
            showSaveError = true
        }
    }
}
