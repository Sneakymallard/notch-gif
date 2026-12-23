import SwiftUI
import UniformTypeIdentifiers

/// `NotchGIF --selftest` checks everything that doesn't need the real island.
@MainActor
enum SelfTest {
    static func run() -> Int32 {
        var fails = 0
        func check(_ n: String, _ ok: Bool) { print(ok ? "PASS" : "FAIL", n); if !ok { fails += 1 } }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("notchgif-test-" + UUID().uuidString)
        try! FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        func bytes(_ s: IslandState) -> Int { (try? JSONEncoder().encode(s).count) ?? .max }

        // Drawing
        func pixels(_ s: IslandState, _ w: Double = 44) -> [UInt8] {
            let r = ImageRenderer(content: SideView(state: s, side: .right, width: w)); r.scale = 2
            guard let im = r.cgImage else { return [] }
            var px = [UInt8](repeating: 0, count: im.width * im.height * 4)
            px.withUnsafeMutableBytes { CGContext(data: $0.baseAddress, width: im.width, height: im.height, bitsPerComponent: 8, bytesPerRow: im.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(im, in: CGRect(x: 0, y: 0, width: im.width, height: im.height)) }
            return px
        }
        func ink(_ p: [UInt8]) -> Int { stride(from: 3, to: p.count, by: 4).count { p[$0] > 40 } }
        let drawn = Pal.all.map { pixels(IslandState(pal: $0.id, t: 0.3)) }
        check("all \(Pal.all.count) characters draw", drawn.allSatisfy { ink($0) > 300 })
        check("every character looks different", Set(drawn).count == Pal.all.count && Set(Pal.all.map(\.id)).count == Pal.all.count)
        check("every motion moves", Motion.allCases.allSatisfy { m in Set([0.1, 0.45, 0.8, 1.2].map { pixels(IslandState(motion: m, t: $0)) }).count > 1 })
        check("every effect shows", Effect.allCases.dropFirst().allSatisfy { e in pixels(IslandState(t: 0.05, effect: e, effectColor: e.defaultColor, place: .left)).contains { $0 > 40 } })
        check("recolouring works", pixels(IslandState(pal: "blob", color: 0xFF0000)) != pixels(IslandState(pal: "blob")))
        var clipped: [String] = []
        for p in Pal.all { for m in Motion.allCases { for t in stride(from: 0.0, to: 1.5, by: 0.1) {
            let px = pixels(IslandState(pal: p.id, motion: m, t: t)), row = 88 * 4
            if stride(from: 3, to: row, by: 4).count(where: { px[$0] > 128 }) > 14 { clipped.append("\(p.id) \(m)"); break }
        } } }
        check("no character is cut off at the top \(clipped)", clipped.isEmpty)

        // Importing
        func file(_ type: UTType, _ n: Int, size: Int = 200, noisy: Bool = false) -> Data {
            let d = NSMutableData(), dst = CGImageDestinationCreateWithData(d, type.identifier as CFString, n, nil)!
            for i in 0..<n {
                let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                if noisy { for y in stride(from: 0, to: size, by: 4) { for x in stride(from: 0, to: size, by: 4) { c.setFillColor(red: .random(in: 0...1), green: .random(in: 0...1), blue: .random(in: 0...1), alpha: 1); c.fill(CGRect(x: x, y: y, width: 4, height: 4)) } } }
                else { c.setFillColor(NSColor(hue: Double(i) / Double(n), saturation: 1, brightness: 1, alpha: 1).cgColor); c.fill(CGRect(x: 50, y: 50, width: 80, height: 100)) }
                CGImageDestinationAddImage(dst, c.makeImage()!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.1]] as CFDictionary)
            }
            CGImageDestinationFinalize(dst); return d as Data
        }
        let gif = try? Importer.clip(from: file(.gif, 4), name: "test", cutOut: false)
        check("GIF keeps its frames and timing", gif?.frames.count == 4 && abs((gif?.ends.last ?? 0) - 0.4) < 0.01 && gif?.frame(at: 0.05) != gif?.frame(at: 0.25) && gif?.frame(at: 0.05) == gif?.frame(at: 0.45))
        check("empty margins are trimmed", gif.flatMap { NSImage(data: $0.frames[0]) }.map { abs($0.size.width / $0.size.height - 0.8) < 0.08 } ?? false)
        check("still picture works", (try? Importer.clip(from: file(.png, 1), name: "x", cutOut: false))?.frames.count == 1)
        let long = try? Importer.clip(from: file(.gif, 400, size: 40), name: "x", cutOut: false)
        check("long GIF is thinned, same length", (long?.frames.count ?? 999) <= Clip.maxFrames && abs((long?.ends.last ?? 0) - 40) < 0.5)
        let hard = try? Importer.clip(from: file(.gif, 3, noisy: true), name: "x", cutOut: false)
        var worst = IslandState(frame: hard?.frames.max { $0.count < $1.count }, motion: .wander, t: 12345.678901234, effect: .lightning, color: 0xFFFFFF, effectColor: 0xFFFFFF, edge: 0xFFFFFF, place: .right, left: 107.123456789, right: 107.123456789, scale: 1.123456789, tall: 149.123456789, flip: true)
        worst.pal = "biscuit"
        check("busiest frame fits 4 KB (\(bytes(worst)) bytes)", hard != nil && bytes(worst) < 4000)
        let scene = ImageRenderer(content: SideView(state: IslandState(pal: "akari", t: 0.3), side: .right, width: 26, zoom: 14)
            .frame(width: 480, height: 420).background(LinearGradient(colors: [.teal, .indigo], startPoint: .top, endPoint: .bottom)))
        let photo = scene.cgImage.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) } ?? Data()
        let cut = (try? Importer.clip(from: photo, name: "x", cutOut: true)).map { pixels(IslandState(frame: $0.frames[0]), 26) } ?? []
        check("background removal keeps the character and clears the corners", ink(cut) > 300 && cut.count > 3 && cut[(4 * 52 + 8) * 4 + 3] < 40)
        check("text file refused", (try? Importer.clip(from: Data("hello".utf8), name: "x", cutOut: false)) == nil)

        // Saving
        let store = ClipStore(folder: tmp.appendingPathComponent("Animations")), suite = "notchgif.test.\(UUID().uuidString)", defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        if let gif { try? store.save(gif) }
        let m = Model(store: store, defaults: defaults)
        check("animations are saved", m.clips.count == 1)
        if let c = m.clips.first { m.choose(c) }
        m.settings.left = 70
        let again = Model(store: store, defaults: defaults)
        check("settings survive a restart", again.settings == m.settings && again.clip != nil && again.settings.left == 70)
        if let c = again.clips.first { again.rename(c, to: "  New name "); check("rename works", again.clips.first?.name == "New name"); again.delete(again.clips[0]) }
        check("deleting falls back to a character", again.clips.isEmpty && again.settings.clip == nil && again.state(at: 0).frame == nil)
        try? Data("broken".utf8).write(to: store.folder.appendingPathComponent("bad.clip"))
        check("damaged file is ignored", store.load().isEmpty)

        print("failures", fails)
        return fails == 0 ? 0 : 1
    }
}
