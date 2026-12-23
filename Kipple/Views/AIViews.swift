import SwiftUI
import AppKit
import KippleCore

// AI analysis: the Storage button, its notes, the consent sheet, Settings, and the pieces of the list and the
// detail sheet that show what the AI said. The AI only describes; the user chooses, and files go to the Trash.

// MARK: - The Storage screen button

/// "AI analysis" beside Clean up: the button, or while it runs, what it's doing and Cancel.
struct AIAnalysisControl: View {
    /// The button's words: "AI analysis" on the Storage header, "Ask AI about these" under the folders Kipple
    /// doesn't recognise. The same button either way.
    let title: String
    @Environment(AppModel.self) private var model

    init(title: String = "AI analysis") {
        self.title = title
    }

    var body: some View {
        if model.aiIsRunning {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(status)
                    .font(.callout)
                    .foregroundStyle(Paper.ink)
                    .lineLimit(1)
                    .contentTransition(.opacity)
                Button("Cancel") { model.cancelAIAnalysis() }
                    .buttonStyle(LineButtonStyle(compact: true))
                    .help("Stop AI analysis. Nothing is used until the AI answers.")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("AI analysis")
            .accessibilityValue(status)
        } else {
            Button {
                model.runAIAnalysis()
            } label: {
                Label(title, systemImage: model.isPro ? "sparkles" : "lock.fill")
            }
            .buttonStyle(LineButtonStyle())
            .disabled(!model.canStartAIAnalysis)
            .help(help)
            .accessibilityLabel(model.isPro ? title : "\(title), part of Kipple Pro")
            .accessibilityValue(model.aiCaption ?? "")
            .accessibilityHint("Explains the big folders Kipple doesn't recognise, in plain English.")
        }
    }

    private var status: String {
        if case .asking = model.aiPhase { return "Asking AI…" }
        // No scan yet: AI analysis looks at the Mac first (the progress bar above is that look).
        if model.phase == .scanning { return "Looking at your Mac first…" }
        return "Finding folders Kipple doesn't recognise…"
    }

    private var help: String {
        if !model.isPro { return "AI analysis is part of Kipple Pro: it explains the big folders Kipple doesn't recognise." }
        if model.aiUsedUp, let caption = model.aiCaption { return "This month's analyses are used. \(caption)." }
        if !model.aiEnabled { return "Explains the big folders Kipple doesn't recognise. Shows what's sent before anything is." }
        return "Asks AI about the big folders Kipple doesn't recognise. Nothing is removed unless you choose it."
    }
}

/// Under the button: "2 left this month", or "Next one on 1 January".
struct AICaption: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if !model.aiIsRunning, let caption = model.aiCaption {
            Text(caption)
                .font(.caption)
                .foregroundStyle(model.aiUsedUp ? Paper.amber : Paper.muted)
                .accessibilityHidden(true)   // the button says it as its value
        }
    }
}

/// A failed analysis (in plain words), or a friendly note, under the Storage header.
struct AINoticeCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if case .failed(let message) = model.aiPhase {
            notice(symbol: "exclamationmark.circle.fill", tint: Paper.amber, text: message, retry: true)
        } else if let note = model.aiNote, !model.aiIsRunning {
            notice(symbol: "sparkles", tint: Paper.accent, text: note, retry: false)
        }
    }

    private func notice(symbol: String, tint: Color, text: String, retry: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true)
            Text(text).foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if retry && model.canStartAIAnalysis {
                Button("Try Again") { model.runAIAnalysis() }
                    .buttonStyle(LineButtonStyle(compact: true))
            }
            Button {
                model.aiPhase = .idle
                model.aiNote = nil
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.borderless)
            .help("Hide")
            .accessibilityLabel("Hide")
        }
        .font(.callout)
        .card(padding: 12, radius: 12)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - What is sent

/// Exactly what goes to the license server (and on to Claude), and what never does.
struct AIPrivacyList: View {
    /// One column under the other (Settings), instead of side by side.
    var stacked = false

    static let sent = [
        "Up to 20 big folders: where they are, with your name taken out",
        "Their size, how many files, and the main file types",
        "When they last changed (the day only)",
        "Up to 8 file names from inside each",
        "Project files nearby, like package.json or .git",
        "Your license key and this Mac's scrambled ID, to check it's Pro",
        "While it's on, about once a day: the key and that ID only, to see how many analyses are left",
    ]

    static let notSent = [
        "What's inside your files",
        "Anything from Photos, Mail, Messages or your passwords",
        "Your name, your email, or your Mac's hardware ID",
    ]

    var body: some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 18))
        layout {
            column("What's sent", Self.sent, symbol: "checkmark.circle.fill", tint: Paper.accent)
            column("Never sent", Self.notSent, symbol: "xmark.circle.fill", tint: Paper.muted)
        }
    }

    private func column(_ title: String, _ lines: [String], symbol: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.headline).foregroundStyle(Paper.ink).accessibilityAddTraits(.isHeader)
            ForEach(lines, id: \.self) { line in
                Label {
                    Text(line).foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: symbol).foregroundStyle(tint)
                }
                .font(.callout)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Consent

/// The first press: what AI analysis does, what's sent and what isn't, and a yes before anything leaves the Mac.
struct AIConsentView: View {
    let analyzeAfter: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetScroller {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 16) {
                    SymbolTile(name: "sparkles", size: 52, tint: Paper.accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Turn on AI analysis?")
                            .font(.serif(26))
                            .foregroundStyle(Paper.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Kipple asks AI about the big folders it doesn't recognise. You see what each one is, whether it comes back by itself, and whether it's safe to remove.")
                            .foregroundStyle(Paper.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                FactRow(facts: [
                    Fact("sparkles", "3 analyses a month"),
                    Fact("hand.point.up.left.fill", "Nothing is removed unless you choose it", tint: Paper.amber),
                    Fact("arrow.uturn.backward", "Trash first, Put Back built in"),
                ])

                AIPrivacyList()
                    .padding(16)
                    .background(Paper.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Paper.line))

                Text("Folder descriptions are sent only when you press AI analysis. While it's on, Kipple checks about once a day how many are left (license key and this Mac's scrambled ID only). Kipple's server passes the descriptions to Claude, Anthropic's AI, and keeps only a count per Mac per month. Turn it off any time in Settings.")
                    .font(.caption)
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    Spacer()
                    Button("Not Now", action: close)
                        .buttonStyle(LineButtonStyle())
                        .keyboardShortcut(.cancelAction)
                    Button {
                        model.acceptAIConsent(analyze: analyzeAfter)
                    } label: {
                        Text(analyzeAfter ? "Turn On and Analyze" : "Turn On").padding(.horizontal, 4)
                    }
                    .buttonStyle(InkButtonStyle())
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(26)
        }
        .frame(width: 620)
        .background(Paper.background)
        .onExitCommand(perform: close)
    }

    private func close() {
        model.sheet = nil
        dismiss()
    }
}

// MARK: - Settings

/// Settings › AI analysis: on or off, what's left this month, and what is sent.
struct AISettingsSection: View {
    /// Opens a sheet on the main window (Settings is its own window).
    let show: @MainActor (ActiveSheet) -> Void
    @Environment(AppModel.self) private var model
    @State private var showingSent: Bool

    init(show: @escaping @MainActor (ActiveSheet) -> Void, expanded: Bool = false) {
        self.show = show
        _showingSent = State(initialValue: expanded)
    }

    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { model.aiEnabled }, set: { on in
                // On only after the sheet that says what's sent; off at once.
                if on { show(.aiConsent(analyzeAfter: false)) } else { model.aiEnabled = false }
            })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Turn on AI analysis")
                    Text("Explains the big folders Kipple doesn't recognise, in plain English. Only when you press AI analysis on the Storage screen.")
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
            } else if model.aiEnabled, let line = model.aiQuotaLine {
                Text(line).foregroundStyle(Paper.muted)
            }
            DisclosureGroup("What is sent?", isExpanded: $showingSent) {
                VStack(alignment: .leading, spacing: 10) {
                    AIPrivacyList(stacked: true)
                    Text("Folder descriptions go out only when you press AI analysis. The daily check sends no folders at all.")
                        .font(.caption).foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)
            }
        } header: {
            Text("AI analysis")
        }
    }
}

// MARK: - The list

/// "AI analysis" under the other sections: what was found and what to keep, each a row like any space hog.
struct AIResultsSection: View {
    let results: [CulpritResult]
    @Environment(AppModel.self) private var model

    var body: some View {
        if !results.isEmpty {
            let total = results.reduce(Int64(0)) { $0 + $1.totalBytes }
            let largest = results.map(\.totalBytes).max() ?? 1
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "AI analysis", subtitle: subtitle, trailing: total > 0 ? total.byteString : nil,
                              tint: CulpritCategory.aiAnalysis.color, symbol: "sparkles")
                VStack(spacing: 0) {
                    ForEach(results) { result in
                        CulpritRow(result: result, largest: largest)
                        if result.id != results.last?.id {
                            Divider().padding(.leading, 70)
                        }
                    }
                }
                .card(padding: 0)
            }
        }
    }

    private var subtitle: String {
        let when = model.aiAnalyzedAt.map { " Analyzed \($0.formatted(date: .long, time: .omitted))." } ?? ""
        // Right under "Kipple doesn't recognise these": the answers read as the next part of that story.
        if !model.unknownRows.isEmpty { return "What AI said about the folders above.\(when) You pick what goes." }
        return "Big folders Kipple doesn't recognise, explained by AI.\(when) You pick what goes."
    }
}

// MARK: - The detail sheet

/// What the AI said about a folder, in two or three words.
struct VerdictBadge: View {
    let verdict: AIVerdict

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .foregroundStyle(color)
            .background(color.opacity(0.13), in: Capsule())
            .fixedSize()
            .accessibilityLabel("AI says: \(text)")
    }

    private var text: String { Self.text(for: verdict) }

    /// "Comes back by itself · fairly sure": also what rows elsewhere read out to VoiceOver.
    static func text(for verdict: AIVerdict) -> String {
        let base: String = switch verdict.verdict {
        case .rebuildable: "Comes back by itself"
        case .notNeeded: "Not needed"
        case .keep: "Keep"
        case .unsure: "Not sure"
        }
        guard verdict.verdict != .unsure else { return base }
        switch verdict.confidence {
        case .high: return base
        case .medium: return base + " · fairly sure"
        case .low: return base + " · unsure"
        }
    }

    private var color: Color {
        if verdict.confidence == .low { return Paper.amber }
        switch verdict.verdict {
        case .rebuildable, .notNeeded: return Paper.accent
        case .keep: return Paper.guide
        case .unsure: return Paper.amber
        }
    }
}

/// Folders of one analysed candidate (a group of render bundles is one), shown together under one explanation.
struct AIItemGroup: Identifiable {
    let id: String
    let info: AIItemInfo?
    var items: [ScanItem]

    var bytes: Int64 { items.reduce(0) { $0 + $1.bytes } }
    var title: String { info?.verdict?.title ?? items.first?.title ?? "" }

    /// The AI's "what it is" and "comes back", as the item carries it (or from the answer itself).
    var explanation: String? {
        if let text = items.first?.explanation, !text.isEmpty { return text }
        guard let verdict = info?.verdict else { return nil }
        let text = [verdict.whatItIs, verdict.comesBack].filter { !$0.isEmpty }.joined(separator: " ")
        return text.isEmpty ? nil : text
    }

    /// Items in their order, gathered by the candidate they came from.
    static func groups(_ items: [ScanItem], info: (ScanItem) -> AIItemInfo?) -> [AIItemGroup] {
        var order: [String] = []
        var byKey: [String: AIItemGroup] = [:]
        for item in items {
            let found = info(item)
            let key = found.map { "candidate:" + $0.candidateID } ?? "item:" + item.id
            if byKey[key] == nil {
                order.append(key)
                byKey[key] = AIItemGroup(id: key, info: found, items: [])
            }
            byKey[key]?.items.append(item)
        }
        return order.compactMap { byKey[$0] }
    }
}

/// The head of a group in the detail sheet: what it is, the AI's word on it, and a tick for all of it.
struct AIGroupHeader: View {
    enum Ticked { case nothing, part, all }

    let group: AIItemGroup
    let selectable: Bool
    let ticked: Ticked
    let toggle: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if selectable {
                Image(systemName: ticked == .all ? "checkmark.circle.fill" : ticked == .part ? "minus.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(ticked == .nothing ? Paper.muted.opacity(0.6) : Paper.accent)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(group.title).font(.headline).foregroundStyle(Paper.ink)
                    if let verdict = group.info?.verdict { VerdictBadge(verdict: verdict) }
                }
                Text(countLine).font(.caption).foregroundStyle(Paper.muted)
                if let text = group.explanation {
                    Text(verbatim: text)
                        .font(.callout)
                        .foregroundStyle(Paper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let advice = group.info?.verdict?.advice, !advice.isEmpty, !(group.explanation ?? "").contains(advice) {
                    Text(verbatim: advice)
                        .font(.callout)
                        .foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            Text(group.bytes.byteString)
                .font(.callout.monospacedDigit().weight(.semibold))
                .foregroundStyle(Paper.ink)
        }
        .padding(14)
        .background(CulpritCategory.aiAnalysis.color.opacity(0.07))
        .contentShape(Rectangle())
        .onTapGesture { if selectable { toggle() } }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(traits)
        .accessibilityValue(selectable ? (ticked == .all ? "All selected" : ticked == .part ? "Some selected" : "Not selected") : "")
        .accessibilityAction { if selectable { toggle() } }
        .focusable(selectable, interactions: .activate)
        .onKeyPress(keys: [.space, .return]) { _ in
            guard selectable else { return .ignored }
            toggle()
            return .handled
        }
    }

    private var traits: AccessibilityTraits {
        guard selectable else { return [] }
        return ticked == .all ? [.isButton, .isSelected] : [.isButton]
    }

    private var countLine: String {
        let n = group.items.count
        let folders = "\(n) folder\(n == 1 ? "" : "s")"
        if let pattern = group.info?.pattern, !pattern.isEmpty { return "\(folders) named \(pattern)" }
        return folders
    }
}

/// Under the list in the detail sheet: AI can be wrong, and nothing goes without a tick.
struct AIFootnote: View {
    var body: some View {
        Label {
            Text("Answers from AI can be wrong. Kipple never removes anything you don't tick, and everything goes to the Trash first.")
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "sparkles").foregroundStyle(CulpritCategory.aiAnalysis.color)
        }
        .font(.caption)
        .foregroundStyle(Paper.muted)
    }
}
