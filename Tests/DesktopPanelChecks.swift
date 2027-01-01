import AppKit
import Carbon.HIToolbox
import SwiftUI

extension ProfileProbe {
    // Exercise only this process's NSWindows and its own field editor.
    // No system-wide key injection, desktop capture or Finder access.
    func checkPanels(scene: DesktopAquarium, clipboard: NSPasteboard) async throws {
        let model = scene.model
        let menu = NSMenu()
        func choose(_ prefix: String) throws {
            scene.menuNeedsUpdate(menu)
            guard let index = menu.items.firstIndex(where: { $0.title.hasPrefix(prefix) && $0.isEnabled }) else {
                throw ProfileFailure(message: "Missing menu item " + prefix)
            }
            menu.performActionForItem(at: index)
        }
        let desktop = NSApp.windows.filter { $0.contentView is WaterView && $0.isVisible }
        guard desktop.count == NSScreen.screens.count, desktop.allSatisfy({
            $0.ignoresMouseEvents && !$0.canBecomeKey && $0.level.rawValue < NSWindow.Level.normal.rawValue
                && $0.collectionBehavior.contains(.canJoinAllSpaces)
                && ($0.contentView as? WaterView)?.hasArtwork == true
        }), !scene.panelVisible, !NSApp.isActive else { throw ProfileFailure(message: "Desktop surface properties") }
        emit(["event": "desktop", "surfaces": desktop.count, "clickThrough": true])
        if ProcessInfo.processInfo.environment["AQUARIUM_SHORTCUT_CHECK"] == "1" {
            try checkShortcut(scene: scene, menu: menu)
        }
        scene.paused = true
        try checkCompactCopy(in: scene, clipboard: clipboard)
        let desktopHitCheck = ProcessInfo.processInfo.environment["AQUARIUM_DESKTOP_HIT_CHECK"] == "1"
        if desktopHitCheck {
            try choose("Use Finder Icons")
            try await until("Desktop copy needs a Finder snapshot") { scene.desktopCopyReady }
            try await Task.sleep(for: .milliseconds(200))
            try await checkDesktopCopy(in: scene, clipboard: clipboard)
            try checkTurningCopy(in: scene, clipboard: clipboard)
            if ProcessInfo.processInfo.environment["AQUARIUM_SPACE_CHECK"] == "1" {
                try await checkCopyAfterSpaceChange(in: scene, clipboard: clipboard)
            }
            try choose("Use Finder Icons")
            guard !scene.desktopCopyReady else { throw ProfileFailure(message: "Desktop copy should return to click-through") }
        }
        func openPanel() async throws -> NSWindow {
            try choose("Fish Now")
            try await until("Search should own the keyboard focus") {
                scene.panelFocused && (NSApp.keyWindow?.firstResponder as? NSTextView)?.isFieldEditor == true
            }
            guard let panel = NSApp.keyWindow, panel.title == "Fish Now" else {
                throw ProfileFailure(message: "Missing panel")
            }
            return panel
        }
        func fishingWindows() -> [NSWindow] {
            NSApp.windows.filter {
                $0.isVisible && $0.level == .floating && !$0.ignoresMouseEvents
                    && $0.contentView is NSHostingView<FishingTargets>
            }
        }
        let priorApp = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let panel = try await openPanel()
        let active = Dictionary(uniqueKeysWithValues: model.activeFish.map { ($0.id, $0) })
        // A reduced-capacity run can start with either species below the surface.
        let categories: [FishCategory?] = scene.visibleCount == active.count ? [.reminder, .task] : [nil]
        for (index, category) in categories.enumerated() {
            let overlays = fishingWindows()
            let candidates = overlays.lazy.compactMap { overlay -> (NSWindow, FishPose)? in
                guard let host = overlay.contentView as? NSHostingView<FishingTargets>,
                      let pose = host.rootView.poses.first(where: {
                          $0.id != model.selectedID && (category == nil || $0.category == category)
                      }) else { return nil }
                return (overlay, pose)
            }
            guard let (overlay, pose) = candidates.first, let target = active[pose.id] else {
                throw ProfileFailure(message: "No visible \(category?.rawValue ?? "animal") available to click in fishing")
            }
            try await Task.sleep(for: .milliseconds(100))
            if index == 0, let behindPanel = overlays.first(where: { $0.frame.contains(panel.frame) }) {
                try saveFishingPreview(overlay: behindPanel, panel: panel)
            }
            let point = overlay.convertPoint(fromScreen: pose.titleCenter)
            let before = model.copyRevision
            NSApp.postEvent(try mouse(.leftMouseUp, in: overlay, point: point), atStart: true)
            overlay.sendEvent(try mouse(.leftMouseDown, in: overlay, point: point))
            try await until("A \(target.category.rawValue) click should copy the entire body and close fishing") {
                !scene.panelVisible && !scene.fishing && fishingWindows().isEmpty
                    && model.copyRevision == before + 1
                    && clipboard.string(forType: .string)?.utf8.elementsEqual(target.body.utf8) == true
            }
            let buttons = overlays.compactMap { ($0.contentView as? NSHostingView<FishingTargets>)?.rootView.poses.count }
                .reduce(0, +)
            emit(["event": "pointer", "category": target.category.rawValue, "copiedExactText": true,
                  "dismissedOnCopy": true, "bodyBytes": target.body.utf8.count, "animals": active.count, "buttons": buttons])
            _ = try await openPanel()
        }
        let targets = fishingWindows()
        func send(_ code: UInt16, _ text: String) throws {
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil,
                characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)
            else { throw ProfileFailure(message: "Missing key event") }
            panel.sendEvent(event)
        }
        if scene.visibleCount < model.activeFish.count {
            let allButtons = targets.compactMap { $0.contentView as? NSHostingView<FishingTargets> }
                .flatMap { $0.rootView.poses.map(\.id) }
            guard let deep = model.activeFish.last, !allButtons.contains(deep.id) else {
                throw ProfileFailure(message: "Expected the final fixture item to be submerged")
            }
            model.searchText = deep.title
            try await until("Search shows a submerged fish") { self.details?.0 == deep.id }
            try send(36, "\r")
            guard !scene.panelVisible && clipboard.string(forType: .string)?.utf8.elementsEqual(deep.body.utf8) == true else {
                throw ProfileFailure(message: "Submerged fish copy mismatch")
            }
            emit(["event": "submerged", "copiedExactText": true])
            try choose("Fish Now")
            try await until("Search is ready after copying submerged fish") {
                scene.panelFocused && (panel.firstResponder as? NSTextView)?.isFieldEditor == true
            }
        }
        try send(8, "c")
        try await until("First character should reach search") { model.searchText == "c" }
        if let editor = panel.firstResponder as? NSTextView {
            editor.insertText("urrent branch", replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        try await until("Both projects available in search") { self.results?.0.count == 2 && model.searchText == "current branch" }
        let matches = model.displayedFish
        try send(125, "\u{F701}")
        try await until("Down arrow selects second command") { model.selectedID == matches[1].id }
        try send(126, "\u{F700}")
        try await until("Up arrow selects first command") { model.selectedID == matches[0].id }
        let write = model.copyText
        model.copyText = { _ in false }
        try send(36, "\r")
        guard scene.panelVisible && model.copySuccess == false && model.selectedID == matches[0].id else {
            throw ProfileFailure(message: "Failed copy should preserve the panel and its selection")
        }
        model.copyText = write
        try send(36, "\r")
        guard !scene.panelVisible && scene.paused && clipboard.string(forType: .string)?.utf8.elementsEqual(matches[0].body.utf8) == true else {
            throw ProfileFailure(message: "Return should copy and exit without resuming motion")
        }
        try choose("Fish Now")
        try await until("The panel is ready for Escape") { scene.panelFocused }
        try send(53, "\u{1B}")
        guard !scene.panelVisible && scene.paused && targets.allSatisfy({ !$0.isVisible }) else {
            throw ProfileFailure(message: "Esc should dismiss fishing without resuming")
        }
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == priorApp else {
            throw ProfileFailure(message: "Fishing changed the frontmost application")
        }
        emit(["event": "fishing", "overlays": targets.count, "keyboard": true, "copiedExactText": true, "pausePreserved": true, "failedCopyStayedOpen": true])
        try choose("Fish Now")
        model.searchText = "current branch"
        try await until("Search matches before display interruption") { model.displayedFish.count == 2 }
        model.selectedID = matches[1].id
        scene.closeFishing(interrupted: true)
        try choose("Fish Now")
        guard model.selectedID == matches[1].id && model.searchText == "current branch" else {
            throw ProfileFailure(message: "Query and selection lost during interruption")
        }
        scene.closeFishing()
        try choose("New Fish")
        try await until("Menu opens a draft") { model.editingFish != nil }
        model.editingFish?.body = "git status  \n"
        let draft = model.editingFish
        scene.closeFishing()
        try choose("Resume Draft")
        guard model.editingFish == draft && scene.panelVisible else { throw ProfileFailure(message: "Draft was lost") }
        model.editingFish = nil
        scene.closeFishing()
        try choose("Released Fish")
        guard model.collection == .released else { throw ProfileFailure(message: "Released collection missing") }
        try choose("ASCII Decoration")
        scene.closeFishing()
        let spriteCount = desktop.compactMap { ($0.contentView as? WaterView)?.visibleSpriteCount }.reduce(0, +)
        guard !scene.decorated && spriteCount == scene.visibleCount else {
            throw ProfileFailure(message: "Paused fish should redraw after a layout change during fishing")
        }
        try choose("ASCII Decoration")
        try choose("Hide Aquarium")
        guard !desktop.contains(where: \.isVisible) else { throw ProfileFailure(message: "Hide failed") }
        _ = try await openPanel()
        guard !fishingWindows().isEmpty else {
            throw ProfileFailure(message: "Fishing targets should appear with the desktop aquarium hidden")
        }
        scene.closeFishing()
        guard !desktop.contains(where: \.isVisible) else {
            throw ProfileFailure(message: "Fishing should preserve the hidden desktop setting")
        }
        try choose("Show Aquarium")
        guard desktop.allSatisfy(\.isVisible) else { throw ProfileFailure(message: "Show failed") }
        emit(["event": "menu", "resumeDraft": true, "resumeSearch": true, "released": true, "hideAndShow": true,
              "fishingWhileDesktopHidden": true])

        simulateFullScreen = true
        scene.menuNeedsUpdate(menu)
        scene.openFishing()
        guard !scene.panelVisible && !scene.fishing && menu.items.first?.isEnabled == false else {
            throw ProfileFailure(message: "Full-screen presentation should block fishing")
        }
        simulateFullScreen = false
        simulateReduceMotion = true
        scene.paused = false
        ticks.removeAll()
        recording = true
        try await Task.sleep(for: .milliseconds(350))
        recording = false
        guard ticks.isEmpty else { throw ProfileFailure(message: "Reduce Motion should stop recurring updates") }
        simulateReduceMotion = false
        scene.paused = true
        if !desktopHitCheck {
            try choose("Use Finder Icons")
            try await until("Unavailable Finder access should offer a retry") { scene.finderFailed }
            try choose("Retry Finder Access")
            try choose("Fish Now")
            guard scene.panelVisible && model.displayedFish.count == 50 else {
                throw ProfileFailure(message: "Search should still work after denied Finder access")
            }
            scene.closeFishing()
            try choose("Use Finder Icons")
        }
        emit(["event": "simulated", "fullScreenBlocked": true, "reduceMotionStopped": true, "finderFallback": !desktopHitCheck])
    }

    private func mouse(_ type: NSEvent.EventType, in window: NSWindow, point: CGPoint) throws -> NSEvent {
        guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, eventNumber: 1, clickCount: 1, pressure: 1)
        else { throw ProfileFailure(message: "Missing mouse event") }
        return event
    }

    private func checkCompactCopy(in scene: DesktopAquarium, clipboard: NSPasteboard) throws {
        let fish = [FishCategory.task, .reminder].compactMap { category in
            scene.model.activeFish.first { $0.category == category }
        }
        guard fish.count == 2 else { throw ProfileFailure(message: "Missing compact animals in fixture") }
        let window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let view = DesktopFishTarget { id, _ in _ = scene.model.copyActiveFish(id) }
        window.contentView = view
        for item in fish {
            let pose = FishPose(id: item.id, center: CGPoint(x: 100, y: 100), facesRight: true,
                                opacity: 1, scale: 1, category: item.category)
            window.setFrame(pose.copyFrame, display: false)
            view.fishID = item.id
            for offset in [-12.0, 12.0] {
                let point = CGPoint(x: view.bounds.midX, y: view.bounds.midY + offset)
                let before = scene.model.copyRevision
                view.mouseDown(with: try mouse(.leftMouseDown, in: window, point: point))
                view.mouseUp(with: try mouse(.leftMouseUp, in: window, point: point))
                guard scene.model.copyRevision == before + 1,
                      clipboard.string(forType: .string)?.utf8.elementsEqual(item.body.utf8) == true else {
                    throw ProfileFailure(message: "A compact animal's outer title line should copy its full body")
                }
            }
        }
        emit(["event": "compact_copy", "exactCopies": 4])
    }

    private func checkDesktopCopy(in scene: DesktopAquarium, clipboard: NSPasteboard) async throws {
        let targets = scene.model.activeFish.filter { $0.title == "Check current branch" }
        let water = NSApp.windows.filter { $0.contentView is WaterView && $0.isVisible }
        func window(for id: Fish.ID) -> NSWindow? {
            NSApp.windows.first { ($0.contentView as? DesktopFishTarget)?.fishID == id && $0.isVisible }
        }
        var routedThroughWindowServer = 0
        var routedBelowOrdinaryWindows = 0
        var coveringLayers: [Int] = []
        var routes: [[Int]] = []
        var targetWindows: [String] = []
        var missedExposedTargets = false
        for target in targets {
            guard let position = water.compactMap({ window -> CGPoint? in
                guard let center = (window.contentView as? WaterView)?.center(of: target.id) else { return nil }
                return window.convertPoint(toScreen: center)
            }).first else { throw ProfileFailure(message: "The desktop fish should be visible") }
            testPointer = position
            try await until("Moving the pointer enables the nearby fish even while paused") { window(for: target.id) != nil }
            guard let window = window(for: target.id), let view = window.contentView as? DesktopFishTarget else {
                throw ProfileFailure(message: "Missing desktop target")
            }
            try await Task.sleep(for: .milliseconds(120))
            let point = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
            let screenPoint = window.convertPoint(toScreen: point)
            let blank = window.convertPoint(toScreen: CGPoint(x: -10, y: point.y))
            guard !window.canBecomeKey && window.collectionBehavior.contains(.canJoinAllSpaces),
                  NSWindow.windowNumber(at: blank, belowWindowWithWindowNumber: 0) != window.windowNumber else {
                throw ProfileFailure(message: "The area outside the fish should pass input through")
            }
            let topWindow = NSWindow.windowNumber(at: screenPoint, belowWindowWithWindowNumber: 0)
            if topWindow == window.windowNumber {
                routedThroughWindowServer += 1
            } else {
                let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
                let levels = Dictionary(uniqueKeysWithValues: windows.compactMap { info -> (Int, Int)? in
                    guard let number = info[kCGWindowNumber as String] as? Int,
                          let level = info[kCGWindowLayer as String] as? Int else { return nil }
                    return (number, level)
                })
                if let layer = levels[topWindow] { coveringLayers.append(layer) }
                // Query the routing below foreground windows without moving them.
                var candidate = topWindow
                var inspected = Set<Int>()
                while let level = levels[candidate], level >= NSWindow.Level.normal.rawValue,
                      inspected.insert(candidate).inserted {
                    candidate = NSWindow.windowNumber(at: screenPoint, belowWindowWithWindowNumber: candidate)
                }
                if candidate == window.windowNumber { routedBelowOrdinaryWindows += 1 }
                if levels[topWindow] == Int(CGWindowLevelForKey(.desktopIconWindow)) { missedExposedTargets = true }
                routes.append([window.windowNumber, window.level.rawValue, topWindow, levels[topWindow] ?? 0,
                               candidate, levels[candidate] ?? 0,
                               window.isOnActiveSpace ? 1 : 0])
                let bounds = windows.first { $0[kCGWindowNumber as String] as? Int == window.windowNumber }?[kCGWindowBounds as String]
                targetWindows.append("\(window.frame) at \(screenPoint), server bounds \(String(describing: bounds))")
            }
            let drag = CGPoint(x: point.x + 20, y: point.y)
            let priorCopy = scene.model.copyRevision
            window.sendEvent(try mouse(.leftMouseDown, in: window, point: point))
            window.sendEvent(try mouse(.leftMouseDragged, in: window, point: drag))
            window.sendEvent(try mouse(.leftMouseUp, in: window, point: point))
            guard scene.model.copyRevision == priorCopy else { throw ProfileFailure(message: "A drag copied a fish") }
            window.sendEvent(try mouse(.leftMouseDown, in: window, point: point))
            window.sendEvent(try mouse(.leftMouseUp, in: window, point: point))
            guard clipboard.string(forType: .string)?.utf8.elementsEqual(target.body.utf8) == true,
                  scene.model.copyRevision == priorCopy + 1, !scene.panelVisible, !NSApp.isActive else {
                throw ProfileFailure(message: "Desktop copy or focus mismatch")
            }
        }
        let blank = CGPoint(x: 12, y: 24)
        let blankWindow = NSWindow.windowNumber(at: blank, belowWindowWithWindowNumber: 0)
        let liveTargets = NSApp.windows.filter { $0.contentView is DesktopFishTarget && $0.isVisible }
        guard targets.count == 2, !liveTargets.contains(where: { $0.windowNumber == blankWindow }) else {
            throw ProfileFailure(message: "Both same-title fish must copy by UUID, and the empty desktop must pass through")
        }
        guard !missedExposedTargets, routedThroughWindowServer + routedBelowOrdinaryWindows > 0 else {
            throw ProfileFailure(message: "WindowServer did not route an exposed title to its copy window: \(routes), \(targetWindows)")
        }
        emit(["event": "desktop_copy", "exactCopies": targets.count, "windowServerHits": routedThroughWindowServer,
              "windowServerHitsBelowForeground": routedBelowOrdinaryWindows, "coveringLayers": coveringLayers, "emptyWaterPassedThrough": true,
              "dragDidNotCopy": true, "pausedPointerTracking": true])
    }

    private func checkCopyAfterSpaceChange(in scene: DesktopAquarium, clipboard: NSPasteboard) async throws {
        let center = NSWorkspace.shared.notificationCenter
        observedSpaceChange = false
        let token = center.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.observedSpaceChange = true }
        }
        defer { center.removeObserver(token) }
        emit(["event": "waiting_for_space"])
        try await until("No active Space change observed", timeout: .seconds(50)) { observedSpaceChange }
        try await Task.sleep(for: .milliseconds(650))
        try await checkDesktopCopy(in: scene, clipboard: clipboard)
        emit(["event": "space_transition", "copiedAfterChange": true])
    }

    private func checkTurningCopy(in scene: DesktopAquarium, clipboard: NSPasteboard) throws {
        guard let fish = scene.model.activeFish.first(where: { $0.category == .command }),
              let screen = NSScreen.screens.first else {
            throw ProfileFailure(message: "A command and a display are required for the turn check")
        }
        let water = NSApp.windows.compactMap { $0.contentView as? WaterView }
        let image = water.lazy.compactMap { $0.titleImage(of: fish.id) }.first
        guard let image else { throw ProfileFailure(message: "Missing cached command title") }
        let window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.backgroundColor = WaterView.fishBodyColor
        window.isOpaque = true
        let view = DesktopFishTarget { id, _ in _ = scene.model.copyActiveFish(id) }
        window.contentView = view
        view.fishID = fish.id
        let before = scene.model.copyRevision
        var widths: [Double] = []
        for phase in [0.0, 0.5, 1.0] {
            let center = CGPoint(x: screen.visibleFrame.midX, y: screen.visibleFrame.midY)
            let pose = FishPose(id: fish.id, center: center, facesRight: phase < 0.5, opacity: 1, scale: 1,
                                turn: SwimTurn(fromRight: true, progress: phase))
            let frame = pose.copyFrame
            window.setFrame(frame, display: false)
            view.setTitle(image, pose: pose)
            let point = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
            widths.append(view.bounds.width)
            view.mouseDown(with: try mouse(.leftMouseDown, in: window, point: point))
            view.mouseUp(with: try mouse(.leftMouseUp, in: window, point: point))
            guard clipboard.string(forType: .string)?.utf8.elementsEqual(fish.body.utf8) == true else {
                throw ProfileFailure(message: "The turning title copied the wrong command")
            }
        }
        guard scene.model.copyRevision == before + 3, widths[1] < widths[0] / 3, widths[0] == widths[2] else {
            throw ProfileFailure(message: "The native title target did not shrink and recover during the turn")
        }
        emit(["event": "turn_copy", "exactCopies": 3, "targetWidths": widths])
    }

    private func checkShortcut(scene: DesktopAquarium, menu: NSMenu) throws {
        func select(_ choice: FishingShortcut.Choice) throws {
            scene.menuNeedsUpdate(menu)
            guard let shortcuts = menu.items.compactMap(\.submenu).first,
                  let index = shortcuts.items.firstIndex(where: { $0.title == choice.label }) else {
                throw ProfileFailure(message: "Missing shortcut configuration")
            }
            shortcuts.performActionForItem(at: index)
            scene.menuNeedsUpdate(menu)
        }
        // Hold one registration in this test process and try to claim it a
        // second time through the real menu. Release it before leaving this call.
        var occupied: EventHotKeyRef?
        defer {
            if let occupied { UnregisterEventHotKey(occupied) }
            try? select(.off)
        }
        let choice = FishingShortcut.Choice.p
        let status = RegisterEventHotKey(UInt32(choice.key), UInt32(cmdKey | controlKey),
            EventHotKeyID(signature: 0x54455354, id: 2), GetApplicationEventTarget(),
            OptionBits(kEventHotKeyExclusive), &occupied)
        try select(choice)
        guard menu.items.contains(where: { $0.title.hasPrefix("Shortcut Unavailable") }),
              menu.items.contains(where: { $0.title == "Fish Now" && $0.isEnabled }) else {
            throw ProfileFailure(message: "Menu fallback for unavailable shortcut")
        }
        if status == noErr, let key = occupied {
            UnregisterEventHotKey(key)
            occupied = nil
            try select(choice)
            guard menu.items.contains(where: { $0.title.hasSuffix(choice.label) }) else {
                throw ProfileFailure(message: "Shortcut registration should recover after a conflict")
            }
        }
        emit(["event": "shortcut", "conflictHandled": true, "registrationRecovered": status == noErr])
    }

    // Render only the two app-owned views against a solid backdrop. This
    // never captures a real wallpaper, filenames or another app's windows.
    private func saveFishingPreview(overlay: NSWindow, panel: NSWindow) throws {
        let size = overlay.frame.size
        guard let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: image) else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        NSColor(srgbRed: 0.08, green: 0.28, blue: 0.34, alpha: 1).setFill()
        NSRect(origin: .zero, size: size).fill()
        for window in [overlay, panel] {
            guard let view = window.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            rep.draw(in: overlay.convertFromScreen(window.frame))
        }
        try image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: ".build/fishing-preview.png"))
    }
}
