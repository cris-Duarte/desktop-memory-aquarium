import AppKit
import SwiftUI

@MainActor
private final class Surface: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(frame: CGRect, interactive: Bool) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isMovable = false
        ignoresMouseEvents = !interactive
        if interactive {
            level = .floating
            collectionBehavior = [.moveToActiveSpace, .ignoresCycle, .fullScreenPrimary]
        } else {
            level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)
            collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        }
        setFrame(frame, display: false)
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class SearchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var keyHandler: ((NSEvent) -> Bool)?

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovableByWindowBackground = true
        level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        collectionBehavior = [.moveToActiveSpace, .ignoresCycle, .fullScreenPrimary]
        title = "Fish Now"
        animationBehavior = .none
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, attachedSheet == nil,
           (firstResponder as? NSTextView)?.hasMarkedText() != true, keyHandler?(event) == true { return }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           let editor = firstResponder as? NSTextView {
            switch event.charactersIgnoringModifiers {
            case "a": editor.selectAll(nil)
            case "v": editor.pasteAsPlainText(nil)
            case "x": editor.cut(nil)
            case "c": editor.copy(nil)
            case "z": editor.undoManager?.undo()
            default: return super.performKeyEquivalent(with: event)
            }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class DesktopAquarium: NSObject {
    // The panel checks can exercise presentation and permission changes
    // without changing the user's desktop or sending events to Finder.
    struct Environment {
        var fullScreen: @MainActor () -> Bool = { NSApp.currentSystemPresentationOptions.contains(.fullScreen) }
        var reduceMotion: @MainActor () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        var readScenery: @Sendable (CGFloat) throws -> Scenery = FinderScenery.read(primaryTop:)
    }

    private struct Display {
        let screen: WaterScreen
        let window: Surface
        let view: WaterView
        let scale: CGFloat
    }

    let model: AquariumModel
    private let defaults: UserDefaults
    private let environment: Environment
    private var displays: [Display] = []
    private var targets: [Surface] = []
    private let panel = SearchPanel()
    private var clock = SwimClock()
    private var motion: AquariumMotion?
    private var fish: [Fish.ID: Fish] = [:]
    private var scenery = Scenery()
    private var timer: Timer?
    private var finderTask: Task<Void, Never>?
    private var presentationObserver: NSKeyValueObservation?
    private var shortcut: FishingShortcut?
    private var status: NSStatusItem?
    private var fishingOwner: pid_t?
    private var resumeFishing = false
    private var isAsleep = false
    private var isConfiguring = false
    private(set) var fishing = false
    private(set) var hidden = false
    private(set) var finderFailed = false
    var onUpdate: ((ContinuousClock.Instant) -> Void)?
    var onResults: (([Fish.ID]) -> Void)?
    var onDetails: ((Fish.ID) -> Void)?
    var visibleCount: Int { motion?.visibleCount ?? 0 }
    var surfaceCount: Int { displays.count }
    var ornamentCount: Int { motion?.map.ornaments.count ?? 0 }
    var panelVisible: Bool { panel.isVisible }
    var panelFocused: Bool { panel.isKeyWindow }
    var surfaceVisible: Bool { displays.contains { $0.window.occlusionState.contains(.visible) } }
    private let capacity: Int?
    private var reduceMotion: Bool { environment.reduceMotion() }
    private var fullScreen: Bool { environment.fullScreen() }
    private var choice: FishingShortcut.Choice {
        FishingShortcut.Choice(rawValue: defaults.string(forKey: "fishingShortcut") ?? "") ?? .p
    }
    var paused: Bool {
        get { defaults.bool(forKey: "aquarium.motionPaused") }
        set { defaults.set(newValue, forKey: "aquarium.motionPaused"); updateClock() }
    }
    var decorated: Bool {
        get { defaults.object(forKey: "aquarium.showsOrnament") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "aquarium.showsOrnament"); rebuild() }
    }

    init(model: AquariumModel, defaults: UserDefaults = .standard, capacity: Int? = nil,
         environment: Environment = Environment()) {
        self.model = model
        self.defaults = defaults
        self.capacity = capacity
        self.environment = environment
        super.init()
    }

    func start(installControls: Bool = true) {
        if installControls {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = NSImage(systemSymbolName: "fish.fill", accessibilityDescription: "Desktop Memory Aquarium")
            item.button?.toolTip = "Desktop Memory Aquarium"
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            status = item
            shortcut = FishingShortcut { [weak self] in self?.toggleFishing() }
            presentationObserver = NSApp.observe(\.currentSystemPresentationOptions, options: [.new]) { [weak self] _, _ in
                Task { @MainActor in self?.updatePresentation() }
            }
            updatePresentation()
        }
        model.collectionChanged = { [weak self] in self?.rebuild() }
        panel.keyHandler = { [weak self] event in self?.handleKey(event) ?? false }
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        center.addObserver(self, selector: #selector(visibilityChanged), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification,
                     NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
                     NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification] {
            workspace.addObserver(self, selector: #selector(workspaceChanged(_:)), name: name, object: nil)
        }
        screensChanged()
        Task { await model.load() }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        finderTask?.cancel()
        shortcut?.stop()
        presentationObserver?.invalidate()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let status { NSStatusBar.system.removeStatusItem(status) }
        panel.orderOut(nil)
        for surface in targets { surface.orderOut(nil) }
        for display in displays { display.window.orderOut(nil) }
    }

    @objc private func workspaceChanged(_ note: Notification) {
        if note.name == NSWorkspace.willSleepNotification { isAsleep = true }
        if note.name == NSWorkspace.didWakeNotification { isAsleep = false }
        if note.name == NSWorkspace.activeSpaceDidChangeNotification ||
           (note.name == NSWorkspace.didActivateApplicationNotification && NSWorkspace.shared.frontmostApplication?.processIdentifier != fishingOwner) || isAsleep {
            if fishing && panel.attachedSheet == nil { closeFishing(interrupted: true) }
        }
        updatePresentation()
        updateClock()
    }

    private func updatePresentation() {
        if fullScreen && fishing { closeFishing(interrupted: true) }
        shortcut?.install(fullScreen ? .off : choice)
    }

    @objc private func screensChanged() {
        isConfiguring = true
        for display in displays { display.window.orderOut(nil) }
        displays = NSScreen.screens.map { screen in
            let water = WaterScreen(frame: screen.frame, visible: screen.visibleFrame)
            let view = WaterView(size: screen.frame.size)
            let window = Surface(frame: screen.frame, interactive: false)
            window.contentView = view
            return Display(screen: water, window: window, view: view, scale: screen.backingScaleFactor)
        }
        isConfiguring = false
        scenery = Scenery()
        rebuild()
        if fishing { presentPanel() }
        else { showDesktop() }
        refreshFinder()
    }

    private func showDesktop() {
        isConfiguring = true
        for display in displays {
            if hidden || fishing { display.window.orderOut(nil) }
            else { display.window.orderFrontRegardless() }
        }
        isConfiguring = false
        // A commit or a display change may have replaced the layer tree
        // while fishing. A paused aquarium has no next tick to fill it.
        updateClock(redraw: !hidden && !fishing)
    }

    @objc private func visibilityChanged() {
        guard !isConfiguring else { return }
        updateClock()
    }

    func setHidden(_ value: Bool) {
        hidden = value
        showDesktop()
        refreshFinder()
    }

    private func rebuild() {
        let active = model.activeFish
        fish = Dictionary(uniqueKeysWithValues: active.map { ($0.id, $0) })
        let existing = motion?.order.filter { fish[$0] != nil } ?? []
        let prior = Set(existing)
        let ids = existing + active.map(\.id).filter { !prior.contains($0) }
        let map = SwimMap(screens: displays.map(\.screen), scenery: scenery, decorate: decorated)
        if motion?.order != ids || motion?.map != map {
            motion = AquariumMotion(map: map, ids: ids, time: clock.seconds(), limit: capacity)
        }
        for display in displays {
            let frame = display.screen.frame
            let ornament = map.ornaments.first { frame.contains($0) }?.offsetBy(dx: -frame.minX, dy: -frame.minY)
            display.view.configure(scale: display.scale, ornament: ornament)
        }
        if fishing { showTargets() }
        updateClock(redraw: true)
    }

    private func updateClock(redraw: Bool = false) {
        let run = !paused && !reduceMotion && !hidden && !isAsleep && !fishing && visibleCount > 0 && surfaceVisible
        guard run != (timer != nil) || redraw else { return }
        clock.setRunning(run)
        if run && timer == nil {
            let next = Timer(timeInterval: SwimMap.interval, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
            RunLoop.main.add(next, forMode: .common)
            timer = next
        } else if !run {
            timer?.invalidate()
            timer = nil
        }
        if !fishing && !hidden { draw(frozen: !run) }
    }

    @objc private func tick() {
        guard timer != nil else { return }
        onUpdate?(.now)
        draw(frozen: false)
    }

    private func draw(frozen: Bool) {
        guard let poses = motion?.poses(at: clock.seconds(), frozen: frozen) else { return }
        for display in displays {
            display.view.drawFish(poses, fish: fish, screen: display.screen.frame)
        }
    }

    // A single permission-bound worker, never a per-frame Finder query.
    private func refreshFinder() {
        finderTask?.cancel()
        guard defaults.bool(forKey: "useFinder"), !hidden, let top = displays.first?.screen.frame.maxY else {
            if scenery != Scenery() { scenery = Scenery(); rebuild() }
            return
        }
        let read = environment.readScenery
        finderTask = Task { [weak self] in
            while !Task.isCancelled {
                if self?.isAsleep == false && self?.fishing == false {
                    let result = await Task.detached(priority: .utility) {
                        try? read(top)
                    }.value
                    guard !Task.isCancelled, let self else { return }
                    if !fishing && !isAsleep {
                        finderFailed = result == nil
                        let updated = result ?? Scenery()
                        if scenery != updated {
                            scenery = updated
                            rebuild()
                        }
                        if finderFailed { return }
                    }
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        guard model.editingFish == nil, !model.isSaving else { return false }
        if event.modifierFlags.contains(.command) && event.charactersIgnoringModifiers == "f" {
            model.searchFocusRequest += 1
            return true
        }
        guard event.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return false }
        switch event.keyCode {
        case 53: closeFishing()
        case 125: model.moveSelection(by: 1)
        case 126: model.moveSelection(by: -1)
        case 36, 76:
            guard let editor = panel.firstResponder as? NSTextView, editor.isFieldEditor else { return false }
            model.copySelection()
        default: return false
        }
        return true
    }

    @objc private func toggleFishing() {
        if fishing { closeFishing() } else { openFishing() }
    }

    func openFishing(collection: AquariumModel.Collection = .aquarium, create: Bool = false) {
        guard !fullScreen, !model.isSaving, panel.attachedSheet == nil else { return }
        if model.editingFish == nil && (!resumeFishing || collection == .released || create) {
            model.showCollection(collection)
            model.resetFilters()
            model.selectedID = model.displayedFish.first?.id
            model.copySuccess = nil
            if create { model.newFish() }
        }
        resumeFishing = false
        fishingOwner = NSWorkspace.shared.frontmostApplication?.processIdentifier
        fishing = true
        updateClock()
        showDesktop()
        presentPanel()
    }

    private func presentPanel() {
        let pointerScreen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        guard !fullScreen, let screen = pointerScreen ?? NSScreen.main ?? NSScreen.screens.first else {
            closeFishing(interrupted: true)
            return
        }
        let frame = screen.visibleFrame
        let size = CGSize(width: min(690, frame.width - 20), height: min(436, frame.height - 20))
        let rect = CGRect(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2,
                          width: size.width, height: size.height)
        let view = AquariumView(model: model, close: { [weak self] in self?.closeFishing() },
                                onResults: onResults, onDetails: onDetails)
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        panel.contentView = host
        panel.setFrame(rect, display: true)
        showTargets()
        panel.makeKeyAndOrderFront(nil)
        model.searchFocusRequest += 1
    }

    private func showTargets() {
        for target in targets { target.orderOut(nil) }
        targets.removeAll()
        guard let frozen = motion?.poses(at: clock.seconds(), frozen: true), let map = motion?.map else { return }
        for display in displays {
            let screen = display.screen
            guard display.window.isOnActiveSpace else { continue }
            let surface = Surface(frame: screen.frame, interactive: true)
            let view = FishingTargets(screen: screen.frame,
                poses: map.fishingTargets(frozen, on: screen, avoiding: panel.frame),
                model: model, pick: { [weak self] id in
                    self?.model.selectFishInTank(id)
                    self?.panel.makeKeyAndOrderFront(nil)
                }, cancel: { [weak self] in self?.closeFishing() })
            let host = NSHostingView(rootView: view)
            host.sizingOptions = []
            surface.contentView = host
            surface.orderFrontRegardless()
            targets.append(surface)
        }
    }

    func closeFishing(interrupted: Bool = false) {
        guard fishing, panel.attachedSheet == nil else { return }
        resumeFishing = interrupted
        fishing = false
        panel.orderOut(nil)
        panel.contentView = nil
        for target in targets { target.orderOut(nil) }
        targets.removeAll()
        showDesktop()
    }
}

extension DesktopAquarium: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        @discardableResult
        func item(_ title: String, _ action: Selector, enabled: Bool = true) -> NSMenuItem {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            entry.target = self
            entry.isEnabled = enabled
            return entry
        }
        let available = !fullScreen && !model.isSaving
        let fishingTitle = fishing ? "Exit Fishing" : model.editingFish == nil ? "Fish Now" : "Resume Draft…"
        let hint = shortcut?.unavailable == true || choice == .off ? "" : "    " + choice.label
        item(fishingTitle + hint, #selector(toggleFishing), enabled: available)
        item("New Fish…", #selector(createFish), enabled: available && model.canCreateFish)
        item("Released Fish…", #selector(showReleased), enabled: available && model.editingFish == nil)
        menu.addItem(.separator())
        item(reduceMotion ? "Reduce Motion is on" : paused ? "Resume Motion" : "Pause Motion",
             #selector(togglePause), enabled: !reduceMotion)
        item(hidden ? "Show Aquarium" : "Hide Aquarium", #selector(toggleHidden))
        item("ASCII Decoration", #selector(toggleDecoration)).state = decorated ? .on : .off
        menu.addItem(.separator())
        let useFinder = defaults.bool(forKey: "useFinder")
        item("Use Finder Icons…", #selector(toggleFinder)).state = useFinder ? .on : .off
        if finderFailed && useFinder {
            item("Retry Finder Access", #selector(retryFinder))
        }
        let choices = NSMenu()
        for option in FishingShortcut.Choice.allCases {
            let entry = choices.addItem(withTitle: option.label, action: #selector(changeShortcut(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = option.rawValue
            entry.state = choice == option ? .on : .off
        }
        let name = shortcut?.unavailable == true ? "Shortcut Unavailable — Change" : "Fishing Shortcut"
        item(name, #selector(toggleFishing)).submenu = choices
        menu.addItem(.separator())
        item("Quit Desktop Memory Aquarium", #selector(quit), enabled: !model.isSaving)
    }

    @objc private func createFish() { openFishing(create: true) }
    @objc private func showReleased() { openFishing(collection: .released) }
    @objc private func togglePause() { paused.toggle() }
    @objc private func toggleHidden() {
        if fishing { closeFishing() }
        setHidden(!hidden)
    }
    @objc private func toggleDecoration() { decorated.toggle() }
    @objc private func toggleFinder() {
        defaults.set(!defaults.bool(forKey: "useFinder"), forKey: "useFinder")
        finderFailed = false
        refreshFinder()
    }
    @objc private func retryFinder() { refreshFinder() }
    @objc private func changeShortcut(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as? String, forKey: "fishingShortcut")
        updatePresentation()
    }
    @objc private func quit() { NSApp.terminate(nil) }
}
