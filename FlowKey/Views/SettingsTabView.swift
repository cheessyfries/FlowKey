import SwiftUI
import SwiftData
import UIKit

private struct SnippetEditorRoute: Identifiable {
    let id = UUID()
    let snippet: QuickSnippet?
}

struct SettingsTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL

    @Query(sort: \QuickSnippet.createdAt, order: .forward)
    private var snippets: [QuickSnippet]

    @AppStorage(AppGroup.Keys.hapticsEnabled, store: AppGroup.defaults)
    private var hapticsEnabled = true

    @AppStorage(AppGroup.Keys.aiProvider, store: AppGroup.defaults)
    private var aiProviderRaw = AIProvider.off.rawValue

    @AppStorage(AppGroup.Keys.aiAPIKey, store: AppGroup.defaults)
    private var aiAPIKey = ""

    @State private var snippetRoute: SnippetEditorRoute?

    private var aiProvider: AIProvider {
        AIProvider(rawValue: aiProviderRaw) ?? .off
    }

    private let setupSteps: [(title: String, detail: String)] = [
        (
            "Add the FlowKey keyboard",
            "Open Settings → General → Keyboard → Keyboards → Add New Keyboard → FlowKey."
        ),
        (
            "Turn on Allow Full Access",
            "Tap FlowKey, then enable Allow Full Access. This lets the keyboard share clips, dictation, translations, and snippets with the app through the App Group."
        ),
        (
            "Switch keyboards in any app",
            "Tap a text field, then tap the globe key until FlowKey appears. Long-press the globe to open the keyboard picker."
        ),
        (
            "Try the Mic button",
            "Tap Mic in the keyboard's utility strip to open Voice Studio and dictate. Return to your app and insert the cleaned text from the Voice panel."
        )
    ]

    var body: some View {
        NavigationStack {
            Form {
                setupSection
                hapticsSection
                expanderSection
                aiSection
                aboutSection
            }
            .navigationTitle("Settings")
            .sheet(item: $snippetRoute) { route in
                SnippetEditorView(snippet: route.snippet)
            }
        }
        .tint(AppTheme.accent)
    }

    // MARK: - Setup guide

    private var setupSection: some View {
        Section {
            ForEach(Array(setupSteps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(AppTheme.accent))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title)
                            .font(.subheadline.weight(.semibold))
                        Text(step.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 3)
            }

            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            } label: {
                Label("Open FlowKey Settings", systemImage: "gear")
            }
            .fontWeight(.semibold)

            HStack(spacing: 10) {
                Image(systemName: AppGroup.containerURL != nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(AppGroup.containerURL != nil ? Color.green : Color.orange)

                VStack(alignment: .leading, spacing: 2) {
                    Text(AppGroup.containerURL != nil ? "Shared storage connected" : "App Group not available")
                        .font(.subheadline.weight(.medium))
                    Text(AppGroup.identifier)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 2)
        } header: {
            Text("Keyboard Setup")
        } footer: {
            Text("FlowKey and FlowKeyExtension both use the App Group \(AppGroup.identifier) for SwiftData and UserDefaults. A provisioning profile with this App Group is required for sharing on a device.")
        }
    }

    // MARK: - Haptics

    private var hapticsSection: some View {
        Section {
            Toggle(isOn: $hapticsEnabled) {
                Label("Key tap haptics", systemImage: "hand.tap")
            }
        } header: {
            Text("Feedback")
        } footer: {
            Text("Uses subtle UIImpactFeedbackGenerator taps on key presses. The keyboard reads this value from the shared App Group.")
        }
    }

    // MARK: - Text expander

    private var expanderSection: some View {
        Section {
            if snippets.isEmpty {
                Text("No snippets yet. Tap + to add one.")
                    .foregroundStyle(.secondary)
            }

            ForEach(snippets) { snippet in
                Button {
                    snippetRoute = SnippetEditorRoute(snippet: snippet)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(snippet.trigger)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.accent)
                        Text(snippet.content)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                    }
                    .padding(.vertical, 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .onDelete(perform: deleteSnippets)
        } header: {
            HStack {
                Text("Custom Text Expander")
                Spacer()
                Button {
                    snippetRoute = SnippetEditorRoute(snippet: nil)
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add snippet")
            }
        } footer: {
            Text("Type a trigger word, then press Space to expand it. Snippets also appear as quick-reply pills in the keyboard's Calc panel; tap a pill to insert the full text.")
        }
    }

    // MARK: - AI cleanup

    private var aiSection: some View {
        Section {
            Picker("Cleanup provider", selection: $aiProviderRaw) {
                ForEach(AIProvider.allCases) { provider in
                    Text(provider.title).tag(provider.rawValue)
                }
            }

            if aiProvider != .off {
                SecureField("API key", text: $aiAPIKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                HStack {
                    Text("Model")
                    Spacer()
                    Text(aiProvider.model)
                        .font(.footnote.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("AI Dictation Cleanup (Optional)")
        } footer: {
            Text("Off uses the built-in offline cleaner that removes filler words, fixes capitalization, and adds punctuation. With an OpenAI or Groq key, Voice Studio also sends the raw transcript to that provider for a final rewrite. The key is stored in the shared App Group defaults and is sent only to the selected provider.")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About") {
            HStack {
                Text("Version")
                Spacer()
                Text("1.0")
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text("Frameworks")
                Spacer()
                Text("SwiftUI · UIKit · SwiftData · Speech · AVFoundation · Translation")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private func deleteSnippets(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(snippets[index])
        }
        try? modelContext.save()
    }
}
