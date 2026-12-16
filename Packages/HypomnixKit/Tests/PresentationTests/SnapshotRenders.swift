import AppKit
import Application
import Domain
import Foundation
import SwiftUI
import Testing
@testable import Presentation

@MainActor
private final class NoActions: HistoryActions {
    func copy(_: UUID) async throws {}
    func keep(_: UUID) async throws -> AccessionNumber { AccessionNumber(12) }
    func release(_: UUID) async throws {}
    func delete(_: UUID) async throws {}
}

/// A small two-tone PNG, so the image row shows a recognizable thumbnail.
private func image() throws -> (ClipItem, CapturedClip) {
    let context = try #require(CGContext(
        data: nil, width: 120, height: 80, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    context.setFillColor(CGColor(red: 0.85, green: 0.62, blue: 0.35, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 120, height: 80))
    context.setFillColor(CGColor(red: 0.16, green: 0.30, blue: 0.45, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 120, height: 34))
    let cgImage = try #require(context.makeImage())
    let png = try #require(NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]))
    let snapshot = PasteboardSnapshot(changeCount: 1, items: [PasteboardItemSnapshot([PasteboardType.png: png])])
    let clip = try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy()).capturedClip)
    return (ClipItem(kind: clip.kind, contentHash: clip.contentHash, capturedAt: .now, retention: .temporary), clip)
}

/// Synthetic demo content from design proposal §7.1.
@MainActor
private func demoModel(empty: Bool = false, full: Bool = false) throws -> HistoryViewModel {
    func text(_ value: String, kept: Int? = nil) throws -> (ClipItem, CapturedClip) {
        let snapshot = PasteboardSnapshot(
            changeCount: 1,
            items: [PasteboardItemSnapshot([PasteboardType.plainText: Data(value.utf8)])]
        )
        let clip = try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy()).capturedClip)
        return (ClipItem(
            kind: clip.kind,
            contentHash: clip.contentHash,
            capturedAt: .now,
            retention: kept.map { .kept(AccessionNumber($0)) } ?? .temporary
        ), clip)
    }
    func file(_ path: String, kept: Int?) throws -> (ClipItem, CapturedClip) {
        let snapshot = PasteboardSnapshot(
            changeCount: 1,
            items: [PasteboardItemSnapshot([PasteboardType.fileURL: Data("file://\(path)".utf8)])]
        )
        let clip = try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy(captureFiles: true)).capturedClip)
        return (ClipItem(
            kind: clip.kind,
            contentHash: clip.contentHash,
            capturedAt: .now,
            retention: kept.map { .kept(AccessionNumber($0)) } ?? .temporary
        ), clip)
    }
    var entries = try [
        text("Meeting moved to 4:30, room 3B"),
        image(),
        text("Wi-Fi guest code: atlas-river-77", kept: 12),
        text("https://apple.com/macos"),
        file("/Users/demo/Documents/Finance/Budget-2027.xlsx", kept: 9),
        text("Thanks for the quick turnaround on the contract draft, see you Monday"),
        text("Invoice 2027-0412 sent"),
    ]
    for index in 0 ..< 17 { try entries.append(text("Older note \(index)")) }
    if empty { entries = [] }
    if full { entries = Array(entries.filter(\.0.isKept)) }
    let times = ["10:42", "10:39", "10:12", "10:01", "09:58", "09:40"]
    var lookup: [UUID: String] = [:]
    for (index, entry) in entries.enumerated() { lookup[entry.0.id] = index < times.count ? times[index] : "09:00" }
    let formatter = RowFormatter(time: { _ in "10:42" }, fileExists: { _ in true }, imageInfo: { _ in nil })
    let model = HistoryViewModel(actions: NoActions(), formatter: formatter)
    model.apply(
        items: entries.map(\.0),
        payloads: Dictionary(uniqueKeysWithValues: entries.map { ($0.0.id, $0.1) }),
        capacity: full ? 2 : 25,
        isFullOfKept: full
    )
    return model
}

/// Writes PNGs for visual comparison against design/proposal.html when SNAPSHOT_DIR is set.
@MainActor
@Suite("Snapshot renders (§12)")
struct SnapshotRenders {
    @Test("Render popover states in light and dark")
    func render() throws {
        guard let directory = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let states: [(String, HistoryViewModel)] = try [
            ("default", demoModel()), ("empty", demoModel(empty: true)), ("full", demoModel(full: true)),
            ("preview", {
                let model = try demoModel()
                model.moveSelection(by: 1)
                model.togglePreview()
                return model
            }()),
        ]
        for (name, model) in states {
            for scheme in [ColorScheme.light, .dark] {
                let view = HistoryMenuContent(model: model, onOpenSettings: {}, onClose: {})
                    .environment(\.theme, Theme.resolve(scheme))
                    .environment(\.colorScheme, scheme)
                    .environment(\.staticRendering, true)
                    .transaction { $0.disablesAnimations = true }
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let image = try #require(renderer.nsImage)
                let tiff = try #require(image.tiffRepresentation)
                let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
                try png
                    .write(
                        to: URL(fileURLWithPath: directory)
                            .appendingPathComponent("\(name)-\(scheme == .dark ? "dark" : "light").png")
                    )
            }
        }
    }
}

@MainActor
private final class NoSettingsActions: SettingsActions {
    func apply(_: Preferences) {}
    func setLaunchAtLogin(_: Bool) throws {}
    func requestNotificationPermission() async -> Bool { true }
    func clearTemporaries() async {}
    func deleteAllKept() async throws {}
    func setAutomaticUpdateChecks(_: Bool) {}
    func checkForUpdates() {}
}

@MainActor
@Suite("Settings snapshot renders")
struct SettingsSnapshotRenders {
    @Test("Render Settings panes in light and dark")
    func render() throws {
        guard let directory = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let model = SettingsViewModel(preferences: Preferences(), launchAtLogin: true, actions: NoSettingsActions())
        model.updateCounts(kept: 5, temporary: 14)
        model.clipboardAccess = .allowed
        model.storageLocation = URL(fileURLWithPath: "/Users/demo/Library/Application Support/Hypomnix/kept.sqlite")
        model.version = "0.1.0"
        model.build = "1"
        let panes: [(String, AnyView)] = [
            ("general", AnyView(GeneralPane(model: model, onOpenNotificationSettings: {}))),
            (
                "history",
                AnyView(HistoryPane(model: model, history: HistoryViewModel(actions: NoActions(), formatter: .live)))
            ),
            ("content", AnyView(ContentPane(model: model))),
            ("privacy", AnyView(PrivacyPane(model: model, onShowInFinder: {}))),
            ("about", AnyView(AboutPane(model: model))),
        ]
        for (name, pane) in panes {
            for scheme in [ColorScheme.light, .dark] {
                let view = pane.frame(width: 520, height: 420)
                    .environment(\.theme, Theme.resolve(scheme))
                    .environment(\.colorScheme, scheme)
                // Forms are scroll-backed, which ImageRenderer does not draw: render a real hosting view.
                let host = NSHostingView(rootView: view)
                host.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
                host.wantsLayer = true
                host.layer?.backgroundColor = NSColor.windowBackgroundColor.resolved(scheme)
                host.frame = NSRect(x: 0, y: 0, width: 520, height: 420)
                let window = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
                window.contentView = host
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.3))
                let rep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                host.cacheDisplay(in: host.bounds, to: rep)
                let png = try #require(rep.representation(using: .png, properties: [:]))
                try png.write(
                    to: URL(fileURLWithPath: directory)
                        .appendingPathComponent("settings-\(name)-\(scheme == .dark ? "dark" : "light").png")
                )
            }
        }
    }
}

private extension NSColor {
    func resolved(_ scheme: ColorScheme) -> CGColor {
        var color = cgColor
        NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance { color = cgColor }
        return color
    }
}
