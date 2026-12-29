import SwiftUI
import KippleCore

// MARK: - Detail

struct CulpritDetailView: View {
    let result: CulpritResult
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Set<String> = []
    /// Opened by dragging a pebble onto the bin: what was in it is ticked.
    @State private var dragged = false

    private var culprit: Culprit { result.culprit }
    /// Found by AI analysis (or AI analysis: keep): the AI's words per folder, grouped, and a footnote.
    private var isAI: Bool { AppModel.isAI(culprit) }
    private var selectable: Bool { culprit.risk == .review && culprit.fix != .guide }
    private var chosenItems: [ScanItem] { selectable ? result.items.filter { selection.contains($0.id) } : result.items }
    private var chosenBytes: Int64 { chosenItems.reduce(0) { $0 + $1.bytes } }
    private var largestItem: Int64 { result.items.map(\.bytes).max() ?? 1 }
    /// What "Select all" ticks: a folder with a note to read first is left for a tick of its own.
    /// So is a folder AI is only fairly sure about.
    private var tickable: Set<String> {
        Set(result.items.filter { $0.caution == nil && (!isAI || model.aiInfo(for: $0)?.verdict?.confidence == .high) }.map(\.id))
    }
    /// A pebble dragged onto the bin was picked by hand: only a note to read first keeps it unticked.
    private var draggable: Set<String> { Set(result.items.filter { $0.caution == nil }.map(\.id)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 24)
                .padding(.top, 22)
                .padding(.bottom, 18)
            Divider()
            ScrollViewReader { proxy in
                ScrollView { content }
                    .onAppear { showClickedFolder(proxy) }
            }
            Divider()
            footer
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
        }
        .frame(width: 660, height: min(680, SheetScroller<EmptyView>.limit)) // never taller than the window: the footer must stay clickable
        .background(Paper.background)
        .onAppear {
            // Dragged from the jar: exactly what was in that pebble. Otherwise what Kipple suggests.
            if let chosen = model.takeDetailPreselection() {
                selection = draggable.intersection(chosen)
                dragged = !selection.isEmpty
            } else {
                selection = Set(result.items.filter(\.isSuggested).map(\.id))
            }
        }
    }

    /// Opened from a folder's row: starts at that folder's card, not at the top of the list.
    private func showClickedFolder(_ proxy: ScrollViewProxy) {
        guard isAI, let folders = model.takeDetailFocus() else { return }
        let groups = AIItemGroup.groups(result.items) { model.aiInfo(for: $0) }
        let clicked = groups.first { group in
            group.items.contains { item in item.url.map { folders.contains(AppModel.normalizedPath($0)) } ?? false }
        }
        guard let clicked, clicked.id != groups.first?.id else { return }
        Task { @MainActor in proxy.scrollTo(clicked.id, anchor: .top) }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            // One line, the facts as chips, and the long version only if you ask for it.
            VStack(alignment: .leading, spacing: 12) {
                Text(inline: culprit.summary.isEmpty ? culprit.explanation : culprit.summary)
                    .font(.title3)
                    .foregroundStyle(Paper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !facts.isEmpty { FactRow(facts: facts) }
                if !culprit.summary.isEmpty && !culprit.explanation.isEmpty {
                    WhyToggle(label: "More about it", text: culprit.explanation)
                }
            }

            notes

            if !isAI { steps }

            if !result.items.isEmpty {
                if isAI { aiItemsList } else { itemsList }
            }

            // AI analysis: what it says about each folder comes first.
            if isAI {
                steps
                AIFootnote()
            }
        }
        .padding(24)
    }

    @ViewBuilder private var steps: some View {
        if !culprit.doItYourselfSteps.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(culprit.fix != .guide ? "Prefer to do it yourself?" : isAI ? "If you want to look closer" : "How to free this space")
                    .font(.headline)
                NumberedSteps(steps: culprit.doItYourselfSteps)
            }
            .card(padding: 16, radius: 12)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            SymbolTile(name: culprit.symbol, size: 56, tint: culprit.category.color)
            VStack(alignment: .leading, spacing: 6) {
                Text(culprit.name).font(.serif(24)).foregroundStyle(Paper.ink)
                HStack(spacing: 8) {
                    if isAI && culprit.risk == .guideOnly {
                        // Not "Use Apple's tools": the AI says these are worth keeping, or isn't sure.
                        Label("Keep", systemImage: "hand.raised.fill")
                            .labelStyle(.titleAndIcon)
                            .font(.caption.weight(.semibold))
                            .imageScale(.small)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .foregroundStyle(Paper.guide)
                            .background(Paper.guide.opacity(0.13), in: Capsule())
                            .fixedSize()
                    } else {
                        RiskBadge(risk: culprit.risk, ownTool: culprit.hasOwnTool)
                    }
                    if isAI {
                        // The title already says "AI analysis": the date says more than the category would.
                        if let analyzed = model.aiAnalyzedAt {
                            // Right after an analysis, what it cost too: "Analyzed 23 December · Used 1 credit · 286 left".
                            Text("Analyzed \(analyzed.formatted(.dateTime.day().month(.wide)))"
                                 + (model.aiLastRun.map { " · \($0.line)" } ?? ""))
                                .font(.caption).foregroundStyle(Paper.muted)
                        }
                    } else {
                        Text(culprit.category.displayName).font(.caption).foregroundStyle(Paper.muted)
                    }
                }
            }
            Spacer()
            if result.status == .found {
                VStack(alignment: .trailing, spacing: 2) {
                    SizeText(result: result, font: .serif(28))
                    if result.placeholderBytes > 0 {
                        Text("+ \(result.placeholderBytes.byteString) only in the cloud")
                            .font(.caption).foregroundStyle(Paper.muted)
                    }
                }
            }
        }
    }

    @ViewBuilder private var notes: some View {
        if let note = result.note {
            InfoRow(symbol: "info.circle.fill", tint: Paper.accent, text: note)
        }
        if result.status == .unreadable {
            InfoRow(symbol: "lock.fill", tint: Paper.muted, text: "macOS keeps this private, so no app can measure it. The steps below still work.")
        }
        if culprit.needsAdmin, let reason = culprit.adminReason, culprit.fix != .guide {
            InfoRow(symbol: "key.fill", tint: Paper.amber, text: reason)
        }
    }

    /// What matters about this, at a glance.
    private var facts: [Fact] {
        if isAI {
            if culprit.risk == .review {
                return [Fact("hand.point.up.left.fill", "You pick what goes", tint: Paper.amber),
                        dragged ? Fact("checkmark.circle", "Ticked: what you dragged", tint: Paper.amber)
                            : Fact("circle", "Nothing is ticked for you", tint: Paper.amber),
                        Fact("trash.fill", "Goes to the Trash first"),
                        Fact("arrow.uturn.backward", "Put Back any time")]
            }
            return [Fact("hand.raised.fill", "Kipple doesn't touch these", tint: Paper.guide),
                    Fact("sparkles", "Explained by AI", tint: Paper.guide)]
        }
        var out: [Fact] = []
        if culprit.risk == .review && culprit.fix != .guide { out.append(Fact("hand.point.up.left.fill", "You pick what goes", tint: Paper.amber)) }
        if culprit.fix == .trash && culprit.risk != .guideOnly {
            out.append(Fact("trash.fill", "Goes to the Trash first"))
            out.append(Fact("arrow.uturn.backward", "Put Back any time"))
        }
        if culprit.risk == .safe && culprit.category == .caches { out.append(Fact("arrow.triangle.2.circlepath", "Rebuilt when needed")) }
        if culprit.fix == .guide {
            out.append(Fact("hand.raised.fill", "Kipple doesn't touch it", tint: Paper.guide))
            out.append(Fact("wrench.and.screwdriver.fill", culprit.hasOwnTool ? "Its own tool does it" : "Apple's own tool does it", tint: Paper.guide))
        }
        if culprit.needsAdmin && culprit.fix != .guide { out.append(Fact("key.fill", "Asks for your password", tint: Paper.amber)) }
        if result.placeholderBytes > 0 { out.append(Fact("icloud", "Some of it only in iCloud", tint: Paper.muted)) }
        return out
    }

    private var itemsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            itemsHeader
            LazyVStack(spacing: 0) {
                ForEach(result.items) { item in
                    ItemRow(item: item, symbol: culprit.symbol, tint: culprit.category.color,
                            sizeKnown: result.sizeIsKnown, fraction: Double(item.bytes) / Double(max(largestItem, 1)),
                            selectable: selectable, isSelected: selection.contains(item.id)) {
                        if selection.contains(item.id) { selection.remove(item.id) } else { selection.insert(item.id) }
                    }
                    if item.id != result.items.last?.id { Divider().padding(.leading, selectable ? 74 : 48) }
                }
            }
            .card(padding: 0, radius: 12)
        }
    }

    /// AI analysis: one card per analysed folder or group, its explanation once at the top, nothing ticked.
    private var aiItemsList: some View {
        let groups = AIItemGroup.groups(result.items) { model.aiInfo(for: $0) }
        return VStack(alignment: .leading, spacing: 10) {
            itemsHeader
            VStack(spacing: 12) {
                ForEach(groups) { group in
                    aiGroupCard(group)
                }
            }
        }
    }

    @ViewBuilder private func aiGroupCard(_ group: AIItemGroup) -> some View {
        if group.items.count == 1, let item = group.items.first {
            ItemRow(item: item, symbol: culprit.symbol, tint: culprit.category.color,
                    sizeKnown: result.sizeIsKnown, fraction: Double(item.bytes) / Double(max(largestItem, 1)),
                    selectable: selectable, isSelected: selection.contains(item.id),
                    toggle: { toggle(item.id) },
                    explanation: group.explanation, verdict: group.info?.verdict,
                    showsSubtitle: group.info?.verdict == nil, isKept: group.isKept,
                    place: item.url.map(FolderPath.display), showsFinderLink: true)
                .card(padding: 0, radius: 12)
        } else {
            let ids = group.tickable
            let shared = group.sharedCaution
            let ticked = ids.filter { selection.contains($0) }.count
            VStack(spacing: 0) {
                AIGroupHeader(group: group, selectable: selectable && !ids.isEmpty,
                              ticked: ticked == 0 ? .nothing : ticked == ids.count ? .all : .part) {
                    if ticked == ids.count { selection.subtract(ids) } else { selection.formUnion(ids) }
                }
                let largest = group.items.map(\.bytes).max() ?? 1
                LazyVStack(spacing: 0) {
                    ForEach(group.items) { item in
                        Divider().padding(.leading, selectable ? 74 : 48)
                        ItemRow(item: item, symbol: culprit.symbol, tint: culprit.category.color,
                                sizeKnown: result.sizeIsKnown, fraction: Double(item.bytes) / Double(max(largest, 1)),
                                selectable: selectable, isSelected: selection.contains(item.id),
                                toggle: { toggle(item.id) },
                                title: item.url?.lastPathComponent, showsSubtitle: false,
                                showsCaution: item.caution != shared)
                    }
                }
            }
            .card(padding: 0, radius: 12)
        }
    }

    private func toggle(_ id: String) {
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
    }

    private var itemsHeader: some View {
            HStack(alignment: .firstTextBaseline) {
                Text(selectable ? "Pick what to remove" : "What's inside").font(.headline)
                Text("\(result.items.count)").font(.caption.weight(.semibold)).foregroundStyle(Paper.muted)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Paper.ink.opacity(0.07), in: Capsule())
                Spacer()
                if selectable, result.items.contains(where: \.isSuggested), result.items.contains(where: { !$0.isSuggested }) {
                    Button("Select suggested") { selection = Set(result.items.filter(\.isSuggested).map(\.id)) }
                        .buttonStyle(.plain).foregroundStyle(Paper.accent)
                }
                if selectable, !tickable.isEmpty {
                    let all = selection.isSuperset(of: tickable)
                    Button(all ? "Select none" : "Select all") {
                        selection = all ? [] : selection.union(tickable)
                    }
                    .buttonStyle(.plain).foregroundStyle(Paper.accent)
                    .help(tickable.count == result.items.count ? "" : isAI ? "Folders with a note, or that AI is only fairly sure about, need a tick of their own"
                          : "Folders with a note to read first need a tick of their own")
                }
            }
    }

    @ViewBuilder private var footer: some View {
        HStack(spacing: 10) {
            // AI analysis: every folder has its own Show in Finder.
            if !isAI, let url = result.items.first?.url, result.status == .found, culprit.detector != .timeMachineSnapshots {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } label: {
                    Label("Show in Finder", systemImage: "folder")
                }
                .buttonStyle(.plain)
                .foregroundStyle(Paper.accent)
            }
            if !isAI {   // AI answers aren't catalog suggestions: the next analysis replaces them
                Menu {
                    Button("Don't Suggest This Again") { model.hide(culprit.id) }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("More")
                .accessibilityLabel("More")
            }
            Spacer()
            Button("Close") { dismiss() }
                .buttonStyle(LineButtonStyle())
                .keyboardShortcut(.cancelAction)
            if culprit.fix != .guide && result.status == .found {
                Button {
                    model.requestFix(result, items: chosenItems)
                } label: {
                    HStack(spacing: 6) {
                        if !model.isPro { Image(systemName: "lock.fill") }
                        Text(primaryTitle)
                    }
                    .padding(.horizontal, 4)
                }
                .buttonStyle(InkButtonStyle())
                .keyboardShortcut(.defaultAction)
                .disabled(chosenItems.isEmpty)
            }
        }
    }

    private var primaryTitle: String {
        // How much goes is only known afterwards: never the size of the whole thing.
        if culprit.action?.cleansInside == true { return "Clean Up…" }
        let verb = culprit.fix == .trash ? "Move to Trash" : "Remove"
        if selectable && chosenItems.isEmpty { return "Pick something first" }
        guard result.sizeIsKnown, chosenBytes > 0 else { return verb + "…" }
        return "\(verb) · \(chosenBytes.byteString)"
    }
}

struct InfoRow: View {
    let symbol: String
    let tint: Color
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(inline: text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct ItemRow: View {
    let item: ScanItem
    let symbol: String
    let tint: Color
    let sizeKnown: Bool
    let fraction: Double
    let selectable: Bool
    let isSelected: Bool
    let toggle: () -> Void
    /// AI analysis: what the AI said this folder is, and its verdict, under the name.
    var explanation: String? = nil
    var verdict: AIVerdict? = nil
    /// AI analysis: the folder's own name instead of the item's title (inside a group that already says what it
    /// is), and no subtitle (the badge or the group says it).
    var title: String? = nil
    var showsSubtitle = true
    /// AI analysis: Kipple keeps it whatever the AI says, where it is, and a way to look at it.
    var isKept = false
    var place: String? = nil
    var showsCaution = true
    var showsFinderLink = false
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: explanation == nil ? .center : .top, spacing: 12) {
            if selectable {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Paper.accent : Paper.muted.opacity(0.6))
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
            }
            ItemIcon(item: item, fallbackSymbol: symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title ?? model.identity.displayName(for: item)).lineLimit(1).truncationMode(.middle)
                    if let verdict { VerdictBadge(verdict: verdict, kept: isKept) }
                }
                // What tells two backups or two installers apart: what the scan says, and when it last changed.
                let details = [place, showsSubtitle ? item.subtitle : nil,
                               item.modified.map { "changed \($0.formatted(date: .abbreviated, time: .omitted))" }]
                    .compactMap { $0 }.filter { !$0.isEmpty }
                if !details.isEmpty {
                    Text(verbatim: details.joined(separator: " · ")).font(.caption).foregroundStyle(Paper.muted)
                        .lineLimit(1).truncationMode(.middle)
                }
                if let explanation, !explanation.isEmpty {
                    Text(verbatim: explanation)
                        .font(.callout)
                        .foregroundStyle(Paper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 3)
                }
                // The item's explanation already ends with the advice (AIFindings puts it there); said once.
                if let advice = verdict?.advice, !isKept, !advice.isEmpty, !(explanation ?? "").contains(advice) {
                    Text(verbatim: advice)
                        .font(.callout)
                        .foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if showsCaution, let caution = item.caution { CautionLine(text: caution) }
                if showsFinderLink, let url = item.url { FinderLink(urls: [url]) }
            }
            Spacer(minLength: 12)
            if sizeKnown {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(item.bytes.byteString).font(.callout.monospacedDigit()).foregroundStyle(Paper.muted)
                    ShareBar(fraction: fraction, color: tint, height: 3).frame(width: 70)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .hoverHighlight()
        .onTapGesture { if selectable { toggle() } }
        .help(item.url?.path ?? item.title)
        .contextMenu {
            if let url = item.url {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                Button("Copy Path") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(url.path, forType: .string)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(traits)
        .accessibilityValue(selectable ? (isSelected ? "Selected" : "Not selected") : "")
        .accessibilityAction { if selectable { toggle() } }
        // Tab reaches it, Space or Return ticks it (with Keyboard navigation on in System Settings).
        .focusable(selectable, interactions: .activate)
        .onKeyPress(keys: [.space, .return]) { _ in
            guard selectable else { return .ignored }
            toggle()
            return .handled
        }
    }

    private var traits: AccessibilityTraits {
        guard selectable else { return [] }
        return isSelected ? [.isButton, .isSelected] : [.isButton]
    }
}

// MARK: - Confirmation (safety rule 2: every top-level item and its size)

struct FixConfirmationView: View {
    let plans: [FixPlan]
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var allItems: [ScanItem] { plans.flatMap(\.items) }
    private var total: Int64 { plans.filter { !$0.cleansInside }.reduce(0) { $0 + $1.totalBytes } }
    /// Only Docker's own cleanup: nothing on the list goes as a whole.
    private var cleansInside: Bool { plans.allSatisfy(\.cleansInside) }
    private var isPermanent: Bool { plans.contains(where: \.isPermanent) }
    private var isEmptyTrash: Bool { plans.count == 1 && plans[0].culprit.action == .emptyTrash }
    /// Before emptying: the newest things in the Trash, by name, so nobody deletes for good what they didn't mean to.
    @State private var trashNames: [String] = []
    @State private var trashCount = 0
    /// The window is as tall as its list needs, up to 620 (or what the main window has room for): then the list
    /// scrolls. Measured, because a scroll view takes whatever height it gets: one item once left half the window empty.
    @State private var aboveHeight: CGFloat = 0
    @State private var listHeight: CGFloat = 0
    private static let footerHeight: CGFloat = 44
    private static let padding: CGFloat = 26
    private static let spacing: CGFloat = 18
    private var windowLimit: CGFloat { min(620, SheetScroller<EmptyView>.limit) }
    private var listRoom: CGFloat {
        guard aboveHeight > 0, listHeight > 0 else { return 160 }
        return min(listHeight, max(90, windowLimit - chromeHeight))
    }
    /// Everything around the list.
    private var chromeHeight: CGFloat { aboveHeight + Self.footerHeight + 2 * Self.padding + 2 * Self.spacing }

    /// The Trash's top-level items, newest first (names only; nothing is opened).
    nonisolated static func trashContents() -> (names: [String], count: Int) {
        let trash = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
        let urls = (try? FileManager.default.contentsOfDirectory(at: trash, includingPropertiesForKeys: [.addedToDirectoryDateKey],
                                                                 options: [.skipsHiddenFiles])) ?? []
        let dated = urls.map { url in
            (url.lastPathComponent, (try? url.resourceValues(forKeys: [.addedToDirectoryDateKey]))?.addedToDirectoryDate ?? .distantPast)
        }
        return (dated.sorted { $0.1 > $1.1 }.prefix(6).map { $0.0 }, urls.count)
    }

    /// What these hold, in words: they can be someone's photos and messages, not app leftovers.
    static let personal: [String: String] = [
        "trash": "The Trash may hold photos, mail or documents you put there. Look in it first if you're not sure.",
        "ios-backups": "A backup holds that iPhone or iPad's photos and messages. Keep the newest one unless the device backs up to iCloud.",
        "whatsapp-media": "These are photos and videos from your WhatsApp chats. The chats stay. Not everything can be downloaded again, so check your phone for what you want to keep.",
        "mail-downloads": "These are copies of attachments you opened from Mail. The originals stay in Mail, but a form you filled in and saved may exist only here. Look first.",
        "tm-snapshots": "They hold your files as they were over the last day. Want something back that you deleted? Get it in Time Machine first.",
    ]
    /// Apps whose files are on the list and that are running right now.
    private var runningApps: [String] {
        Set(allItems.compactMap(\.bundleID)).compactMap { id in
            NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.localizedName
        }.sorted()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            VStack(alignment: .leading, spacing: Self.spacing) {
                heading
                notes
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { aboveHeight = $0 }

            ScrollView {
                list.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
            }
            .scrollIndicators(.visible)
            .frame(height: listRoom)

            footer.frame(height: Self.footerHeight)
        }
        .padding(Self.padding)
        // Bottom: should the notes alone ever outgrow a tiny window, the buttons still take clicks.
        .frame(width: 580, height: aboveHeight > 0 ? min(chromeHeight + listRoom, windowLimit) : nil, alignment: .bottom)
        .background(Paper.background)
        .task {
            guard isEmptyTrash else { return }
            let contents = await Task.detached(priority: .userInitiated) { Self.trashContents() }.value
            trashNames = contents.names
            trashCount = contents.count
        }
    }

    private var heading: some View {
        HStack(alignment: .top, spacing: 16) {
            SymbolTile(name: isPermanent ? "exclamationmark.triangle.fill" : "trash.fill", size: 52,
                       tint: isPermanent ? Paper.amber : Paper.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.serif(24)).foregroundStyle(Paper.ink).accessibilityAddTraits(.isHeader)
                Text(subtitle).foregroundStyle(Paper.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(plans) { plan in
                if let text = plan.culprit.confirmation {
                    InfoRow(symbol: "info.circle.fill", tint: Paper.amber, text: text)
                }
            }
            ForEach(plans.filter { $0.culprit.needsAdmin }) { plan in
                InfoRow(symbol: "key.fill", tint: Paper.amber,
                        text: plan.culprit.adminReason ?? "macOS will ask for your password.")
            }
            if !isPermanent, !runningApps.isEmpty {
                InfoRow(symbol: "app.badge.checkmark", tint: Paper.amber,
                        text: "\(ListFormatter.localizedString(byJoining: runningApps)) \(runningApps.count == 1 ? "is" : "are") open. Quit \(runningApps.count == 1 ? "it" : "them") first, so they don't make these files again while Kipple works.")
            }
            // Personal things on the list are said for what they are; the "never your photos" promise only
            // shows when it's true of everything on the list.
            ForEach(plans.filter { Self.personal[$0.culprit.id] != nil }) { plan in
                InfoRow(symbol: "person.crop.square.fill", tint: Paper.amber, text: Self.personal[plan.culprit.id] ?? "")
            }
            if isEmptyTrash && !trashNames.isEmpty {
                InfoRow(symbol: "trash", tint: Paper.muted,
                        text: "Newest in the Trash: " + trashNames.joined(separator: ", ")
                            + (trashCount > trashNames.count ? ", and \(trashCount - trashNames.count) more." : "."))
            }
            FactRow(facts: (isPermanent || isEmptyTrash ? [] : [Fact("arrow.uturn.backward", "Put Back until you empty the Trash")])
                    + (plans.contains { Self.personal[$0.culprit.id] != nil } ? []
                       : plans.contains { AppModel.isAI($0.culprit) }
                           ? [Fact("lock.shield.fill", "Kipple looks inside each one again before it goes")]
                           : [Fact("lock.shield.fill", "Never Photos, Messages, mailboxes or passwords")]))
        }
    }

    /// Every item that goes, with its size.
    private var list: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(plans) { plan in
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(plan.culprit.name).font(.subheadline.weight(.semibold))
                        Spacer()
                        if plan.culprit.detector != .timeMachineSnapshots && plan.totalBytes > 0 {
                            Text(plan.cleansInside ? "part of \(plan.totalBytes.byteString)" : plan.totalBytes.byteString)
                                .font(.subheadline.monospacedDigit()).foregroundStyle(Paper.muted)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Paper.ink.opacity(0.04))
                    ForEach(plan.items) { item in
                        Divider()
                        HStack(spacing: 10) {
                            ItemIcon(item: item, fallbackSymbol: plan.culprit.symbol, tint: plan.culprit.category.color)
                            if AppModel.isAI(plan.culprit), let url = item.url {
                                ConfirmedFolder(item: item, url: url)
                            } else {
                                Text(model.identity.displayName(for: item)).lineLimit(1).truncationMode(.middle)
                            }
                            Spacer()
                            if plan.culprit.detector != .timeMachineSnapshots && !plan.cleansInside {
                                Text(item.bytes.byteString).monospacedDigit().foregroundStyle(Paper.muted)
                            }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .help(item.url?.path ?? item.title)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Paper.ink.opacity(0.1)))
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if total > 0 {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Total").font(.caption).foregroundStyle(Paper.muted)
                    Text(total.byteString).font(.title3.weight(.semibold).monospacedDigit())
                }
            }
            Spacer()
            if model.isFixing || model.phase == .scanning {
                ProgressView().controlSize(.small)
                Text(model.isFixing ? "Working…" : "Looking first…").foregroundStyle(Paper.muted)
            }
            Button("Cancel") { dismiss() }
                .buttonStyle(LineButtonStyle())
                .keyboardShortcut(.cancelAction)
                .disabled(model.isFixing)
            Button(role: isPermanent ? .destructive : nil) {
                Task { await model.perform(plans) }
            } label: {
                Text(actionTitle).padding(.horizontal, 6)
            }
            .buttonStyle(InkButtonStyle(fill: isPermanent ? Paper.amber : Paper.ink))
            // Return confirms what can be put back; something that's gone for good takes ⌘Return.
            .keyboardShortcut(isPermanent ? KeyboardShortcut(.return, modifiers: .command) : .defaultAction)
            .disabled(!model.canClean)
        }
    }

    private var title: String {
        if isEmptyTrash { return "Empty the Trash?" }
        if cleansInside, let name = plans.first?.culprit.name { return "Clean up \(name)?" }
        let n = allItems.count
        let things = "\(n) item\(n == 1 ? "" : "s")"
        return isPermanent ? "Remove \(things) for good?" : "Move \(things) to the Trash?"
    }

    private var subtitle: String {
        if isEmptyTrash { return "Deleted for good. This gives the space back." }
        if isPermanent { return "This can't be undone." }
        if plans.contains(where: { AppModel.isAI($0.culprit) }) { return "AI can be wrong. Read the names below first." }
        return "Every item is listed below."
    }

    private var actionTitle: String {
        if isEmptyTrash { return "Empty Trash" }
        if cleansInside { return "Clean Up" }
        return isPermanent ? "Remove" : "Move to Trash"
    }
}

/// A folder AI analysis found, in the confirmation: its own name first (that's what goes), then where it is and what
/// the AI called it, and what Kipple saw in it.
struct ConfirmedFolder: View {
    let item: ScanItem
    let url: URL
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: url.lastPathComponent).lineLimit(1).truncationMode(.middle)
            Text(verbatim: line).font(.caption).foregroundStyle(Paper.muted).lineLimit(1).truncationMode(.middle)
            if let caution = item.caution { CautionLine(text: caution) }
        }
    }

    private var line: String {
        let place = "in " + FolderPath.display(url.deletingLastPathComponent())
        guard let title = model.aiInfo(for: item)?.verdict?.title, !title.isEmpty else { return place }
        return place + " · " + title
    }
}

// MARK: - Result

struct FixResultView: View {
    let summary: FixSummary
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow
    @State private var celebrate = false

    private var success: Bool { summary.failures.isEmpty && summary.succeededCount > 0 }

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: success ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 60))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(success ? Paper.accent : Paper.amber)
                .symbolEffect(.bounce, value: celebrate)
                .padding(.top, 6)

            VStack(spacing: 6) {
                Text(headline).font(.serif(26)).foregroundStyle(Paper.ink).multilineTextAlignment(.center)
                if summary.succeededCount > 0, let everyday = summary.bytes.everyday {
                    Text("That's room for \(everyday).").font(.callout).foregroundStyle(Paper.muted)
                }
                if summary.movedToTrash {
                    FactRow(facts: [
                        Fact("trash.fill", "Space returns when you empty the Trash"),
                        Fact("arrow.uturn.backward", "Put Back under the jar"),
                    ], centered: true)
                    .padding(.top, 4)
                } else if let before = summary.freeBefore, let after = summary.freeAfter, after > before {
                    // Deleted for good: the space is back now, so show it.
                    Text("Free space: \(before.byteString) → \(after.byteString)")
                        .font(.callout.weight(.medium)).foregroundStyle(Paper.accent)
                        .padding(.top, 4)
                }
                if summary.comesBackSoon {
                    FactRow(facts: [Fact("clock", "Docker hands the space back within a few minutes")], centered: true)
                        .padding(.top, 4)
                }
            }

            ForEach(summary.logWarnings, id: \.self) { warning in
                InfoRow(symbol: "exclamationmark.triangle.fill", tint: Paper.amber, text: warning)
            }

            if !summary.failures.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Some things stayed where they were").font(.headline)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(summary.failures) { failure in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(model.identity.displayName(for: failure.item)).font(.callout.weight(.medium))
                                    Text(failure.reason).font(.caption).foregroundStyle(Paper.muted)
                                        .textSelection(.enabled)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(maxHeight: 160)
                    Button("Tell Daniel about it") {
                        let lines = summary.failures.prefix(8).map { "- \(model.identity.displayName(for: $0.item)): \($0.reason)" }
                        model.support.start(with: "Some things stayed where they were:\n" + lines.joined(separator: "\n") + "\n\n")
                        model.sheet = nil
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Paper.accent)
                }
                .card(padding: 14, radius: 12)
            }

            if summary.failures.contains(where: { $0.reason.contains("Automation") }) {
                Button("Open Automation Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(LineButtonStyle())
            }

            HStack(spacing: 10) {
                Button("Removal Log") { openWindow(id: WindowID.log) }
                    .buttonStyle(.plain)
                    .foregroundStyle(Paper.accent)
                Spacer()
                if summary.movedToTrash, let plan = model.emptyTrashPlan {
                    Button("Empty Trash…") { model.sheet = .confirm([plan]) }
                        .buttonStyle(LineButtonStyle())
                }
                Button("Done") { dismiss() }
                    .buttonStyle(InkButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 520)
        .background(Paper.background)
        .onExitCommand { dismiss() }   // Esc closes it like Done
        .onAppear { celebrate = true }
    }

    private var headline: String {
        let count = summary.succeededCount
        if count == 0 { return "Nothing was removed" }
        let things = "\(count) item\(count == 1 ? "" : "s")"
        let trashed = summary.reports.filter(\.movedToTrash).reduce(Int64(0)) { $0 + $1.bytes }
        let gone = summary.bytes - trashed
        // Docker cleaned up, but didn't say how much.
        if summary.bytes == 0 && summary.reports.allSatisfy(\.keepsItems) { return "Docker cleaned up" }
        // A clean can mix both: things moved to the Trash, and things only removable for good.
        if trashed > 0 && gone > 0 { return "Moved \(trashed.byteString) to the Trash and freed \(gone.byteString)" }
        if summary.movedToTrash { return "Moved \(summary.bytes.byteString) to the Trash" + (count > 1 ? " (\(things))" : "") }
        return summary.bytes > 0 ? "Freed \(summary.bytes.byteString)" : "Done: \(things) removed"
    }
}

// MARK: - Full Disk Access (safety rule 5: explain before the system prompt)

struct FullDiskAccessView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var lookNote: String?

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 6) {
                Text("Let Kipple see your whole Mac").font(.serif(26)).foregroundStyle(Paper.ink)
                Text("Without it, most of your disk stays hidden from Kipple.").foregroundStyle(Paper.muted)
            }
            .multilineTextAlignment(.center)

            AccessExplainer()

            HStack {
                if let lookNote {
                    Text(lookNote).font(.caption).foregroundStyle(Paper.amber)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("Not now") { model.sheet = nil; dismiss() }
                    .buttonStyle(LineButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button("Look Again") {
                    model.refreshFullDiskAccess()
                    if model.fullDiskAccess {
                        dismiss()
                        model.startScan()
                    } else {
                        lookNote = "Not on yet. If Kipple's switch is already on, turn it off and on again (a new version of Kipple needs a fresh yes). If macOS offered Quit & Reopen, choose it."
                    }
                }
                .buttonStyle(LineButtonStyle())
                Button("Open System Settings") { model.openFullDiskAccessSettings() }
                    .buttonStyle(InkButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 580)
        .background(Paper.background)
        .onExitCommand { model.sheet = nil; dismiss() }
    }
}

// MARK: - License (plan cards; Pro lifts)

struct LicenseView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var key = ""
    @State private var error: String?
    @State private var busy = false
    @State private var activated: Bool

    /// `activated` lets a screenshot show the sheet right after the key worked.
    init(activated: Bool = false) {
        _activated = State(initialValue: activated)
    }
    /// The field holds the key this Mac already remembers.
    @State private var recheck = false
    @State private var lifted = Motion.isStatic

    var body: some View {
        // The sheet scrolls if a window is too short for it, and the ✕ stays in its corner either way:
        // a tester's 800 pt window once left "Not now" in a strip that took no clicks.
        SheetScroller {
            content
        }
        .overlay(alignment: .topTrailing) {
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Paper.muted)
                    .frame(width: 28, height: 28)
                    .background(Paper.ink.opacity(0.06), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Close")
            .accessibilityLabel("Close")
            .padding(14)
        }
        .frame(width: 640)
        .background(Paper.background)
        .onExitCommand(perform: close)   // Esc
        // A kipple://activate link while this window is already open.
        .onChange(of: model.pendingKey) { if let pending = model.takePendingKey() { key = pending } }
        .task {
            // A key this Mac remembers but that isn't Pro right now (refused, offline too long): it's already in
            // the field, and the button says Check Again.
            guard !model.isPro, key.isEmpty, let remembered = await model.rememberedKey() else { return }
            if key.isEmpty { key = remembered; recheck = true }
        }
        .onAppear {
            // Opened from a kipple://activate link: the key is already filled in.
            if let pending = model.takePendingKey() { key = pending }
            guard !lifted else { return }
            withAnimation(Motion.spring(.spring(duration: 0.6, bounce: 0.3).delay(0.15))) { lifted = true }
        }
    }

    /// Closes the sheet through the model (the same state that opened it), not only the environment's dismiss.
    private func close() {
        model.sheet = nil
        dismiss()
        model.licenseSheetClosed()
    }

    /// A Pro user who opens this (Kipple › Kipple Pro…) sees their license, not the sales pitch.
    @ViewBuilder private var content: some View {
        if model.isPro && !activated {
            proContent
        } else {
            salesContent
        }
    }

    @State private var confirmingRemove = false

    private var proContent: some View {
        VStack(spacing: 18) {
            SymbolTile(name: "checkmark.seal.fill", size: 56, tint: Paper.accent)
            VStack(spacing: 6) {
                Text("Kipple Pro is on").font(.serif(28)).foregroundStyle(Paper.ink)
                if case .pro(let licensee) = model.licenseState {
                    Text("This Mac · \(licensee)").font(.callout).foregroundStyle(Paper.muted)
                }
            }
            FactRow(facts: Self.aiFact + [
                Fact(Self.cleanUpSymbol, "Clean up"), Fact("folder.fill", "Sort in Tidy"),
                Fact("plus.square.on.square", "Remove duplicates"), Fact("bolt.fill", "Auto-tidy"),
                Fact("arrow.down.circle", "Every update included"),
            ], centered: true)
            Text("Moving to a new Mac? Remove the license here first, then paste your key on the new one. The key is in the email from Daniel from Kipple.")
                .font(.callout).foregroundStyle(Paper.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 460)
            HStack(spacing: 12) {
                Button("Remove License from This Mac…") { confirmingRemove = true }
                    .buttonStyle(LineButtonStyle())
                    .confirmationDialog("Remove the license from this Mac?", isPresented: $confirmingRemove) {
                        Button("Remove License", role: .destructive) { Task { await model.deactivateLicense() } }
                    } message: {
                        Text("Pro turns off here, and the key is free to use on another Mac.")
                    }
                Button("Done", action: close)
                    .buttonStyle(InkButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
            if let note = model.licenseNote {
                Label(note, systemImage: "exclamationmark.circle.fill").font(.callout).foregroundStyle(Paper.amber)
            }
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 34)
        .frame(maxWidth: .infinity)
    }

    /// What Free includes: a real taste of both halves, one analysis and ten sorted files.
    private static let freeFeatures: [(String, String)] = {
        var out = [("magnifyingglass", "See everything filling your Mac"),
                   ("text.bubble", "Plain-English explanations")]
        if AIServices.isOffered { out.append(("sparkles", "One AI analysis")) }
        out += [
            ("text.viewfinder", "Preview new names and folders"),
            ("tray.and.arrow.down", "Sort your first \(TidyModel.freeSorts) files"),
            ("plus.square.on.square", "Find duplicates"),
            // With an analysis in it, "nothing leaves your Mac" would be wrong.
            ("lock.shield", AIServices.isOffered ? "Your files stay on your Mac" : "Nothing leaves your Mac"),
        ]
        return out
    }()

    /// What Pro adds, AI first (where this version has it).
    private static let proFeatures: [(String, String)] = {
        var out: [(String, String)] = []
        if AIServices.isOffered { out.append(("sparkles", "AI explains folders nobody recognizes")) }
        out += [
            (cleanUpSymbol, "One-click clean up"),
            ("text.viewfinder", "Rename and sort files by what's inside"),
            ("bolt.fill", "Auto-tidy Downloads"),
            ("plus.square.on.square", "Remove duplicate copies"),
            ("exclamationmark.triangle", "Emergency mode, menu bar watcher"),
            ("arrow.uturn.backward", "Trash first, Put Back built in"),
        ]
        return out
    }()
    /// Sparkles mean AI where there is AI.
    private static let cleanUpSymbol = AIServices.isOffered ? "bubbles.and.sparkles" : "sparkles"
    private static let aiFact: [Fact] = AIServices.isOffered ? [Fact("sparkles", "AI analysis")] : []

    private var salesContent: some View {
        VStack(spacing: 16) {
            if let reason = model.proReason {
                // What was just tried: the sheet is about that, and it carries on once Pro is on.
                Label(reason + " It carries on by itself once Pro is on.", systemImage: "lock.fill")
                    .font(.callout.weight(.medium)).foregroundStyle(Paper.ink)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(Paper.accent.opacity(0.1), in: Capsule())
            }
            VStack(spacing: 5) {
                heading
                    .font(.serif(26)).foregroundStyle(Paper.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(subheading)
                    .font(.callout)
                    .foregroundStyle(Paper.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 26)

            HStack(alignment: .bottom, spacing: 14) {
                PlanCard(name: "Free", price: "$0", note: "forever", highlighted: false, features: Self.freeFeatures) {
                    Text(model.isPro ? "Included" : "Your current plan")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(Paper.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Paper.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                PlanCard(name: "Pro", price: "$27", note: "once, yours forever", highlighted: true, features: Self.proFeatures) {
                    if model.isPro {
                        Label("Yours. Thank you!", systemImage: "checkmark.seal.fill")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Paper.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Paper.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    } else if let url = model.purchaseURL {
                        Button {
                            openURL(url)
                        } label: {
                            Text("Buy Kipple Pro").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle(fill: Paper.accent))
                    }
                }
                .offset(y: lifted ? -6 : 0)
            }

            // The small print sits under both cards, where it has room (inside the card it spilled out).
            if !model.isPro, model.purchaseURL != nil {
                VStack(spacing: 3) {
                    Text("One Mac · Secure checkout by Whop · 14-day refund · Your key arrives by email within a minute")
                        .font(.caption).foregroundStyle(Paper.muted)
                    if let family = model.familyPurchaseURL {
                        Button("Several Macs at home? Kipple Pro Family: up to 3 Macs for $39") { openURL(family) }
                            .buttonStyle(.plain).font(.caption.weight(.semibold)).foregroundStyle(Paper.accent)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }

            if activated {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Kipple Pro is on. Thank you!", systemImage: "checkmark.seal.fill")
                        .font(.headline).foregroundStyle(Paper.accent)
                    FactRow(facts: Self.aiFact + [
                        Fact(Self.cleanUpSymbol, "One-click clean up"), Fact("folder.fill", "Sort in Tidy"),
                        Fact("plus.square.on.square", "Remove duplicates"), Fact("bolt.fill", "Auto-tidy (sidebar)"),
                        Fact("menubar.rectangle", "Menu bar watcher (Settings)"),
                    ])
                    // The first thing Pro can do for them, one click away.
                    let folders = model.foldersToAskAfterActivation
                    if folders > 0 {
                        HStack(spacing: 12) {
                            Text("\(folders) big folder\(folders == 1 ? " is" : "s are") waiting for an explanation. \((model.aiCredits?.included ?? 300).formatted()) AI credits are included.")
                                .foregroundStyle(Paper.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            Button {
                                model.askAIAfterLicenseSheet()
                                close()
                            } label: {
                                Label("Ask AI", systemImage: "sparkles").padding(.horizontal, 2)
                            }
                            .buttonStyle(InkButtonStyle(fill: Paper.accent, compact: true))
                            .help("Shows what's sent before anything is")
                        }
                        .font(.callout)
                        .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Paper.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if !model.isPro {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        TextField("Already bought it? Paste your license key", text: $key)
                            .textFieldStyle(.roundedBorder)
                            .font(.body.monospaced())
                            .onSubmit(activate)
                        Button(action: activate) {
                            if busy { ProgressView().controlSize(.small).padding(.horizontal, 14) } else { Text(recheck ? "Check Again" : "Activate") }
                        }
                        .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty || busy)
                    }
                    #if KIPPLE_TESTBUILD
                    Text("Test build: the key KIPPLE-TEST-0000-0000-0000 unlocks Pro.")
                        .font(.caption.weight(.semibold)).foregroundStyle(Paper.amber)
                        .textSelection(.enabled)
                    #else
                    Text("It's in the email from Daniel from Kipple (check Spam if it isn't there).")
                        .font(.caption).foregroundStyle(Paper.muted)
                    if let note = model.licenseNote {
                        Label(note, systemImage: "exclamationmark.circle.fill")
                            .font(.callout).foregroundStyle(Paper.amber)
                    }
                    #endif
                    if let error {
                        Label(error, systemImage: "exclamationmark.circle.fill").foregroundStyle(Paper.red).font(.callout)
                            .textSelection(.enabled)
                    }
                }
            }

            HStack(alignment: .center, spacing: 12) {
                if !model.isPro {
                    Text("Without Pro, Kipple still shows everything filling your Mac, and how to clean each thing yourself.")
                        .font(.caption).foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button(model.isPro ? "Close" : "Not now", action: close)
                    .buttonStyle(LineButtonStyle())
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 20)
    }

    /// Right after the free analysis: what it found on this very Mac. Otherwise the promise. Once Pro is on, too.
    private var heading: Text {
        switch activated ? nil : model.proPitch {
        case .ai(let bytes)?:
            Text("AI found ") + Text(bytes.byteString).foregroundStyle(Paper.accent) + Text(" you could free up.")
        case .cleanUp(let bytes)?:
            Text("Kipple can free up ") + Text(bytes.byteString).foregroundStyle(Paper.accent) + Text(" right now.")
        case nil:
            Text("Room to ") + Text("breathe.").foregroundStyle(Paper.accent) + Text(" Files in their place.")
        }
    }

    private var subheading: String {
        switch activated ? nil : model.proPitch {
        case .ai?:
            "You pick, and it goes to the Trash, with Put Back. $27 once, every update included."
        case .cleanUp?:
            "Safe to clean, Trash first, with Put Back. $27 once, every update included."
        case nil:
            "Looking is free. \(AIServices.isOffered ? "AI, cleaning" : "Cleaning") and tidying: $27 once, every update included."
        }
    }

    private func activate() {
        // Return in the empty field, or a second Return while the first check runs, does nothing.
        guard !busy, !key.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        busy = true
        error = nil
        Task {
            do {
                try await model.activate(key: key)
                activated = true   // the sheet now shows Pro as yours; it closes when the user is ready
            } catch {
                self.error = error.localizedDescription
            }
            busy = false
        }
    }
}

struct PlanCard<Footer: View>: View {
    let name: String
    let price: String
    let note: String
    let highlighted: Bool
    let features: [(String, String)]
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(name).font(.title3.weight(.semibold))
                Spacer()
                if highlighted {
                    Text("Recommended")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .foregroundStyle(Paper.onAccent)
                        .background(Paper.accent, in: Capsule())
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(price).font(.serif(36))
                Text(note).font(.caption).foregroundStyle(Paper.muted)
            }
            VStack(alignment: .leading, spacing: 7) {
                ForEach(features, id: \.1) { feature in
                    Label {
                        Text(feature.1).fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        // One width for every symbol, so the lines start at the same place.
                        Image(systemName: feature.0).foregroundStyle(highlighted ? Paper.accent : Paper.muted)
                            .frame(width: 18)
                    }
                    .font(.callout)
                }
            }
            Spacer(minLength: 0)
            footer
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 220, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)   // never squeezed shorter than its content
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(highlighted ? Paper.accent : Paper.ink.opacity(0.1), lineWidth: highlighted ? 2 : 1)
        )
        .shadow(color: .black.opacity(highlighted ? 0.14 : 0.04), radius: highlighted ? 18 : 6, y: highlighted ? 8 : 2)
    }
}

extension PlanCard where Footer == EmptyView {
    init(name: String, price: String, note: String, highlighted: Bool, features: [(String, String)]) {
        self.init(name: name, price: price, note: note, highlighted: highlighted, features: features) { EmptyView() }
    }
}

// MARK: - Sheets that always fit

/// A sheet's content at its natural height, scrolling only when the window is too short for it. macOS gives a sheet
/// no more room than its window: past that, the bottom of a taller sheet is drawn but takes no clicks.
struct SheetScroller<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var height: CGFloat = 0

    var body: some View {
        ScrollView(.vertical) {
            content
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: height > 0 ? min(height, Self.limit) : nil)
    }

    /// The room under the main window's title bar, less a margin.
    @MainActor static var limit: CGFloat {
        let window = NSApp.mainWindow ?? NSApp.windows.first { $0.isVisible && $0.sheetParent == nil && $0.canBecomeMain }
        return max(380, (window?.contentLayoutRect.height ?? 760) - 24)
    }
}
