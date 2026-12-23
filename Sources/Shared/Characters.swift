import SwiftUI

// Original characters, drawn in code in a 100×100 space with the feet at y = 96.
// The island is black, so avoid very dark colours at the outline.

struct Pal: Identifiable, Hashable {
    enum Group: String, CaseIterable { case heroes = "Anime Heroes", critters = "Cartoon Friends" }
    var id: String, name: String, blurb: String, color: UInt32, group: Group
    var motion: Motion, effect: Effect

    static let all: [Pal] = [
        Pal(id: "ren", name: "Ren", blurb: "Storm swordsman", color: 0x7C6BFF, group: .heroes, motion: .attack, effect: .lightning),
        Pal(id: "akari", name: "Akari", blurb: "Ember mage", color: 0xFF5A3C, group: .heroes, motion: .attack, effect: .flames),
        Pal(id: "yuki", name: "Yuki", blurb: "Snow spirit", color: 0x8FD3FF, group: .heroes, motion: .float, effect: .snow),
        Pal(id: "kuro", name: "Kuro", blurb: "Rooftop ninja", color: 0x4E68A8, group: .heroes, motion: .run, effect: .none),
        Pal(id: "hana", name: "Hana", blurb: "Blossom guardian", color: 0xFF8FBF, group: .heroes, motion: .dance, effect: .petals),
        Pal(id: "tsuno", name: "Tsuno", blurb: "Little horned rascal", color: 0x2FC7A5, group: .heroes, motion: .jump, effect: .none),
        Pal(id: "mochi", name: "Mochi", blurb: "Sleepy cat", color: 0xFFB45E, group: .critters, motion: .wander, effect: .none),
        Pal(id: "biscuit", name: "Biscuit", blurb: "Very good dog", color: 0xE89A4F, group: .critters, motion: .run, effect: .none),
        Pal(id: "clover", name: "Clover", blurb: "Bouncy bunny", color: 0xF6EAF2, group: .critters, motion: .jump, effect: .hearts),
        Pal(id: "ribbit", name: "Ribbit", blurb: "Happy frog", color: 0x6BCB5A, group: .critters, motion: .jump, effect: .waves),
        Pal(id: "pip", name: "Pip", blurb: "Tiny penguin", color: 0x5C86D6, group: .critters, motion: .wander, effect: .snow),
        Pal(id: "boo", name: "Boo", blurb: "Friendly ghost", color: 0xF1F3FF, group: .critters, motion: .float, effect: .none),
        Pal(id: "blob", name: "Blob", blurb: "Wobbly slime", color: 0x54D6C4, group: .critters, motion: .jump, effect: .none),
        Pal(id: "bolt", name: "Bolt", blurb: "Pocket robot", color: 0xA9B7C9, group: .critters, motion: .dance, effect: .sparkles),
    ]
    static func find(_ id: String) -> Pal { all.first { $0.id == id } ?? all[0] }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    /// The colour mixed towards white (positive) or black (negative).
    static func shade(_ hex: UInt32, _ by: Double) -> Color {
        let to = by > 0 ? 255.0 : 0, k = abs(by)
        func c(_ s: UInt32) -> Double { (Double(hex >> s & 255) * (1 - k) + to * k) / 255 }
        return Color(.sRGB, red: c(16), green: c(8), blue: c(0))
    }
}

private func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

extension GraphicsContext {
    func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: Color) {
        fill(Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)), with: .color(c))
    }
    func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ c: Color) {
        fill(Path(roundedRect: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h), cornerRadius: r), with: .color(c))
    }
    func poly(_ c: Color, _ p: [(Double, Double)]) {
        fill(Path { q in q.addLines(p.map { pt($0.0, $0.1) }); q.closeSubpath() }, with: .color(c))
    }
    func limb(_ a: (Double, Double), _ b: (Double, Double), _ w: Double, _ c: Color) {
        stroke(Path { $0.move(to: pt(a.0, a.1)); $0.addLine(to: pt(b.0, b.1)) }, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round))
    }
    func curve(_ a: (Double, Double), _ m: (Double, Double), _ b: (Double, Double), _ w: Double, _ c: Color) {
        stroke(Path { $0.move(to: pt(a.0, a.1)); $0.addQuadCurve(to: pt(b.0, b.1), control: pt(m.0, m.1)) }, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round))
    }
}

private let ink = Color(hex: 0x231B2E)

/// Two eyes looking to the right, closed during a blink.
private func eyes(_ g: GraphicsContext, _ y: Double, gap: Double, w: Double, h: Double, iris: Color = ink, at x: Double = 53, blink: Bool) {
    for e in [x - gap / 2, x + gap / 2] {
        if blink { g.curve((e - w / 2, y), (e, y + 3), (e + w / 2, y), 2.5, ink); continue }
        g.oval(e, y, w, h, ink)
        if iris != ink { g.oval(e, y + h * 0.14, w * 0.76, h * 0.62, iris) }
        g.oval(e + w * 0.14, y - h * 0.22, w * 0.42, h * 0.34, .white)
    }
}
private func cheeks(_ g: GraphicsContext, _ y: Double, _ gap: Double) {
    for x in [53 - gap / 2, 53 + gap / 2] { g.oval(x, y, 8, 5, Color(hex: 0xFF7F8F).opacity(0.55)) }
}

func drawPal(_ g: GraphicsContext, _ id: String, _ p: Pose, _ hex: UInt32) {
    switch id {
    case "ren", "akari", "yuki", "kuro", "hana", "tsuno": hero(g, id, p, hex)
    case "boo": ghost(g, p, hex)
    case "blob": slime(g, p, hex)
    case "bolt": robot(g, p, hex)
    case "pip": penguin(g, p, hex)
    default: critter(g, id, p, hex)
    }
}

// MARK: Heroes

private func hero(_ g: GraphicsContext, _ id: String, _ p: Pose, _ hex: UInt32) {
    let main = Color(hex: hex), dark = Color.shade(hex, -0.35), light = Color.shade(hex, 0.45)
    let skin = Color(hex: 0xFFDCC2)
    let hair: Color, hairDark: Color, iris: Color
    switch id {
    case "ren": (hair, hairDark, iris) = (Color(hex: 0xE4E6F5), Color(hex: 0xAEB3D6), main)
    case "akari": (hair, hairDark, iris) = (Color(hex: 0xD9702F), Color(hex: 0xA84A1E), Color(hex: 0xFFB02E))
    case "yuki": (hair, hairDark, iris) = (Color(hex: 0xF7FBFF), Color(hex: 0xBFD9F2), Color(hex: 0x3F8FE0))
    case "kuro": (hair, hairDark, iris) = (main, dark, Color(hex: 0x9FE8FF))
    case "hana": (hair, hairDark, iris) = (main, dark, Color(hex: 0x4FB477))
    default: (hair, hairDark, iris) = (main, dark, Color(hex: 0xFFC23D))
    }
    let sway = p.arm * 5

    // Behind the body
    if id == "yuki" {
        g.fill(Path { q in q.move(to: pt(26, 34)); q.addQuadCurve(to: pt(18 - sway, 88), control: pt(12, 62)); q.addLine(to: pt(80 - sway, 88)); q.addQuadCurve(to: pt(76, 34), control: pt(88, 62)); q.closeSubpath() }, with: .color(hairDark))
    }
    if id == "akari" {
        for s in [-1.0, 1] { g.curve((50 + s * 24, 26), (50 + s * 46, 36), (50 + s * 38 - sway, 70), 13, hair) }
    }
    if id == "kuro" { // scarf tails stream behind
        g.curve((40, 64), (18, 56 + sway), (2, 68 - sway), 8, Color(hex: 0xF0425A))
        g.curve((40, 66), (22, 70 - sway), (8, 82 + sway), 6, Color(hex: 0xC92B45))
    }
    if id == "tsuno" { g.curve((38, 84), (14, 88), (12, 68 + sway), 4, main); g.poly(main, [(6, 70 + sway), (12, 58 + sway), (19, 70 + sway)]) }

    // Legs and body
    let boot = id == "yuki" ? light : ink.mix(with: main, by: 0.35)
    g.limb((44, 82), (44 - p.leg * 9, 93), 9, boot)
    g.limb((57, 82), (57 + p.leg * 9, 93), 9, boot)
    let coat = id == "akari" ? Color(hex: hex) : id == "tsuno" ? Color(hex: 0xF2A541) : id == "kuro" ? dark : id == "hana" ? Color(hex: 0xFFF4F8) : main
    let trim = id == "hana" ? main : id == "kuro" ? main : light
    g.limb((40, 68), (32 - p.arm * 4, 79), 8, coat)
    g.poly(coat, [(38, 60), (63, 60), (70, 86), (31, 86)])
    g.poly(trim, [(46, 60), (56, 60), (51, 72)])
    g.box(50.5, 77, 32, 4, 1, trim)

    // Head
    g.oval(50, 38, 56, 53, skin)
    if id == "kuro" { g.fill(Path { $0.addArc(center: pt(50, 38), radius: 27.5, startAngle: .degrees(12), endAngle: .degrees(168), clockwise: false) }, with: .color(dark)) }
    eyes(g, 42, gap: 22, w: 10, h: 14, iris: iris, blink: p.blink)
    if id != "kuro" {
        cheeks(g, 51, 36)
        if p.swing != nil { g.oval(54, 55, 6, 5, Color(hex: 0xB23A48)) } else { g.curve((50, 54), (54, 57.5), (58, 54), 2, Color(hex: 0xB23A48)) }
    }

    // Hair
    let cap = Path { q in
        q.move(to: pt(21, 42)); q.addQuadCurve(to: pt(50, 5), control: pt(17, 7)); q.addQuadCurve(to: pt(79, 42), control: pt(83, 7))
        q.addLine(to: pt(72, 30)); q.addLine(to: pt(64, 36)); q.addLine(to: pt(58, 26)); q.addLine(to: pt(47, 36)); q.addLine(to: pt(41, 26)); q.addLine(to: pt(30, 38)); q.closeSubpath()
    }
    switch id {
    case "ren", "tsuno":
        g.poly(hairDark, [(20, 40), (8, 26), (22, 24), (14, 8), (32, 14), (40, 0), (50, 11), (64, 1), (68, 14), (86, 9), (79, 25), (92, 30), (79, 42)])
        g.fill(cap, with: .color(hair))
    case "hana":
        g.box(23, 42, 11, 34, 5, hair); g.box(77, 42, 11, 34, 5, hair); g.fill(cap, with: .color(hair))
        for a in 0..<5 { let r = Double(a) / 5 * 2 * .pi; g.oval(70 + cos(r) * 5, 17 + sin(r) * 5, 7, 7, .white) }
        g.oval(70, 17, 5, 5, Color(hex: 0xFFC93D))
    case "kuro":
        g.fill(cap, with: .color(hair)); g.box(50, 27, 56, 8, 3, Color(hex: 0xF0425A)); g.box(54, 27, 14, 6, 2, Color(hex: 0xE8EDF5))
    default:
        g.fill(cap, with: .color(hair)); g.curve((36, 14), (48, 8), (60, 13), 3, light.opacity(0.6))
        if id == "yuki" { g.poly(Color(hex: 0x6FC3FF), [(50, 9), (54, 15), (50, 22), (46, 15)]) }
    }
    if id == "tsuno" { for s in [-1.0, 1] { g.poly(Color(hex: 0xFFF0CF), [(50 + s * 13, 13), (50 + s * 24, 12), (50 + s * 22, -4)]) } }

    // Front arm and weapon
    let turn = p.swing.map { -70 + 150 * $0 } ?? (-25 + p.arm * 14)
    if let s = p.swing, s > 0, id != "yuki" { // trail behind the blade
        g.stroke(Path { $0.addArc(center: pt(62, 68), radius: 36, startAngle: .degrees(-90), endAngle: .degrees(-90 + 140 * s), clockwise: false) },
                 with: .color(light.opacity(0.75)), style: StrokeStyle(lineWidth: 7 * (1 - abs(s - 0.6) * 0.6), lineCap: .round))
    }
    var a = g
    a.translateBy(x: 62, y: 68); a.rotate(by: .degrees(turn))
    a.limb((0, 0), (9, 0), 8, coat); a.oval(12, 0, 8, 8, skin)
    switch id {
    case "ren": a.limb((14, 0), (40, -4), 5, Color(hex: 0xF3F6FF)); a.limb((16, 1), (38, -2), 2, light); a.limb((15, -5), (16, 5), 3.5, Color(hex: 0xFFC93D))
    case "akari": a.limb((6, 4), (32, -9), 4, Color(hex: 0x9A6238)); a.oval(35, -11, 14, 14, Color(hex: 0xFF8A2B)); a.oval(35, -10, 7, 7, Color(hex: 0xFFE27A))
    case "kuro": a.poly(Color(hex: 0xDCE4F0), [(13, -3), (32, 0), (13, 3)])
    case "hana": a.limb((12, 0), (32, -6), 3, Color(hex: 0x5BAF6A)); for k in 0..<5 { let r = Double(k) / 5 * 2 * .pi; a.oval(34 + cos(r) * 5, -7 + sin(r) * 5, 7, 7, main) }; a.oval(34, -7, 5, 5, Color(hex: 0xFFE27A))
    case "tsuno": a.limb((12, 0), (34, -4), 9, Color(hex: 0xB4895C)); for x in [20.0, 27, 34] { a.oval(x, -3, 3, 3, .white) }
    default: break
    }
}

// MARK: Critters

private func critter(_ g: GraphicsContext, _ id: String, _ p: Pose, _ hex: UInt32) {
    let c = Color(hex: hex), dark = Color.shade(hex, -0.28), pale = Color.shade(hex, 0.72)
    // Tail, feet, body
    if id == "mochi" { g.curve((32, 82), (4, 84), (12, 54 + p.arm * 8), 8, dark) }
    if id == "biscuit" { g.curve((32, 76), (8, 72), (18, 56 + p.arm * 8), 11, c); g.oval(18, 57 + p.arm * 8, 7, 7, pale) }
    if id == "clover" { g.oval(27, 82, 15, 15, .white) }
    g.oval(40 - p.leg * 8, 92, 17, 9, dark); g.oval(60 + p.leg * 8, 92, 17, 9, dark)
    g.oval(50, 78, 46, 34, c); g.oval(52, 81, 27, 24, pale)
    g.limb((64, 72), (73, 74 - p.arm * 10 - (p.swing ?? 0) * 12), 9, c)
    // Ears
    let e = p.arm * 3
    switch id {
    case "clover":
        for s in [-1.0, 1] { g.curve((50 + s * 12, 28), (50 + s * 14, 10), (50 + s * 17 - e, 2), 13, c); g.curve((50 + s * 12, 24), (50 + s * 14, 12), (50 + s * 16 - e, 5), 5, Color(hex: 0xFFA3BE)) }
    case "ribbit":
        for s in [-1.0, 1] { g.oval(52 + s * 17, 22, 24, 24, c) }
    default:
        for s in [-1.0, 1] {
            g.poly(id == "biscuit" ? dark : c, [(50 + s * 30, 36), (50 + s * 28 - e, 6), (50 + s * 6, 22)])
            g.poly(Color(hex: 0xFFA3AE), [(50 + s * 25, 28), (50 + s * 24.5 - e, 14), (50 + s * 13, 22)])
        }
    }
    // Face
    g.oval(50, 45, 66, 52, c)
    switch id {
    case "ribbit":
        for s in [-1.0, 1] {
            if p.blink { g.curve((46 + s * 17, 22), (52 + s * 17, 26), (58 + s * 17, 22), 3, ink); continue }
            g.oval(52 + s * 17, 22, 17, 17, .white); g.oval(54 + s * 17, 22, 9, 11, ink); g.oval(56 + s * 17, 19, 4, 4, .white)
        }
        g.curve((36, 48), (53, 62), (70, 48), 3, ink); cheeks(g, 47, 46)
    case "biscuit":
        g.oval(54, 55, 38, 28, pale); g.oval(40, 32, 8, 5, pale); g.oval(66, 32, 8, 5, pale)
        eyes(g, 42, gap: 27, w: 9, h: 11, blink: p.blink)
        g.oval(56, 58, 9, 11, Color(hex: 0xFF7F8F)); g.oval(55, 51, 10, 7, ink); cheeks(g, 52, 48)
    default:
        if id == "mochi" { for x in [42.0, 50, 58] { g.limb((x, 21), (x, 29), 4, dark) } }
        eyes(g, 44, gap: 28, w: 10, h: 13, blink: p.blink)
        g.oval(53, 51, 6, 4, Color(hex: 0xFF7F8F))
        g.curve((47, 55), (50, 59), (53, 55), 2, ink); g.curve((53, 55), (56, 59), (59, 55), 2, ink); cheeks(g, 54, 46)
        if id == "clover" { g.box(53, 59, 5, 5, 1, .white) }
        if id == "mochi" { for s in [-1.0, 1] { g.limb((53 + s * 26, 51), (53 + s * 38, 48), 1.8, pale); g.limb((53 + s * 26, 55), (53 + s * 38, 56), 1.8, pale) } }
    }
}

private func ghost(_ g: GraphicsContext, _ p: Pose, _ hex: UInt32) {
    let c = Color(hex: hex), w = p.arm * 5
    g.fill(Path { q in
        q.move(to: pt(20, 88)); q.addLine(to: pt(20, 44)); q.addCurve(to: pt(80, 44), control1: pt(20, 2), control2: pt(80, 2)); q.addLine(to: pt(80, 88))
        q.addQuadCurve(to: pt(65, 86), control: pt(72, 100 + w)); q.addQuadCurve(to: pt(50, 86), control: pt(57, 74 - w))
        q.addQuadCurve(to: pt(35, 86), control: pt(43, 100 + w)); q.addQuadCurve(to: pt(20, 88), control: pt(27, 74 - w))
    }, with: .color(c))
    g.oval(17, 60 - w, 15, 12, c); g.oval(84, 58 + w - (p.swing ?? 0) * 12, 15, 12, c)
    eyes(g, 42, gap: 25, w: 11, h: 16, blink: p.blink); cheeks(g, 53, 42); g.oval(53, 58, 9, 10, Color(hex: 0x5A4A72))
}

private func slime(_ g: GraphicsContext, _ p: Pose, _ hex: UInt32) {
    let c = Color(hex: hex), w = p.arm * 4
    g.fill(Path { q in
        q.move(to: pt(10, 86)); q.addCurve(to: pt(50, 22 + w), control1: pt(8, 46), control2: pt(32, 38)); q.addCurve(to: pt(90, 86), control1: pt(68, 38), control2: pt(92, 46))
        q.addQuadCurve(to: pt(10, 86), control: pt(50, 106))
    }, with: .color(c))
    g.oval(50, 88, 58, 8, .shade(hex, -0.18)); g.oval(31, 58, 10, 16, .white.opacity(0.65))
    eyes(g, 66, gap: 26, w: 10, h: 14, blink: p.blink); g.curve((48, 76), (53, 82), (58, 76), 3, ink); cheeks(g, 75, 42)
}

private func penguin(_ g: GraphicsContext, _ p: Pose, _ hex: UInt32) {
    let c = Color(hex: hex), orange = Color(hex: 0xFFA93D)
    g.oval(40 - p.leg * 7, 93, 18, 8, orange); g.oval(60 + p.leg * 7, 93, 18, 8, orange)
    g.limb((24, 56), (15, 72 - p.arm * 9), 11, .shade(hex, -0.25))
    g.box(50, 53, 62, 80, 31, c); g.oval(53, 66, 44, 50, .white)
    g.oval(43, 36, 25, 26, .white); g.oval(64, 36, 25, 26, .white)
    g.limb((78, 56), (86, 72 + p.arm * 9 - (p.swing ?? 0) * 26), 11, .shade(hex, -0.25))
    eyes(g, 37, gap: 21, w: 9, h: 12, blink: p.blink); g.poly(orange, [(47, 45), (61, 45), (54, 54)]); cheeks(g, 48, 38)
}

private func robot(_ g: GraphicsContext, _ p: Pose, _ hex: UInt32) {
    let c = Color(hex: hex), dark = Color.shade(hex, -0.4), glow = Color(hex: 0x5CF0FF)
    g.limb((50, 18), (50 + p.arm * 4, 6), 3, dark); g.oval(50 + p.arm * 4, 6, 10, 10, Color(hex: 0xFF5C6C))
    g.limb((41, 84), (41 - p.leg * 7, 92), 9, dark); g.limb((60, 84), (60 + p.leg * 7, 92), 9, dark)
    g.limb((32, 70), (20, 76 + p.arm * 9), 8, dark); g.limb((68, 70), (80, 76 - p.arm * 9 - (p.swing ?? 0) * 20), 8, dark)
    g.box(50, 74, 38, 28, 7, c); g.oval(50, 74, 12, 12, glow); g.oval(50, 74, 6, 6, .white)
    g.box(17, 38, 8, 18, 3, dark); g.box(83, 38, 8, 18, 3, dark)
    g.box(50, 38, 62, 44, 13, c); g.box(52, 38, 49, 30, 9, ink)
    for x in [42.0, 63] { p.blink ? g.box(x, 36, 11, 3, 1, glow) : g.box(x, 36, 10, 13, 4, glow) }
    g.curve((47, 46), (52.5, 50), (58, 46), 2.5, glow)
}
