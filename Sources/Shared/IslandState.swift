import ActivityKit
import Foundation

enum Motion: String, Codable, CaseIterable, Identifiable {
    case idle, run, jump, dance, float, attack, wander
    var id: String { rawValue }
    var title: String { self == .attack ? "Attack" : rawValue.capitalized }
    var symbol: String {
        switch self {
        case .idle: "figure.stand"
        case .run: "figure.run"
        case .jump: "arrow.up"
        case .dance: "music.note"
        case .float: "cloud"
        case .attack: "bolt"
        case .wander: "arrow.left.arrow.right"
        }
    }
}

enum Effect: String, Codable, CaseIterable, Identifiable {
    case none, sparkles, flames, waves, petals, lightning, snow, hearts
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var defaultColor: UInt32 {
        switch self {
        case .none, .sparkles: 0xFFD84D
        case .flames: 0xFF6A2B
        case .waves: 0x3BA7FF
        case .petals: 0xFF9EC4
        case .lightning: 0xFFE94A
        case .snow: 0xDDF1FF
        case .hearts: 0xFF5C8A
        }
    }
}

enum Placement: String, Codable, CaseIterable, Identifiable {
    case left, right, both
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// Everything the island needs to draw one moment. ActivityKit allows 4 KB in total,
/// so characters are sent by name and only imported animations carry a picture.
struct IslandState: Codable, Hashable {
    var pal = "mochi"
    var frame: Data?
    var motion = Motion.idle
    var t = 0.0             // seconds of animation, already scaled by speed
    var effect = Effect.none
    var color: UInt32?      // nil keeps the character's own colour
    var effectColor: UInt32 = 0xFFD84D
    var edge: UInt32?       // colour of the thin line around the expanded island
    var place = Placement.right
    var left = 0.0          // width of each side, in points
    var right = 34.0
    var scale = 1.0
    var tall = 90.0         // height of the expanded island's content
    var flip = false
}

struct NotchGIFAttributes: ActivityAttributes {
    typealias ContentState = IslandState
}
