import AppKit
import Foundation

/// Stores entry photos on disk and hands out downscaled, cached images.
///
/// Entries reference a photo by file name only (`Entry.photoData`). Older
/// versions stored an absolute file URL string instead; those references are
/// still resolved.
final class ImageStore {
    static let shared = ImageStore()

    /// Longest side of a stored photo, in pixels. Avatars render at 70pt at most.
    static let maxPixelSize = 256

    private let directory: URL
    private let legacyDirectory: URL?
    private let fileManager = FileManager.default
    private let cache = NSCache<NSString, NSImage>()

    /// - Parameters:
    ///   - directory: Where photos are written.
    ///   - legacyDirectory: Where older versions wrote photos, used when a
    ///     legacy absolute URL no longer points at an existing file.
    init(directory: URL, legacyDirectory: URL? = nil) {
        self.directory = directory
        self.legacyDirectory = legacyDirectory
    }

    private convenience init() {
        let appSupportURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.init(
            directory: appSupportURL.appendingPathComponent("Photos", isDirectory: true),
            legacyDirectory: appSupportURL
        )
    }

    /// Downscales the image, writes it as PNG and returns the reference to
    /// store in `Entry.photoData`.
    func save(_ image: NSImage) throws -> String {
        guard let data = Self.downscaledPNGData(from: image) else {
            throw ImageStoreError.encodingFailed
        }

        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileName = UUID().uuidString + ".png"
        try data.write(to: directory.appendingPathComponent(fileName), options: .atomic)
        return fileName
    }

    /// The image for a stored reference, downscaled and cached in memory.
    func image(for reference: String) -> NSImage? {
        let key = reference as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        guard let url = url(for: reference),
              let data = try? Data(contentsOf: url),
              let image = Self.downscaledImage(from: data) else {
            return nil
        }

        cache.setObject(image, forKey: key)
        return image
    }

    /// Removes the photo file for a stored reference, if there is one.
    func delete(_ reference: String) {
        cache.removeObject(forKey: reference as NSString)
        guard let url = url(for: reference),
              (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { return }
        try? fileManager.removeItem(at: url)
    }

    /// Legacy file URLs may point to an old sandbox. Only use the PNG file
    /// name inside our own storage, even when the original URL still exists.
    func url(for reference: String) -> URL? {
        let folder: URL
        let name: String
        if reference.hasPrefix("file:") {
            guard let legacyDirectory, let url = URL(string: reference), url.isFileURL else { return nil }
            folder = legacyDirectory
            name = url.lastPathComponent
        } else {
            folder = directory
            name = reference
        }
        guard !name.contains("/"), name.lowercased().hasSuffix(".png") else { return nil }
        let url = folder.appendingPathComponent(name)
        guard (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true else { return nil }
        return url
    }
}

enum ImageStoreError: LocalizedError {
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "The image could not be saved"
        }
    }
}

// MARK: - Downscaling

extension ImageStore {
    private static func downscaledPNGData(from image: NSImage) -> Data? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let scaled = downscale(cgImage) else {
            return nil
        }
        return NSBitmapImageRep(cgImage: scaled).representation(using: .png, properties: [:])
    }

    private static func downscaledImage(from data: Data) -> NSImage? {
        guard let source = NSBitmapImageRep(data: data)?.cgImage,
              let scaled = downscale(source) else {
            return nil
        }
        return NSImage(cgImage: scaled, size: NSSize(width: scaled.width, height: scaled.height))
    }

    private static func downscale(_ image: CGImage) -> CGImage? {
        let longestSide = max(image.width, image.height)
        guard longestSide > maxPixelSize else {
            return image
        }

        let scale = CGFloat(maxPixelSize) / CGFloat(longestSide)
        let width = max(1, Int((CGFloat(image.width) * scale).rounded()))
        let height = max(1, Int((CGFloat(image.height) * scale).rounded()))

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }
}
