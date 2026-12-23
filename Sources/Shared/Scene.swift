import SwiftUI

/// Draws one side of the island. The app's preview and the real island both use this.
struct SideView: View {
    var state: IslandState
    var side: Placement
    var width: Double
    var height = 26.0
    var zoom = 1.0

    var body: some View {
        Canvas { g, _ in
            var g = g
            g.scaleBy(x: zoom, y: zoom)
            let size = CGSize(width: width, height: height)
            drawEffect(g, size, state)
            if state.place == .both || state.place == side { drawActor(g, size, state, mirrored: state.place == .both && side == .left) }
        }
        .frame(width: width * zoom, height: height * zoom)
        .clipShape(.rect(cornerRadius: min(height * 0.42, 14) * zoom))
        .transaction { $0.animation = nil } // no cross-fade between moments
        .accessibilityHidden(true)
    }
}

/// One character, or one imported picture, centred in the given space.
func drawActor(_ g: GraphicsContext, _ size: CGSize, _ s: IslandState, mirrored: Bool = false) {
    var pose = Pose(s.motion, s.t), g = g
    let picture = s.frame.flatMap { NSImage(data: $0) }
    let shape = picture.map { $0.size.width / max($0.size.height, 1) } ?? 1
    // Leave headroom for jumps and swings, and never spill over a narrow side.
    let h = min(size.height, size.width / shape) * s.scale * (picture == nil ? 1 : 0.94) * (s.motion == .jump ? 0.84 : 1)
    let w = h * shape, k = h / 100
    let room = max(0, size.width - w)
    let x = (s.motion == .wander ? pose.travel : 0.5) * room + w / 2
    if s.motion != .wander { pose.dx = min(max(pose.dx * k, -room / 2 - 2), room / 2 + 2) / k }
    g.translateBy(x: x + pose.dx * k, y: size.height / 2 + 50 * k + pose.dy * k)
    if (pose.faceLeft != s.flip) != mirrored { g.scaleBy(x: -1, y: 1) }
    g.rotate(by: .degrees(pose.angle))
    g.scaleBy(x: pose.sx, y: pose.sy)
    if let picture {
        let r = CGRect(x: -w / 2, y: -h, width: w, height: h)
        g.clip(to: Path(roundedRect: r, cornerRadius: h * 0.12))
        g.draw(Image(nsImage: picture), in: r)
    } else {
        let pal = Pal.find(s.pal)
        g.scaleBy(x: k * 0.9, y: k * 0.9)
        g.translateBy(x: -50, y: -98)
        drawPal(g, pal.id, pose, s.color ?? pal.color)
    }
}

/// A repeatable "random" number from 0 to 1.
private func rnd(_ i: Int, _ salt: Double) -> Double { let v = sin(Double(i) * 127.1 + salt * 311.7) * 43758.5453; return v - v.rounded(.down) }

func drawEffect(_ g: GraphicsContext, _ size: CGSize, _ s: IslandState) {
    guard s.effect != .none, size.width > 2 else { return }
    let c = Color(hex: s.effectColor), light = Color.shade(s.effectColor, 0.6), w = size.width, h = size.height, u = h / 26
    let count = max(4, Int(w / (6 * u)))
    switch s.effect {
    case .none: break
    case .sparkles:
        for i in 0..<count {
            let life = (s.t * 0.7 + rnd(i, 1)).truncatingRemainder(dividingBy: 1), r = sin(life * .pi) * 3.4 * u
            star(g, rnd(i, 2) * w, rnd(i, 3) * h, r, i % 2 == 0 ? c : light)
        }
    case .flames:
        for i in 0..<(count * 2) {
            let life = (s.t * 1.1 + rnd(i, 1)).truncatingRemainder(dividingBy: 1), r = (1 - life * 0.8) * 7 * u
            let x = (Double(i) + 0.5) / Double(count * 2) * w + sin(s.t * 5 + Double(i)) * 1.5 * u
            g.oval(x, h - life * h * 0.8, r, r * 1.5, (life < 0.25 ? light : c).opacity(1 - life * 0.6))
        }
    case .waves:
        for (n, shade) in [(0.0, c.opacity(0.5)), (1.7, c)] {
            g.fill(Path { q in
                q.move(to: CGPoint(x: 0, y: h))
                for x in stride(from: 0.0, through: w + 2, by: 2) { q.addLine(to: CGPoint(x: x, y: h * (n == 0 ? 0.66 : 0.76) + sin(x / (5 * u) + s.t * 4 + n) * 2.4 * u)) }
                q.addLine(to: CGPoint(x: w, y: h)); q.closeSubpath()
            }, with: .color(shade))
        }
        for i in 0..<(count / 2) { let l = (s.t * 0.8 + rnd(i, 4)).truncatingRemainder(dividingBy: 1); g.oval(rnd(i, 5) * w, h * 0.75 - sin(l * .pi) * h * 0.5, 2 * u, 2.6 * u, light) }
    case .petals, .snow, .hearts:
        for i in 0..<count {
            let speed = 0.16 + rnd(i, 1) * 0.14, l = (s.t * speed + rnd(i, 2)).truncatingRemainder(dividingBy: 1)
            let up = s.effect == .hearts, y = (up ? 1 - l : l) * (h + 6 * u) - 3 * u
            let x = rnd(i, 3) * w + sin(s.t * 1.4 + Double(i)) * 3 * u
            var q = g; q.translateBy(x: x, y: y)
            if s.effect == .petals { q.rotate(by: .degrees(s.t * 90 + Double(i) * 50)); q.oval(0, 0, 5 * u, 2.8 * u, i % 2 == 0 ? c : light) }
            else if s.effect == .snow { q.oval(0, 0, (1.4 + rnd(i, 6) * 1.6) * u, (1.4 + rnd(i, 6) * 1.6) * u, c) }
            else { let r = 1.7 * u; q.oval(-r * 0.8, 0, r * 2, r * 2, c); q.oval(r * 0.8, 0, r * 2, r * 2, c); q.poly(c, [(-r * 1.7, r * 0.4), (r * 1.7, r * 0.4), (0, r * 2.4)]) }
        }
    case .lightning:
        let beat = Int(s.t * 5), power = 1 - (s.t * 5 - Double(beat))
        guard beat % 4 < 2 else { return }
        var points: [CGPoint] = []
        for i in 0...max(4, count / 2) { points.append(CGPoint(x: Double(i) / Double(max(4, count / 2)) * w, y: h * (0.2 + 0.6 * rnd(i + beat * 17, 7)))) }
        let bolt = Path { $0.addLines(points) }
        g.stroke(bolt, with: .color(c.opacity(0.45 * power)), style: StrokeStyle(lineWidth: 4 * u, lineJoin: .round))
        g.stroke(bolt, with: .color(light.opacity(0.4 + 0.6 * power)), style: StrokeStyle(lineWidth: 1.4 * u, lineJoin: .round))
    }
}

private func star(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ c: Color) {
    let i = r * 0.28
    g.poly(c, [(x, y - r), (x + i, y - i), (x + r, y), (x + i, y + i), (x, y + r), (x - i, y + i), (x - r, y), (x - i, y - i)])
}
