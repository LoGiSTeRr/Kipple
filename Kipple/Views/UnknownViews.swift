import SwiftUI
import AppKit
import KippleCore

// "Kipple doesn't recognize these": the big folders nothing on Kipple's list explains, found after every scan, free.
// Kipple doesn't know what they are, so it never offers to remove them here. "Ask AI about these" (AI analysis,
// Pro) says what each one is; its answers then show on these rows, and a click opens AI analysis's detail sheet.

/// What a row here offers. Nothing that removes: removal happens only in AI analysis's own sheet, after asking.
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

/// The section, under the catalog's sections: the folders, and AI's answers once there are any. Same shape as `RiskSection`: a header
/// with its total, then one card of rows; the AI analysis button closes the card.
struct UnknownFoldersSection: View {
    /// The rows to show (the search field may have narrowed them).
    let rows: [UnknownFolderRow]
    @Environment(AppModel.self) private var model

    static let title = "Kipple doesn't recognize these"
    static let subtitle = "Big folders that aren't on Kipple's list. Kipple doesn't know what they are, so it doesn't offer to remove them."
    static let symbol = "questionmark.folder.fill"
    /// The same section once AI has answered for every folder in it.
    static let answeredTitle = "What AI said"

    /// AI has answered for everything here it may be asked about. (Right after a scan the answers' names are here before
    /// the answers are: Kipple is looking inside those folders again.)
    private var allAnswered: Bool { someAnswered && rows.allSatisfy { answered($0) || !$0.canAskAI } }
    private var someAnswered: Bool { rows.contains(where: answered) }
    private func answered(_ row: UnknownFolderRow) -> Bool {
        row.aiCulpritID != nil || (model.aiIsRestoring && row.ai?.verdict != nil)
    }

    /// What these are and, once AI has answered, how much of it can go.
    private var subtitle: String {
        guard someAnswered else { return Self.subtitle }
        let start = allAnswered ? "Big folders that aren't on Kipple's list, explained by AI."
            : "Big folders that aren't on Kipple's list. AI has explained some of them."
        // Not while the search field narrows the list: the number is for all of it.
        if rows.count == model.unknownRows.count,
           let bytes = model.result(id: AIFindings.reviewCulpritID)?.totalBytes, bytes > 0 {
            return start + " It says \(bytes.byteString) can go. You choose: click one to read more."
        }
        return start + " Click one to read more. Nothing goes unless you choose it."
    }
    /// Something here AI may be asked about. Not while the search field hides some: AI is asked about all of them.
    private var canAsk: Bool {
        AIServices.isOffered && rows.count == model.unknownRows.count && rows.contains(where: \.canAskAI)
    }

    var body: some View {
        if !rows.isEmpty {
            let total = rows.reduce(Int64(0)) { $0 + $1.bytes }
            let largest = rows.map(\.bytes).max() ?? 1
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: allAnswered ? Self.answeredTitle : Self.title,
                              subtitle: subtitle,
                              trailing: total > 0 ? total.byteString : nil,
                              tint: allAnswered ? CulpritCategory.aiAnalysis.color : Paper.guide,
                              symbol: allAnswered ? "sparkles" : Self.symbol)
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        UnknownFolderRowView(row: row, largest: largest)
                        if canAsk || row.id != rows.last?.id { Divider().padding(.leading, 70) }
                    }
                    if canAsk { AskAIStrip(allAnswered: allAnswered, someAnswered: someAnswered) }
                }
                .card(padding: 0)
                AINoticeCard()   // the same as at the top of the page, which is out of sight from here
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
        let noun = !ext.isEmpty && ext.contains(where: \.isLetter) ? "file" : "folder"
        return "\(row.members.count) \(noun)\(row.members.count == 1 ? "" : "s") named \(pattern)"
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
        if row.privateApp != nil {
            line = "Private, never sent to AI · " + line
        } else if row.isLeftOut {
            line = "Left out of AI analysis · " + line
        }
        if let date = row.candidate.newestModification {
            line += " · changed \(date.formatted(date: .abbreviated, time: .omitted))"
        }
        return line
    }

    var body: some View {
        HStack(spacing: 14) {
            SymbolTile(name: !row.canAskAI ? "lock.fill" : verdict != nil ? "sparkles" : row.isGroup ? "square.stack.3d.down.right.fill" : "folder.fill",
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
                    if canLeaveOut {
                        // The same "more" button as in the detail sheet's corner.
                        Menu {
                            leaveOutButton
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .help("More")
                        .accessibilityLabel("More about \(title)")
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
            if canLeaveOut {
                Divider()
                leaveOutButton
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityText)
    }

    /// Private apps' folders are never sent anyway.
    private var canLeaveOut: Bool { AIServices.isOffered && row.privateApp == nil }

    @ViewBuilder private var leaveOutButton: some View {
        if row.isLeftOut {
            Button("Include in AI Analysis") { model.includeInAI(row) }
        } else {
            Button("Leave Out of AI Analysis") { model.leaveOutOfAI(row) }
        }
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
/// (`AIAnalysisControl`, with its lock once Free has had its one, and its level and balance underneath), on the tint AI analysis's
/// group headers use in the detail sheet.
struct AskAIStrip: View {
    /// Every folder here already has an AI answer: offer to ask again instead.
    let allAnswered: Bool
    /// Some do: the question is about the rest.
    let someAnswered: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: "sparkles")
                .font(.title3)
                .foregroundStyle(CulpritCategory.aiAnalysis.color)
                .frame(width: 42)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(allAnswered ? "AI analysis has looked at these" : someAnswered ? "Want to know what the rest are?" : "Want to know what they are?")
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
        if allAnswered { return lastTime + "Ask again after big changes, like a finished project." }
        if someAnswered && model.isPro { return lastTime + "Ask again and AI looks at all of these. Nothing goes unless you choose it." }
        if model.aiFreeAvailable { return "AI analysis says what each one is and whether it's safe to remove. You choose what goes." }
        if !model.isPro { return "AI analysis says what each one is and whether it's safe to remove. You choose what goes. Part of Kipple Pro." }
        return "AI analysis says what each one is and whether it's safe to remove. Nothing goes unless you choose it."
    }

    /// "Analyzed December 28, 2026. Used 1 credit. " (what's left is right under the button).
    private var lastTime: String {
        guard let date = model.aiAnalyzedAt else { return "" }
        return "Analyzed \(date.formatted(date: .long, time: .omitted)). " + (model.aiLastRun.map { $0.used + ". " } ?? "")
    }
}
