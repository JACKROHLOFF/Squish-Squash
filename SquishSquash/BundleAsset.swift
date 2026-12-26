import SpriteKit
import UIKit

enum BundleAsset {
    enum Folder: String {
        case sprites = "Resources/Sprites"
        case audio = "Resources/Audio"
    }

    private static var imageCache: [String: UIImage] = [:]
    private static var textureCache: [String: SKTexture] = [:]
    private static var trimmedTextureCache: [String: SKTexture] = [:]
    private static var areGameplaySpriteTexturesReady = false
    private static var isPreparingGameplaySpriteTextures = false
    private static var gameplaySpriteTextureCompletions: [() -> Void] = []

    static func image(named name: String, folder: Folder) -> UIImage? {
        let cacheKey = "\(folder.rawValue)/\(name)"
        if let cached = imageCache[cacheKey] {
            return cached
        }

        if let direct = UIImage(named: name) {
            imageCache[cacheKey] = direct
            return direct
        }

        for candidate in candidates(for: name) {
            if let url = Bundle.main.url(forResource: candidate.base, withExtension: candidate.ext, subdirectory: folder.rawValue) {
                if let image = UIImage(contentsOfFile: url.path) {
                    imageCache[cacheKey] = image
                    return image
                }
            }

            if let url = Bundle.main.url(forResource: candidate.base, withExtension: candidate.ext) {
                if let image = UIImage(contentsOfFile: url.path) {
                    imageCache[cacheKey] = image
                    return image
                }
            }
        }

        return nil
    }

    static func texture(named name: String) -> SKTexture? {
        if let cached = textureCache[name] {
            return cached
        }

        guard let image = image(named: name, folder: .sprites) else { return nil }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        textureCache[name] = texture
        return texture
    }

    static func trimmedTexture(named name: String, alphaThreshold: UInt8 = 12) -> SKTexture? {
        let cacheKey = "\(name)|\(alphaThreshold)"
        if let cached = trimmedTextureCache[cacheKey] {
            return cached
        }

        guard
            let image = image(named: name, folder: .sprites),
            let cgImage = image.cgImage,
            let visibleRect = visiblePixelRect(in: cgImage, alphaThreshold: alphaThreshold),
            let cropped = cgImage.cropping(to: visibleRect)
        else {
            return texture(named: name)
        }

        let trimmed = SKTexture(cgImage: cropped)
        trimmed.filteringMode = .linear
        trimmedTextureCache[cacheKey] = trimmed
        return trimmed
    }

    static func preloadGameplaySpriteTextures(completion: @escaping () -> Void = {}) {
        if areGameplaySpriteTexturesReady {
            completion()
            return
        }

        gameplaySpriteTextureCompletions.append(completion)
        guard !isPreparingGameplaySpriteTextures else { return }
        isPreparingGameplaySpriteTextures = true

        let textures = VegitableSpritesKind.allCases.compactMap { trimmedTexture(named: $0.resourceName) }
        guard !textures.isEmpty else {
            finishGameplaySpriteTexturePreload()
            return
        }

        SKTexture.preload(textures) {
            DispatchQueue.main.async {
                finishGameplaySpriteTexturePreload()
            }
        }
    }

    static func audioURL(named name: String) -> URL? {
        for candidate in candidates(for: name) {
            if let url = Bundle.main.url(forResource: candidate.base, withExtension: candidate.ext, subdirectory: Folder.audio.rawValue) {
                return url
            }

            if let url = Bundle.main.url(forResource: candidate.base, withExtension: candidate.ext) {
                return url
            }
        }

        return nil
    }

    private static func candidates(for name: String) -> [(base: String, ext: String?)] {
        let url = URL(fileURLWithPath: name)
        let stem = url.deletingPathExtension().lastPathComponent
        let existingExt = url.pathExtension.isEmpty ? nil : url.pathExtension

        var result: [(String, String?)] = []

        if let existingExt {
            result.append((stem, existingExt))
        } else {
            result.append((name, nil))
            result.append((name, "png"))
            result.append((name, "wav"))
            result.append((name, "mp3"))
        }

        return result
    }

    private static func visiblePixelRect(in image: CGImage, alphaThreshold: UInt8) -> CGRect? {
        let width = image.width
        let height = image.height
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel

        guard
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else {
            return nil
        }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        guard let data = context.data?.assumingMemoryBound(to: UInt8.self) else {
            return nil
        }

        var minX = width
        var maxX = -1
        var minY = height
        var maxY = -1

        for y in 0 ..< height {
            for x in 0 ..< width {
                let offset = (y * bytesPerRow) + (x * bytesPerPixel)
                let alpha = data[offset + 3]

                guard alpha >= alphaThreshold else { continue }

                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }

        guard minX <= maxX, minY <= maxY else {
            return nil
        }

        return CGRect(
            x: minX,
            y: minY,
            width: maxX - minX + 1,
            height: maxY - minY + 1
        )
    }

    private static func finishGameplaySpriteTexturePreload() {
        areGameplaySpriteTexturesReady = true
        isPreparingGameplaySpriteTextures = false
        let completions = gameplaySpriteTextureCompletions
        gameplaySpriteTextureCompletions.removeAll()
        completions.forEach { $0() }
    }
}
