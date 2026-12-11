import SwiftUI
import AppKit
import UniformTypeIdentifiers
import KippleCore

// MARK: - Tidy a folder: the desk

struct TidyView: View {
    let folder: TidyFolder
    @Environment(TidyModel.self) private var tidy
    @State private var width: CGFloat = 920

    var body: some View {
        let phase = tidy.phase(folder)
        let scale = min(1, max(0.55, width / DeskLayout.size.width))
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    TidyHeader(folder: folder)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            GeometryReader { g in
                                Color.clear
                                    .onAppear { width = g.size.width }
                                    .onChange(of: g.size.width) { _, w in width = w }
                            }
                        }
                    if tidy.settings == nil {
                        DestinationChooser()
                    } else {
                        DeskBoard(folder: folder)
                            .frame(width: DeskLayout.size.width, height: DeskLayout.size.height, alignment: .topLeading)
                            .scaleEffect(scale, anchor: .topLeading)
                            .frame(width: DeskLayout.size.width * scale, height: DeskLayout.size.height * scale, alignment: .topLeading)
                            .frame(maxWidth: .infinity)
                            .zIndex(1)
                        if phase == .ready || phase == .applying {
                            TidyChanges(folder: folder).id("changes")
                        }
                        if case .done = phase, !tidy.lastFailures.isEmpty {
                            Label("\(tidy.lastFailures.count) file\(tidy.lastFailures.count == 1 ? "" : "s") stayed put: \(tidy.lastFailures.prefix(2).joined(separator: "; "))",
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
            .onChange(of: tidy.folderFilter) { _, filter in
                guard filter != nil else { return }
                withAnimation(.easeInOut(duration: 0.45)) { proxy.scrollTo("changes", anchor: .top) }
            }
        }
        .background(Paper.background)
        .navigationTitle(folder.name)
    }
}

/// First use: where should sorted files go?
struct DestinationChooser: View {
    @Environment(TidyModel.self) private var tidy
    @State private var hovered: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Where should sorted files go?").font(.serif(22)).foregroundStyle(Paper.ink)
            Text("Kipple makes a folder for each kind of file (Invoices, Receipts, Travel…) in the place you choose.")
                .foregroundStyle(Paper.muted)
            HStack(alignment: .top, spacing: 14) {
                option(0, folders: ["Invoices", "Receipts"], title: "Folders in Documents",
                       example: "Documents › Invoices\nDocuments › Receipts", note: "Downloads and Desktop stay clean.") {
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
                Text(note).font(.caption).foregroundStyle(Paper.muted.opacity(0.8))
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
                Picker("Show", selection: $tidy.filter) {
                    ForEach(TidyFilter.allCases) { f in Text(f.rawValue).tag(f) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 440)

                let items = tidy.items(folder).filter { !tidy.flown.contains($0.id) }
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

    var body: some View {
        HStack(spacing: 12) {
            Button {
                tidy.toggle(item, in: folder)
            } label: {
                Image(systemName: item.isIncluded ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isIncluded ? Color.accentColor : Color.secondary.opacity(0.5))
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .help(item.isIncluded ? "Leave this file as it is" : "Include this file")

            Image(nsImage: TidyModel.icon(for: item.source))
                .resizable()
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 3) {
                if editing {
                    TextField("Name", text: $draft)
                        .textFieldStyle(.roundedBorder)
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
                        Text("was \(item.oldName)").strikethrough(false).foregroundStyle(.secondary)
                    }
                    switch item.status {
                    case .notSure:
                        Label("Not sure what this is, so it stays as it is", systemImage: "questionmark.circle")
                            .foregroundStyle(.orange)
                    case .ready, .nameKept:
                        Text(item.isRenamed ? "· \(item.insight.summary)" : item.insight.summary).foregroundStyle(.tertiary)
                    }
                }
                .font(.caption)
                .lineLimit(1)
            }
            Spacer(minLength: 12)
            if item.isMoved {
                Label(item.destinationFolder.lastPathComponent, systemImage: "folder.fill")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.1), in: Capsule())
                    .foregroundStyle(Color.accentColor)
            }
            Button {
                startEditing()
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            .help("Change the name")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .opacity(item.isIncluded ? 1 : 0.55)
        .hoverHighlight()
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.source]) }
            Button("Open") { NSWorkspace.shared.open(item.source) }
            Button("Change Name…") { startEditing() }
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

    private let candidateRoots = ["Downloads", "Desktop", "Documents", "Pictures", "Movies", "Music"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    (Text("Find ") + Text("duplicates").foregroundColor(.accentColor))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Text("Files with exactly the same content, even under different names. Kipple keeps one and moves the extra copies to the Trash, so you can put them back.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                roots
                switch tidy.duplicatePhase {
                case .reading:
                    HStack { ProgressView().controlSize(.small); Text("Comparing files…") }.card()
                case .done(let message):
                    Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(.green).card()
                default:
                    EmptyView()
                }
                if !tidy.duplicateGroups.isEmpty {
                    ForEach(tidy.duplicateGroups.prefix(200)) { group in
                        DuplicateGroupCard(group: group)
                    }
                } else if tidy.duplicatePhase == .ready {
                    Label("No duplicates found. Nice and tidy.", systemImage: "sparkles").card()
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: 1000)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .safeAreaInset(edge: .bottom) {
            if !tidy.duplicateGroups.isEmpty {
                let extras = tidy.duplicateGroups.reduce(0) { $0 + $1.files.count - 1 }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(extras) extra cop\(extras == 1 ? "y" : "ies") · \(tidy.duplicateWaste.byteString)").font(.headline)
                        Text("One copy of each file is always kept.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        tidy.removeDuplicates()
                    } label: {
                        HStack(spacing: 6) {
                            if !app.isPro { Image(systemName: "lock.fill") }
                            Text("Move \(extras) to Trash")
                        }
                        .padding(.horizontal, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 14)
                .background(.bar)
                .overlay(alignment: .top) { Divider() }
            }
        }
        .navigationTitle("Duplicates")
    }

    private var roots: some View {
        @Bindable var tidy = tidy
        return HStack(spacing: 8) {
            Text("Look in").foregroundStyle(.secondary)
            ForEach(candidateRoots, id: \.self) { name in
                let path = TidyFolder.home(name).path
                let on = tidy.duplicateRoots.contains(path)
                Button {
                    if on { tidy.duplicateRoots.remove(path) } else { tidy.duplicateRoots.insert(path) }
                } label: {
                    Text(name)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(on ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05), in: Capsule())
                        .foregroundStyle(on ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.plain)
            }
            Spacer()
            Button {
                tidy.findDuplicates()
            } label: {
                Label(tidy.duplicatePhase == .idle ? "Find Duplicates" : "Look Again", systemImage: "plus.square.on.square")
            }
            .buttonStyle(.borderedProminent)
            .disabled(tidy.duplicateRoots.isEmpty || tidy.duplicatePhase == .reading)
        }
    }
}

struct DuplicateGroupCard: View {
    let group: DuplicateGroup
    @Environment(TidyModel.self) private var tidy

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                CopiesStack(url: group.keep, count: group.files.count)
                VStack(alignment: .leading, spacing: 1) {
                    Text(group.keep.lastPathComponent).font(.headline).lineLimit(1).truncationMode(.middle)
                    Text("\(group.files.count) identical copies · \(group.size.byteString) each")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("+\(group.wastedBytes.byteString)").font(.headline.monospacedDigit()).foregroundStyle(.green)
            }
            .padding(14)
            Divider()
            ForEach(group.files) { file in
                let keep = (tidy.duplicateKeep[group.id] ?? group.keep) == file.url
                HStack(spacing: 10) {
                    Button {
                        tidy.duplicateKeep[group.id] = file.url
                    } label: {
                        Image(systemName: keep ? "largecircle.fill.circle" : "circle")
                            .foregroundStyle(keep ? Color.accentColor : Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Keep this copy")
                    VStack(alignment: .leading, spacing: 1) {
                        Text(file.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                        Text((file.url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
                    }
                    Spacer()
                    Text(keep ? "Keep" : "To Trash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(keep ? Color.green : Color.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .onTapGesture { tidy.duplicateKeep[group.id] = file.url }
                .contextMenu { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) } }
            }
        }
        .card(padding: 0)
    }
}

// MARK: - History

struct HistoryView: View {
    @Environment(TidyModel.self) private var tidy
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 6) {
                        (Text("Every change, ") + Text("undoable").foregroundColor(.accentColor))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                        Text("Undo puts files back where they were, under their old names.").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Storage Removal Log") { openWindow(id: WindowID.log) }
                }
                if tidy.batches.isEmpty {
                    ContentUnavailableView("Nothing changed yet", systemImage: "clock.arrow.circlepath",
                                           description: Text("When Kipple renames, sorts or removes something, it shows up here."))
                        .padding(.top, 40)
                }
                ForEach(tidy.batches) { batch in
                    BatchCard(batch: batch)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: 1000)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .task { await tidy.loadHistory() }
        .navigationTitle("History")
    }
}

struct BatchCard: View {
    let batch: ChangeBatch
    @Environment(TidyModel.self) private var tidy
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: batch.isFullyUndone ? "arrow.uturn.backward.circle.fill" : "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(batch.isFullyUndone ? Color.secondary : Color.green)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(batch.title).font(.headline)
                        if batch.isAutomatic {
                            Text("Auto").font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6).padding(.vertical, 1)
                                .background(Color.accentColor.opacity(0.14), in: Capsule())
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    Text("\(batch.changes.count) file\(batch.changes.count == 1 ? "" : "s") · \(batch.date.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if batch.isFullyUndone {
                    Text("Undone").foregroundStyle(.secondary)
                } else {
                    Button {
                        tidy.undo(batch)
                    } label: {
                        Label("Undo", systemImage: "arrow.uturn.backward")
                    }
                }
            }
            .padding(14)
            Divider()
            ForEach(batch.changes.prefix(expanded ? batch.changes.count : 6)) { change in
                HStack(spacing: 8) {
                    Image(nsImage: NSWorkspace.shared.icon(for: UTType(filenameExtension: (change.newName as NSString).pathExtension) ?? .data))
                        .resizable().frame(width: 20, height: 20)
                    if change.kind == .trash {
                        Text(change.oldName).lineLimit(1)
                        Image(systemName: "arrow.right").font(.caption).foregroundStyle(.tertiary)
                        Text("Trash").foregroundStyle(.secondary)
                    } else if change.oldName != change.newName {
                        Text(change.oldName).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        Image(systemName: "arrow.right").font(.caption).foregroundStyle(.tertiary)
                        Text(change.newName).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                            .foregroundStyle(change.undone ? Color.secondary : Color.accentColor)
                    } else {
                        Text(change.newName).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if let label = change.folderLabel {
                        Label(label, systemImage: change.kind == .trash ? "trash" : "folder.fill")
                            .font(.caption)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                }
                .strikethrough(change.undone, color: .secondary)
                .opacity(change.undone ? 0.55 : 1)
                .font(.callout)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .contextMenu {
                    if !change.undone { Button("Undo This File") { tidy.undo(change) } }
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: change.undone ? change.from : change.to)])
                    }
                }
            }
            if batch.changes.count > 6 {
                Button(expanded ? "Show less" : "Show all \(batch.changes.count)") {
                    withAnimation(.snappy) { expanded.toggle() }
                }
                .buttonStyle(.link)
                .padding(14)
            }
        }
        .card(padding: 0)
    }
}
