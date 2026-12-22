import Foundation
import SwiftData

/// Builds one SwiftData container that points at the shared App Group store.
/// Both FlowKey and FlowKeyExtension use the same file through this type.
enum Persistence {
    static let container: ModelContainer = makeContainer()

    static func makeContext() -> ModelContext {
        ModelContext(container)
    }

    static var storeURL: URL {
        let fileManager = FileManager.default
        if let groupURL = AppGroup.containerURL {
            let directory = groupURL.appendingPathComponent("FlowKeyData", isDirectory: true)
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
            return directory.appendingPathComponent("FlowKey.store")
        }

        // The App Group is unavailable only when the app is not provisioned for it.
        // Keep the app usable in that case with a private store.
        let support = (try? fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? fileManager.temporaryDirectory
        let directory = support.appendingPathComponent("FlowKeyData", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
        return directory.appendingPathComponent("FlowKey.store")
    }

    private static func makeContainer() -> ModelContainer {
        let schema = Schema([ClipboardItem.self, QuickSnippet.self])
        let url = storeURL
        do {
            let configuration = ModelConfiguration(
                "FlowKey",
                schema: schema,
                url: url,
                cloudKitDatabase: .none
            )
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            print("FlowKey: could not open shared store at \(url.path): \(error)")
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            do {
                return try ModelContainer(for: schema, configurations: [fallback])
            } catch {
                fatalError("FlowKey: could not create a SwiftData container: \(error)")
            }
        }
    }
}
