import Foundation

struct PendingLocationTrack: Codable, Identifiable {
    let id: UUID
    let latitude: Double
    let longitude: Double
    let address: String
    let recordedAt: Date
}

enum LocationTrackQueue {
    private static let storageKey = "geonexis.pendingLocationTracks"

    static func enqueue(latitude: Double, longitude: Double, address: String) {
        var items = all()
        items.append(
            PendingLocationTrack(
                id: UUID(),
                latitude: latitude,
                longitude: longitude,
                address: address,
                recordedAt: Date()
            )
        )
        save(items)
    }

    static func all() -> [PendingLocationTrack] {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return [] }
        return (try? JSONDecoder().decode([PendingLocationTrack].self, from: data)) ?? []
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    static func remove(ids: Set<UUID>) {
        let remaining = all().filter { !ids.contains($0.id) }
        save(remaining)
    }

    private static func save(_ items: [PendingLocationTrack]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}
