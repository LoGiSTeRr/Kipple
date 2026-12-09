import SwiftUI
import KippleCore

// MARK: - Removal log (safety rule 6)

struct RemovalLogView: View {
    @Environment(AppModel.self) private var model
    @State private var entries: [RemovalLogEntry] = []
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if entries.isEmpty {
                ContentUnavailableView("Nothing removed yet", systemImage: "list.bullet.rectangle",
                                       description: Text("Everything Kipple moves to the Trash shows up here, so you can always find it again."))
            } else {
                Table(entries) {
                    TableColumn("Date") { e in
                        Text(e.date.formatted(date: .abbreviated, time: .shortened))
                    }
                    .width(min: 120, ideal: 140)
                    TableColumn("What") { e in
                        VStack(alignment: .leading) {
                            Text(e.itemTitle)
                            Text(e.culpritName).font(.caption).foregroundStyle(.secondary)
                        }
                        .help(e.originalPath ?? "")
                    }
                    TableColumn("Size") { e in
                        Text(e.bytes > 0 ? e.bytes.byteString : "–").monospacedDigit()
                    }
                    .width(min: 70, ideal: 80)
                    TableColumn("Where it went") { e in
                        HStack {
                            Text(status(e)).foregroundStyle(.secondary)
                            Spacer()
                            if e.canPutBack {
                                Button("Put Back") { putBack(e) }.controlSize(.small)
                            }
                        }
                    }
                    .width(min: 180, ideal: 220)
                }
            }
            if let message {
                Text(message).font(.callout).foregroundStyle(.secondary).padding(8)
            }
        }
        .navigationTitle("Removal Log")
        .task { await reload() }
    }

    private func status(_ e: RemovalLogEntry) -> String {
        if e.restored { return "Put back" }
        switch e.method {
        case .trash: return e.canPutBack ? "In the Trash" : "Trash emptied"
        case .trashWithFinder: return "Moved to the Trash by Finder"
        case .permanent: return "Removed for good"
        }
    }

    private func reload() async {
        entries = await model.removalLog.entries()
    }

    private func putBack(_ e: RemovalLogEntry) {
        Task {
            do {
                try await model.removalLog.putBack(e.id)
                message = "\(e.itemTitle) is back where it was."
            } catch {
                message = error.localizedDescription
            }
            await reload()
        }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(UpdaterModel.self) private var updater

    var body: some View {
        @Bindable var model = model
        @Bindable var updater = updater
        Form {
            Section("Menu bar watcher") {
                Toggle("Show free space in the menu bar and warn me when something grows fast",
                       isOn: $model.watcherEnabled)
                    .disabled(!model.isPro)
                if !model.isPro {
                    Text("Part of Kipple Pro.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Privacy") {
                LabeledContent("Full Disk Access") {
                    Text(model.fullDiskAccess ? "On" : "Off")
                }
                if !model.fullDiskAccess {
                    Button("Turn on Full Disk Access…") { model.sheet = .fullDiskAccess }
                }
                Text("Kipple makes no network calls except license and update checks. No analytics.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("License") {
                LabeledContent("Status") {
                    switch model.licenseState {
                    case .free: Text("Free")
                    case .pro(let licensee): Text("Pro · \(licensee)")
                    }
                }
                if model.isPro {
                    Button("Remove License from This Mac") { Task { await model.deactivateLicense() } }
                } else {
                    Button("Get Kipple Pro…") { model.sheet = .license }
                }
            }
            Section("Updates") {
                if updater.isAvailable {
                    Toggle("Check for updates automatically", isOn: $updater.automaticallyChecks)
                    Button("Check Now") { updater.checkForUpdates() }
                } else {
                    Text("Updates aren't set up in this build.").foregroundStyle(.secondary)
                }
                LabeledContent("Space hog list") {
                    Text("version \(model.catalog.catalogVersion) (\(model.catalogSource == .bundled ? "built in" : "downloaded"))")
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 520)
    }
}

// MARK: - Menu bar (Pro)

struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @State private var checking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let disk = model.disk {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(disk.availableBytes.byteString) free")
                        .font(.title2.weight(.semibold))
                    ProgressView(value: Double(disk.usedBytes), total: Double(max(disk.totalBytes, 1)))
                        .tint(disk.isCriticallyLow ? Color.red : Color.accentColor)
                    Text("\(disk.usedBytes.byteString) used of \(disk.totalBytes.byteString)")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Divider()
            if model.growthAlerts.isEmpty {
                Label("Nothing grew much this week.", systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
            } else {
                Text("Growing fast").font(.headline)
                ForEach(model.growthAlerts) { alert in
                    Label(alert.message, systemImage: "arrow.up.right")
                }
            }
            if let last = model.lastWatchCheck {
                Text("Checked \(last.formatted(.relative(presentation: .named)))")
                    .font(.caption).foregroundStyle(.tertiary)
            }
            Divider()
            HStack {
                Button("Open Kipple") {
                    openWindow(id: WindowID.main)
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button(checking ? "Checking…" : "Check Now") {
                    checking = true
                    Task {
                        await model.watcher.checkNow()
                        checking = false
                    }
                }
                .disabled(checking)
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 320)
    }
}
