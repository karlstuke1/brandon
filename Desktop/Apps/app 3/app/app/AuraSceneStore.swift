import Foundation

actor AuraSceneStore {
    static let shared = AuraSceneStore()

    private let fileURL: URL
    private var cache: [UUID: AuraEnvelope] = [:]
    private var didLoad = false

    private init() {
        if let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            fileURL = docs.appendingPathComponent("AuraScenes.json")
        } else {
            fileURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AuraScenes.json")
        }
    }

    func save(_ envelope: AuraEnvelope, for messageID: UUID) async {
        await ensureLoaded()
        cache[messageID] = envelope
        await flush()
    }

    func saveMany(_ entries: [UUID: AuraEnvelope]) async {
        await ensureLoaded()
        for (id, envelope) in entries {
            cache[id] = envelope
        }
        await flush()
    }

    func load(for messageID: UUID) async -> AuraEnvelope? {
        await ensureLoaded()
        return cache[messageID]
    }

    func loadMany(for messageIDs: [UUID]) async -> [UUID: AuraEnvelope] {
        await ensureLoaded()
        var result: [UUID: AuraEnvelope] = [:]
        for id in messageIDs {
            if let envelope = cache[id] {
                result[id] = envelope
            }
        }
        return result
    }

    func knownMessageIDs() async -> [UUID] {
        await ensureLoaded()
        return Array(cache.keys)
    }

    private func ensureLoaded() async {
        guard !didLoad else { return }
        didLoad = true

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            cache = [:]
            return
        }

        do {
            let data = try Data(contentsOf: fileURL)
            guard !data.isEmpty else {
                cache = [:]
                return
            }
            let decoded = try JSONDecoder().decode([String: AuraEnvelope].self, from: data)
            cache = Dictionary(uniqueKeysWithValues: decoded.compactMap { key, value in
                guard let uuid = UUID(uuidString: key) else { return nil }
                return (uuid, value)
            })
        } catch {
            print("AuraSceneStore: Failed to load scene cache: \(error)")
            cache = [:]
        }
    }

    private func flush() async {
        let serializable = Dictionary(uniqueKeysWithValues: cache.map { ($0.key.uuidString, $0.value) })
        do {
            let data = try JSONEncoder().encode(serializable)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("AuraSceneStore: Failed to persist scene cache: \(error)")
        }
    }
}
