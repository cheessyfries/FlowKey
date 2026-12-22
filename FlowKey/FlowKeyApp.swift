import SwiftUI
import SwiftData

@main
struct FlowKeyApp: App {
    private let sharedContainer: ModelContainer

    init() {
        AppGroup.registerDefaults()
        sharedContainer = Persistence.container
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(sharedContainer)
    }
}
