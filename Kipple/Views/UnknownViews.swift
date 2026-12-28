import SwiftUI
import AppKit
import KippleCore

// "Kipple doesn't recognise these": the big folders nothing on Kipple's list explains, found after every scan, free.
// Kipple doesn't know what they are, so it never offers to remove them here. "Ask AI about these" (AI analysis,
// Pro) says what each one is; its answers then show on these rows and in the AI analysis section below.

/// What a row here offers. Nothing that removes: removal happens only in AI analysis's own section, after asking.
enum UnknownFolderAction: Hashable {
    /// Opens what AI analysis said about these folders (its detail sheet).
    case whatAISaid(culpritID: String)
    case showInFinder
}

/// "~/Movies/Exports": the home folder as ~, like Finder's path bar (it's the user's own screen, so names stay).
enum FolderPath {
    static func display(_ url: URL) -> String {
        let path = AppModel.normalizedPath(url)
        let home = AppModel.normalizedPath(FileManager.default.homeDirectoryForCurrentUser)
        if path == home { return "~" }
        if path.hasPrefix(home + "/") { return "~" + path.dropFirst(home.count) }
        // Screenshots use a sample home (/Users/anna).
        let parts = path.split(separator: "/").map(String.init)
        if parts.count >= 2, parts[0] == "Users", parts[1] != "Shared" {
            return parts.count == 2 ? "~" : "~/" + parts.dropFirst(2).joined(separator: "/")
        }
        return path
    }
}

/// The section, between the catalog's sections and AI analysis's answers. Same shape as `RiskSection`: a header
/// with its total, then one card of rows; the AI analysis button closes the card.
struct UnknownFoldersSection: View {
    /// The rows to show (the search field may have narrowed them).
    let rows: [UnknownFolderRow]
    @Environment(AppModel.self) private var model

    static let title = "Kipple doesn't recognise these"
    static let subtitle = "Big folders that aren't on Kipple's list. Kipple doesn't know what they are, so it doesn't offer to remove them."
    static let symbol = "questionmark.folder.fill"
    /// The same section once AI has answered for every folder in it.
    static let answeredTitle = "What AI said"
    static let answeredSubtitle = "Big folders that aren't on Kipple's list, explained by AI. Click one to read more. Nothing goes unless you choose it."

    /// AI has answered for everything here it may be asked about. (Right after a scan the answers' names are here before
    /// the answers are: Kipple is looking inside those folders again.)
    private var allAnswered: Bool {
        func answered(_ row: UnknownFolderRow) -> Bool {
            row.aiCulpritID != nil || (model.aiIsRestoring && row.ai?.verdict != nil)
        }
        return rows.contains(where: answered) && rows.allSatisfy { answered($0) || $0.privateApp != nil }
    }
    /// Something here AI may be asked about.
    private var canAsk: Bool { AIServices.isOffered && rows.contains { $0.privateApp == nil } }

    var body: some View {
        if !rows.isEmpty {
            let total = rows.reduce(Int64(0)) { $0 + $1.bytes }
            let largest = rows.map(\.bytes).max() ?? 1
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: allAnswered ? Self.answeredTitle : Self.title,
                              subtitle: allAnswered ? Self.answeredSubtitle : Self.subtitle,
                              trailing: total > 0 ? total.byteString : nil,
                              tint: allAnswered ? CulpritCategory.aiAnalysis.color : Paper.guide,
                              symbol: allAnswered ? "sparkles" : Self.symbol)
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        UnknownFolderRowView(row: row, largest: largest)
                        if canAsk || row.id != rows.last?.id { Divider().padding(.leading, 70) }
                    }
                    if canAsk { AskAIStrip(allAnswered: allAnswered) }
                }
                .card(padding: 0)
            }
        } else if model.unknownRows.isEmpty && model.unknownPhase == .looking && model.phase != .scanning {
            // Right after a scan, for a little while: say what's happening instead of leaving a gap.
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: Self.title, tint: Paper.guide, symbol: Self.symbol)
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Looking for big folders that aren't on Kipple's list…")
                        .foregroundStyle(Paper.muted)
                }
                .font(.callout)
                .card(padding: 12, radius: 12)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// One big folder, or a set of look-alike folders in one place. Laid out like `CulpritRow` (tile, name, count,
/// one line, share bar, size, a small pill button), with no Clean or Review button: Kipple doesn't know what it is.
struct UnknownFolderRowView: View {
    let row: UnknownFolderRow
    let largest: Int64
    @Environment(AppModel.self) private var model

    /// Every action a row offers (the flow test checks none of them removes anything).
    static func actions(for row: UnknownFolderRow) -> [UnknownFolderAction] {
        var out: [UnknownFolderAction] = []
        if let id = row.aiCulpritID { out.append(.whatAISaid(culpritID: id)) }
        out.append(.showInFinder)
        return out
    }

    private var verdict: AIVerdict? { row.ai?.verdict }
    private var tint: Color { verdict == nil ? Paper.guide : CulpritCategory.aiAnalysis.color }
    private var place: String { FolderPath.display(row.candidate.url) }

    /// "6 folders named bundle-*" (or files, for "clip-*.mp4").
    private var groupName: String {
        let pattern = row.candidate.pattern ?? "*"
        let ext = (pattern as NSString).pathExtension
        let noun = !ext.isEmpty && ext.contains(where: \.isLetter) ? "files" : "folders"
        return "\(row.members.count) \(noun) named \(pattern)"
    }

    private var title: String {
        if let app = row.privateApp { return app }
        if let verdict { return verdict.title }
        return row.isGroup ? groupName : row.candidate.url.lastPathComponent
    }

    /// Where it is (and, once AI has named a group, what the group is), and when it last changed.
    private var detail: String {
        var line = place
        if row.isGroup { line = verdict == nil ? "In \(place)" : "\(groupName) in \(place)" }
        if row.privateApp != nil { line = "Private, never sent to AI · " + line }
        if let date = row.candidate.newestModification {
            line += " · changed \(date.formatted(date: .abbreviated, time: .omitted))"
        }
        return line
    }

    var body: some View {
        HStack(spacing: 14) {
            SymbolTile(name: row.privateApp != nil ? "lock.fill" : verdict != nil ? "sparkles" : row.isGroup ? "square.stack.3d.down.right.fill" : "folder.fill",
                       size: 42, tint: tint)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(verbatim: title).font(.headline).lineLimit(1).truncationMode(.middle)
                    if let verdict { VerdictBadge(verdict: verdict, kept: row.isKept) }
                }
                Text(verbatim: detail)
                    .foregroundStyle(Paper.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if largest > 0 {
                    ShareBar(fraction: Double(row.bytes) / Double(largest), color: tint)
                        .frame(maxWidth: 240)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 16)
            VStack(alignment: .trailing, spacing: 8) {
                Text(row.bytes.byteString)
                    .font(.title3.monospacedDigit().weight(.semibold))
                HStack(spacing: 6) {
                    ForEach(Self.actions(for: row), id: \.self) { action in
                        button(for: action)
                    }
                }
            }
            // The chevron column every list row has, so sizes and buttons line up with the rows above. Shown once
            // the row opens something (what AI said); until then its room is kept, empty.
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Paper.muted)
                .opacity(row.aiCulpritID == nil ? 0 : 1)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .hoverHighlight()
        .onTapGesture { openWhatAISaid() }
        .help(row.isGroup ? "\(groupName) in \(place)" : place)
        .contextMenu {
            Button("Show in Finder") { showInFinder() }
            Button("Copy Path") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(row.candidate.url.path, forType: .string)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityText)
    }

    /// A row AI has answered for opens that answer, like a click on any other list row opens its details.
    private func openWhatAISaid() {
        if let id = row.aiCulpritID { model.openAIAnswer(id, at: row.members) }
    }

    @ViewBuilder private func button(for action: UnknownFolderAction) -> some View {
        switch action {
        case .whatAISaid(let id):
            // "Review…" where there's something to choose, like every other row; "See why" where Kipple keeps it.
            Button(id == AIFindings.reviewCulpritID ? "Review…" : "See why") { model.openAIAnswer(id, at: row.members) }
                .buttonStyle(LineButtonStyle(compact: true))
                .help("What AI analysis said about \(row.isGroup ? "these folders" : "this folder")")
        case .showInFinder:
            Button("Show in Finder") { showInFinder() }
                .buttonStyle(LineButtonStyle(compact: true))
                .help("Opens Finder with \(row.isGroup ? "these folders" : "this folder") selected")
        }
    }

    private func showInFinder() {
        // A group's members sit side by side in one folder: Finder selects them all there.
        let urls = row.isGroup ? Array(row.members.prefix(200)) : [row.candidate.url]
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    private var accessibilityText: String {
        var parts = [title, row.bytes.byteString]
        if row.isKept { parts.append("Kipple keeps this") } else if let verdict { parts.append("AI says: \(VerdictBadge.text(for: verdict))") }
        parts.append(detail)
        return parts.joined(separator: ", ")
    }
}

/// The card's last row: AI analysis, offered for exactly these folders. The same button as on the Storage header
/// (`AIAnalysisControl`, with its lock for Free, and its level and balance underneath), on the tint AI analysis's
/// group headers use in the detail sheet.
struct AskAIStrip: View {
    /// Every folder here already has an AI answer: offer to ask again instead.
    let allAnswered: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: "sparkles")
                .font(.title3)
                .foregroundStyle(CulpritCategory.aiAnalysis.color)
                .frame(width: 42)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(allAnswered ? "AI analysis has looked at these" : "Want to know what they are?")
                    .font(.headline)
                    .foregroundStyle(Paper.ink)
                Text(caption)
                    .font(.callout)
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 5) {
                AIAnalysisControl(title: allAnswered ? "Ask AI again" : "Ask AI about these")
                AICaption()
            }
            // The rows' chevron column, kept empty, so this button lines up with theirs.
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .hidden()
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(CulpritCategory.aiAnalysis.color.opacity(0.07),
                    in: UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 14, bottomTrailingRadius: 14,
                                               topTrailingRadius: 0, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private var caption: String {
        if allAnswered { return "Folders change. Ask again after big changes, like a finished project." }
        if !model.isPro { return "AI analysis says what each one is and whether it's safe to remove. Part of Kipple Pro." }
        return "AI analysis says what each one is and whether it's safe to remove. Nothing goes unless you choose it."
    }
}
