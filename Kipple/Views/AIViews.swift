import SwiftUI
import AppKit
import KippleCore

// AI analysis: the Storage button and its level, its notes, the consent and credits sheets, Settings, and the pieces
// of the list and the detail sheet that show what the AI said. The AI only describes; the user chooses, and files go to the Trash.

// MARK: - The Storage screen button

/// "AI analysis" beside Clean up: the button, or while it runs, what it's doing and Cancel.
struct AIAnalysisControl: View {
    /// The button's words: "AI analysis" on the Storage header, "Ask AI about these" under the folders Kipple
    /// doesn't recognize. The same button either way.
    let title: String
    @Environment(AppModel.self) private var model
    /// The answer takes longer than it usually does: say so, so it doesn't look stuck.
    @State private var slow = false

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
                    .help(model.isPro ? "Stop AI analysis. Nothing is charged until the AI answers." : "Stop AI analysis")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("AI analysis")
            .accessibilityValue(status)
            .task(id: model.aiPhase == .asking) {
                slow = false
                guard model.aiPhase == .asking else { return }
                try? await Task.sleep(for: .seconds(45))
                if !Task.isCancelled { slow = true }
            }
        } else {
            Button {
                model.runAIAnalysis()
            } label: {
                Label(title, systemImage: open ? "sparkles" : "lock.fill")
            }
            .buttonStyle(LineButtonStyle())
            .disabled(!model.canStartAIAnalysis)
            .help(help)
            .accessibilityLabel(open ? title : "\(title), part of Kipple Pro")
            .accessibilityValue(accessibilityValue)
            .accessibilityHint("Explains the big folders Kipple doesn't recognize, in plain English.")
        }
    }

    /// No lock: Pro, or the free one is still there.
    private var open: Bool { model.isPro || model.aiFreeAvailable }

    private var status: String {
        if case .asking = model.aiPhase {
            // What real answers about 18 folders took: 16 to 20 seconds on Quick, 26 to 31 on Deep.
            return slow ? "AI is still thinking…" : "Asking AI, about \(model.aiAskingLevel == .deep ? 30 : 20) seconds…"
        }
        // No scan yet: AI analysis looks at the Mac first (the progress bar above is that look).
        if model.phase == .scanning { return "Looking at your Mac first…" }
        return "Finding unknown folders…"
    }

    private var help: String {
        if model.aiFreeAvailable { return "Explains the big folders Kipple doesn't recognize. Your first one is free. Shows what's sent before anything is." }
        if !model.isPro { return "Your free AI analysis is used. More are part of Kipple Pro." }
        if !model.aiEnabled { return "Explains the big folders Kipple doesn't recognize. Shows what's sent before anything is." }
        if model.aiOutOfCredits { return "Your AI credits are used up. Shows the ways to carry on." }
        return "Asks AI about the big folders Kipple doesn't recognize. Nothing is removed unless you choose it."
    }

    /// "Quick, 287 credits": the level and the balance the caption under the button shows.
    private var accessibilityValue: String {
        if model.aiFreeAvailable { return "The first one is free" }
        guard model.isPro, model.aiEnabled else { return "" }
        let level = model.aiLevelInfo(model.aiLevel).label
        return model.aiCaption.map { "\(level), \($0)" } ?? level
    }
}

/// Under the button: the level and the balance ("Quick · 287 credits", or "Quick · Own API key"), in the caption
/// style the button has always had under it. A click opens the choice between Quick and Deep. Without Pro: that the
/// first one is free, while it is.
struct AICaption: View {
    @Environment(AppModel.self) private var model
    @State private var choosing = false

    var body: some View {
        if !model.aiIsRunning, model.aiFreeAvailable {
            Text("The first one is free")
                .font(.caption)
                .foregroundStyle(Paper.muted)
                .accessibilityHidden(true)   // the button above says it
        } else if !model.aiIsRunning, model.isPro, model.aiEnabled {
            let level = model.aiLevelInfo(model.aiLevel)
            Button {
                choosing = true
            } label: {
                HStack(spacing: 3) {
                    Text(verbatim: model.aiCaption.map { "\(level.label) · \($0)" } ?? level.label)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                }
                .font(.caption)
                .foregroundStyle(model.aiOutOfCredits ? Paper.amber : Paper.muted)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Choose how closely AI looks: Quick or Deep")
            .popover(isPresented: $choosing, arrowEdge: .bottom) {
                AILevelChooser { choosing = false }
                    .environment(model)
            }
            .accessibilityLabel("Level: \(level.label), \(CreditsText.about(level))")
            .accessibilityValue(model.aiCaption ?? "")
            .accessibilityHint("Choose Quick or Deep")
        }
    }
}

/// The caption's popover: Quick or Deep, what each one typically costs, and what's left. Laid out like the jar's
/// popovers (`JarInfoView`), with the tick of AI analysis's group headers.
struct AILevelChooser: View {
    let done: () -> Void
    @Environment(AppModel.self) private var model

    init(done: @escaping () -> Void = {}) {
        self.done = done
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How closely should AI look?")
                .font(.serif(20))
                .foregroundStyle(Paper.ink)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 4) {
                ForEach(AILevel.allCases, id: \.self) { level in
                    row(level)
                }
            }
            Text(footnote)
                .font(.caption)
                .foregroundStyle(Paper.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout)
        .padding(18)
        .frame(width: 340)
    }

    private func row(_ level: AILevel) -> some View {
        let info = model.aiLevelInfo(level)
        let selected = model.aiLevel == level
        return Button {
            model.aiLevel = level
            done()
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Paper.accent : Paper.muted.opacity(0.6))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(info.label).font(.headline).foregroundStyle(Paper.ink)
                        Spacer(minLength: 8)
                        Text(model.aiOwnKeyActive ? "Your own key" : CreditsText.about(info))
                            .font(.caption)
                            .foregroundStyle(Paper.muted)
                    }
                    Text(Self.blurb(level))
                        .foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(10)
            .background(selected ? Paper.accent.opacity(0.07) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(info.label), \(model.aiOwnKeyActive ? "uses your own key" : CreditsText.about(info))")
        .accessibilityHint(Self.blurb(level))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : [.isButton])
    }

    static func blurb(_ level: AILevel) -> String {
        switch level {
        case .quick: "Right for most folders. The usual choice."
        case .deep: "Looks more carefully at unusual or mixed folders. Takes a little longer."
        }
    }

    private var footnote: String {
        if model.aiOwnKeyActive { return "With your own key, Anthropic bills your account instead of using credits." }
        let left = model.aiCredits.map { "You have \(CreditsText.count($0.remaining)). " } ?? ""
        return left + "An analysis is charged for what it really uses, and nothing if it fails."
    }
}

/// A failed analysis (in plain words), or a friendly note, under the Storage header.
struct AINoticeCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.aiIsRunning, model.aiRunKind == .firstLook, model.phase != .scanning {
            AIWorkingCard()
        } else if case .failed(let message) = model.aiPhase {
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
            if model.aiNoteOpens != nil {
                Button("See What AI Found") { model.openAIAnswers() }
                    .buttonStyle(InkButtonStyle(compact: true))
            }
            if retry && model.canStartAIAnalysis {
                Button("Try Again") { model.runAIAnalysis() }
                    .buttonStyle(LineButtonStyle(compact: true))
            }
            if retry {
                Button("Tell Daniel") { model.support.start(with: "AI analysis stopped with: \(text)\n\n") }
                    .buttonStyle(.plain).foregroundStyle(Paper.accent)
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

/// The first look with AI, after a scan: what AI is doing right now, in the place its answer will have.
struct AIWorkingCard: View {
    @Environment(AppModel.self) private var model
    /// The answer takes longer than it usually does: say so, so it doesn't look stuck.
    @State private var slow = false

    var body: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            (Text(title).foregroundStyle(Paper.ink) + Text(" " + detail).foregroundStyle(Paper.muted))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button("Cancel") { model.cancelAIAnalysis() }
                .buttonStyle(LineButtonStyle(compact: true))
                .help("Stop AI analysis")
        }
        .font(.callout)
        .card(padding: 12, radius: 12)
        .accessibilityElement(children: .contain)
        .task(id: model.aiPhase == .asking) {
            slow = false
            guard model.aiPhase == .asking else { return }
            try? await Task.sleep(for: .seconds(45))
            if !Task.isCancelled { slow = true }
        }
    }

    private var title: String {
        guard case .asking = model.aiPhase else { return "Now AI takes a look." }
        let count = model.aiAskingCount
        return "AI is explaining \(count) big folder\(count == 1 ? "" : "s")."
    }

    private var detail: String {
        guard case .asking = model.aiPhase else { return "Kipple is picking the big folders it doesn't know." }
        return slow ? "It's still thinking." : "About 20 seconds. You can look around meanwhile."
    }
}

/// Under the jar, for anyone who hasn't said yet whether AI may look too: one question, one click. What AI gets is said
/// right there, like on the welcome screen.
struct AIScanCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            SymbolTile(name: "sparkles", size: 46, tint: Paper.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline).foregroundStyle(Paper.ink)
                Text(text)
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("See exactly what's sent") { model.sheet = .aiConsent(analyzeAfter: true) }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Paper.accent)
            }
            Spacer(minLength: 8)
            Button("Not Now") { model.closeAIQuestion() }
                .buttonStyle(LineButtonStyle())
                .help("The AI analysis button stays at the top")
            Button(model.isPro ? "Use AI" : "Explain for Free") { model.useAIWithScan() }
                .buttonStyle(InkButtonStyle())
        }
        .card()
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Paper.accent.opacity(0.25), lineWidth: 1))
        .accessibilityElement(children: .contain)
    }

    /// With the real number, as soon as Kipple knows it.
    private var title: String {
        let count = model.phase != .scanning && model.unknownPhase == .done
            ? model.unexplainedUnknownRows.filter(\.canAskAI).count : 0
        guard count > 0 else { return "Should AI explain your big folders too?" }
        return "Kipple doesn't know \(count) of your big folders. AI can explain \(count == 1 ? "it" : "them")."
    }

    private var text: String {
        let sent = "It's Anthropic's Claude, and it gets their place, their size and a few file names, never what's inside your files."
        return model.isPro
            ? "AI says what each one is and whether it can go, and does the same for new ones after every scan. \(sent) About 1 credit, and none when nothing's new."
            : "AI says what each one is and whether it can go. \(sent) The first time is free."
    }
}

// MARK: - What is sent

/// Exactly what goes to the license server (and on to Claude), and what never does.
struct AIPrivacyList: View {
    /// One column under the other (Settings), instead of side by side.
    var stacked = false
    /// The free analysis, without Pro: no license key, no credits to look up.
    var free = false

    static let folders = [
        "Up to 20 big folders: where they are, with your name taken out",
        "Their size, how many files, and the main file types",
        "When they last changed (the day only)",
        "Up to 8 file names from inside each",
        "Project files nearby, like package.json or .git",
    ]

    static let sent = folders + [
        "Your license key and this Mac's scrambled ID, to check it's Pro and use your credits",
        "While it's on, about once a day: the key and that ID only, to show your credits",
    ]

    static let sentFree = folders + [
        "This Mac's scrambled ID, so the free analysis counts once",
    ]

    static let notSent = [
        "What's inside your files",
        "Anything from Photos, mail and messaging apps, wallets or password managers",
        "Any folder you leave out: the ••• menu beside it in the list",
        "Your name, your email, or your Mac's hardware ID",
    ]

    var body: some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 18))
        layout {
            column("What's sent", free ? Self.sentFree : Self.sent, symbol: "checkmark.circle.fill", tint: Paper.accent)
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
/// Without Pro, the same sheet for the one free analysis: nothing is turned on, and less is sent.
struct AIConsentView: View {
    let analyzeAfter: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var free: Bool { !model.isPro }

    var body: some View {
        SheetScroller {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 16) {
                    SymbolTile(name: "sparkles", size: 52, tint: Paper.accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(free ? "Your first AI analysis is free" : "Turn on AI analysis?")
                            .font(.serif(26))
                            .foregroundStyle(Paper.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Kipple asks AI about the big folders it doesn't recognize. You see what each one is, whether it comes back by itself, and whether it's safe to remove. \(levelsLine)")
                            .foregroundStyle(Paper.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                FactRow(facts: [
                    Fact("sparkles", free ? "One free analysis on this Mac" : "\((model.aiCredits?.included ?? 300).formatted()) AI credits included"),
                    Fact("hand.point.up.left.fill", "Nothing is removed unless you choose it", tint: Paper.amber),
                    Fact("arrow.uturn.backward", "Trash first, Put Back built in"),
                ])

                AIPrivacyList(free: free)
                    .padding(16)
                    .background(Paper.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Paper.line))

                Text(free
                     ? "Nothing is sent until you press \(yes). Kipple's server passes the descriptions to Claude, Anthropic's AI, and keeps only that this Mac has had its free analysis."
                     : "Nothing is sent until you press \(yes). After each scan, Kipple then asks AI about what's new: about 1 credit, and none when nothing's new. In Settings you can keep it to the AI analysis button. While it's on, Kipple checks about once a day how many credits are left (license key and this Mac's scrambled ID only). Kipple's server passes the descriptions to Claude, Anthropic's AI, and keeps only your credit balance. Turn it off any time in Settings.")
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
                        Text(yes).padding(.horizontal, 4)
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

    /// What the yes button says. Before the first scan it starts that scan, with AI.
    private var yes: String {
        if !model.hasSeenWelcome { return "Start with AI" }
        return free ? "Analyze for Free" : analyzeAfter ? "Turn On and Analyze" : "Turn On"
    }

    /// "Each analysis uses about 1 credit on Quick, or about 13 on Deep."
    private var levelsLine: String {
        if free { return "An answer usually takes about half a minute." }
        let quick = model.aiLevelInfo(.quick), deep = model.aiLevelInfo(.deep)
        return "Each analysis uses \(CreditsText.about(quick)) on \(quick.label), or about \(deep.estimate.formatted()) on \(deep.label). An answer usually takes about half a minute."
    }

    private func close() {
        model.sheet = nil
        dismiss()
    }
}

// MARK: - Out of credits

/// Out of AI credits (or a credits code from a link): the ways on, as rows in one card like the Storage list's.
/// Laid out like the consent sheet: the tile and serif title, the choices, then the small print.
struct AICreditsView: View {
    let reason: AICreditsReason
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var code: String
    @State private var redeemBusy = false
    @State private var redeemError: String?
    @State private var addingKey: Bool
    @State private var typedKey: String
    /// What just worked (credits added, or the key), with the way to carry on.
    @State private var done: String?

    /// The extra values let screenshots show the code field with an error, and the key field open.
    init(reason: AICreditsReason, redeemError: String? = nil, addingKey: Bool = false, typedKey: String = "") {
        self.reason = reason
        if case .redeem(let code) = reason { _code = State(initialValue: code ?? "") } else { _code = State(initialValue: "") }
        _redeemError = State(initialValue: redeemError)
        _addingKey = State(initialValue: addingKey)
        _typedKey = State(initialValue: typedKey)
    }

    private var level: AILevel? {
        if case .outOfCredits(let level) = reason { return level }
        return nil
    }

    var body: some View {
        SheetScroller {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 16) {
                    SymbolTile(name: "sparkles", size: 52, tint: Paper.accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.serif(26))
                            .foregroundStyle(Paper.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text(subtitle)
                            .foregroundStyle(Paper.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let done {
                    doneBox(done)
                }

                VStack(spacing: 0) {
                    if let quick = quickInstead {
                        row(symbol: "sparkles", tint: CulpritCategory.aiAnalysis.color,
                            title: "Run a Quick analysis instead",
                            detail: "About \(CreditsText.count(quick.estimate)). You have \(CreditsText.count(model.aiCredits?.remaining ?? 0)) left.") {
                            Button("Run Quick") { model.runAIAnalysisAfterSheet(level: .quick) }
                                .buttonStyle(LineButtonStyle(compact: true))
                        }
                        Divider().padding(.leading, 70)
                    }
                    buyRow
                    if level != nil {
                        Divider().padding(.leading, 70)
                        ownKeyRow
                        Divider().padding(.leading, 70)
                        row(symbol: "internaldrive", tint: Paper.guide, title: "Keep going without AI",
                            detail: "Scans, cleaning and the list of folders Kipple doesn't recognize never use credits.") {
                            Button("Keep Going", action: close)
                                .buttonStyle(LineButtonStyle(compact: true))
                                .keyboardShortcut(.cancelAction)
                        }
                    }
                }
                .card(padding: 0)

                HStack(alignment: .center, spacing: 12) {
                    Text("Credits never expire. An analysis is charged for what it really uses, and nothing if it fails.")
                        .font(.caption).foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    if level == nil {
                        Spacer(minLength: 0)
                        Button("Close", action: close)
                            .buttonStyle(LineButtonStyle())
                            .keyboardShortcut(.cancelAction)
                    }
                }
            }
            .padding(26)
        }
        .frame(width: 620)
        .background(Paper.background)
        .onExitCommand(perform: close)
        .task {
            // A pack may have been redeemed on another Mac of the family: ask the server before saying there's nothing.
            guard let level else { return }
            await model.refreshAICredits(force: true)
            if done == nil, let left = model.aiCredits?.remaining, left >= model.aiLevelInfo(level).reserve {
                done = "Your license has \(CreditsText.count(left))."
            }
        }
    }

    // MARK: Words

    private var title: String {
        switch reason {
        case .redeem: return "Add AI credits"
        case .outOfCredits(let level):
            if done != nil { return "Ready when you are" }
            if (model.aiCredits?.remaining ?? 0) > 0 { return "Not enough credits for \(model.aiLevelInfo(level).label)" }
            return "You've used your AI credits"
        }
    }

    private var subtitle: String {
        switch reason {
        case .redeem:
            return "Paste the code from your credits email. The credits go onto your Kipple Pro license."
        case .outOfCredits(let level):
            if done != nil { return "Nothing was charged so far." }
            let info = model.aiLevelInfo(level)
            if let left = model.aiCredits?.remaining, left > 0 {
                return "You have \(CreditsText.count(left)) left. A \(info.label) analysis can use up to \(info.reserve.formatted()). Nothing was charged."
            }
            return "Nothing was charged. Pick how you'd like to carry on."
        }
    }

    /// Deep didn't fit, Quick does.
    private var quickInstead: AILevelInfo? {
        guard level == .deep, done == nil else { return nil }
        let quick = model.aiLevelInfo(.quick)
        guard let left = model.aiCredits?.remaining, left >= quick.reserve else { return nil }
        return quick
    }

    // MARK: Rows

    /// One choice: a tile, what it is, and its button on the right (`CulpritRow`'s shape).
    private func row<Trailing: View>(symbol: String, tint: Color, title: String, detail: String,
                                     @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(alignment: .center, spacing: 14) {
            SymbolTile(name: symbol, size: 42, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(Paper.ink)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .accessibilityElement(children: .contain)
    }

    private var buyRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let url = model.creditsPurchaseURL {
                row(symbol: "plus.circle.fill", tint: Paper.accent, title: "Buy 300 credits · $5",
                    detail: "Secure checkout by Whop. Your code arrives by email: paste it below.") {
                    Button {
                        openURL(url)
                    } label: {
                        Text("Buy Credits").padding(.horizontal, 2)
                    }
                    .buttonStyle(InkButtonStyle(fill: Paper.accent, compact: true))
                    .help("Opens the secure checkout in your browser")
                }
            } else {
                row(symbol: "plus.circle.fill", tint: Paper.accent, title: "Add credits",
                    detail: "Credit packs aren't available yet. If you have a code, paste it below.") { EmptyView() }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    TextField("Have a code? Paste it here", text: $code)
                        .textFieldStyle(.roundedBorder)
                        .font(.body.monospaced())
                        .onSubmit(redeem)
                    Button(action: redeem) {
                        if redeemBusy { ProgressView().controlSize(.small).padding(.horizontal, 14) } else { Text("Redeem") }
                    }
                    .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || redeemBusy)
                }
                if let redeemError {
                    Label(redeemError, systemImage: "exclamationmark.circle.fill")
                        .font(.callout).foregroundStyle(Paper.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, 72)
            .padding(.trailing, 16)
            .padding(.bottom, 14)
        }
    }

    private var ownKeyRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            row(symbol: "key.fill", tint: Paper.guide, title: "Use your own Anthropic key",
                detail: "Folder descriptions go straight to Anthropic, billed to your account. No credits needed.") {
                if model.aiOwnKeyHint != nil && !model.aiUseOwnKey {
                    Button("Use My Key") {
                        model.aiUseOwnKey = true
                        if let level { model.runAIAnalysisAfterSheet(level: level) }
                    }
                    .buttonStyle(LineButtonStyle(compact: true))
                } else if !addingKey && done == nil {
                    Button("Add Key…") { addingKey = true }
                        .buttonStyle(LineButtonStyle(compact: true))
                }
            }
            if addingKey && done == nil {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        SecureField("Paste your Anthropic API key", text: $typedKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.body.monospaced())
                            .onSubmit(checkKey)
                        Button(action: checkKey) {
                            if model.aiOwnKeyStatus == .checking {
                                ProgressView().controlSize(.small).padding(.horizontal, 14)
                            } else {
                                Text("Check and Use")
                            }
                        }
                        .disabled(typedKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                  || model.aiOwnKeyStatus == .checking)
                    }
                    if model.aiOwnKeyStatus != .checking { OwnKeyStatusLine(status: model.aiOwnKeyStatus) }
                    HStack(spacing: 4) {
                        Text("It stays in this Mac's Keychain.")
                            .font(.caption).foregroundStyle(Paper.muted)
                        Link("How to get a key", destination: AppModel.ownKeyHelpURL)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Paper.accent)
                    }
                }
                .padding(.leading, 72)
                .padding(.trailing, 16)
                .padding(.bottom, 14)
            }
        }
    }

    /// What just worked, on the tint the license sheet uses for "Kipple Pro is on", with the way on.
    private func doneBox(_ text: String) -> some View {
        HStack(spacing: 12) {
            Label(text, systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(Paper.accent)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let level {
                Button {
                    model.runAIAnalysisAfterSheet(level: level)
                } label: {
                    Text("Analyze Now").padding(.horizontal, 4)
                }
                .buttonStyle(InkButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Paper.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: Actions

    private func redeem() {
        guard !redeemBusy, !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        redeemBusy = true
        redeemError = nil
        Task {
            do {
                let added = try await model.redeemCredits(code: code)
                done = model.aiCredits.map { AppModel.redeemedMessage(added: added, credits: $0) }
                    ?? "Added \(CreditsText.count(added))."
                code = ""
            } catch {
                redeemError = error.localizedDescription
            }
            redeemBusy = false
        }
    }

    private func checkKey() {
        let key = typedKey
        guard !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, model.aiOwnKeyStatus != .checking else { return }
        Task {
            await model.checkOwnKey(key)
            switch model.aiOwnKeyStatus {
            case .ok, .warning:
                typedKey = ""
                done = "Your key is saved. Analyses now go straight to Anthropic."
            default:
                break
            }
        }
    }

    private func close() {
        model.sheet = nil
        dismiss()
    }
}

// MARK: - Settings

/// Settings › AI analysis: on or off, the credits (buy, redeem), the level, the user's own Anthropic key, and what
/// is sent. Native form rows, like the rest of Settings.
struct AISettingsSection: View {
    /// Opens a sheet on the main window (Settings is its own window).
    let show: @MainActor (ActiveSheet) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var showingSent: Bool
    @State private var redeeming: Bool
    @State private var code: String
    @State private var redeemBusy = false
    @State private var redeemError: String?
    @State private var redeemDone: String?
    @State private var typedKey: String

    /// The extra values let screenshots show the redeem field (with an error) and a typed key.
    init(show: @escaping @MainActor (ActiveSheet) -> Void, expanded: Bool = false, redeeming: Bool = false,
         code: String = "", redeemError: String? = nil, typedKey: String = "") {
        self.show = show
        _showingSent = State(initialValue: expanded)
        _redeeming = State(initialValue: redeeming)
        _code = State(initialValue: code)
        _redeemError = State(initialValue: redeemError)
        _typedKey = State(initialValue: typedKey)
    }

    var body: some View {
        @Bindable var model = model
        Section {
            Toggle(isOn: Binding(get: { model.aiEnabled }, set: { on in
                // On only after the sheet that says what's sent; off at once.
                if on { show(.aiConsent(analyzeAfter: false)) } else { model.aiEnabled = false }
            })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Turn on AI analysis")
                    Text("Explains the big folders Kipple doesn't recognize, in plain English.")
                        .font(.caption).foregroundStyle(Paper.muted)
                }
            }
            .disabled(!model.isPro)
            if !model.isPro {
                HStack {
                    Label(model.aiComesAfterScan ? "Your free one comes with the next scan. More are part of Kipple Pro."
                          : model.aiFreeAvailable ? "The first one is free, on the Storage screen. More are part of Kipple Pro."
                          : "Your free analysis is used. More are part of Kipple Pro.",
                          systemImage: model.aiFreeAvailable ? "sparkles" : "lock.fill")
                        .foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if model.aiComesAfterScan {
                        Button("Don't") { model.takeBackFreeAI() }.help("Scans stay without AI until you press AI analysis")
                    }
                    Button("Learn more…") { show(.license) }
                }
            } else if model.aiEnabled {
                Toggle(isOn: $model.aiWithScan) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Explain what's new after every scan")
                        Text("Always Quick: about 1 credit, and none when nothing's new. Off: only when you press AI analysis on the Storage screen.")
                            .font(.caption).foregroundStyle(Paper.muted)
                    }
                }
                credits
                Picker(selection: $model.aiLevel) {
                    ForEach(AILevel.allCases, id: \.self) { level in
                        let info = model.aiLevelInfo(level)
                        Text("\(info.label) · \(CreditsText.about(info))").tag(level)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Level")
                        Text("Quick is right for most folders. Deep looks more carefully at unusual ones.")
                            .font(.caption).foregroundStyle(Paper.muted)
                    }
                }
                ownKey
            }
            if !model.aiLeftOut.isEmpty {
                LabeledContent("Left out by you") {
                    Button("Include \(model.aiLeftOut.count) Again") { model.includeAllInAI() }
                }
            }
            DisclosureGroup("What is sent?", isExpanded: $showingSent) {
                VStack(alignment: .leading, spacing: 10) {
                    AIPrivacyList(stacked: true, free: !model.isPro)
                    Text(model.isPro
                         ? "Folder descriptions go out when you press AI analysis, and after a scan if you switched that on. The daily check sends no folders at all. With your own Anthropic key, the descriptions go straight from this Mac to Anthropic, and Kipple's server doesn't see them."
                         : "Folder descriptions go out once, for your free analysis, and only after you said yes to it. Kipple's server passes them to Claude, Anthropic's AI, and keeps only that this Mac has had its free analysis.")
                        .font(.caption).foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)
            }
        } header: {
            Text("AI analysis")
        }
    }

    // MARK: Credits

    @ViewBuilder private var credits: some View {
        LabeledContent {
            if let line = model.aiCreditsLine {
                Text(line).foregroundStyle(Paper.muted).multilineTextAlignment(.trailing)
            } else {
                Text("Not checked yet").foregroundStyle(Paper.muted)
            }
        } label: {
            Text("AI credits")
        }
        HStack(spacing: 10) {
            if let url = model.creditsPurchaseURL {
                Button("Buy More Credits…") { openURL(url) }
            }
            Button("Redeem a Code…") {
                redeeming.toggle()
                redeemError = nil
                redeemDone = nil
            }
            Spacer()
        }
        if model.creditsPurchaseURL == nil {
            Text("Credit packs aren't available yet. If you have a code, you can redeem it.")
                .font(.caption).foregroundStyle(Paper.muted)
        }
        if redeeming {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    TextField("Code", text: $code, prompt: Text("Paste the code from your credits email"))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .font(.body.monospaced())
                        .onSubmit(redeem)
                    Button(action: redeem) {
                        if redeemBusy { ProgressView().controlSize(.small).padding(.horizontal, 14) } else { Text("Redeem") }
                    }
                    .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || redeemBusy)
                }
                if let redeemError {
                    Label(redeemError, systemImage: "exclamationmark.circle.fill")
                        .font(.caption).foregroundStyle(Paper.red)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let redeemDone {
                    Label(redeemDone, systemImage: "checkmark.circle.fill")
                        .font(.caption).foregroundStyle(Paper.accent)
                }
            }
        }
    }

    private func redeem() {
        guard !redeemBusy, !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        redeemBusy = true
        redeemError = nil
        redeemDone = nil
        Task {
            do {
                let added = try await model.redeemCredits(code: code)
                redeemDone = model.aiCredits.map { AppModel.redeemedMessage(added: added, credits: $0) }
                    ?? "Added \(CreditsText.count(added))."
                code = ""
            } catch {
                redeemError = error.localizedDescription
            }
            redeemBusy = false
        }
    }

    // MARK: Own Anthropic key

    @ViewBuilder private var ownKey: some View {
        Toggle(isOn: Binding(get: { model.aiUseOwnKey }, set: { model.aiUseOwnKey = $0 })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Use my own Anthropic API key")
                Text("Analyses go straight to Anthropic and are billed to your Anthropic account. No credits are used.")
                    .font(.caption).foregroundStyle(Paper.muted)
            }
        }
        if model.aiUseOwnKey {
            if let hint = model.aiOwnKeyHint {
                LabeledContent("Saved key") {
                    Text(verbatim: hint).font(.body.monospaced()).foregroundStyle(Paper.muted)
                }
                HStack(spacing: 10) {
                    Button("Check Key") { Task { await model.checkOwnKey() } }
                        .disabled(model.aiOwnKeyStatus == .checking)
                    Button("Remove Key", role: .destructive) { model.removeOwnKey(); typedKey = "" }
                    Spacer()
                }
            } else {
                HStack {
                    SecureField("API key", text: $typedKey, prompt: Text("Paste your Anthropic API key"))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .font(.body.monospaced())
                        .onSubmit(checkTyped)
                    Button("Check Key", action: checkTyped)
                        .disabled(typedKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                  || model.aiOwnKeyStatus == .checking)
                }
            }
            OwnKeyStatusLine(status: model.aiOwnKeyStatus)
            VStack(alignment: .leading, spacing: 4) {
                Text("Your key stays in this Mac's Keychain; Kipple sends folder descriptions straight to Anthropic.")
                    .font(.caption).foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Link("How to get an Anthropic API key", destination: AppModel.ownKeyHelpURL)
                    .font(.caption)
            }
        }
    }

    private func checkTyped() {
        let key = typedKey
        guard !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, model.aiOwnKeyStatus != .checking else { return }
        Task {
            await model.checkOwnKey(key)
            if model.aiOwnKeyHint != nil { typedKey = "" }
        }
    }
}

/// How the user's own key stands, in one line: checking, works, works with a note, or didn't work.
struct OwnKeyStatusLine: View {
    let status: OwnKeyStatus

    var body: some View {
        switch status {
        case .unknown:
            EmptyView()
        case .checking:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Checking with Anthropic…").foregroundStyle(Paper.muted)
            }
            .font(.caption)
        case .ok:
            Label("Your key works. Analyses use it instead of credits.", systemImage: "checkmark.circle.fill")
                .font(.caption).foregroundStyle(Paper.accent)
        case .warning(let message):
            Label(message, systemImage: "exclamationmark.circle.fill")
                .font(.caption).foregroundStyle(Paper.amber)
                .fixedSize(horizontal: false, vertical: true)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.circle.fill")
                .font(.caption).foregroundStyle(Paper.red)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - The detail sheet

/// What the AI said about a folder, in two or three words.
struct VerdictBadge: View {
    let verdict: AIVerdict
    /// Kipple found something in it that's worth keeping: its word counts, not the AI's.
    var kept = false

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .foregroundStyle(color)
            .background(color.opacity(0.13), in: Capsule())
            .fixedSize()
            .accessibilityLabel(kept ? "Kipple keeps this" : "AI says: \(text)")
    }

    private var text: String { kept ? "Keep" : Self.text(for: verdict) }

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
        if kept { return Paper.guide }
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
    /// Kipple keeps these whatever the AI says.
    var isKept: Bool { items.first?.subtitle == AIFindings.keptSubtitle }
    /// The AI's advice, unless Kipple keeps these (then it would say the opposite).
    var advice: String? { isKept ? nil : info?.verdict?.advice }

    /// The note every folder here has: shown once, at the top.
    var sharedCaution: String? {
        guard let first = items.first?.caution, items.allSatisfy({ $0.caution == first }) else { return nil }
        return first
    }

    /// What the tick at the top takes: a folder with a note of its own is left for its own tick.
    var tickable: [String] {
        let shared = sharedCaution
        return items.filter { $0.caution == nil || $0.caution == shared }.map(\.id)
    }

    /// The folder they're all in.
    var place: String? { items.first?.url.map { FolderPath.display($0.deletingLastPathComponent()) } }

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
            var key = found.map { "candidate:" + $0.candidateID } ?? "item:" + item.id
            // Kept by Kipple: together only when it's for the same reason.
            if item.subtitle == AIFindings.keptSubtitle { key += ":" + (item.explanation ?? "") }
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
                    if let verdict = group.info?.verdict { VerdictBadge(verdict: verdict, kept: group.isKept) }
                }
                Text(verbatim: countLine).font(.caption).foregroundStyle(Paper.muted)
                    .lineLimit(1).truncationMode(.middle)
                if let text = group.explanation {
                    Text(verbatim: text)
                        .font(.callout)
                        .foregroundStyle(Paper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let advice = group.advice, !advice.isEmpty, !(group.explanation ?? "").contains(advice) {
                    Text(verbatim: advice)
                        .font(.callout)
                        .foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let caution = group.sharedCaution { CautionLine(text: caution) }
                FinderLink(urls: group.items.compactMap(\.url))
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
        var line = "\(n) folder\(n == 1 ? "" : "s")"
        if let pattern = group.info?.pattern, !pattern.isEmpty { line += " named \(pattern)" }
        if let place = group.place { line += " in \(place)" }
        return line
    }
}

/// What Kipple saw in a folder that's worth reading before ticking it.
struct CautionLine: View {
    let text: String

    var body: some View {
        Label {
            Text(verbatim: text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.circle.fill")
        }
        .font(.caption)
        .foregroundStyle(Paper.amber)
        .padding(.top, 2)
        .accessibilityLabel("Read this first: \(text)")
    }
}

/// "Show in Finder" under what the AI said about a folder: looking is the best check.
struct FinderLink: View {
    let urls: [URL]

    var body: some View {
        if !urls.isEmpty {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(Array(urls.prefix(200))) }
                .buttonStyle(.plain)
                .font(.callout)
                .foregroundStyle(Paper.accent)
                .padding(.top, 2)
        }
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
