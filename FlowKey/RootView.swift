import SwiftUI
import SwiftData

enum AppTab: Hashable {
    case clipboard
    case voice
    case settings
}

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: AppTab = .clipboard
    @State private var voiceLaunchToken = 0
    @State private var clipboardRefreshID = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            ClipboardTabView()
                // Recreate the tab when the app returns to the foreground so
                // @Query reads clips written by the keyboard in its own process.
                .id(clipboardRefreshID)
                .tabItem {
                    Label("Clipboard", systemImage: "doc.on.clipboard")
                }
                .tag(AppTab.clipboard)

            VoiceStudioView(launchToken: voiceLaunchToken)
                .tabItem {
                    Label("Voice Studio", systemImage: "mic.fill")
                }
                .tag(AppTab.voice)

            SettingsTabView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(AppTab.settings)
        }
        .tint(AppTheme.accent)
        .task {
            ClipboardVault.seedDefaultSnippetsIfNeeded(context: modelContext)
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            if newPhase == .active, oldPhase != .active {
                clipboardRefreshID += 1
            }
        }
        .onOpenURL { url in
            guard url.scheme?.lowercased() == "flowkey" else { return }
            if url.host?.lowercased() == "dictate" {
                voiceLaunchToken += 1
                selectedTab = .voice
            }
        }
    }
}
