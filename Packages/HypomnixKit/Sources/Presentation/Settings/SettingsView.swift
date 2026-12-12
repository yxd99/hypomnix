public import Application
public import SwiftUI

/// The separate Settings window (design proposal §8): native controls and type; Hypomnix shows
/// itself only through bronze (kept), terracotta (destroy) and the About pane.
public struct SettingsView: View {
    let model: SettingsViewModel
    let history: HistoryViewModel
    let onShowInFinder: () -> Void
    let onOpenNotificationSettings: () -> Void

    public init(
        model: SettingsViewModel,
        history: HistoryViewModel,
        onShowInFinder: @escaping () -> Void,
        onOpenNotificationSettings: @escaping () -> Void
    ) {
        self.model = model
        self.history = history
        self.onShowInFinder = onShowInFinder
        self.onOpenNotificationSettings = onOpenNotificationSettings
    }

    public var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") {
                GeneralPane(model: model, onOpenNotificationSettings: onOpenNotificationSettings)
            }
            Tab("History", systemImage: "clock") { HistoryPane(model: model, history: history) }
            Tab("Content", systemImage: "doc.on.clipboard") { ContentPane(model: model) }
            Tab("Privacy", systemImage: "lock") { PrivacyPane(model: model, onShowInFinder: onShowInFinder) }
            Tab("About", systemImage: "info.circle") { AboutPane(model: model) }
        }
        .frame(width: 520)
        .themed()
    }
}

/// A form row: title with an explanatory caption, and a trailing control.
struct SettingRow<Control: View>: View {
    let title: String
    let caption: String?
    @ViewBuilder let control: Control

    var body: some View {
        LabeledContent {
            control
        } label: {
            Text(title)
            if let caption { Text(caption) }
        }
    }
}

struct GeneralPane: View {
    @Bindable var model: SettingsViewModel
    let onOpenNotificationSettings: () -> Void

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
                if let error = model.launchAtLoginError {
                    Text(error).font(.callout).foregroundStyle(.secondary)
                }
                Picker("Appearance", selection: $model.preferences.appearance) {
                    Text("System").tag(Preferences.Appearance.system)
                    Text("Light").tag(Preferences.Appearance.light)
                    Text("Dark").tag(Preferences.Appearance.dark)
                }
                .pickerStyle(.segmented)
                Toggle(isOn: Binding(
                    get: { model.preferences.notifications },
                    set: { value in Task { await model.setNotifications(value) } }
                )) {
                    Text("Notifications")
                    Text("Only when the table is full or a kept file goes missing.")
                }
                if model.notificationsDenied {
                    HStack {
                        Text("Notifications are turned off for Hypomnix in System Settings.")
                            .font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        Button("Open System Settings…", action: onOpenNotificationSettings)
                    }
                }
            }
            Section {
                Toggle(isOn: Binding(
                    get: { model.automaticUpdateChecks },
                    set: { model.setAutomaticUpdateChecks($0) }
                )) {
                    Text("Check for updates automatically")
                    Text("Asks GitHub for a newer version once a day. Nothing you copy is ever sent.")
                }
                HStack {
                    Spacer()
                    Button("Check for Updates…") { model.checkForUpdates() }
                        .disabled(!model.canCheckForUpdates)
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct HistoryPane: View {
    @Bindable var model: SettingsViewModel
    let history: HistoryViewModel
    @State private var confirmClear = false
    @State private var managing = false

    var body: some View {
        Form {
            Section {
                SettingRow(
                    title: "Capacity",
                    caption: "Kept items count toward capacity but are never removed automatically."
                ) {
                    Stepper(value: $model.preferences.capacity, in: Preferences.capacityRange) {
                        Text("\(model.preferences.capacity)").monospacedDigit()
                    }
                    .accessibilityLabel("Capacity")
                    .accessibilityValue("\(model.preferences.capacity) items")
                }
                VStack(alignment: .leading, spacing: Space.small) {
                    UsageBar(kept: model.keptCount, temporary: model.temporaryCount, free: model.freeCount)
                    Text(model.usageText).font(.callout).foregroundStyle(.secondary).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
            Section {
                SettingRow(title: "Temporary items", caption: "Removes everything on the table that is not kept.") {
                    Button("Clear…") { confirmClear = true }
                        .disabled(model.temporaryCount == 0)
                }
                SettingRow(title: "Collection", caption: "Review, release or delete kept items.") {
                    Button("Manage…") { managing = true }
                        .disabled(model.keptCount == 0)
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Clear temporary items?", isPresented: $confirmClear) {
            Button("Clear", role: .destructive) { Task { await model.clearTemporaries() } }
        } message: {
            Text("Kept items stay in the collection.")
        }
        .sheet(isPresented: $managing) { CollectionSheet(history: history) }
    }
}

/// Kept, temporary and free places as one bar.
struct UsageBar: View {
    @Environment(\.theme) private var theme
    let kept: Int
    let temporary: Int
    let free: Int

    var body: some View {
        GeometryReader { proxy in
            let total = max(1, kept + temporary + free)
            HStack(spacing: 2) {
                segment(kept, of: total, width: proxy.size.width, color: theme.kept)
                segment(temporary, of: total, width: proxy.size.width, color: theme.textSecondary.opacity(0.55))
                segment(free, of: total, width: proxy.size.width, color: theme.hairline)
            }
        }
        .frame(height: 8)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func segment(_ count: Int, of total: Int, width: CGFloat, color: Color) -> some View {
        if count > 0 {
            Rectangle().fill(color).frame(width: max(2, width * CGFloat(count) / CGFloat(total) - 2))
        }
    }
}

/// Review, release or delete kept items without opening the menu.
struct CollectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let history: HistoryViewModel

    private var kept: [HistoryRow] { history.rows.filter(\.isKept) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Collection").font(.headline).padding(Space.xlarge)
            if kept.isEmpty {
                Text("No kept items.").foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 120)
            } else {
                List(kept) { row in
                    HStack(spacing: Space.medium) {
                        Image(systemName: row.glyph.symbolName).foregroundStyle(theme.textSecondary)
                        VStack(alignment: .leading) {
                            Text(row.title).lineLimit(1)
                            if let detail = row.detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        if case let .accession(number) = row.trailing {
                            Text(number).font(Typography.accession).foregroundStyle(theme.kept)
                        }
                        Button("Release") { history.selection = row.id; Task { await history.toggleKeepSelection() } }
                        Button("Delete…", role: .destructive) {
                            history.selection = row.id
                            Task { await history.requestDeleteSelection() }
                        }
                    }
                    .accessibilityElement(children: .contain)
                }
                .frame(minHeight: 240)
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(Space.xlarge)
        }
        .frame(width: 480)
        .confirmationDialog(
            "Delete this kept item?",
            isPresented: Binding(get: { history.pendingDeletion != nil }, set: { if !$0 { history.cancelDeletion() } })
        ) {
            Button("Delete", role: .destructive) { Task { await history.confirmDeletion() } }
        } message: {
            Text("It is removed from the collection permanently.")
        }
    }
}

struct ContentPane: View {
    @Bindable var model: SettingsViewModel

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $model.preferences.captureText) {
                    Text("Text")
                    Text("Plain text, rich text and HTML.")
                }
                Toggle(isOn: $model.preferences.captureImages) {
                    Text("Images")
                    Text("PNG, JPEG and TIFF. Images over 20 MB are skipped.")
                }
                Toggle(isOn: $model.preferences.captureFiles) {
                    Text("Files")
                    Text("Remembers where a file is, never its contents.")
                }
            } footer: {
                Text("Password managers mark what they copy as concealed. Hypomnix never records those items.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct PrivacyPane: View {
    @Environment(\.theme) private var theme
    let model: SettingsViewModel
    let onShowInFinder: () -> Void
    @State private var confirmDelete = false
    @State private var deleteFailed = false

    var body: some View {
        Form {
            Section {
                explanation(
                    "On the table",
                    "Temporary items live only in memory. They are never written to disk "
                        + "and disappear when Hypomnix quits or the Mac restarts."
                )
                explanation(
                    "In the collection",
                    "Kept items are encrypted (AES-GCM) with a key stored in your Keychain. "
                        + "Nothing is synced or sent anywhere."
                )
            }
            Section {
                LabeledContent("Clipboard access", value: model.clipboardAccess.label)
                if let location = model.storageLocation {
                    SettingRow(title: "Stored at", caption: location.path(percentEncoded: false)) {
                        Button("Show in Finder", action: onShowInFinder)
                    }
                }
            }
            Section {
                SettingRow(
                    title: "Delete the collection",
                    caption: "Permanently deletes every kept item. This cannot be undone."
                ) {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Text("Delete all…").foregroundStyle(theme.destructive)
                    }
                    .disabled(model.keptCount == 0)
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Delete every kept item?", isPresented: $confirmDelete) {
            Button("Delete all", role: .destructive) {
                Task {
                    do { try await model.deleteAllKept() } catch { deleteFailed = true }
                }
            }
        } message: {
            Text("All \(model.keptCount) kept items are deleted permanently. This cannot be undone.")
        }
        .alert("Some kept items could not be deleted", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The ones that remain are still in the collection. Try again.")
        }
    }

    private func explanation(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: Space.xsmall) {
            Text(title)
            Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct AboutPane: View {
    @Environment(\.theme) private var theme
    let model: SettingsViewModel

    var body: some View {
        VStack(spacing: Space.large) {
            Wordmark(height: 22).foregroundStyle(theme.textPrimary).accessibilityLabel("Hypomnix")
            Text("Your memory, within reach.").font(.title3).foregroundStyle(.secondary)
            Text("Version \(model.version) (\(model.build))").font(.callout).foregroundStyle(.secondary)
                .textSelection(.enabled)
            HStack(spacing: Space.xlarge) {
                Link("Source code", destination: URL(string: "https://github.com/yxd99/hypomnix")!)
                Link("License", destination: URL(string: "https://github.com/yxd99/hypomnix/blob/main/LICENSE.md")!)
            }
            Text("Free to use, change and share. Not for sale.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xxxlarge * 2)
    }
}
