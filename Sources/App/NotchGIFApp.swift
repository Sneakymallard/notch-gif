import SwiftUI

@main
enum Main {
    @MainActor static func main() {
        let a = CommandLine.arguments
        if a.contains("--selftest") { exit(SelfTest.run()) }
        if let i = a.firstIndex(of: "--icon"), a.count > i + 1 { exit(AppIcon.write(to: a[i + 1]) ? 0 : 1) }
        NotchGIFApp.main()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ n: Notification) { NSApp.activate(); Model.shared.launch() }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    func application(_ a: NSApplication, open urls: [URL]) {
        let files = urls.filter(\.isFileURL)
        if !files.isEmpty { Task { await Model.shared.add(files, cutOut: UserDefaults.standard.object(forKey: "cutOut") as? Bool ?? true) } }
    }
    func applicationShouldTerminate(_ a: NSApplication) -> NSApplication.TerminateReply {
        Task { await Model.shared.shutDown(); a.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }
}

struct NotchGIFApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @ObservedObject private var model = Model.shared

    var body: some Scene {
        Window("Notch GIF", id: "main") { MainView().environmentObject(model) }
            .defaultSize(width: 940, height: 680)
            .windowResizability(.contentMinSize)
        MenuBarExtra("Notch GIF", systemImage: "sparkles.rectangle.stack") { MenuContent().environmentObject(model) }
    }
}

struct MenuContent: View {
    @EnvironmentObject private var model: Model
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Toggle("Show in Dynamic Island", isOn: Binding(get: { model.settings.enabled }, set: { on in
            if on { openWindow(id: "main"); NSApp.activate() } // only the front app may start it
            model.settings.enabled = on
        }))
        Divider()
        ForEach(Pal.Group.allCases, id: \.self) { g in
            Menu(g.rawValue) { ForEach(Pal.all.filter { $0.group == g }) { p in Button(p.name) { model.choose(p) } } }
        }
        if !model.clips.isEmpty { Menu("My Animations") { ForEach(model.clips) { c in Button(c.name) { model.choose(c) } } } }
        Divider()
        Button("Open Notch GIF") { openWindow(id: "main"); NSApp.activate() }
        Button("Quit Notch GIF") { NSApp.terminate(nil) }
    }
}

enum AppIcon {
    @MainActor static func write(to path: String) -> Bool {
        let art = ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous).fill(LinearGradient(colors: [Color(hex: 0x8F7BFF), Color(hex: 0xFF7FB2)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Capsule().fill(.black).frame(width: 690, height: 330)
            HStack(spacing: 40) { ForEach(["ren", "mochi"], id: \.self) { SideView(state: IslandState(pal: $0, t: 0.3), side: .right, width: 26, zoom: 10) } }
        }.frame(width: 824, height: 824).padding(100)
        guard let im = ImageRenderer(content: art).cgImage else { return false }
        return (try? NSBitmapImageRep(cgImage: im).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))) != nil
    }
}
