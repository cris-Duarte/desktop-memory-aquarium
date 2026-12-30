import AppKit
import Carbon.HIToolbox
import SwiftUI

extension ProfileProbe {
    // Exercise only this process's NSWindows and its own field editor.
    // No system-wide key injection, desktop capture or Finder access.
    func checkPanels(scene: DesktopAquarium, clipboard: NSPasteboard) async throws {
        let model = scene.model
        let priorApp = NSWorkspace.shared.frontmostApplication?.processIdentifier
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
                && ($0.contentView?.layer?.sublayers?.contains { $0.contents != nil } == true)
        }), !scene.panelVisible, !NSApp.isActive else { throw ProfileFailure(message: "Desktop surface properties") }
        emit(["event": "desktop", "surfaces": desktop.count, "clickThrough": true])
        if ProcessInfo.processInfo.environment["AQUARIUM_SHORTCUT_CHECK"] == "1" {
            try checkShortcut(scene: scene, menu: menu)
        }
        scene.paused = true
        try choose("Fish Now")
        try await until("Floating panel should be key") { scene.panelFocused }
        guard let panel = NSApp.keyWindow, panel.title == "Fish Now" else { throw ProfileFailure(message: "Missing panel") }
        try await until("Search should accept the first character") { (panel.firstResponder as? NSTextView)?.isFieldEditor == true }
        let targets = NSApp.windows.filter { $0.isVisible && $0.level == .floating && !$0.ignoresMouseEvents }
        guard !targets.isEmpty else { throw ProfileFailure(message: "No fishing targets visible on the active Space") }
        guard let overlay = targets.first(where: { $0.frame.contains(panel.frame) }),
              let host = overlay.contentView as? NSHostingView<FishingTargets>,
              let pose = host.rootView.poses.first(where: { $0.id != model.selectedID }) else {
            throw ProfileFailure(message: "No fish available to click")
        }
        let point = overlay.convertPoint(fromScreen: pose.center)
        func mouse(_ type: NSEvent.EventType) throws -> NSEvent {
            guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: overlay.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1)
            else { throw ProfileFailure(message: "Missing mouse event") }
            return event
        }
        try await Task.sleep(for: .milliseconds(100))
        NSApp.postEvent(try mouse(.leftMouseUp), atStart: true)
        overlay.sendEvent(try mouse(.leftMouseDown))
        try await until("Click should show the matching details") { self.details?.0 == pose.id }
        emit(["event": "pointer", "matchingDetails": true, "buttons": host.rootView.poses.count])
        if scene.visibleCount < model.activeFish.count {
            let allButtons = targets.compactMap { $0.contentView as? NSHostingView<FishingTargets> }
                .flatMap { $0.rootView.poses.map(\.id) }
            guard let deep = model.activeFish.last, !allButtons.contains(deep.id) else {
                throw ProfileFailure(message: "Expected the final fixture item to be submerged")
            }
            model.searchText = deep.title
            try await until("Search shows a submerged fish") { self.details?.0 == deep.id }
            model.copySelection()
            guard clipboard.string(forType: .string)?.utf8.elementsEqual(deep.body.utf8) == true else {
                throw ProfileFailure(message: "Submerged fish copy mismatch")
            }
            emit(["event": "submerged", "copiedExactText": true])
            model.resetFilters()
            try await until("Clear search") { self.results?.0.count == 50 }
        }
        try await Task.sleep(for: .milliseconds(150))
        try saveFishingPreview(overlay: overlay, panel: panel)
        func send(_ code: UInt16, _ text: String) throws {
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil,
                characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)
            else { throw ProfileFailure(message: "Missing key event") }
            panel.sendEvent(event)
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
        try send(36, "\r")
        guard clipboard.string(forType: .string)?.utf8.elementsEqual(matches[0].body.utf8) == true else {
            throw ProfileFailure(message: "Return should copy the selected command")
        }
        try await Task.sleep(for: .milliseconds(200))
        if let host = panel.contentView, let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: ".build/fishing-panel.png"))
        }
        try send(53, "\u{1B}")
        guard !scene.panelVisible && scene.paused && targets.allSatisfy({ !$0.isVisible }) else {
            throw ProfileFailure(message: "Esc should dismiss fishing without resuming")
        }
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == priorApp else {
            throw ProfileFailure(message: "Fishing changed the frontmost application")
        }
        emit(["event": "fishing", "overlays": targets.count, "keyboard": true, "copiedExactText": true, "pausePreserved": true])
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
        let layers = desktop.flatMap { $0.contentView?.layer?.sublayers ?? [] }
        guard !scene.decorated && layers.filter({ $0.contents != nil }).count == scene.visibleCount else {
            throw ProfileFailure(message: "Paused fish should redraw after a layout change during fishing")
        }
        try choose("ASCII Decoration")
        try choose("Hide Aquarium")
        guard !desktop.contains(where: \.isVisible) else { throw ProfileFailure(message: "Hide failed") }
        try choose("Show Aquarium")
        guard desktop.allSatisfy(\.isVisible) else { throw ProfileFailure(message: "Show failed") }
        emit(["event": "menu", "resumeDraft": true, "resumeSearch": true, "released": true, "hideAndShow": true])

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
        try choose("Use Finder Icons")
        try await until("Unavailable Finder access should offer a retry") { scene.finderFailed }
        try choose("Retry Finder Access")
        try choose("Fish Now")
        guard scene.panelVisible && model.displayedFish.count == 50 else {
            throw ProfileFailure(message: "Search should still work after denied Finder access")
        }
        scene.closeFishing()
        try choose("Use Finder Icons")
        emit(["event": "simulated", "fullScreenBlocked": true, "reduceMotionStopped": true, "finderFallback": true])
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
