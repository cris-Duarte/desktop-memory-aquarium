import AppKit
import SwiftUI

@MainActor
private final class Surface: NSPanel {
    enum Role { case water, desktopFish, fishing, notice }

    private static var iconLevel: Int { Int(CGWindowLevelForKey(.desktopIconWindow)) }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(frame: CGRect, role: Role) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        animationBehavior = .none
        hidesOnDeactivate = false
        isMovable = false
        ignoresMouseEvents = role == .water || role == .notice
        switch role {
        case .fishing, .notice:
            level = .floating
            collectionBehavior = [.moveToActiveSpace, .ignoresCycle,
                                  role == .fishing ? .fullScreenPrimary : .fullScreenNone]
        case .water, .desktopFish:
            level = NSWindow.Level(rawValue: Self.iconLevel + (role == .desktopFish ? 1 : -1))
            collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        }
        if role == .desktopFish {
            // This rectangle lies wholly inside the fish's painted body.
            isOpaque = true
            backgroundColor = WaterView.fishBodyColor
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
        var pointerLocation: @MainActor () -> CGPoint = { NSEvent.mouseLocation }
    }

    private struct Display {
        let screen: WaterScreen
        let window: Surface
        let view: WaterView
        let scale: CGFloat
    }

    private struct ClickArea {
        let window: Surface
        let view: DesktopFishTarget
    }

    let model: AquariumModel
    private let defaults: UserDefaults
    private let environment: Environment
    private var displays: [Display] = []
    private var targets: [Surface] = []
    private var clickAreas: [Fish.ID: ClickArea] = [:]
    private var spareClickAreas: [ClickArea] = []
    private let panel = SearchPanel()
    private let notice = Surface(frame: .zero, role: .notice)
    private var noticeTask: Task<Void, Never>?
    private var clock = SwimClock()
    private var motion: AquariumMotion?
    private var fish: [Fish.ID: Fish] = [:]
    private var scenery = Scenery()
    private var iconBounds: [CGRect] = []
    private var timer: Timer?
    private var swimming = false
    private var desktopPoses: [FishPose] = []
    private var lastPointer: CGPoint?
    private var finderTask: Task<Void, Never>?
    private var presentationObserver: NSKeyValueObservation?
    private var shortcut: FishingShortcut?
    private var status: NSStatusItem?
    private var fishingOwner: pid_t?
    private var resumeFishing = false
    private var isAsleep = false
    private var isConfiguring = false
    private var wasFullScreen = false
    private(set) var fishing = false
    private(set) var hidden = false
    private(set) var finderFailed = false
    private(set) var desktopCopyReady = false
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
        dismissNotice()
        for surface in targets { surface.orderOut(nil) }
        clearClickAreas()
        for display in displays { display.window.orderOut(nil) }
    }

    @objc private func workspaceChanged(_ note: Notification) {
        if note.name == NSWorkspace.willSleepNotification { isAsleep = true }
        if note.name == NSWorkspace.didWakeNotification { isAsleep = false }
        if note.name == NSWorkspace.activeSpaceDidChangeNotification ||
           (note.name == NSWorkspace.didActivateApplicationNotification && NSWorkspace.shared.frontmostApplication?.processIdentifier != fishingOwner) || isAsleep {
            if fishing && panel.attachedSheet == nil { closeFishing(interrupted: true) }
        }
        let changedSpace = note.name == NSWorkspace.activeSpaceDidChangeNotification
        if changedSpace || isAsleep { dismissNotice() }
        for area in clickAreas.values { area.view.cancelClick() }
        updatePresentation()
        updateClock(redraw: changedSpace)
    }

    private func updatePresentation() {
        let nowFullScreen = fullScreen
        if nowFullScreen && fishing { closeFishing(interrupted: true) }
        shortcut?.install(nowFullScreen ? .off : choice)
        if wasFullScreen != nowFullScreen {
            wasFullScreen = nowFullScreen
            updateClock(redraw: true)
        }
    }

    @objc private func screensChanged() {
        isConfiguring = true
        clearClickAreas()
        for display in displays { display.window.orderOut(nil) }
        displays = NSScreen.screens.map { screen in
            let water = WaterScreen(frame: screen.frame, visible: screen.visibleFrame)
            let view = WaterView(size: screen.frame.size)
            let window = Surface(frame: screen.frame, role: .water)
            window.contentView = view
            return Display(screen: water, window: window, view: view, scale: screen.backingScaleFactor)
        }
        isConfiguring = false
        scenery = Scenery()
        iconBounds = []
        desktopCopyReady = false
        dismissNotice()
        rebuild()
        if fishing { presentPanel() }
        else { showDesktop() }
        refreshFinder()
    }

    private func showDesktop() {
        isConfiguring = true
        if hidden || fishing || !desktopCopyReady { clearClickAreas() }
        for display in displays {
            if hidden || fishing { display.window.orderOut(nil) }
            else { display.window.orderFrontRegardless() }
        }
        isConfiguring = false
        // A commit or a display change may have replaced the layer tree
        // while fishing. A paused aquarium has no next tick to fill it.
        updateClock(redraw: !hidden && !fishing)
    }

    private func releaseClickArea(_ area: ClickArea) {
        area.view.fishID = nil
        area.window.orderOut(nil)
        spareClickAreas.append(area)
    }

    private func clearClickAreas() {
        for area in clickAreas.values { releaseClickArea(area) }
        clickAreas.removeAll()
        lastPointer = nil
    }

    @objc private func visibilityChanged(_ notification: Notification) {
        guard !isConfiguring, let window = notification.object as? NSWindow,
              displays.contains(where: { $0.window === window }) else { return }
        updateClock(redraw: desktopCopyReady)
    }

    func setHidden(_ value: Bool) {
        hidden = value
        if hidden { dismissNotice() }
        showDesktop()
        refreshFinder()
    }

    private func rebuild() {
        let active = model.activeFish
        fish = Dictionary(uniqueKeysWithValues: active.map { ($0.id, $0) })
        let existing = motion?.order.filter { fish[$0] != nil } ?? []
        let prior = Set(existing)
        let ids = existing + active.map(\.id).filter { !prior.contains($0) }
        let categories = Dictionary(uniqueKeysWithValues: active.map { ($0.id, $0.category) })
        let map = SwimMap(screens: displays.map(\.screen), scenery: scenery, decorate: decorated)
        if motion?.order != ids || motion?.map != map || motion?.categories != categories {
            motion = AquariumMotion(map: map, ids: ids, categories: categories, time: clock.seconds(), limit: capacity)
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
        let visible = !hidden && !isAsleep && !fishing && visibleCount > 0 && surfaceVisible
        let animate = visible && !paused && !reduceMotion
        let runLoopNeeded = animate || (visible && desktopCopyReady && !fullScreen)
        guard animate != swimming || runLoopNeeded != (timer != nil) || redraw else { return }
        swimming = animate
        clock.setRunning(animate)
        if runLoopNeeded && timer == nil {
            let next = Timer(timeInterval: SwimMap.interval, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
            RunLoop.main.add(next, forMode: .common)
            timer = next
        } else if !runLoopNeeded {
            timer?.invalidate()
            timer = nil
        }
        if !fishing && !hidden { draw(frozen: !animate) }
    }

    @objc private func tick() {
        guard timer != nil else { return }
        if swimming {
            onUpdate?(.now)
            draw(frozen: false)
        } else {
            let pointer = environment.pointerLocation()
            if lastPointer != pointer { updateClickAreas(desktopPoses, near: pointer) }
        }
    }

    private func draw(frozen: Bool) {
        guard let poses = motion?.poses(at: clock.seconds(), frozen: frozen) else { return }
        desktopPoses = poses
        for display in displays { display.view.drawFish(poses, fish: fish, screen: display.screen.frame) }
        if desktopCopyReady && surfaceVisible && !isAsleep && !fullScreen {
            updateClickAreas(poses, near: environment.pointerLocation())
        } else if !clickAreas.isEmpty { clearClickAreas() }
    }

    private func updateClickAreas(_ poses: [FishPose], near pointer: CGPoint) {
        // A small panel sits within each unobstructed title. No screen-sized
        // interactive window can swallow invisible input if alpha hit tests fail.
        lastPointer = pointer
        let nearby = CGRect(x: pointer.x - 220, y: pointer.y - 150, width: 440, height: 300)
        let clickable = poses.filter { pose in
            nearby.contains(pose.center) && pose.opacity >= 0.75
                && displays.contains { $0.screen.usable.contains(pose.swimmingBounds) }
                && !iconBounds.contains { $0.intersects(pose.swimmingBounds) }
        }
        let ids = Set(clickable.map(\.id))
        for id in clickAreas.keys where !ids.contains(id) {
            if let area = clickAreas.removeValue(forKey: id) { releaseClickArea(area) }
        }
        for pose in clickable {
            let title = displays.lazy.compactMap { $0.view.titleImage(of: pose.id) }.first
            let rect = pose.copyFrame
            if let area = clickAreas[pose.id] {
                area.view.setTitle(title, pose: pose)
                if area.window.frame.size != rect.size { area.window.setFrame(rect, display: true, animate: false) }
                else if area.window.frame.origin != rect.origin { area.window.setFrameOrigin(rect.origin) }
            } else {
                let area = spareClickAreas.popLast() ?? makeClickArea(frame: rect)
                area.view.fishID = pose.id
                area.view.setTitle(title, pose: pose)
                area.window.setFrame(rect, display: false, animate: false)
                area.window.orderFrontRegardless()
                area.window.display()
                clickAreas[pose.id] = area
            }
        }
    }

    private func makeClickArea(frame: CGRect) -> ClickArea {
        let view = DesktopFishTarget { [weak self] id, point in self?.copyFromDesktop(id, at: point) }
        let window = Surface(frame: frame, role: .desktopFish)
        window.contentView = view
        return ClickArea(window: window, view: view)
    }

    // A single permission-bound worker, never a per-frame Finder query.
    private func refreshFinder() {
        finderTask?.cancel()
        guard defaults.bool(forKey: "useFinder"), !hidden, let top = displays.first?.screen.frame.maxY else {
            updateScenery(nil)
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
                        updateScenery(result)
                        if finderFailed { return }
                    }
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    private func updateScenery(_ result: Scenery?) {
        let changed = desktopCopyReady != (result != nil)
        let updated = result ?? Scenery()
        desktopCopyReady = result != nil
        finderFailed = result == nil && defaults.bool(forKey: "useFinder") && !hidden
        if scenery != updated {
            scenery = updated
            iconBounds = updated.iconBounds
            rebuild()
        }
        if changed { showDesktop() }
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
            copyFromFishing()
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
        dismissNotice()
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
                                copy: { [weak self] in self?.copyFromFishing() },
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
        // Fishing windows join the active Space independently of the now-hidden water windows.
        for display in displays {
            let screen = display.screen
            let surface = Surface(frame: screen.frame, role: .fishing)
            let poses = map.fishingTargets(frozen, on: screen, avoiding: panel.frame)
            let view = FishingTargets(screen: screen.frame,
                poses: poses,
                model: model, pick: { [weak self] id in
                    guard let self else { return }
                    model.selectFishInTank(id)
                    if model.selectedID == id { copyFromFishing(at: poses.first { $0.id == id }?.center) }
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

    private func copyFromDesktop(_ id: Fish.ID, at point: CGPoint) {
        guard desktopCopyReady, !hidden, !fishing, !fullScreen,
              desktopPoses.contains(where: { $0.id == id && $0.copyFrame.contains(point) }),
              let success = model.copyActiveFish(id) else { return }
        showNotice(success: success, at: point)
    }

    private func copyFromFishing(at point: CGPoint? = nil) {
        guard fishing, panel.attachedSheet == nil, model.copySelection() == true else { return }
        let anchor = point ?? CGPoint(x: panel.frame.midX, y: panel.frame.midY)
        closeFishing()
        showNotice(success: true, at: anchor)
    }

    private func showNotice(success: Bool, at point: CGPoint) {
        guard let screen = displays.first(where: { $0.screen.frame.contains(point) })?.screen.usable else { return }
        let width: CGFloat = success ? 98 : 160
        let height: CGFloat = 30
        let label = Label(success ? "Copied" : "Couldn’t copy", systemImage: success ? "checkmark.circle" : "exclamationmark.circle")
            .font(.callout.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: width, height: height)
            .background(.black.opacity(0.87), in: Capsule())
            .accessibilityHidden(true)
        notice.contentView = NSHostingView(rootView: label)
        notice.setFrame(CGRect(x: min(screen.maxX - width, max(screen.minX, point.x - width / 2)),
                               y: min(screen.maxY - height, max(screen.minY, point.y + 20)),
                               width: width, height: height), display: true)
        notice.orderFrontRegardless()
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1.35)) }
            catch { return }
            self?.notice.orderOut(nil)
        }
    }

    private func dismissNotice() {
        noticeTask?.cancel()
        noticeTask = nil
        notice.orderOut(nil)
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
        let finderTitle = useFinder ? "Use Finder Icons…" : "Use Finder Icons for Desktop Copy…"
        item(finderTitle, #selector(toggleFinder)).state = useFinder ? .on : .off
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
