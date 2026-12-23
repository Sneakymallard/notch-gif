import AppKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import Vision

/// An imported animation, already shrunk to fit ActivityKit's 4 KB limit.
struct Clip: Codable, Identifiable, Hashable {
    static let maxBytes = 2500  // grows by a third when encoded
    static let maxFrames = 150
    static let maxFile = 60_000_000

    var id = UUID()
    var name: String
    var frames: [Data]
    var ends: [Double]          // when each frame finishes, in seconds
    var isCutOut = false

    func frame(at t: Double) -> Data {
        guard frames.count > 1, let total = ends.last, total > 0 else { return frames[0] }
        let r = t.truncatingRemainder(dividingBy: total), x = r < 0 ? r + total : r
        return frames[ends.firstIndex { x < $0 } ?? 0]
    }
}

enum ImportError: LocalizedError {
    case unreadable, tooBig, noSubject
    var errorDescription: String? {
        switch self {
        case .unreadable: "That file isn't a picture or animation this app can read. Try a GIF, PNG, WebP or JPEG."
        case .tooBig: "That file is over 60 MB. Try a smaller one."
        case .noSubject: "No character stood out from the background in that animation."
        }
    }
}

enum Importer {
    /// Reads a picture or animation. With `cutOut`, only the main subject is kept.
    static func clip(from data: Data, name: String, cutOut: Bool) throws -> Clip {
        guard data.count <= Clip.maxFile else { throw ImportError.tooBig }
        guard let src = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(src) > 0 else { throw ImportError.unreadable }
        let count = CGImageSourceGetCount(src), step = max(1, Int((Double(count) / Double(Clip.maxFrames)).rounded(.up)))
        let small: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 480, kCGImageSourceCreateThumbnailWithTransform: true]
        var images: [CGImage] = [], ends: [Double] = [], t = 0.0
        for i in 0..<count {
            t += delay(src, i)
            guard i % step == 0 else { if !ends.isEmpty { ends[ends.count - 1] = t }; continue }
            guard let im = CGImageSourceCreateThumbnailAtIndex(src, i, small as CFDictionary) else { continue }
            images.append(im); ends.append(t)
        }
        guard !images.isEmpty else { throw ImportError.unreadable }
        if cutOut {
            let cut = images.map { subject($0) }
            guard cut.contains(where: { $0 != nil }) else { throw ImportError.noSubject }
            // Frames without a clear subject repeat the one before.
            var last = cut.first { $0 != nil }!!
            images = cut.map { if let c = $0 { last = c }; return last }
        }
        if let box = commonBounds(images) { images = images.map { $0.cropping(to: box) ?? $0 } }
        return Clip(name: name, frames: try images.map { guard let d = shrink($0) else { throw ImportError.unreadable }; return d }, ends: ends, isCutOut: cutOut)
    }

    private static func delay(_ s: CGImageSource, _ i: Int) -> Double {
        let p = CGImageSourceCopyPropertiesAtIndex(s, i, nil) as? [CFString: Any] ?? [:]
        for (dict, key) in [(kCGImagePropertyGIFDictionary, kCGImagePropertyGIFUnclampedDelayTime), (kCGImagePropertyPNGDictionary, kCGImagePropertyAPNGUnclampedDelayTime), (kCGImagePropertyWebPDictionary, kCGImagePropertyWebPUnclampedDelayTime)] {
            if let d = (p[dict] as? [CFString: Any])?[key] as? Double, d >= 0.02 { return d }
        }
        return 0.1
    }

    private static let ci = CIContext()
    private static func subject(_ im: CGImage) -> CGImage? {
        let handler = VNImageRequestHandler(cgImage: im), req = VNGenerateForegroundInstanceMaskRequest()
        guard (try? handler.perform([req])) != nil, let r = req.results?.first, !r.allInstances.isEmpty,
              let px = try? r.generateMaskedImage(ofInstances: r.allInstances, from: handler, croppedToInstancesExtent: false) else { return nil }
        let out = CIImage(cvPixelBuffer: px)
        return ci.createCGImage(out, from: out.extent)
    }

    /// The area used by any frame, so empty margins don't waste the island's few pixels.
    private static func commonBounds(_ images: [CGImage]) -> CGRect? {
        guard let f = images.first, images.allSatisfy({ $0.width == f.width && $0.height == f.height }) else { return nil }
        let n = 64
        var lo = (x: n, y: n), hi = (x: -1, y: -1)
        for im in images {
            var px = [UInt8](repeating: 0, count: n * n * 4)
            px.withUnsafeMutableBytes { b in
                let c = CGContext(data: b.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                c?.draw(im, in: CGRect(x: 0, y: 0, width: n, height: n))
            }
            for y in 0..<n { for x in 0..<n where px[(y * n + x) * 4 + 3] > 24 { lo = (min(lo.x, x), min(lo.y, y)); hi = (max(hi.x, x), max(hi.y, y)) } }
        }
        guard hi.x >= lo.x else { return nil }
        let sx = Double(f.width) / Double(n), sy = Double(f.height) / Double(n)
        return CGRect(x: Double(lo.x) * sx, y: Double(lo.y) * sy, width: Double(hi.x - lo.x + 1) * sx, height: Double(hi.y - lo.y + 1) * sy).integral
    }

    /// Prefers sharp PNG, then HEIC (which keeps transparency), then fewer pixels.
    static func shrink(_ im: CGImage) -> Data? {
        for h in [56.0, 48, 40, 32, 24, 16] {
            let k = min(h / Double(im.height), 216 / Double(im.width)), w = max(1, Int(Double(im.width) * k)), hh = max(1, Int(Double(im.height) * k))
            guard let c = CGContext(data: nil, width: w, height: hh, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            c.interpolationQuality = .high
            c.draw(im, in: CGRect(x: 0, y: 0, width: w, height: hh))
            guard let out = c.makeImage() else { return nil }
            if let d = encode(out, .png, 1), d.count <= Clip.maxBytes { return d }
            for q in [0.8, 0.6, 0.45] { if let d = encode(out, .heic, q), d.count <= Clip.maxBytes { return d } }
        }
        return nil
    }
    private static func encode(_ im: CGImage, _ type: UTType, _ quality: Double) -> Data? {
        let d = NSMutableData()
        guard let dst = CGImageDestinationCreateWithData(d, type.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dst, im, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(dst) ? d as Data : nil
    }
}

/// Imported animations on disk, one file each.
struct ClipStore {
    var folder: URL
    static var standard: ClipStore {
        let base = ProcessInfo.processInfo.environment["NOTCHGIF_DIR"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("NotchGIF")
        return ClipStore(folder: base.appendingPathComponent("Animations"))
    }
    private func file(_ id: UUID) -> URL { folder.appendingPathComponent(id.uuidString + ".clip") }
    func load() -> [Clip] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "clip" }
            .compactMap { try? PropertyListDecoder().decode(Clip.self, from: Data(contentsOf: $0)) }
            .filter { !$0.frames.isEmpty && $0.frames.count == $0.ends.count }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    func save(_ c: Clip) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let e = PropertyListEncoder(); e.outputFormat = .binary
        try e.encode(c).write(to: file(c.id), options: .atomic)
    }
    func delete(_ c: Clip) throws { try FileManager.default.removeItem(at: file(c.id)) }
}
