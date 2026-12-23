import SwiftUI
import UniformTypeIdentifiers

/// Stands in for `@State`, which needs a macro plugin that only ships with Xcode.
final class Local<Value>: ObservableObject {
    @Published var value: Value
    init(_ v: Value) { value = v }
}

enum Page: String, CaseIterable, Identifiable {
    case characters = "Characters", animations = "My Animations", size = "Island Size", style = "Motion & Style", general = "General"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .characters: "person.2"
        case .animations: "photo.on.rectangle.angled"
        case .size: "arrow.left.and.right"
        case .style: "paintbrush"
        case .general: "gearshape"
        }
    }
}

struct MainView: View {
    @EnvironmentObject private var model: Model
    @AppStorage("page") private var page = Page.characters
    @AppStorage("cutOut") private var cutOut = true
    @StateObject private var dropping = Local(false)

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: Binding<Page?>(get: { page }, set: { if let p = $0 { page = p } })) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            VStack(spacing: 0) {
                IslandPreview().padding([.horizontal, .top], 20).padding(.bottom, 12)
                switch page {
                case .characters: CharactersPage()
                case .animations: AnimationsPage()
                case .size: SizePage()
                case .style: StylePage()
                case .general: GeneralPage()
                }
            }
            .frame(minWidth: 580, minHeight: 520)
            .navigationTitle(page.rawValue)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Toggle("Show in Dynamic Island", isOn: $model.settings.enabled).toggleStyle(.switch).help("Show \(model.title) in the Dynamic Island")
                }
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            page = .animations
            Task { await model.add(urls, cutOut: cutOut) }
            return true
        } isTargeted: { dropping.value = $0 }
        .overlay { if dropping.value { RoundedRectangle(cornerRadius: 12).strokeBorder(.tint, lineWidth: 3).padding(4).allowsHitTesting(false) } }
        .alert("Something went wrong", isPresented: Binding(get: { model.alert != nil }, set: { if !$0 { model.alert = nil } })) { Button("OK") {} } message: { Text(model.alert ?? "") }
    }
}

/// A larger copy of the island, drawn with the same code that macOS shows.
struct IslandPreview: View {
    @EnvironmentObject private var model: Model
    @Environment(\.accessibilityReduceMotion) private var still
    private let start = Date()

    var body: some View {
        VStack(spacing: 10) {
            TimelineView(.animation(minimumInterval: 1 / model.settings.fps, paused: still)) { c in
                let s = model.state(at: c.date.timeIntervalSince(start) * model.settings.speed), z = 1.7
                let wide = max(s.left, s.right) // macOS keeps the island centred
                HStack(spacing: 0) {
                    SideView(state: s, side: .left, width: s.left, zoom: z).frame(width: wide * z, alignment: .trailing)
                    Color.clear.frame(width: 59 * z)
                    SideView(state: s, side: .right, width: s.right, zoom: z).frame(width: wide * z, alignment: .leading)
                }
                .padding(.horizontal, 8 * z)
                .frame(height: 32 * z)
                .background(.black, in: .capsule)
                .overlay { if let e = s.edge { Capsule().strokeBorder(Color(hex: e).opacity(0.7), lineWidth: 1.5) } }
            }
            .frame(maxWidth: .infinity).frame(height: 104)
            .background(LinearGradient(colors: [Color(hex: 0x6D7BFF), Color(hex: 0xC58BFF), Color(hex: 0xFFA9B8)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 16))
            .accessibilityElement().accessibilityLabel("Preview of \(model.title) in the Dynamic Island")
            HStack(spacing: 6) { StatusLine(); Spacer(); Text(model.title).foregroundStyle(.secondary) }.font(.callout)
        }
    }
}

struct StatusLine: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        switch model.status {
        case .off: Label("Not showing", systemImage: "circle").foregroundStyle(.secondary)
        case .starting: Label("Starting…", systemImage: "circle.dotted").foregroundStyle(.secondary)
        case .on: Label("Showing in your Dynamic Island", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .problem(let why): Label(why, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        }
    }
}

// MARK: Pages

private let columns = [GridItem(.adaptive(minimum: 118), spacing: 14)]

struct Card<Art: View>: View {
    var title: String, detail: String, selected: Bool
    var action: () -> Void
    @ViewBuilder var art: (_ hovering: Bool) -> Art
    @StateObject private var hovering = Local(false)

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                art(hovering.value).frame(height: 84).frame(maxWidth: .infinity).background(.black, in: .rect(cornerRadius: 12))
                Text(title).font(.headline).lineLimit(1).padding(.top, 2)
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(8)
            .background(selected ? AnyShapeStyle(.tint.opacity(0.16)) : AnyShapeStyle(.quaternary.opacity(hovering.value ? 0.8 : 0.4)), in: .rect(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.tint, lineWidth: selected ? 2 : 0) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { hovering.value = $0 }
        .accessibilityLabel("\(title), \(detail)").accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct CharactersPage: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                ForEach(Pal.Group.allCases, id: \.self) { g in
                    Text(g.rawValue).font(.title3.bold()).padding(.top, 4)
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(Pal.all.filter { $0.group == g }) { p in
                            Card(title: p.name, detail: p.blurb, selected: model.settings.clip == nil && model.settings.pal == p.id) { model.choose(p) } art: { moving in
                                Thumb(moving: moving) { t in IslandState(pal: p.id, motion: moving ? p.motion : .idle, t: t) }
                            }
                        }
                    }
                }
            }.padding(20)
        }
    }
}

/// A small picture that only animates while the pointer is over it.
struct Thumb: View {
    var moving: Bool
    var state: (Double) -> IslandState
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !moving)) { c in
            SideView(state: state(moving ? c.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600) : 0.3), side: .right, width: 36, zoom: 2.8)
        }
    }
}

struct AnimationsPage: View {
    @EnvironmentObject private var model: Model
    @StateObject private var picking = Local(false)
    @AppStorage("cutOut") private var cutOut = true
    @StateObject private var renaming = Local<Clip?>(nil)
    @StateObject private var deleting = Local<Clip?>(nil)
    @StateObject private var name = Local("")

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.down").font(.largeTitle).foregroundStyle(.tint)
                    Text("Add your own characters").font(.headline)
                    Text("Drop GIFs or pictures anywhere in this window, or choose them here. Short loops with one clear character work best.")
                        .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    HStack(spacing: 14) {
                        Button("Choose Files…") { picking.value = true }.buttonStyle(.borderedProminent)
                        Toggle("Remove the background", isOn: $cutOut)
                    }
                    if model.importing { ProgressView("Preparing…").controlSize(.small) }
                }
                .frame(maxWidth: .infinity).padding(22)
                .background { RoundedRectangle(cornerRadius: 16).strokeBorder(.quaternary, style: StrokeStyle(lineWidth: 1.5, dash: [6])) }
                .dropDestination(for: URL.self) { urls, _ in Task { await model.add(urls, cutOut: cutOut) }; return true }

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(model.clips) { c in
                        Card(title: c.name, detail: c.frames.count > 1 ? "\(c.frames.count) frames" : "Still picture", selected: model.settings.clip == c.id) { model.choose(c) } art: { moving in
                            Thumb(moving: moving) { t in IslandState(frame: c.frame(at: t), motion: .idle, t: moving ? t : 0) }
                        }
                        .contextMenu {
                            Button("Rename…") { name.value = c.name; renaming.value = c }
                            Button("Delete…", role: .destructive) { deleting.value = c }
                        }
                    }
                }
            }.padding(20)
        }
        .fileImporter(isPresented: $picking.value, allowedContentTypes: [.image], allowsMultipleSelection: true) { r in
            if case .success(let urls) = r { Task { await model.add(urls, cutOut: cutOut) } }
        }
        .alert("Rename animation", isPresented: Binding(get: { renaming.value != nil }, set: { if !$0 { renaming.value = nil } }), presenting: renaming.value) { c in
            TextField("Name", text: $name.value)
            Button("Rename") { model.rename(c, to: name.value) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this animation?", isPresented: Binding(get: { deleting.value != nil }, set: { if !$0 { deleting.value = nil } }), presenting: deleting.value) { c in
            Button("Delete \(c.name)", role: .destructive) { model.delete(c) }
        } message: { _ in Text("Your original file is not affected.") }
    }
}

struct SizePage: View {
    @EnvironmentObject private var model: Model
    @AppStorage("linkSides") private var linked = true
    private let presets: [(String, Double, Double)] = [("Tiny", 26, 26), ("Standard", 44, 44), ("Roomy", 64, 64), ("Wide", 84, 84), ("Maximum", Model.maxWidth, Model.maxWidth)]

    var body: some View {
        Form {
            Section {
                LabeledContent("Presets") {
                    HStack { ForEach(presets, id: \.0) { p in Button(p.0) { var s = model.settings; s.left = p.1; s.right = p.2; linked = p.1 == p.2; model.settings = s } } }
                }
                width("Left side", $model.settings.left, other: $model.settings.right)
                width("Right side", $model.settings.right, other: $model.settings.left)
                Toggle("Keep both sides the same", isOn: $linked).onChange(of: linked) { _, on in if on { model.settings.left = max(model.settings.left, model.settings.right); model.settings.right = model.settings.left } }
            } header: { Text("Width") } footer: { Text("macOS resizes the real island to match, up to \(Int(Model.maxWidth)) points a side. It always keeps the island centred, so the wider side sets the overall size, and it keeps the height fixed until the island expands.").foregroundStyle(.secondary) }
            Section("Character") {
                Picker("Show on", selection: $model.settings.place) { ForEach(Placement.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
                    .onChange(of: model.settings.place) { _, p in // never hide the character on a closed side
                        if p != .right, model.settings.left < 26 { model.settings.left = 44 }
                        if p != .left, model.settings.right < 26 { model.settings.right = 44 }
                    }
                slider("Size", $model.settings.scale, 0.6...1.15, "\(Int((model.settings.scale * 100).rounded()))%")
            }
            Section {
                slider("Height", $model.settings.tall, 60...150, "\(Int(model.settings.tall)) pt")
            } header: { Text("Expanded island") } footer: { Text("Point at the island and it opens up to show your character larger.").foregroundStyle(.secondary) }
        }.formStyle(.grouped)
    }
    private func width(_ title: String, _ v: Binding<Double>, other: Binding<Double>) -> some View {
        slider(title, Binding(get: { v.wrappedValue }, set: { n in let x = n < 13 ? 0 : max(n, 26); v.wrappedValue = x; if linked { other.wrappedValue = x } }), 0...Model.maxWidth, v.wrappedValue == 0 ? "Off" : "\(Int(v.wrappedValue)) pt")
    }
}

private func slider(_ title: String, _ v: Binding<Double>, _ r: ClosedRange<Double>, _ value: String) -> some View {
    LabeledContent(title) {
        HStack { Slider(value: v, in: r).accessibilityLabel(title).accessibilityValue(value); Text(value).monospacedDigit().foregroundStyle(.secondary).frame(width: 52, alignment: .trailing) }
    }
}

struct StylePage: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        Form {
            Section("Motion") {
                Picker("Movement", selection: $model.settings.motion) { ForEach(Motion.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) } }
                slider("Speed", $model.settings.speed, 0.4...2, String(format: "%.1f×", model.settings.speed))
                Toggle("Face the other way", isOn: $model.settings.flip)
            }
            Section("Effect") {
                Picker("Effect", selection: $model.settings.effect) { ForEach(Effect.allCases) { Text($0.title).tag($0) } }
                    .onChange(of: model.settings.effect) { _, e in model.settings.effectColor = e.defaultColor }
                if model.settings.effect != .none { ColorPicker("Effect colour", selection: color($model.settings.effectColor), supportsOpacity: false) }
            }
            Section("Colours") {
                if model.settings.clip == nil {
                    optional("Recolour \(model.title)", $model.settings.color, Pal.find(model.settings.pal).color)
                }
                optional("Tint the edge of the expanded island", $model.settings.edge, 0x8F7BFF)
            }
        }.formStyle(.grouped)
    }
    private func color(_ v: Binding<UInt32>) -> Binding<Color> { Binding(get: { Color(hex: v.wrappedValue) }, set: { v.wrappedValue = $0.hex }) }
    @ViewBuilder private func optional(_ title: String, _ v: Binding<UInt32?>, _ start: UInt32) -> some View {
        Toggle(title, isOn: Binding(get: { v.wrappedValue != nil }, set: { v.wrappedValue = $0 ? start : nil }))
        if v.wrappedValue != nil { ColorPicker("Colour", selection: color(Binding(get: { v.wrappedValue ?? start }, set: { v.wrappedValue = $0 })), supportsOpacity: false) }
    }
}

extension Color {
    var hex: UInt32 {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return 0xFFFFFF }
        func b(_ v: CGFloat) -> UInt32 { UInt32((min(max(v, 0), 1) * 255).rounded()) }
        return b(c.redComponent) << 16 | b(c.greenComponent) << 8 | b(c.blueComponent)
    }
}

struct GeneralPage: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        Form {
            Section {
                Toggle("Open at login", isOn: Binding(get: { model.opensAtLogin }, set: { model.opensAtLogin = $0 }))
                Picker("Smoothness", selection: $model.settings.fps) { Text("Battery saver").tag(5.0); Text("Balanced").tag(10.0); Text("Smooth").tag(15.0) }
            } footer: { Text("Smoother animation uses more power. Animation pauses while the display is asleep.").foregroundStyle(.secondary) }
            Section { Text("Closing this window keeps your character in the island. Use the menu bar icon to switch characters or quit. macOS may end the island after several hours; click this window to bring it back.").foregroundStyle(.secondary) }
        }.formStyle(.grouped)
    }
}
