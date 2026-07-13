import Foundation
import UIKit

enum ProfilePhotoStore {
    private static var directoryURL: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("profile-photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func fileURL(for employeeId: String) -> URL {
        let safeId = employeeId
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "_")
        return directoryURL.appendingPathComponent("\(safeId).jpg")
    }

    static func save(employeeId: String, jpegData: Data) {
        guard !employeeId.isEmpty, !jpegData.isEmpty else { return }
        try? jpegData.write(to: fileURL(for: employeeId), options: .atomic)
    }

    static func load(employeeId: String) -> UIImage? {
        guard !employeeId.isEmpty else { return nil }
        guard let data = try? Data(contentsOf: fileURL(for: employeeId)) else { return nil }
        return UIImage(data: data)
    }

    static func clear(employeeId: String) {
        guard !employeeId.isEmpty else { return }
        try? FileManager.default.removeItem(at: fileURL(for: employeeId))
    }
}
