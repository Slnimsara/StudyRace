import SwiftUI
import UIKit
import CryptoKit

final class AvatarImageCache {
    static let shared = AvatarImageCache()

    private let memory = NSCache<NSString, UIImage>()
    private let ioQueue = DispatchQueue(label: "studyrace.avatar-cache", qos: .utility)
    private let directory: URL

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        directory = base.appendingPathComponent("AvatarCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        memory.countLimit = 300
        memory.totalCostLimit = 40 * 1024 * 1024
    }

    static func key(url: String, pointSize: CGFloat, scale: CGFloat) -> String {
        let raw = "\(url)|\(Int(pointSize))|\(Int(scale))"
        let hash = SHA256.hash(data: Data(raw.utf8)).map { String(format: "%02x", $0) }.joined()
        return hash
    }

    func image(for key: String) -> UIImage? {
        memory.object(forKey: key as NSString)
    }

    func cachedImage(for key: String) -> UIImage? {
        if let mem = memory.object(forKey: key as NSString) { return mem }
        let url = fileURL(for: key)
        guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else { return nil }
        memory.setObject(image, forKey: key as NSString, cost: data.count)
        return image
    }

    func store(_ image: UIImage, data: Data, for key: String) {
        memory.setObject(image, forKey: key as NSString, cost: data.count)
        let url = fileURL(for: key)
        ioQueue.async {
            try? data.write(to: url, options: .atomic)
        }
    }

    func load(urlString: String, pointSize: CGFloat, scale: CGFloat) async -> UIImage? {
        let key = Self.key(url: urlString, pointSize: pointSize, scale: scale)
        if let cached = cachedImage(for: key) { return cached }

        guard let url = URL(string: urlString) else { return nil }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }
            let maxPixel = max(64, Int(pointSize * scale * 2))
            guard let image = downsample(data: data, maxPixel: maxPixel) else { return nil }
            let storedData = image.jpegData(compressionQuality: 0.85) ?? data
            store(image, data: storedData, for: key)
            return image
        } catch {
            return nil
        }
    }

    private func fileURL(for key: String) -> URL {
        directory.appendingPathComponent(key).appendingPathExtension("jpg")
    }

    private func downsample(data: Data, maxPixel: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cg)
    }
}
