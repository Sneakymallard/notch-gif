import ActivityKit
import AppKit
import ServiceManagement
import SwiftUI

struct Settings: Codable, Equatable {
    var enabled = false
    var pal = "ren"
    var clip: UUID?             // set when an imported animation is chosen
    var motion = Motion.attack
    var effect = Effect.lightning
    var color: UInt32?
    var effectColor = Effect.lightning.defaultColor
    var edge: UInt32?
    var place = Placement.right
    var left = 44.0
    var right = 44.0
    var scale = 1.0
    var tall = 90.0
    var flip = false
    var speed = 1.0
    var fps = 10.0
}

@MainActor
final class Model: ObservableObject {
    /// macOS stops widening each side of the island at about this many points.
    static let maxWidth = 108.0
    static let shared = Model()

    enum Status: Equatable { case off, starting, on, problem(String) }

    @Published var settings: Settings { didSet { if settings != oldValue { changed(from: oldValue) } } }
    @Published private(set) var clips: [Clip] = []
    @Published private(set) var status = Status.off
    @Published private(set) var importing = false
    @Published var alert: String?

    private let store: ClipStore, defaults: UserDefaults
    private var activity: Activity<NotchGIFAttributes>?
    private var startedAt = Date.distantPast
    private var loop: Task<Void, Never>?
    private var awake: NSObjectProtocol?
    private var screenAsleep = false
    private var phase = 0.0, last = Date()

    init(store: ClipStore = .standard, defaults: UserDefaults = .standard) {
        self.store = store; self.defaults = defaults
        settings = defaults.data(forKey: "settings").flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
        clips = store.load()
        if let c = settings.clip, !clips.contains(where: { $0.id == c }) { settings.clip = nil }
    }

    // MARK: Choosing

    var clip: Clip? { settings.clip.flatMap { id in clips.first { $0.id == id } } }
    var title: String { clip?.name ?? Pal.find(settings.pal).name }

    func choose(_ p: Pal) {
        var s = settings
        (s.clip, s.pal, s.color, s.motion, s.effect, s.effectColor) = (nil, p.id, nil, p.motion, p.effect, p.effect.defaultColor)
        settings = s
    }
    func choose(_ c: Clip) {
        var s = settings
        s.clip = c.id
        // The animation already moves by itself; a still picture needs help.
        s.motion = c.frames.count > 1 ? .idle : .float
        s.effect = .none
        settings = s
    }
    func state(at t: Double) -> IslandState {
        let s = settings
        return IslandState(pal: s.pal, frame: clip?.frame(at: t), motion: s.motion, t: t, effect: s.effect, color: s.color, effectColor: s.effectColor,
                           edge: s.edge, place: s.place, left: s.left, right: s.right, scale: s.scale, tall: s.tall, flip: s.flip)
    }

    // MARK: Importing

    func add(_ urls: [URL], cutOut: Bool) async {
        importing = true; defer { importing = false }
        for u in urls {
            let name = u.deletingPathExtension().lastPathComponent
            do {
                let size = try u.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= Clip.maxFile else { throw ImportError.tooBig }
                let c = try await Task.detached(priority: .userInitiated) { try Importer.clip(from: Data(contentsOf: u), name: name, cutOut: cutOut) }.value
                try store.save(c)
                clips = store.load()
                choose(c)
            } catch { alert = "\(u.lastPathComponent): \(error.localizedDescription)" }
        }
    }
    func rename(_ c: Clip, to name: String) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return }
        var c = c; c.name = n
        do { try store.save(c); clips = store.load() } catch { alert = error.localizedDescription }
    }
    func delete(_ c: Clip) {
        do { try store.delete(c) } catch { alert = error.localizedDescription; return }
        clips = store.load()
        if settings.clip == c.id { choose(Pal.find(settings.pal)) }
    }

    // MARK: Island

    private func changed(from old: Settings) {
        if let d = try? JSONEncoder().encode(settings) { defaults.set(d, forKey: "settings") }
        if settings.enabled != old.enabled { settings.enabled ? start() : stop() }
    }

    func launch() {
        for old in Activity<NotchGIFAttributes>.activities { Task { await old.end(nil, dismissalPolicy: .immediate) } }
        let c = NSWorkspace.shared.notificationCenter
        c.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.screenAsleep = true } }
        c.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.screenAsleep = false } }
        if settings.enabled { start() }
    }

    private func start() {
        guard loop == nil else { return }
        status = .starting; last = Date()
        // Without this, macOS slows the timer down while other apps are in front.
        awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Animating the Dynamic Island")
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.tick()
                try? await Task.sleep(for: .seconds(1 / max(self.settings.fps, 1)))
            }
        }
    }
    private func stop() {
        loop?.cancel(); loop = nil
        if let a = awake { ProcessInfo.processInfo.endActivity(a); awake = nil }
        status = .off
        let a = activity; activity = nil
        Task { await a?.end(nil, dismissalPolicy: .immediate) }
    }
    func shutDown() async {
        loop?.cancel(); loop = nil
        await activity?.end(nil, dismissalPolicy: .immediate)
        activity = nil
    }

    private func tick() async {
        let now = Date()
        phase += min(now.timeIntervalSince(last), 0.5) * settings.speed
        last = now
        if screenAsleep { return }
        if let a = activity {
            switch a.activityState {
            case .active, .stale, .pending: break
            case .dismissed:
                activity = nil; settings.enabled = false // closed from the island, so leave it closed
                return
            default: activity = nil
            }
            // macOS ends activities after some hours and only lets the front app start
            // one, so swap in a fresh one whenever this app is in front.
            if activity != nil, NSApp.isActive, now.timeIntervalSince(startedAt) > 3600 { activity = nil; await a.end(nil, dismissalPolicy: .immediate) }
        }
        if activity == nil { request() }
        await activity?.update(.init(state: state(at: phase), staleDate: nil))
    }
    private func request() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return report("Live Activities are turned off for Notch GIF. Allow them in System Settings.") }
        guard NSApp.isActive else { return report("Paused by macOS. Click this window to start it again.") }
        do {
            activity = try Activity.request(attributes: NotchGIFAttributes(), content: .init(state: state(at: phase), staleDate: nil))
            startedAt = Date(); status = .on
        } catch { report(error.localizedDescription) }
    }
    private func report(_ why: String) { if status != .problem(why) { status = .problem(why) } }

    // MARK: Open at login

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            do { newValue ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() } catch { alert = error.localizedDescription }
        }
    }
}
