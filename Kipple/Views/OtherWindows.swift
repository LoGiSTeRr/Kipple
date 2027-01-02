import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers
import KippleCore

// MARK: - Removal log (safety rule 6)

struct RemovalLogView: View {
    @Environment(AppModel.self) private var model
    @State private var entries: [RemovalLogEntry] = []
    @State private var message: String?

    private var inTrash: [RemovalLogEntry] { entries.filter(\.canPutBack) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if entries.isEmpty {
                ContentUnavailableView {
                    Label("Nothing removed yet", systemImage: "clock.arrow.circlepath")
                } description: {
                    Text("Whatever Kipple moves to the Trash lands here, ready to Put Back.")
                }
            } else {
                header
                Divider()
                Table(entries) {
                    TableColumn("When") { e in
                        Text(e.date.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(Paper.muted)
                    }
                    .width(min: 120, ideal: 140)
                    TableColumn("What") { e in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(e.itemTitle).lineLimit(1)
                            Text(e.culpritName).font(.caption).foregroundStyle(Paper.muted)
                        }
                        .help(e.originalPath ?? "")
                    }
                    TableColumn("Size") { e in
                        Text(e.bytes > 0 ? e.bytes.byteString : "–").monospacedDigit()
                    }
                    .width(min: 70, ideal: 80)
                    TableColumn("Where it is now") { e in
                        // canPutBack looks at the disk: once per row.
                        let state = status(e)
                        let canPutBack = e.canPutBack
                        HStack {
                            Label(state.text, systemImage: state.symbol)
                                .foregroundStyle(state.color)
                            Spacer()
                            if e.isStrandedInTrash, let trashed = e.trashedPath {
                                Button("Show in Trash") {
                                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: trashed)])
                                }
                                .buttonStyle(LineButtonStyle(compact: true))
                                .help("Something new is at \(e.originalPath ?? "its old place"). Look at both before moving anything.")
                            }
                            if canPutBack {
                                Button("Put Back") { putBack(e) }
                                    .buttonStyle(LineButtonStyle(compact: true))
                                    .help("Move it back to \(e.originalPath ?? "where it was")")
                            }
                        }
                    }
                    .width(min: 200, ideal: 240)
                }
                .scrollContentBackground(.hidden)
            }
            if let message {
                Label(message, systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(Paper.muted)
                    .padding(10)
            }
        }
        .navigationTitle("Removal Log")
        // Reloads when a clean or a Put Back elsewhere changes the log while this window is open.
        .task(id: model.logRevision) { await reload() }
    }

    private var header: some View {
        HStack(spacing: 14) {
            SymbolTile(name: "trash.fill", size: 40, tint: Paper.accent)
            VStack(alignment: .leading, spacing: 2) {
                // Put back is not removed: those are counted on their own.
                let gone = entries.filter { !$0.restored }
                let back = entries.count - gone.count
                Text("\(gone.count) item\(gone.count == 1 ? "" : "s") removed, \(gone.reduce(Int64(0)) { $0 + $1.bytes }.byteString) in total"
                     + (back > 0 ? " · \(back) put back" : ""))
                    .font(.headline)
                Text(inTrash.isEmpty
                     ? "Nothing is waiting in the Trash."
                     : "\(inTrash.count) still in the Trash and can be put back with one click.")
                    .foregroundStyle(Paper.muted)
            }
            Spacer()
            if inTrash.count > 1 {
                Button("Put Back All \(inTrash.count)") { putBackAll() }
                    .buttonStyle(LineButtonStyle(compact: true))
                    .help("Moves everything still in the Trash back where it was")
            }
            Button("Export…") { export() }
                .help("Save the whole log as a spreadsheet (CSV)")
            Button {
                NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash"))
            } label: {
                Label("Open Trash", systemImage: "trash")
            }
        }
        .padding(16)
    }

    private func status(_ e: RemovalLogEntry) -> (text: String, symbol: String, color: Color) {
        if e.restored { return ("Put back", "arrow.uturn.backward.circle.fill", Paper.accent) }
        switch e.method {
        case .trash:
            if e.canPutBack { return ("In the Trash", "trash.fill", Paper.muted) }
            if e.isStrandedInTrash { return ("In the Trash; its old place is taken", "trash.fill", Paper.amber) }
            return ("Trash emptied", "checkmark.circle", Paper.muted)
        case .trashWithFinder: return ("Moved to the Trash by Finder", "trash.fill", Paper.muted)
        case .permanent: return ("Removed for good", "xmark.circle", Paper.amber)
        }
    }

    private func reload() async {
        entries = await model.removalLog.entries()
    }

    /// The log as CSV, for your own records or for support.
    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Kipple Removal Log.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        func cell(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        let rows = entries.map { e in
            [e.date.ISO8601Format(), e.culpritName, e.itemTitle, e.originalPath ?? "", String(e.bytes), status(e).text]
                .map(cell).joined(separator: ",")
        }
        let csv = (["When,What,Item,Original place,Bytes,Now"] + rows).joined(separator: "\n")
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            message = "Couldn't save it: \(error.localizedDescription)"
        }
    }

    private func putBackAll() {
        let entries = inTrash
        Task {
            var back: [String] = []
            var failed = 0
            for e in entries {
                do {
                    try await model.removalLog.putBack(e.id)
                    if let p = e.originalPath { back.append(p) }
                } catch { failed += 1 }
            }
            model.didPutBack(paths: back)
            message = failed == 0 ? (back.count == 1 ? "It's back where it was." : "All \(back.count) are back where they were.")
                                  : "\(back.count) \(back.count == 1 ? "is" : "are") back; \(failed) couldn't come back (see below)."
            await reload()
        }
    }

    private func putBack(_ e: RemovalLogEntry) {
        Task {
            do {
                try await model.removalLog.putBack(e.id)
                model.didPutBack(paths: [e.originalPath].compactMap { $0 })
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
    @Environment(TidyModel.self) private var tidy
    @Environment(UpdaterModel.self) private var updater
    @Environment(\.openWindow) private var openWindow
    @State private var confirmTidyReset = false
    @State private var loginItemTick = 0
    @State private var confirmingRemove = false
    @State private var copiedKey = false

    /// Sheets belong to the main window: bring it forward first, or the sheet opens behind Settings
    /// (or nowhere, if the main window was closed) and the button seems to do nothing.
    private func show(_ sheet: ActiveSheet) {
        openWindow(id: WindowID.main)
        NSApp.activate()
        model.sheet = sheet
    }

    var body: some View {
        @Bindable var model = model
        @Bindable var tidy = tidy
        @Bindable var updater = updater
        Form {
            Section {
                LabeledContent("Sorted files go to") {
                    Menu(tidy.settings?.destination.title ?? "Not chosen yet") {
                        Button("Folders in Documents") { tidy.setDestination(.documents) }
                        Button("Folders in the same place") { tidy.setDestination(.sameFolder) }
                        Button("Choose a Folder…") {
                            if let d = tidy.chooseCustomDestination() { tidy.setDestination(d) }
                        }
                    }
                    .fixedSize()
                }
                Toggle("Give files clearer names", isOn: $tidy.renameSetting)
                    .disabled(tidy.settings == nil)
                Toggle("Sort files into folders", isOn: $tidy.sortSetting)
                    .disabled(tidy.settings == nil)
                Text("Kipple reads files only on this Mac. Every rename and move can be undone in History.")
                    .font(.caption).foregroundStyle(Paper.muted)
                if tidy.settings != nil {
                    Button("Start Over with Tidy…") { confirmTidyReset = true }
                        .confirmationDialog("Start over with Tidy?", isPresented: $confirmTidyReset) {
                            Button("Start Over") { tidy.resetSettings() }
                        } message: {
                            Text("Kipple asks again where sorted files go, and the sidebar goes back to Downloads and Desktop. Files and History stay as they are.")
                        }
                }
            } header: {
                Text("Tidy")
            }

            Section {
                Toggle(isOn: $model.watcherEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Menu bar watcher")
                        Text("Shows free space in the menu bar and lets you know when something grows fast, like \"WhatsApp grew 14 GB this week\".")
                            .font(.caption).foregroundStyle(Paper.muted)
                    }
                }
                .disabled(!model.isPro)
                if !model.isPro {
                    HStack {
                        Label("Part of Kipple Pro", systemImage: "lock.fill").foregroundStyle(Paper.muted)
                        Spacer()
                        Button("Learn more…") { show(.license) }
                    }
                }
                // The watcher and Auto-tidy only run while Kipple is open: this keeps them going after a restart.
                Toggle(isOn: Binding(get: { LoginItem.isOn }, set: { LoginItem.set($0); loginItemTick += 1 })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Open Kipple at login")
                        Text("So the menu bar watcher and Auto-tidy keep working after you restart your Mac.")
                            .font(.caption).foregroundStyle(Paper.muted)
                    }
                }
                .id(loginItemTick)
            } header: {
                Text("Watcher")
            }

            if AIServices.isOffered { AISettingsSection(show: show) }

            Section {
                LabeledContent {
                    Label(model.fullDiskAccess ? "On" : "Off",
                          systemImage: model.fullDiskAccess ? "checkmark.circle.fill" : "minus.circle")
                        .foregroundStyle(model.fullDiskAccess ? Paper.accent : Paper.muted)
                } label: {
                    Text("Full Disk Access")
                }
                if !model.fullDiskAccess {
                    Button("Turn on Full Disk Access…") { show(.fullDiskAccess) }
                }
                Text(AIServices.isOffered
                    ? "Your files never leave this Mac. Kipple goes online only for its license, updates, messages you send Daniel, and AI analysis when you turn it on and press it (names, types, sizes and dates of big folders and some files in them, never what's inside a file). No analytics, no account."
                    : "Your files never leave this Mac. Kipple goes online only for its license, updates and messages you send Daniel. No analytics, no account.")
                    .font(.caption).foregroundStyle(Paper.muted)
            } header: {
                Text("Privacy")
            }

            Section {
                LabeledContent("Status") {
                    switch model.licenseState {
                    case .free: Text("Free")
                    case .pro(let licensee): Label("Pro · \(licensee)", systemImage: "checkmark.seal.fill").foregroundStyle(Paper.accent)
                    }
                }
                if model.isPro {
                    // The key lives in this Mac's Keychain: no need to dig out the email for a new Mac.
                    Button(copiedKey ? "Copied" : "Copy License Key") {
                        Task {
                            guard let key = await model.rememberedKey() else { return }
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(key, forType: .string)
                            copiedKey = true
                            try? await Task.sleep(for: .seconds(2))
                            copiedKey = false
                        }
                    }
                    Button("Remove License from This Mac…") { confirmingRemove = true }
                        .confirmationDialog("Remove the license from this Mac?", isPresented: $confirmingRemove) {
                            Button("Remove License", role: .destructive) { Task { await model.deactivateLicense() } }
                        } message: {
                            Text("Pro turns off here, and the key is free to use on another Mac. Copy the key first (Copy License Key) if you don't have the email.")
                        }
                } else {
                    Button("Get Kipple Pro…") { show(.license) }
                    if model.licenseNote != nil {
                        // A key that was refunded or refused: let it go, so the warning stops.
                        Button("Forget This Key") { Task { await model.forgetLicense() } }
                    }
                }
                if let note = model.licenseNote {
                    Label(note, systemImage: "exclamationmark.circle.fill")
                        .font(.caption).foregroundStyle(Paper.amber)
                }
            } header: {
                Text("License")
            }

            Section {
                if updater.isAvailable {
                    Toggle("Check for updates automatically", isOn: $updater.automaticallyChecks)
                    Toggle(isOn: $updater.automaticallyInstalls) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Install updates by themselves")
                            Text("Downloads in the background and installs the next time you quit Kipple. Your license, settings and History stay.")
                                .font(.caption).foregroundStyle(Paper.muted)
                        }
                    }
                    .disabled(!updater.automaticallyChecks)
                    Button("Check Now") { updater.checkForUpdates() }
                } else {
                    Text("Updates aren't set up in this build.").foregroundStyle(Paper.muted)
                }
                LabeledContent("Known space hogs") {
                    Text("version \(String(model.catalog.catalogVersion)) · updated with Kipple")
                        .foregroundStyle(Paper.muted)
                }
                if !model.hiddenCulprits.isEmpty {
                    LabeledContent("Hidden by you") {
                        Button("Show \(model.hiddenCulprits.count) Again") { model.unhideAll() }
                    }
                }
            } header: {
                Text("Updates")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Paper.background)
        .tint(Paper.accent)
        // Never taller than the screen: at "Larger Text" a 13-inch Mac has about 616 points; the form scrolls.
        .frame(width: 540, height: min(680, (NSScreen.main?.visibleFrame.height ?? 800) - 40))
    }
}

// MARK: - Menu bar (Pro)

struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(UpdaterModel.self) private var updater
    @Environment(\.openWindow) private var openWindow
    @State private var checking = false

    var body: some View {
        menu.onAppear { model.refreshDisk() }
    }

    @ViewBuilder private var menu: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(model.isPro ? "Kipple Pro" : "Kipple", systemImage: "internaldrive.fill").font(.headline)
                Spacer()
                if let last = model.lastWatchCheck {
                    Text("checked \(last.formatted(.relative(presentation: .named)))")
                        .font(.caption).foregroundStyle(Paper.muted)
                }
            }

            if let disk = model.disk {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(disk.availableBytes.byteString) free")
                        .font(.serif(30))
                        .foregroundStyle(disk.fillColor)
                    ShareBar(fraction: Double(disk.usedBytes) / Double(max(disk.totalBytes, 1)),
                             color: disk.fillColor, height: 7)
                    Text("\(disk.usedBytes.byteString) used of \(disk.totalBytes.byteString)")
                        .font(.caption).foregroundStyle(Paper.muted)
                }
            }

            // A new version: one click, and the card in the window shows the rest.
            if let offer = updater.offer {
                Button {
                    openWindow(id: WindowID.main)
                    NSApp.activate()
                    updater.update()
                } label: {
                    Label("Kipple \(offer.version) is ready. Update", systemImage: "arrow.down.circle.fill")
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Paper.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Paper.accent)
            }

            // A reply from Daniel waiting: one click to read it.
            if model.support.unread > 0 {
                Button {
                    openWindow(id: WindowID.main)
                    NSApp.activate()
                    model.sidebarSelection = .support
                } label: {
                    Label("Daniel replied. Read it", systemImage: "bubble.left.fill")
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Paper.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Paper.accent)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("This week").font(.subheadline.weight(.semibold)).foregroundStyle(Paper.muted)
                if model.growthAlerts.isEmpty {
                    Label(model.lastWatchCheck == nil
                          ? "Kipple looks every few hours. Anything growing fast shows up here."
                          : "Nothing grew fast lately.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Paper.accent)
                } else {
                    ForEach(model.growthAlerts) { alert in
                        Button {
                            openWindow(id: WindowID.main)
                            NSApp.activate()
                            model.openCulprit(alert.culpritID)
                        } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.up.right.circle.fill")
                                .foregroundStyle(Paper.amber)
                                .font(.title3)
                            Text(alert.message).foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Paper.amber.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Show what's inside")
                    }
                }
            }

            Divider()
            HStack {
                Button {
                    openWindow(id: WindowID.main)
                    NSApp.activate()
                } label: {
                    Text("Open Kipple")
                }
                .buttonStyle(InkButtonStyle())
                Button(checking ? "Checking…" : "Check Now") {
                    checking = true
                    Task {
                        await model.watcher.checkNow()
                        checking = false
                    }
                }
                .buttonStyle(LineButtonStyle())
                .disabled(checking)
                Spacer()
                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Paper.muted)
                .help("Quit Kipple")
                .accessibilityLabel("Quit Kipple")
            }
        }
        .padding(16)
        .frame(width: 320)
        .background(Paper.background)
        .tint(Paper.accent)
    }
}

/// Settings › Open Kipple at login (the system's own login items list).
enum LoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            // macOS may ask the user to approve it in System Settings › General › Login Items.
            if on { SMAppService.openSystemSettingsLoginItems() }
        }
    }
}
