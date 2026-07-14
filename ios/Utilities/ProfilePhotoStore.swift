import Foundation
import UIKit

enum SelfieImageEncoder {
    static func jpegData(
        from image: UIImage,
        maxDimension: CGFloat = 1024,
        compressionQuality: CGFloat = 0.72
    ) -> Data? {
        let upright = normalizedUp(image)
        return resize(upright, maxDimension: maxDimension).jpegData(compressionQuality: compressionQuality)
    }

    /// Front-camera preview is mirrored; saved selfies should match what the user framed.
    static func mirroredForFrontCamera(_ image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { context in
            let rect = CGRect(origin: .zero, size: image.size)
            context.cgContext.translateBy(x: rect.width, y: 0)
            context.cgContext.scaleBy(x: -1, y: 1)
            image.draw(in: rect)
        }
    }

    private static func normalizedUp(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    private static func resize(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension else { return image }

        let scale = maxDimension / maxSide
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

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
