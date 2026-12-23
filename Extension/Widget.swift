import ActivityKit
import SwiftUI
import WidgetKit

struct NotchGIFActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NotchGIFAttributes.self) { c in
            Big(state: c.state, width: 280).padding(8)
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { Big(state: c.state, width: 280) }
            } compactLeading: {
                // macOS sizes the island to fit these two views.
                if c.state.left > 0 { SideView(state: c.state, side: .left, width: c.state.left) }
            } compactTrailing: {
                if c.state.right > 0 { SideView(state: c.state, side: .right, width: c.state.right) }
            } minimal: {
                Big(state: c.state, width: 24, height: 24)
            }
            .keylineTint(c.state.edge.map { Color(hex: $0) })
        }
    }
}

/// The whole scene in one view, for the expanded island.
struct Big: View {
    var state: IslandState
    var width: Double
    var height: Double?
    var body: some View {
        var s = state
        s.place = .right
        return SideView(state: s, side: .right, width: width, height: height ?? state.tall)
    }
}

@main
struct NotchGIFBundle: WidgetBundle {
    var body: some Widget { NotchGIFActivity() }
}
