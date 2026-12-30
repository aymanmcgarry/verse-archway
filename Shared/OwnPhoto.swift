import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// The user's own photo, as a small copy in the folder that the app shares with its widgets. It never leaves the iPhone.
enum OwnPhoto {
    enum Size: CGFloat, CaseIterable { case widget = 800, screen = 2000 }

    static var folder: URL {
        let shared = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.id) ?? .applicationSupportDirectory
        return shared.appendingPathComponent("photo", isDirectory: true)
    }

    private static func file(_ name: String, _ size: Size) -> URL { folder.appendingPathComponent("\(name)-\(Int(size.rawValue)).jpg") }

    static func image(_ name: String?, _ size: Size) -> UIImage? { name.flatMap { UIImage(contentsOfFile: file($0, size).path) } }

    /// Its new name, or `nil` if this is no picture. Location and other hidden details are not copied.
    static func save(_ data: Data) -> String? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = UUID().uuidString
        for size in Size.allCases {
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                            kCGImageSourceThumbnailMaxPixelSize: size.rawValue]
            guard let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                  let jpeg = UIImage(cgImage: small).jpegData(compressionQuality: 0.85),
                  (try? jpeg.write(to: file(name, size), options: .atomic)) != nil else { return nil }
        }
        return name
    }

    /// Deletes every copy that is not in use any more.
    static func clean(keeping name: String?) {
        for file in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            if let name, file.lastPathComponent.hasPrefix(name) { continue }
            try? FileManager.default.removeItem(at: file)
        }
    }
}
