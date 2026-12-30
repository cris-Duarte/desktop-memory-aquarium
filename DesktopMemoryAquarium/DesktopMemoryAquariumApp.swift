import AppKit

@main
@MainActor
final class DesktopMemoryAquariumApp: NSObject, NSApplicationDelegate {
    private let model = AquariumModel(repository: FishRepository(fileURL: FishRepository.defaultURL))
    private lazy var desktop = DesktopAquarium(model: model)

    static func main() {
        let app = NSApplication.shared
        let delegate = DesktopMemoryAquariumApp()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        desktop.start()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        desktop.openFishing()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !model.isSaving else { return .terminateCancel }
        if let draft = model.editingFish,
           draft != (model.fish.first { $0.id == draft.id } ?? Fish(id: draft.id)) {
            let alert = NSAlert()
            alert.messageText = "Discard unsaved changes and quit?"
            alert.informativeText = "The saved collection will stay unchanged."
            alert.addButton(withTitle: "Keep Editing")
            alert.addButton(withTitle: "Discard and Quit")
            guard alert.runModal() == .alertSecondButtonReturn else { return .terminateCancel }
        }
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        desktop.stop()
    }
}
