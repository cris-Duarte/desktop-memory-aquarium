import AppKit

@MainActor
enum FishClipboard {
    static func copy(_ text: String, to pasteboard: NSPasteboard = .general) -> Bool {
        pasteboard.clearContents()
        return pasteboard.writeObjects([text as NSString])
    }
}
