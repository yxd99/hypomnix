public import AppKit
public import Application

/// Mirror of `NSPasteboard.AccessBehavior` so presentation code can explain the current setting.
public enum PasteboardAccess: Sendable, Equatable {
    case systemDefault
    case ask
    case alwaysAllow
    case alwaysDeny
}

/// `PasteboardPort` backed by an `NSPasteboard`.
/// Reads data only for the types Hypomnix supports; marker types are reported by name with empty data.
@MainActor
public final class SystemPasteboard: PasteboardPort {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public var changeCount: Int { pasteboard.changeCount }

    /// The user's macOS privacy setting for this app's pasteboard access.
    public var access: PasteboardAccess {
        switch pasteboard.accessBehavior {
        case .ask: .ask
        case .alwaysAllow: .alwaysAllow
        case .alwaysDeny: .alwaysDeny
        default: .systemDefault
        }
    }

    public func readSnapshot() -> PasteboardSnapshot {
        let items = (pasteboard.pasteboardItems ?? []).map { item in
            let present = Set(item.types.map(\.rawValue))
            var data: [String: Data] = [:]
            for type in PasteboardType.markers where present.contains(type) {
                data[type] = Data()
            }
            for type in PasteboardType.readable where present.contains(type) {
                data[type] = item.data(forType: NSPasteboard.PasteboardType(type))
            }
            return PasteboardItemSnapshot(data)
        }
        return PasteboardSnapshot(changeCount: pasteboard.changeCount, items: items)
    }

    public func write(_ representations: [String: Data]) -> Int {
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        for (type, data) in representations {
            item.setData(data, forType: NSPasteboard.PasteboardType(type))
        }
        pasteboard.writeObjects([item])
        return pasteboard.changeCount
    }
}
