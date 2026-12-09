import SwiftUI
import KippleCore

// MARK: - Detail

struct CulpritDetailView: View {
    let result: CulpritResult
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Set<String> = []

    private var culprit: Culprit { result.culprit }
    private var selectable: Bool { culprit.risk == .review && culprit.fix != .guide }
    private var selectedItems: [ScanItem] { result.items.filter { selection.contains($0.id) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(culprit.explanation)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)

                    if let note = result.note {
                        Label(note, systemImage: "info.circle").foregroundStyle(.secondary)
                    }
                    if result.status == .unreadable {
                        Label("macOS keeps this private, so no app can measure it.", systemImage: "lock")
                            .foregroundStyle(.secondary)
                    }
                    if culprit.needsAdmin, let reason = culprit.adminReason, culprit.fix != .guide {
                        Label(reason, systemImage: "key").foregroundStyle(.secondary)
                    }

                    if !culprit.guideSteps.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(culprit.fix == .guide ? "How to fix it" : "The other way: do it yourself")
                                .font(.headline)
                            NumberedSteps(steps: culprit.guideSteps)
                        }
                    }

                    if !result.items.isEmpty {
                        itemsList
                    }
                }
                .padding(20)
            }
            Divider()
            footer.padding(16)
        }
        .frame(width: 620, height: 640)
        .onAppear {
            selection = Set(result.items.filter(\.isSuggested).map(\.id))
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            SymbolIcon(name: culprit.symbol, size: 48, tint: culprit.risk.color)
            VStack(alignment: .leading, spacing: 4) {
                Text(culprit.name).font(.title2.weight(.semibold))
                RiskBadge(risk: culprit.risk)
            }
            Spacer()
            if result.status == .found {
                VStack(alignment: .trailing) {
                    SizeText(result: result).font(.title2)
                    if result.placeholderBytes > 0 {
                        Text("+ \(result.placeholderBytes.byteString) only in the cloud")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var itemsList: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(selectable ? "Pick what to remove" : "What's inside").font(.headline)
                Spacer()
                if selectable {
                    Button(selection.count == result.items.count ? "Select none" : "Select all") {
                        selection = selection.count == result.items.count ? [] : Set(result.items.map(\.id))
                    }
                    .buttonStyle(.link)
                }
            }
            LazyVStack(spacing: 0) {
                ForEach(result.items) { item in
                    ItemRow(item: item, symbol: culprit.symbol, sizeKnown: result.sizeIsKnown,
                            selectable: selectable, isSelected: selection.contains(item.id)) {
                        if selection.contains(item.id) { selection.remove(item.id) } else { selection.insert(item.id) }
                    }
                    Divider()
                }
            }
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    @ViewBuilder private var footer: some View {
        HStack {
            if let url = result.items.first?.url, culprit.fix != .guide || result.status == .found {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
            Spacer()
            Button("Close") { dismiss() }
                .keyboardShortcut(.cancelAction)
            if culprit.fix != .guide && result.status == .found {
                let items = selectable ? selectedItems : result.items
                Button {
                    model.requestFix(result, items: items)
                } label: {
                    let bytes = items.reduce(Int64(0)) { $0 + $1.bytes }
                    let title = culprit.fix == .trash ? "Move to Trash" : "Fix"
                    if model.isPro {
                        Text(result.sizeIsKnown ? "\(title) (\(bytes.byteString))" : title)
                    } else {
                        Label("\(title)…", systemImage: "lock.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(items.isEmpty)
            }
        }
    }
}

struct ItemRow: View {
    let item: ScanItem
    let symbol: String
    let sizeKnown: Bool
    let selectable: Bool
    let isSelected: Bool
    let toggle: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 10) {
            if selectable {
                Button(action: toggle) {
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                        .font(.title3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isSelected ? "Selected" : "Not selected")
            }
            ItemIcon(item: item, fallbackSymbol: symbol)
            VStack(alignment: .leading, spacing: 1) {
                Text(model.identity.displayName(for: item)).lineLimit(1).truncationMode(.middle)
                if let subtitle = item.subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                } else if model.identity.identity(for: item.bundleID) != nil {
                    Text(item.title).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
                }
            }
            Spacer()
            if sizeKnown {
                Text(item.bytes.byteString).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture { if selectable { toggle() } }
        .help(item.url?.path ?? item.title)
    }
}

// MARK: - Confirmation (safety rule 2: list every item and its size)

struct FixConfirmationView: View {
    let plans: [FixPlan]
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var allItems: [ScanItem] { plans.flatMap(\.items) }
    private var total: Int64 { plans.reduce(0) { $0 + $1.totalBytes } }
    private var isPermanent: Bool { plans.contains(where: \.isPermanent) }
    private var needsAdmin: Bool { plans.contains { $0.culprit.needsAdmin } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: isPermanent ? "exclamationmark.triangle" : "trash")
                    .font(.largeTitle)
                    .foregroundStyle(isPermanent ? Color.orange : Color.accentColor)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title2.weight(.semibold))
                    Text(subtitle).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }

            ForEach(plans) { plan in
                if let text = plan.culprit.confirmation {
                    Label(text, systemImage: "info.circle")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if needsAdmin {
                ForEach(plans.filter { $0.culprit.needsAdmin }) { plan in
                    Label(plan.culprit.adminReason ?? "macOS will ask for your password.", systemImage: "key")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            List {
                ForEach(plans) { plan in
                    Section(plan.culprit.name) {
                        ForEach(plan.items) { item in
                            HStack {
                                Text(model.identity.displayName(for: item)).lineLimit(1).truncationMode(.middle)
                                Spacer()
                                if plan.culprit.detector != .timeMachineSnapshots {
                                    Text(item.bytes.byteString).monospacedDigit().foregroundStyle(.secondary)
                                }
                            }
                            .help(item.url?.path ?? item.title)
                        }
                    }
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            .frame(minHeight: 180)

            HStack {
                if total > 0 {
                    Text("Total: \(total.byteString)").font(.headline)
                }
                Spacer()
                if model.isFixing { ProgressView().controlSize(.small) }
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(model.isFixing)
                Button(actionTitle, role: isPermanent ? .destructive : nil) {
                    Task { await model.perform(plans) }
                }
                .buttonStyle(.borderedProminent)
                .tint(isPermanent ? Color.orange : Color.accentColor)
                .keyboardShortcut(.defaultAction)
                .disabled(model.isFixing)
            }
        }
        .padding(24)
        .frame(width: 560, height: 560)
    }

    private var title: String {
        if isPermanent {
            if plans.count == 1, plans[0].culprit.action == .emptyTrash { return "Empty the Trash?" }
            return "Remove \(allItems.count) item\(allItems.count == 1 ? "" : "s") for good?"
        }
        return "Move \(allItems.count) item\(allItems.count == 1 ? "" : "s") to the Trash?"
    }

    private var subtitle: String {
        if isPermanent { return "This can't be undone. Here's exactly what will happen:" }
        return "You can put anything back from the Trash until you empty it. Quit the apps involved first."
    }

    private var actionTitle: String {
        if !isPermanent { return "Move to Trash" }
        if plans.count == 1, plans[0].culprit.action == .emptyTrash { return "Empty Trash" }
        return "Remove"
    }
}

// MARK: - Result

struct FixResultView: View {
    let summary: FixSummary
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: summary.failures.isEmpty ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(summary.failures.isEmpty ? Color.green : Color.orange)
                VStack(alignment: .leading, spacing: 4) {
                    Text(headline).font(.title2.weight(.semibold))
                    if summary.movedToTrash {
                        Text("The space comes back when the Trash is emptied. Changed your mind? Open the Trash and choose Put Back, or use the Removal Log.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if !summary.failures.isEmpty {
                Text("Some things weren't removed:").font(.headline)
                List(summary.failures) { failure in
                    VStack(alignment: .leading) {
                        Text(model.identity.displayName(for: failure.item))
                        Text(failure.reason).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .listStyle(.bordered)
                .frame(minHeight: 100, maxHeight: 200)
            }

            HStack {
                Button("Removal Log") { openWindow(id: WindowID.log) }
                Spacer()
                if summary.movedToTrash, let plan = model.emptyTrashPlan {
                    Button("Empty Trash…") { model.sheet = .confirm([plan]) }
                }
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 520)
    }

    private var headline: String {
        let count = summary.succeededCount
        if count == 0 { return "Nothing was removed" }
        if summary.movedToTrash {
            return "Moved \(count) item\(count == 1 ? "" : "s") (\(summary.bytes.byteString)) to the Trash"
        }
        return summary.bytes > 0 ? "Removed \(count) item\(count == 1 ? "" : "s") (\(summary.bytes.byteString))" : "Done"
    }
}

// MARK: - Full Disk Access (safety rule 5: explain before the system prompt)

struct FullDiskAccessView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                SymbolIcon(name: "lock.shield", size: 52, tint: .blue)
                Text("Let Kipple look in a few more places").font(.title2.weight(.semibold))
            }
            point("Why", "Some of the biggest space hogs, like iPhone backups, Mail and WhatsApp attachments, and the Trash, are in folders macOS keeps private. To measure them, Kipple needs Full Disk Access.")
            point("What Kipple reads", "Only names and sizes of files in the places listed in this app. It never opens your photos, messages, emails or documents.")
            point("Nothing leaves your Mac", "Kipple has no account and sends nothing anywhere. Everything stays on this Mac.")
            point("Without it", "Kipple still works. You'll see app caches, Xcode files, old installers and more, just not the private folders.")

            VStack(alignment: .leading, spacing: 8) {
                Text("How to turn it on").font(.headline)
                NumberedSteps(steps: [
                    "Click Open System Settings below.",
                    "Find Kipple in the list and turn it on. If it isn't there, click +, and pick Kipple from your Applications folder.",
                    "Come back here. Kipple looks again by itself.",
                ])
            }

            HStack {
                Spacer()
                Button("Not now") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Open System Settings") { model.openFullDiskAccessSettings() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 540)
    }

    private func point(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline)
            Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - License

struct LicenseView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var key = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                SymbolIcon(name: "sparkles", size: 52, tint: .purple)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kipple Pro").font(.title2.weight(.semibold))
                    Text("$24, once. No subscription, no account.").foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Label("Fix everything Kipple finds, in one click", systemImage: "wand.and.stars")
                Label("Emergency mode when your Mac is nearly full", systemImage: "exclamationmark.triangle")
                Label("Menu bar watcher with weekly growth alerts", systemImage: "menubar.rectangle")
                Label("Looking and explanations stay free forever", systemImage: "magnifyingglass")
            }

            if let url = model.purchaseURL {
                Button("Buy Kipple Pro") { openURL(url) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }

            Divider()
            Text("Already bought it? Enter your license key:").font(.headline)
            HStack {
                TextField("KIPPLE-XXXX-XXXX-XXXX-XXXX", text: $key)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .onSubmit(activate)
                Button("Activate", action: activate)
                    .disabled(key.isEmpty || busy)
            }
            if let error {
                Text(error).foregroundStyle(.red).font(.callout)
            }
            HStack {
                Spacer()
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(28)
        .frame(width: 500)
    }

    private func activate() {
        busy = true
        error = nil
        Task {
            do {
                try await model.activate(key: key)
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
            busy = false
        }
    }
}
