import AppKit

@main
@MainActor
final class AquariumProfileApp: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AquariumProfileApp()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let probe = ProfileProbe()
        Task {
            do {
                try await probe.run()
                NSApp.terminate(nil)
            } catch {
                probe.emit(["event": "error", "message": error.localizedDescription])
                exit(EXIT_FAILURE)
            }
        }
    }
}

@MainActor
final class ProfileProbe {
    private enum Mode: String { case moving, paused, hidden, covered }
    private final class Cover: NSPanel {
        override var canBecomeKey: Bool { false }
        override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    }
    private var covers: [NSPanel] = []

    var ticks: [ContinuousClock.Instant] = []
    var recording = false
    var simulateFullScreen = false
    var simulateReduceMotion = false
    var testPointer: CGPoint?
    var observedSpaceChange = false
    var results: ([Fish.ID], ContinuousClock.Instant)?
    var details: (Fish.ID, ContinuousClock.Instant)?

    func tick(_ time: ContinuousClock.Instant) {
        if recording { ticks.append(time) }
    }

    func run() async throws {
        let config = ProcessInfo.processInfo.environment
        guard config["AQUARIUM_DATA_DIRECTORY"] != nil else {
            throw ProfileFailure(message: "Run the profile script with disposable data.")
        }
        let limit = Int(config["AQUARIUM_PROFILE_LIMIT"] ?? "50") ?? 50
        let defaults = UserDefaults.standard
        defaults.set(false, forKey: "useFinder")
        defaults.set(true, forKey: "aquarium.showsOrnament")
        let panelChecks = config["AQUARIUM_PANEL_CHECKS"] == "1"
        let desktopHitCheck = config["AQUARIUM_DESKTOP_HIT_CHECK"] == "1"
        let profileDesktopInput = config["AQUARIUM_PROFILE_DESKTOP_INPUT"] == "1"
        var environment = DesktopAquarium.Environment()
        if panelChecks {
            defaults.set("Off", forKey: "fishingShortcut")
            environment.fullScreen = { self.simulateFullScreen || NSApp.currentSystemPresentationOptions.contains(.fullScreen) }
            environment.reduceMotion = { self.simulateReduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
            environment.readScenery = { _ in throw FinderScenery.ReadError.unavailable }
        }
        if desktopHitCheck || profileDesktopInput {
            environment.readScenery = { _ in Scenery() }
        }
        if desktopHitCheck || profileDesktopInput {
            let frame = NSScreen.screens.first?.visibleFrame
            let center = frame.map { CGPoint(x: $0.midX, y: $0.midY) }
            environment.pointerLocation = { self.testPointer ?? center ?? NSEvent.mouseLocation }
        }
        if profileDesktopInput { defaults.set(true, forKey: "useFinder") }
        let model = AquariumModel(repository: FishRepository(fileURL: FishRepository.defaultURL))
        let scene = DesktopAquarium(model: model, capacity: limit, environment: environment)
        scene.onUpdate = { self.tick($0) }
        scene.onResults = { self.results = ($0, .now) }
        scene.onDetails = { self.details = ($0, .now) }
        let runs = Int(config["AQUARIUM_PROFILE_RUNS"] ?? "") ?? 3
        let sampleSeconds = Int(config["AQUARIUM_PROFILE_SECONDS"] ?? "") ?? 60
        let settleSeconds = Int(config["AQUARIUM_PROFILE_SETTLE"] ?? "") ?? 10
        guard runs > 0, sampleSeconds > 0, settleSeconds >= 0 else {
            throw ProfileFailure(message: "Profile durations and repetitions must be valid.")
        }
        let plan: [Mode]
        if let custom = config["AQUARIUM_PROFILE_PLAN"], !custom.isEmpty {
            let names = custom.split(separator: ",")
            plan = names.compactMap { Mode(rawValue: String($0)) }
            guard !plan.isEmpty, plan.count == names.count else {
                throw ProfileFailure(message: "The profile plan must use moving, paused, hidden or covered.")
            }
        } else {
            plan = Array(repeating: [Mode.moving, .paused], count: runs).flatMap { $0 }
                + Array(repeating: .hidden, count: runs)
        }
        let original = try Data(contentsOf: FishRepository.defaultURL)
        scene.start(installControls: panelChecks)
        defer {
            for cover in covers { cover.orderOut(nil) }
            scene.stop()
        }
        try await until("50 fish loaded") { model.loadState == .ready && model.activeFish.count == 50 }
        emit([
            "event": "setup", "os": ProcessInfo.processInfo.operatingSystemVersionString,
            "fish": model.activeFish.count, "screens": NSScreen.screens.map { NSStringFromRect($0.visibleFrame) },
            "drawnSlots": scene.visibleCount, "requestedUpdateHz": 30,
            "desktopInputProfile": profileDesktopInput,
            "ornament": scene.ornamentCount, "samplePlan": panelChecks ? [] : plan.map(\.rawValue), "sampleSeconds": sampleSeconds,
            "settleSeconds": settleSeconds, "reduceMotion": NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        ])
        guard scene.visibleCount == limit else { throw ProfileFailure(message: "Insufficient surface capacity.") }
        let clipboard = NSPasteboard(name: .init("com.crisduarte.aquarium.profile.\(UUID())"))
        defer { clipboard.releaseGlobally() }
        model.copyText = { FishClipboard.copy($0, to: clipboard) }
        if panelChecks {
            try await checkPanels(scene: scene, clipboard: clipboard)
            guard try Data(contentsOf: FishRepository.defaultURL) == original else {
                throw ProfileFailure(message: "The controls changed the fixture")
            }
            emit(["event": "complete", "fixtureUnchanged": true])
            return
        }
        if config["AQUARIUM_PROFILE_SKIP_SEARCH"] != "1" {
            let target = try findTarget(in: model)
            for mode in [Mode.moving, .paused] {
                prepare(mode, scene: scene)
                for attempt in 1...5 {
                    try await Task.sleep(for: .milliseconds(180))
                    results = nil
                    details = nil
                    let start = ContinuousClock.now
                    scene.openFishing()
                    try await until("The fishing panel opens") { scene.panelVisible && self.results != nil }
                    let searchStart = ContinuousClock.now
                    model.searchText = "current branch"
                    model.projectFilter = "Sample App B"
                    try await until("Search shows the expected project match") { self.results?.0 == [target.id] }
                    guard let searchEnd = results?.1 else { throw ProfileFailure(message: "Missing result timing") }
                    model.selectFishInTank(target.id)
                    do {
                        try await until("The matching details are shown") { self.details?.0 == target.id }
                    } catch {
                        emit(["event": "missing_detail", "open": scene.panelVisible, "key": scene.panelFocused,
                              "selected": model.selectedID == target.id, "anyDetail": details != nil,
                              "resultCount": model.displayedFish.count])
                        throw error
                    }
                    guard let detailEnd = details?.1 else { throw ProfileFailure(message: "Missing detail timing") }
                    let wasKey = scene.panelFocused
                    if let panel = NSApp.keyWindow,
                       let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                                 timestamp: ProcessInfo.processInfo.systemUptime,
                                                 windowNumber: panel.windowNumber, context: nil, characters: "\r",
                                                 charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36) {
                        try await until("Search field takes the keyboard") { (panel.firstResponder as? NSTextView)?.isFieldEditor == true }
                        panel.sendEvent(key)
                    }
                    let copied = model.copySuccess == true && clipboard.string(forType: .string)?.utf8.elementsEqual(target.body.utf8) == true
                    emit([
                        "event": "retrieval", "mode": mode.rawValue, "attempt": attempt,
                        "panelMs": 1000 * seconds(start.duration(to: searchStart)),
                        "searchMs": 1000 * seconds(searchStart.duration(to: searchEnd)),
                        "detailMs": 1000 * seconds(searchStart.duration(to: detailEnd)),
                        "keyPanel": wasKey, "copiedExactText": copied, "dismissedOnCopy": !scene.panelVisible
                    ])
                    guard copied, !scene.panelVisible else { throw ProfileFailure(message: "Copy or automatic dismissal failed.") }
                }
            }
        }
        scene.decorated = false
        guard scene.ornamentCount == 0 else { throw ProfileFailure(message: "Failed to hide decoration.") }
        scene.decorated = true
        guard scene.ornamentCount > 0 else { throw ProfileFailure(message: "Failed to show decoration.") }
        emit(["event": "ornament", "hideAndShow": true])
        var repetitions: [Mode: Int] = [:]
        for mode in plan {
            repetitions[mode, default: 0] += 1
            try await sample(mode, run: repetitions[mode, default: 0], in: scene,
                             settle: settleSeconds, duration: sampleSeconds)
        }

        let stored = try Data(contentsOf: FishRepository.defaultURL)
        guard stored == original else { throw ProfileFailure(message: "The profile changed the data file.") }
        emit(["event": "complete", "fixtureUnchanged": true])
    }

    private func sample(_ mode: Mode, run: Int, in scene: DesktopAquarium, settle: Int, duration: Int) async throws {
        prepare(mode, scene: scene)
        try await Task.sleep(for: .seconds(settle))
        try verifyWindow(mode, scene: scene)
        ticks.removeAll(keepingCapacity: true)
        let start = ContinuousClock.now
        let cpuAtStart = cpuTime()
        recording = true
        try await Task.sleep(for: .seconds(duration))
        recording = false
        let elapsed = seconds(start.duration(to: .now))
        let cpu = 100 * (cpuTime() - cpuAtStart) / elapsed
        try verifyWindow(mode, scene: scene)
        let gaps = zip(ticks, ticks.dropFirst()).map { 1000 * seconds($0.duration(to: $1)) }.sorted()
        emit([
            "event": "sample", "mode": mode.rawValue, "run": run,
            "drawnSlots": mode == .hidden || mode == .covered ? 0 : scene.visibleCount,
            "appActive": NSApp.isActive, "surfaceVisible": scene.surfaceVisible,
            "seconds": elapsed, "updates": ticks.count, "updateHz": Double(ticks.count) / elapsed,
            "cpuPercentOneCore": cpu, "p95UpdateMs": percentile(gaps, 0.95),
            "maxUpdateMs": gaps.last ?? 0, "gapsAbove50Ms": gaps.filter { $0 > 50 }.count
        ])
    }

    private func verifyWindow(_ mode: Mode, scene: DesktopAquarium) throws {
        let expected = switch mode {
        case .hidden: scene.hidden && !scene.surfaceVisible
        case .covered: !scene.hidden && !scene.paused && !scene.surfaceVisible
        case .moving, .paused: scene.surfaceVisible && !scene.hidden
        }
        guard expected else { throw ProfileFailure(message: "Wrong window state for the \(mode.rawValue) sample.") }
    }

    func emit(_ entry: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: entry, options: .sortedKeys) else { return }
        FileHandle.standardOutput.write(data + Data([10]))
    }

    private func prepare(_ mode: Mode, scene: DesktopAquarium) {
        // Put two test surfaces below the desktop level. One is an opaque
        // cover so that this check does not depend on the wallpaper's alpha.
        let coveredLevel = Int(CGWindowLevelForKey(.desktopWindow)) - 2
        let iconLevel = Int(CGWindowLevelForKey(.desktopIconWindow))
        for window in NSApp.windows {
            guard window.contentView is WaterView || window.contentView is DesktopFishTarget else { continue }
            let level = mode == .covered ? coveredLevel : iconLevel + (window.contentView is DesktopFishTarget ? 1 : -1)
            if window.level.rawValue != level { window.level = .init(rawValue: level) }
        }
        scene.setHidden(mode == .hidden)
        scene.paused = mode == .paused
        if mode == .covered && covers.isEmpty {
            for screen in NSScreen.screens {
                let cover = Cover(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                                  backing: .buffered, defer: false)
                cover.level = .init(rawValue: coveredLevel + 1)
                cover.ignoresMouseEvents = true
                cover.hidesOnDeactivate = false
                cover.isOpaque = true
                cover.hasShadow = false
                cover.backgroundColor = .black
                cover.setFrame(screen.frame, display: true)
                cover.orderFrontRegardless()
                covers.append(cover)
            }
        } else if mode != .covered {
            for cover in covers { cover.orderOut(nil) }
            covers.removeAll()
        }
    }

    private func findTarget(in model: AquariumModel) throws -> Fish {
        guard let fish = model.activeFish.first(where: {
            $0.title == "Check current branch" && $0.project == "Sample App B"
        }) else {
            throw ProfileFailure(message: "The sample command is missing.")
        }
        return fish
    }

    func until(_ message: String, timeout: Duration = .seconds(5), condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: timeout)
        while !condition() {
            guard ContinuousClock.now < deadline else { throw ProfileFailure(message: message) }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    private func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }

    private func percentile(_ sorted: [Double], _ fraction: Double) -> Double {
        guard !sorted.isEmpty else { return 0 }
        return sorted[Int(ceil(Double(sorted.count) * fraction)) - 1]
    }

    private func cpuTime() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        return Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec)
            + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1e6
    }

    struct ProfileFailure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }
}
