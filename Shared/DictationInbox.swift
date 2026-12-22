import Foundation

struct DictationDraft: Codable, Equatable, Identifiable {
    let id: UUID
    let text: String
    let createdAt: Date
}

/// A tiny App Group inbox for the newest cleaned dictation transcript.
/// The Voice Studio publishes here, and the keyboard reads it on return.
enum DictationInbox {
    static func publish(_ text: String, defaults: UserDefaults = AppGroup.defaults) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }

        let draft = DictationDraft(id: UUID(), text: clean, createdAt: Date())
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(draft) else { return }
        defaults.set(data, forKey: AppGroup.Keys.latestDictation)
        defaults.synchronize()
    }

    static func latest(defaults: UserDefaults = AppGroup.defaults) -> DictationDraft? {
        guard let data = defaults.data(forKey: AppGroup.Keys.latestDictation) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let draft = try? decoder.decode(DictationDraft.self, from: data),
              !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return draft
    }

    /// Removes the draft only when it is still the newest one.
    static func clear(id: UUID? = nil, defaults: UserDefaults = AppGroup.defaults) {
        if let id, latest(defaults: defaults)?.id != id {
            return
        }
        defaults.removeObject(forKey: AppGroup.Keys.latestDictation)
        defaults.synchronize()
    }
}
