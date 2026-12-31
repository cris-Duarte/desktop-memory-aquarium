import AppKit
import Carbon.HIToolbox

// Finder.sdef exposes desktop position (dpos) for every desktop item. Request
// just that property, first for folders, then for all items. No file URLs.
enum FinderScenery {
    private typealias Descriptor = NSAppleEventDescriptor

    static func read(primaryTop: CGFloat) throws -> Scenery {
        // Give the system consent dialog its own lifetime. Finder's short
        // request timeout starts only after Automation permission is settled.
        let target = Descriptor(bundleIdentifier: "com.apple.finder")
        guard let address = target.aeDesc else { throw ReadError.unavailable }
        let status = AEDeterminePermissionToAutomateTarget(address, code("core"), code("getd"), true)
        guard status == noErr else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
        let folders = try positions(of: "cfol", primaryTop: primaryTop)
        let items = try positions(of: "cobj", primaryTop: primaryTop)
        guard folders.allSatisfy(items.contains) else { throw ReadError.inconsistent }
        return Scenery(folders: folders, obstacles: items.filter { !folders.contains($0) })
    }

    enum ReadError: Error { case unavailable, inconsistent }

    private static func code(_ value: String) -> UInt32 {
        precondition(value.utf8.count == 4)
        return value.utf8.reduce(0) { ($0 << 8) | UInt32($1) }
    }

    private static func reference(_ kind: String, in parent: Descriptor, property: String? = nil) throws -> Descriptor {
        let record = Descriptor.record()
        record.setDescriptor(Descriptor(typeCode: code(kind)), forKeyword: code("want"))
        record.setDescriptor(parent, forKeyword: code("from"))
        record.setDescriptor(Descriptor(enumCode: code(property == nil ? "indx" : "prop")), forKeyword: code("form"))
        if let property {
            record.setDescriptor(Descriptor(typeCode: code(property)), forKeyword: code("seld"))
        } else {
            var all = code("all ")
            guard let ordinal = Descriptor(descriptorType: code("abso"), bytes: &all, length: 4) else { throw ReadError.unavailable }
            record.setDescriptor(ordinal, forKeyword: code("seld"))
        }
        guard let result = record.coerce(toDescriptorType: code("obj ")) else { throw ReadError.unavailable }
        return result
    }

    static func positionRequest(for kind: String) throws -> NSAppleEventDescriptor {
        let desktop = try reference("prop", in: .null(), property: "desk")
        let elements = try reference(kind, in: desktop)
        let request = Descriptor(eventClass: code("core"), eventID: code("getd"),
                                 targetDescriptor: Descriptor(bundleIdentifier: "com.apple.finder"),
                                 returnID: -1, transactionID: 0)
        request.setParam(try reference("prop", in: elements, property: "dpos"), forKeyword: code("----"))
        return request
    }

    private static func positions(of kind: String, primaryTop: CGFloat) throws -> [CGPoint] {
        let request = try positionRequest(for: kind)
        let reply = try request.sendEvent(options: [.waitForReply, .canInteract], timeout: 3)
        guard (reply.paramDescriptor(forKeyword: code("errn"))?.int32Value ?? 0) == 0,
              let list = reply.paramDescriptor(forKeyword: code("----")),
              list.descriptorType == code("list") else { throw ReadError.unavailable }
        return try (0..<list.numberOfItems).map { index in
            guard let point = list.atIndex(index + 1), let decoded = decode(point, primaryTop: primaryTop) else {
                throw ReadError.inconsistent
            }
            return decoded
        }.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
    }

    static func decode(_ point: NSAppleEventDescriptor, primaryTop: CGFloat) -> CGPoint? {
        // QuickDraw points store vertical first, then horizontal in host byte order.
        if point.descriptorType == code("QDpt"), point.data.count == 4 {
            return point.data.withUnsafeBytes {
                CGPoint(x: CGFloat($0.loadUnaligned(fromByteOffset: 2, as: Int16.self)),
                        y: primaryTop - CGFloat($0.loadUnaligned(as: Int16.self)))
            }
        }
        if point.descriptorType == code("list"), point.numberOfItems == 2,
           let x = point.atIndex(1), let y = point.atIndex(2) {
            return CGPoint(x: CGFloat(x.int32Value), y: primaryTop - CGFloat(y.int32Value))
        }
        return nil
    }
}

@MainActor
final class FishingShortcut {
    enum Choice: String, CaseIterable {
        case p = "P", k = "K", j = "J", off = "Off"
        var key: Int {
            switch self {
            case .p: kVK_ANSI_P
            case .k: kVK_ANSI_K
            case .j: kVK_ANSI_J
            case .off: 0
            }
        }
        var label: String { self == .off ? "Off" : "⌃⌘" + rawValue }
    }

    private var handler: EventHandlerRef?
    private var hotKey: EventHotKeyRef?
    private let action: () -> Void
    private(set) var unavailable = false
    private var registered: Choice?
    private static let signature: OSType = 0x41515541 // AQUA

    init(action: @escaping () -> Void) {
        self.action = action
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                    EventParamType(typeEventHotKeyID), nil,
                                    MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                  id.signature == 0x41515541, id.id == 1 else { return OSStatus(eventNotHandledErr) }
            MainActor.assumeIsolated {
                Unmanaged<FishingShortcut>.fromOpaque(context).takeUnretainedValue().action()
            }
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func install(_ choice: Choice) {
        if registered == choice && !unavailable { return }
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        registered = choice
        unavailable = false
        guard choice != .off else { return }
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        unavailable = handler == nil || RegisterEventHotKey(UInt32(choice.key), UInt32(cmdKey | controlKey),
            id, GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &hotKey) != noErr
    }

    func stop() {
        install(.off)
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }
}
