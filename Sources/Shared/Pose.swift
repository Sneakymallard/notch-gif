import Foundation

/// Where a character is at one moment. Distances are in the 100×100 drawing space.
struct Pose {
    var dx = 0.0, dy = 0.0      // offset; negative dy is up
    var angle = 0.0             // degrees
    var sx = 1.0, sy = 1.0      // squash and stretch
    var leg = 0.0, arm = 0.0    // -1...1
    var swing: Double?          // weapon progress 0...1 during an attack
    var travel = 0.5            // 0...1 across the available width
    var faceLeft = false
    var blink = false

    init(_ motion: Motion, _ t: Double) {
        func wave(_ hz: Double, _ shift: Double = 0) -> Double { sin((t * hz + shift) * 2 * .pi) }
        func cycle(_ length: Double) -> Double { let r = t.truncatingRemainder(dividingBy: length); return (r < 0 ? r + length : r) / length }
        blink = cycle(3.1) > 0.95
        switch motion {
        case .idle:
            sy = 1 + 0.03 * wave(0.7); sx = 2 - sy; arm = 0.25 * wave(0.7)
        case .run:
            leg = wave(2.2); arm = -leg; dy = -5 * abs(wave(2.2)); angle = 5
        case .jump:
            let c = cycle(1.1)
            if c < 0.2 { let k = sin(c / 0.2 * .pi); sy = 1 - 0.16 * k; sx = 1 + 0.12 * k }
            else { let k = sin((c - 0.2) / 0.8 * .pi); dy = -20 * k; sy = 1 + 0.05 * k; sx = 2 - sy; arm = k; leg = 0.4 * k }
        case .dance:
            angle = 9 * wave(1); dx = 6 * wave(1); dy = -5 * abs(wave(1)); arm = wave(2); leg = 0.6 * wave(1)
        case .float:
            dy = -5 + 5 * wave(0.45); angle = 5 * wave(0.3); arm = 0.5 * wave(0.45)
        case .attack:
            let c = cycle(1.5)
            if c < 0.35 { let k = c / 0.35; swing = 0; dx = -5 * k; angle = -7 * k }
            else if c < 0.5 { let k = (c - 0.35) / 0.15; swing = k; dx = -5 + 15 * k; angle = -7 + 17 * k; leg = k }
            else { let k = (c - 0.5) / 0.5; swing = 1; dx = 10 * (1 - k); angle = 10 * (1 - k); leg = 1 - k }
        case .wander:
            let c = cycle(8)
            travel = c < 0.5 ? c * 2 : 2 - c * 2
            faceLeft = c >= 0.5
            leg = wave(1.8); arm = -leg; dy = -4 * abs(wave(1.8))
        }
    }
}
