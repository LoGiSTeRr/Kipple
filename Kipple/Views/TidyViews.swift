import SwiftUI
import AppKit
import UniformTypeIdentifiers
import KippleCore

// MARK: - Tidy a folder: the desk

struct TidyView: View {
    let folder: TidyFolder
    @Environment(TidyModel.self) private var tidy
    @State private var viewport: CGFloat?

    var body: some View {
        let phase = tidy.phase(folder)
        // Measured on the scroll view (the window's width), never on the content, which the board itself widens.
        // Until it's measured, assume no width (a wide guess would widen the page and be read back as the window).
        let width = viewport.map { min($0, DeskLayout.size.width + 48) - 48 } ?? 0
        let boardWidth = DeskLayout.width(forAvailable: width)
        let scale = min(1, max(0.55, width / boardWidth))
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    TidyHeader(folder: folder)
                    if tidy.settings == nil {
                        DestinationChooser()
                    } else {
                        DeskBoard(folder: folder, width: boardWidth)
                            .frame(width: boardWidth, height: DeskLayout.size.height, alignment: .topLeading)
                            .scaleEffect(scale, anchor: .topLeading)
                            .frame(width: boardWidth * scale, height: DeskLayout.size.height * scale, alignment: .topLeading)
                            .opacity(viewport == nil ? 0 : 1)
                            .frame(maxWidth: .infinity)
                            .zIndex(1)
                        if phase == .ready || phase == .applying || !tidy.waiting(folder).isEmpty {
                            TidyChanges(folder: folder).id("changes")
                        }
                        // Downloads just got sorted: the moment to offer keeping it that way.
                        if phase.isDone, tidy.waiting(folder).isEmpty, folder == TidyFolder.home("Downloads"), !tidy.autoTidyEnabled {
                            HStack(spacing: 14) {
                                Image(systemName: "bolt.fill").foregroundStyle(Paper.accent).font(.title3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Keep Downloads tidy by itself?").font(.headline).foregroundStyle(Paper.ink)
                                    Text("Auto-tidy sorts new downloads like this, ten minutes after they arrive. Every change shows in History.")
                                        .font(.callout).foregroundStyle(Paper.muted)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer()
                                Button("Turn On Auto-tidy") { tidy.autoTidySwitch = true }
                                    .buttonStyle(InkButtonStyle(compact: true))
                            }
                            .card()
                        }
                        let failures = tidy.lastFailures(for: folder)
                        if phase.isDone || phase == .ready, !failures.isEmpty {
                            Label("\(failures.count) file\(failures.count == 1 ? "" : "s") stayed put: \(failures.prefix(2).joined(separator: "; "))",
                                  systemImage: "exclamationmark.circle.fill")
                                .font(.callout).foregroundStyle(Paper.amber)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: DeskLayout.size.width + 48)
                .frame(maxWidth: .infinity)
            }
            .background { WidthReader(width: $viewport) }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewport = $0 }
            .onChange(of: tidy.folderFilter) { _, filter in
                guard filter != nil else { return }
                withAnimation(.easeInOut(duration: 0.45)) { proxy.scrollTo("changes", anchor: .top) }
            }
        }
        .background(Paper.background)
        .navigationTitle(folder.name)
        // Reading changes nothing (files only move on Sort), so a folder opened for the first time reads itself,
        // like the site's demo, instead of waiting behind a button.
        // Also when the folder becomes unread again (Settings changed, a sort was undone) while it's on screen.
        .task(id: "\(folder.path)|\(tidy.phase(folder) == .idle)|\(tidy.settings != nil)") {
            guard tidy.settings != nil, !tidy.tidyIsOff, tidy.phase(folder) == .idle, !tidy.stopped.contains(folder.path),
                  FileManager.default.fileExists(atPath: folder.path) else { return }
            tidy.read(folder)
        }
    }
}

/// First use: where should sorted files go?
struct DestinationChooser: View {
    @Environment(TidyModel.self) private var tidy
    @State private var hovered: Int?
    private let documentsInICloud = TidyPlanner.syncsToICloud(FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Documents", isDirectory: true))

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Where should sorted files go?").font(.serif(22)).foregroundStyle(Paper.ink)
            Text("Kipple makes a folder for each kind of file (Invoices, Receipts, Travel…) in the place you choose.")
                .foregroundStyle(Paper.muted)
            HStack(alignment: .top, spacing: 14) {
                option(0, folders: ["Invoices", "Receipts"], title: "Folders in Documents",
                       example: "Documents › Invoices\nDocuments › Receipts",
                       note: documentsInICloud
                           ? "Your Documents sync with iCloud, so papers upload there. Videos, installers and archives stay on this Mac."
                           : "Downloads and Desktop stay clean.") {
                    tidy.setDestination(.documents)
                }
                option(1, folders: ["Travel", "Screenshots"], title: "Folders in the same place",
                       example: "Downloads › Travel\nDesktop › Screenshots", note: "Files stay near where they were.") {
                    tidy.setDestination(.sameFolder)
                }
                option(2, folders: ["Bank statements", "Pictures"], title: "A folder I choose",
                       example: "Any folder, even on\nanother drive", note: "Kipple makes the folders inside it.") {
                    if let destination = tidy.chooseCustomDestination() {
                        tidy.setDestination(destination)
                    }
                }
            }
        }
        .card(padding: 22, radius: 16)
    }

    private func option(_ index: Int, folders: [String], title: String, example: String, note: String,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: -18) {
                    ForEach(Array(folders.enumerated()), id: \.offset) { n, name in
                        let c = FolderPalette.colors(for: name)
                        ZStack {
                            FolderBack().fill(Color(nsColor: c.dark))
                            FolderFront().fill(Color(nsColor: c.light))
                        }
                        .frame(width: 96, height: 80)
                        .scaleEffect(0.5)
                        .frame(width: 48, height: 40)
                        .rotationEffect(.degrees(n == 0 ? -4 : 5))
                    }
                }
                Text(title).font(.headline).foregroundStyle(Paper.ink)
                Text(example)
                    .font(.callout.monospaced())
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(note).font(.caption).foregroundStyle(Paper.muted)
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
            .background(Paper.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(hovered == index ? Paper.accent : Paper.line, lineWidth: hovered == index ? 2 : 1))
            .scaleEffect(hovered == index ? 1.015 : 1)
            .animation(.spring(duration: 0.25), value: hovered)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? index : (hovered == index ? nil : hovered) }
    }
}

/// Under the desk: every change, one by one, to check, leave out or rename before sorting.
struct TidyChanges: View {
    let folder: TidyFolder
    @Environment(TidyModel.self) private var tidy

    var body: some View {
        @Bindable var tidy = tidy
        if let plan = tidy.plan(folder) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Every change, one by one").font(.serif(22)).foregroundStyle(Paper.ink)
                    Spacer()
                    if let only = tidy.folderFilter {
                        Button {
                            withAnimation(.snappy) { tidy.folderFilter = nil }
                        } label: {
                            Label("Only \(only)", systemImage: "xmark.circle.fill")
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(Paper.accent)
                        .help("Show every file")
                    }
                }
                let items = tidy.items(folder).filter { !tidy.flown.contains($0.id) }
                HStack {
                    Picker("Show", selection: $tidy.filter) {
                        ForEach(TidyFilter.allCases) { f in Text(f.rawValue).tag(f) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 440)
                    Spacer()
                    // Only files that would change count: a "Not sure" file staying put shouldn't make every
                    // visible row look ticked while the button still says Include.
                    let changing = items.filter(\.changesSomething)
                    if !changing.isEmpty {
                        let allIn = changing.allSatisfy(\.isIncluded)
                        let out = changing.filter { !$0.isIncluded }.count
                        Button(allIn ? "Leave these out" : "Include \(out) more") {
                            tidy.setIncluded(!allIn, items: changing, in: folder)
                        }
                        .buttonStyle(.plain).foregroundStyle(Paper.accent)
                        .help("Applies to the files shown with this filter")
                    }
                }
                if items.isEmpty {
                    Text("Nothing here.").foregroundStyle(Paper.muted).padding(.vertical, 20)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { item in
                            VStack(spacing: 0) {
                                TidyRow(item: item, folder: folder)
                                if item.id != items.last?.id { Divider().padding(.leading, 60) }
                            }
                        }
                    }
                    .card(padding: 0)
                }
                if !plan.skipped.isEmpty {
                    DisclosureGroup("\(plan.skipped.count) file\(plan.skipped.count == 1 ? "" : "s") left alone") {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(plan.skipped.enumerated()), id: \.offset) { _, skip in
                                HStack {
                                    Text(skip.name).lineLimit(1).truncationMode(.middle)
                                    Spacer()
                                    Text(skip.reason).foregroundStyle(Paper.muted)
                                }
                                .font(.callout)
                            }
                        }
                        .padding(.top, 6)
                    }
                    .foregroundStyle(Paper.muted)
                }
            }
        }
    }
}

struct TidyRow: View {
    let item: TidyItem
    let folder: TidyFolder
    @Environment(TidyModel.self) private var tidy
    @State private var editing = false
    @State private var draft = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        HStack(spacing: 12) {
            Button {
                tidy.toggle(item, in: folder)
            } label: {
                Image(systemName: item.isIncluded ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isIncluded ? Paper.accent : Paper.muted.opacity(0.5))
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .help(item.isIncluded ? "Leave this file as it is" : "Include this file")
            .accessibilityLabel("Include \(item.oldName)")
            .accessibilityValue(item.isIncluded ? "On" : "Off")

            RowThumb(item: item)

            VStack(alignment: .leading, spacing: 3) {
                if editing {
                    TextField("Name", text: $draft)
                        .textFieldStyle(.roundedBorder)
                        .focused($nameFocused)
                        .onAppear { nameFocused = true }   // ready to type the moment it opens
                        .onSubmit {
                            tidy.rename(item, to: draft, in: folder)
                            editing = false
                        }
                        .onExitCommand { editing = false }
                } else {
                    Text(item.newName)
                        .font(.body.weight(item.isRenamed ? .semibold : .regular))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .onTapGesture(count: 2) { startEditing() }
                }
                HStack(spacing: 6) {
                    if item.isRenamed {
                        Text("was \(item.oldName)").strikethrough(false).foregroundStyle(Paper.muted)
                    }
                    switch item.status {
                    case .notSure:
                        Label("Not sure what this is, so it stays as it is. Name it yourself with the pencil.", systemImage: "questionmark.circle")
                            .foregroundStyle(Paper.amber)
                    case .ready, .nameKept:
                        Text(item.isRenamed ? "· \(item.insight.summary)" : item.insight.summary).foregroundStyle(Paper.muted)
                    }
                }
                .font(.caption)
                .lineLimit(1)
            }
            Spacer(minLength: 12)
            if item.isMoved {
                FolderChip(name: item.destinationFolder.lastPathComponent)
                    .help("Goes to " + (item.destinationFolder.path as NSString).abbreviatingWithTildeInPath)
            }
            Button {
                startEditing()
            } label: {
                Image(systemName: "pencil")
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Change the name")
            .accessibilityLabel("Change the name of \(item.oldName)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .opacity(item.isIncluded ? 1 : 0.55)
        .hoverHighlight()
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.source]) }
            Button("Open") { NSWorkspace.shared.open(item.source) }
            Button("Change Name…") { startEditing() }
            // Any folder this sort uses, or leave the file where it is.
            Menu("Put in Folder") {
                ForEach(tidy.destinations(folder), id: \.self) { dest in
                    Button(dest.lastPathComponent) { tidy.move(item, to: dest, in: folder) }
                }
                Divider()
                Button("Leave It Here") { tidy.move(item, to: item.source.deletingLastPathComponent(), in: folder) }
            }
        }
    }

    private func startEditing() {
        draft = (item.newName as NSString).deletingPathExtension
        editing = true
    }
}

// MARK: - Duplicates

struct DuplicatesView: View {
    @Environment(TidyModel.self) private var tidy
    @Environment(AppModel.self) private var app
    @State private var confirmingDuplicates = false

    private let candidateRoots = ["Downloads", "Desktop", "Documents", "Pictures", "Movies", "Music"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    (Text("Find ") + Text("duplicates").foregroundStyle(Paper.accent))
                        .font(.serif(34))
                        .foregroundStyle(Paper.ink)
                    FactRow(facts: [
                        Fact("doc.on.doc.fill", "Same content, any name"), Fact("hand.point.up.left.fill", "You pick the keeper"),
                        Fact("trash.fill", "Extras go to the Trash"), Fact("arrow.uturn.backward", "Put Back any time"),
                    ])
                }
                roots
                switch tidy.duplicatePhase {
                case .reading:
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        let p = tidy.duplicateProgress
                        Text(p.totalJobs > 0 ? "Comparing files · \(p.completedJobs) of \(p.totalJobs) sizes" : "Listing files…")
                            .monospacedDigit()
                        Spacer()
                        Button("Stop") { tidy.stopFindingDuplicates() }
                            .buttonStyle(LineButtonStyle(compact: true))
                    }
                    .card()
                case .done(let message):
                    VStack(alignment: .leading, spacing: 8) {
                        Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(Paper.accent)
                        let failures = tidy.duplicateFailures
                        if !failures.isEmpty {
                            Label("\(failures.count) cop\(failures.count == 1 ? "y" : "ies") stayed: \(failures.prefix(2).joined(separator: "; "))",
                                  systemImage: "exclamationmark.circle.fill")
                                .font(.callout).foregroundStyle(Paper.amber)
                        }
                    }
                    .card()
                default:
                    EmptyView()
                }
                if !tidy.duplicateGroups.isEmpty {
                    ForEach(tidy.shownDuplicates) { group in
                        DuplicateGroupCard(group: group)
                    }
                    if tidy.duplicateGroups.count > TidyModel.shownDuplicateGroups {
                        Label("\(tidy.duplicateGroups.count - TidyModel.shownDuplicateGroups) more groups appear after these are done.",
                              systemImage: "ellipsis.circle")
                            .font(.callout).foregroundStyle(Paper.muted).card()
                    }
                } else if tidy.duplicatePhase == .ready && tidy.duplicateClosed.isEmpty {
                    Label("No duplicates found. Nice and tidy.", systemImage: "sparkles").card()
                }
                if tidy.duplicatePhase == .ready, !tidy.duplicateClosed.isEmpty {
                    Label("macOS isn't letting Kipple look into \(tidy.duplicateClosed.formatted(.list(type: .and))), so copies there aren't counted. Turn on Full Disk Access in Settings, then look again.",
                          systemImage: "lock.fill")
                        .foregroundStyle(Paper.muted).fixedSize(horizontal: false, vertical: true).card()
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: 968)
            .frame(maxWidth: .infinity)
        }
        .background(Paper.background)
        .safeAreaInset(edge: .bottom) {
            if !tidy.duplicateGroups.isEmpty {
                let shown = tidy.chosenDuplicates
                let extras = shown.reduce(0) { $0 + $1.files.count - 1 }
                let waste = shown.reduce(Int64(0)) { $0 + $1.wastedBytes }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(extras) extra cop\(extras == 1 ? "y" : "ies") · \(waste.byteString)")
                            .font(.headline).foregroundStyle(Paper.ink)
                        Text("One copy of each always stays. Synced with iCloud? Removals reach your other devices too.")
                            .font(.caption).foregroundStyle(Paper.muted)
                    }
                    Spacer()
                    Button {
                        if app.isPro { confirmingDuplicates = true } else { tidy.removeDuplicates() }
                    } label: {
                        Label("Move \(extras) to the Trash", systemImage: app.isPro ? "trash" : "lock.fill")
                    }
                    .buttonStyle(InkButtonStyle())
                    .disabled(extras == 0 || tidy.duplicatePhase == .applying || tidy.duplicatePhase == .reading)
                    .confirmationDialog("Move \(extras) extra cop\(extras == 1 ? "y" : "ies") to the Trash?",
                                        isPresented: $confirmingDuplicates) {
                        Button("Move to Trash") { tidy.removeDuplicates() }
                    } message: {
                        Text("One copy of each file stays, the one marked Keep. \(waste.byteString) goes to the Trash, where you can put it back until you empty it. History can undo it too.")
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(Paper.card)
                .overlay(alignment: .top) { Rectangle().fill(Paper.line).frame(height: 1) }
            }
        }
        .navigationTitle("Duplicates")
    }

    private var extraRoots: [String] {
        let known = Set(candidateRoots.map { TidyFolder.home($0).path })
        return tidy.duplicateRoots.filter { !known.contains($0) }.sorted()
    }

    private func addRoot() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Look Here"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let reason = TidyModel.refusal(forTidying: url) {
            let alert = NSAlert()
            alert.messageText = "Kipple won't look for duplicates here"
            alert.informativeText = reason
            alert.runModal()
            return
        }
        tidy.duplicateRoots.insert(url.path)
    }

    private var roots: some View {
        @Bindable var tidy = tidy
        // The chips wrap onto a second line as a group (never a word broken in two); the button keeps its size.
        return HStack(alignment: .center, spacing: 14) {
            FlowLayout(spacing: 8, lineSpacing: 8) {
            Text("Look in").foregroundStyle(Paper.muted)
            ForEach(candidateRoots, id: \.self) { name in
                let path = TidyFolder.home(name).path
                let on = tidy.duplicateRoots.contains(path)
                Button {
                    if on { tidy.duplicateRoots.remove(path) } else { tidy.duplicateRoots.insert(path) }
                } label: {
                    // A tick as well as the color: on and off must read without color.
                    Label(name, systemImage: on ? "checkmark" : "plus")
                        .labelStyle(.titleAndIcon)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(on ? Paper.accent.opacity(0.14) : Paper.ink.opacity(0.05), in: Capsule())
                        .foregroundStyle(on ? Paper.accent : Paper.muted)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityValue(on ? "Included" : "Not included")
            }
            // Folders the user added themselves: a click takes them off again.
            ForEach(extraRoots, id: \.self) { path in
                Button {
                    tidy.duplicateRoots.remove(path)
                } label: {
                    Label((path as NSString).lastPathComponent, systemImage: "xmark")
                        .labelStyle(.titleAndIcon)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Paper.accent.opacity(0.14), in: Capsule())
                        .foregroundStyle(Paper.accent)
                }
                .buttonStyle(.plain)
                .help(path)
            }
            Button("Add Folder…") { addRoot() }
                .buttonStyle(.plain).foregroundStyle(Paper.accent)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                tidy.findDuplicates()
            } label: {
                Label(tidy.duplicatePhase == .idle ? "Find Duplicates" : "Look Again", systemImage: "plus.square.on.square")
                    .lineLimit(1).fixedSize()
            }
            .buttonStyle(InkButtonStyle())
            .disabled(tidy.duplicateRoots.isEmpty || tidy.duplicatePhase == .reading)
        }
    }
}

struct DuplicateGroupCard: View {
    let group: DuplicateGroup
    @Environment(TidyModel.self) private var tidy

    private var skipped: Bool { tidy.duplicateSkipped.contains(group.id) }
    private var keeper: URL { tidy.duplicateKeep[group.id] ?? group.keep }   // the one the user picked, not the first guess
    private var freed: Int64 { group.freedBytes(keeping: keeper) }

    private var note: String {
        let copies = "\(group.files.count) identical copies"
        if freed == 0 { return "\(copies) · they share their space, so removing them frees nothing" }
        if skipped { return "\(copies) · all of them stay" }
        return "\(copies) · \(group.size.byteString) each" + (group.sharesStorage ? ", some share their space" : "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                CopiesStack(url: keeper, count: group.files.count)
                VStack(alignment: .leading, spacing: 1) {
                    Text(keeper.lastPathComponent).font(.headline).lineLimit(1).truncationMode(.middle)
                    Text(note)
                        .font(.caption).foregroundStyle(Paper.muted)
                }
                Spacer()
                if !skipped, freed > 0 {
                    Text("+\(freed.byteString)").font(.headline.monospacedDigit()).foregroundStyle(Paper.accent)
                }
                // Some copies are on purpose (a backup, a file two projects need): one click leaves the whole group alone.
                Button(skipped ? "Include" : "Leave All") {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if skipped { tidy.duplicateSkipped.remove(group.id) } else { tidy.duplicateSkipped.insert(group.id) }
                    }
                }
                .buttonStyle(LineButtonStyle(compact: true))
                .help(skipped ? "Remove the extra copies of this file too" : "Keep every copy of this file")
            }
            .padding(14)
            Divider()
            ForEach(group.files) { file in
                let keep = skipped || (tidy.duplicateKeep[group.id] ?? group.keep) == file.url
                HStack(spacing: 10) {
                    Button {
                        tidy.duplicateKeep[group.id] = file.url
                    } label: {
                        Image(systemName: keep ? "largecircle.fill.circle" : "circle")
                            .font(.title3)
                            .foregroundStyle(keep ? Paper.accent : Paper.muted)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Keep this copy")
                    .accessibilityLabel("Keep \(file.url.lastPathComponent)")
                    .accessibilityAddTraits(keep ? .isSelected : [])
                    VStack(alignment: .leading, spacing: 1) {
                        Text(file.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                        Text((file.url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath)
                            .font(.caption).foregroundStyle(Paper.muted).lineLimit(1).truncationMode(.head)
                    }
                    Spacer()
                    Text(keep ? "Keep" : "To Trash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(keep ? Paper.accent : Paper.muted)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .onTapGesture { tidy.duplicateKeep[group.id] = file.url }
                .contextMenu {
                    Button("Open") { NSWorkspace.shared.open(file.url) }
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }
                }
            }
        }
        .card(padding: 0)
    }
}

// MARK: - History

struct HistoryView: View {
    @Environment(TidyModel.self) private var tidy
    @Environment(\.openWindow) private var openWindow
    @State private var query = ""

    /// Batches whose title or any file name (old or new) matches the search.
    private var shown: [ChangeBatch] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return tidy.batches }
        return tidy.batches.filter { b in
            b.title.localizedCaseInsensitiveContains(q)
                || b.changes.contains { $0.oldName.localizedCaseInsensitiveContains(q) || $0.newName.localizedCaseInsensitiveContains(q) }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 6) {
                        (Text("Every change, ") + Text("undoable").foregroundStyle(Paper.accent))
                            .font(.serif(34))
                            .foregroundStyle(Paper.ink)
                        Text("Undo puts files back where they were, under their old names.").foregroundStyle(Paper.muted)
                    }
                    Spacer()
                    Button("Storage Removal Log") { openWindow(id: WindowID.log) }
                        .buttonStyle(LineButtonStyle())
                }
                if tidy.batches.isEmpty {
                    ContentUnavailableView("Nothing changed yet", systemImage: "clock.arrow.circlepath",
                                           description: Text("Renames, sorts and removed copies show up here, ready to Undo."))
                        .padding(.top, 40)
                }
                if !query.isEmpty && shown.isEmpty {
                    Text("Nothing in History matches “\(query)”.").foregroundStyle(Paper.muted)
                }
                ForEach(shown) { batch in
                    BatchCard(batch: batch)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: 968)
            .frame(maxWidth: .infinity)
        }
        .background(Paper.background)
        .task { await tidy.loadHistory() }
        .searchable(text: $query, placement: .toolbar, prompt: "Search file names")
        .navigationTitle("History")
    }
}

struct BatchCard: View {
    let batch: ChangeBatch
    @Environment(TidyModel.self) private var tidy
    @State private var expanded = false
    @State private var hoveredChange: UUID?
    @State private var confirmingUndo = false

    private var failures: [String] { tidy.undoFailures[batch.id] ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: batch.isFullyUndone ? "arrow.uturn.backward.circle.fill" : "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(batch.isFullyUndone ? Paper.muted : Paper.accent)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(batch.title).font(.headline)
                        if batch.isAutomatic {
                            Text("Auto").font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6).padding(.vertical, 1)
                                .background(Paper.accent.opacity(0.14), in: Capsule())
                                .foregroundStyle(Paper.accent)
                        }
                    }
                    Text("\(batch.changes.count) file\(batch.changes.count == 1 ? "" : "s") · \(batch.date.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption).foregroundStyle(Paper.muted)
                }
                Spacer()
                if batch.isFullyUndone {
                    Text("Undone").foregroundStyle(Paper.muted)
                } else {
                    Button {
                        // A big sort undone by a stray click would scatter hundreds of files back: ask first.
                        if failures.isEmpty && batch.changes.count > 1 { confirmingUndo = true } else { tidy.undo(batch) }
                    } label: {
                        Label(failures.isEmpty ? "Undo" : "Try Again", systemImage: "arrow.uturn.backward")
                    }
                    .buttonStyle(LineButtonStyle())
                    .confirmationDialog("Undo \u{201C}\(batch.title)\u{201D}?", isPresented: $confirmingUndo) {
                        Button("Undo \(batch.changes.filter { !$0.undone }.count) Changes") { tidy.undo(batch) }
                    } message: {
                        Text("Every file goes back to its old name and place. Files removed to the Trash come back too, if they're still there.")
                    }
                }
            }
            .padding(14)
            // What Undo couldn't put back, and why, right where the button was pressed.
            if !failures.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label("\(failures.count) file\(failures.count == 1 ? "" : "s") couldn't go back:", systemImage: "exclamationmark.circle.fill")
                        .font(.callout.weight(.medium))
                    ForEach(failures.prefix(4), id: \.self) { line in
                        Text(line).font(.caption).lineLimit(2)
                    }
                    if failures.count > 4 {
                        Text("and \(failures.count - 4) more").font(.caption)
                    }
                }
                .foregroundStyle(Paper.amber)
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
            if let renamed = tidy.undoRenamed[batch.id], !renamed.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Label("A new file has the old name, so \(renamed.count == 1 ? "this one" : "these") came back next to it:",
                          systemImage: "info.circle.fill")
                        .font(.callout.weight(.medium))
                    ForEach(renamed.prefix(4), id: \.self) { Text($0).font(.caption) }
                }
                .foregroundStyle(Paper.muted)
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
            Divider()
            ForEach(batch.changes.prefix(expanded ? batch.changes.count : 6)) { change in
                HStack(spacing: 8) {
                    Image(nsImage: TidyModel.icon(forExtension: (change.newName as NSString).pathExtension))
                        .resizable().frame(width: 20, height: 20)
                    if change.kind == .trash {
                        Text(change.oldName).lineLimit(1)
                        Image(systemName: "arrow.right").font(.caption).foregroundStyle(Paper.muted.opacity(0.75))
                        Text("Trash").foregroundStyle(Paper.muted)
                    } else if change.oldName != change.newName {
                        Text(change.oldName).foregroundStyle(Paper.muted).lineLimit(1).truncationMode(.middle)
                        Image(systemName: "arrow.right").font(.caption).foregroundStyle(Paper.muted.opacity(0.75))
                        Text(change.newName).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                            .foregroundStyle(change.undone ? Paper.muted : Paper.accent)
                    } else {
                        Text(change.newName).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if let label = change.folderLabel, !(change.kind == .trash && label == "Trash") {
                        if change.kind == .trash {
                            Label(label, systemImage: "trash")
                                .font(.caption)
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Paper.ink.opacity(0.06), in: Capsule())
                        } else {
                            FolderChip(name: label)
                        }
                    }
                }
                .strikethrough(change.undone, color: Paper.muted)
                .opacity(change.undone ? 0.55 : 1)
                .font(.callout)
                // One file back, without hunting for the right-click menu: an Undo arrow on the row under the mouse.
                .overlay(alignment: .trailing) {
                    if hoveredChange == change.id && !change.undone {
                        Button {
                            tidy.undo(change)
                        } label: {
                            Label("Undo", systemImage: "arrow.uturn.backward")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Paper.card, in: Capsule())
                                .overlay(Capsule().strokeBorder(Paper.line))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Paper.accent)
                        .help("Put this one file back")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
                .onHover { hoveredChange = $0 ? change.id : (hoveredChange == change.id ? nil : hoveredChange) }
                .contextMenu {
                    if !change.undone { Button("Undo This File") { tidy.undo(change) } }
                    Button("Show in Finder") {
                        let candidates = change.undone ? [change.from, change.to] : [change.to, change.from]
                        if let path = candidates.first(where: { !$0.isEmpty && FileManager.default.fileExists(atPath: $0) }) {
                            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
                        }
                    }
                }
            }
            if batch.changes.count > 6 {
                Button(expanded ? "Show less" : "Show all \(batch.changes.count)") {
                    withAnimation(.snappy) { expanded.toggle() }
                }
                .buttonStyle(.plain).foregroundStyle(Paper.accent)
                .padding(14)
            }
        }
        .card(padding: 0)
    }
}
