import SwiftUI
import KippleCore

struct MainView: View {
    @Environment(AppModel.self) private var model
    @State private var viewport: CGFloat?
    @State private var query = ""

    /// The search field: a space hog's name, or anything inside it (an app's name, a folder).
    private func matching(_ results: [CulpritResult]) -> [CulpritResult] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return results }
        return results.filter { r in
            r.culprit.name.localizedCaseInsensitiveContains(q)
                || r.items.contains { model.identity.displayName(for: $0).localizedCaseInsensitiveContains(q) }
        }
    }

    /// The same search, for the folders Kipple doesn't recognize: their place, their name pattern, what AI called them.
    private func matchingFolders(_ rows: [UnknownFolderRow]) -> [UnknownFolderRow] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return rows }
        return rows.filter { r in
            r.candidate.url.path.localizedCaseInsensitiveContains(q)
                || (r.candidate.pattern ?? "").localizedCaseInsensitiveContains(q)
                || (r.ai?.verdict?.title ?? "").localizedCaseInsensitiveContains(q)
                || r.members.contains { $0.lastPathComponent.localizedCaseInsensitiveContains(q) }
        }
    }
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            if model.isEmergency {
                EmergencyBanner()
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        StorageJarSection()
                            .zIndex(1)   // hover tips may reach over the list below

                        if let report = model.report {
                            if !model.fullDiskAccess && !model.hiddenByFullDiskAccess.isEmpty && !model.accessBannerClosed {
                                FullDiskAccessBanner()
                            }
                            if model.fixableResults.isEmpty && model.phase == .finished {
                                AllTidyCard()
                            }
                            if !model.foundResults.isEmpty {
                                Text("Everything Kipple found")
                                    .font(.serif(22))
                                    .foregroundStyle(Paper.ink)
                                    .padding(.top, 6)
                            }
                            RiskSection(risk: .safe, results: matching(model.safeResults.filter { $0.culprit.id != PebbleBuilder.trashCulpritID }))
                            .id("section-safe")
                            // AI's answers have their place in the list of folders Kipple doesn't recognize, so they
                            // read as AI's, not the catalog's.
                            RiskSection(risk: .review, results: matching(model.reviewResults.filter { !AppModel.isAI($0.culprit) }))
                                .id("section-review")
                            RiskSection(risk: .guideOnly, results: matching(model.guideResults.filter { !AppModel.isAI($0.culprit) }))
                                .id("section-guide")
                            // Under the catalog: the big folders Kipple doesn't recognize, each with what AI said.
                            UnknownFoldersSection(rows: matchingFolders(model.unknownRows)).id("section-unknown")
                            UnexplainedCard().id("section-system")
                            ScanFooter(report: report)
                        }
                        if model.report == nil && model.phase == .idle && model.hasSeenWelcome && !model.needsAccessStep {
                            // Stopped before the first look finished: the way forward is right here, not a small
                            // toolbar arrow.
                            HStack(spacing: 14) {
                                Label("Kipple stopped looking before it finished.", systemImage: "pause.circle.fill")
                                    .foregroundStyle(Paper.muted)
                                Spacer()
                                Button("Look Now") { model.startScan() }
                                    .buttonStyle(InkButtonStyle())
                            }
                            .card()
                        }
                        if let problem = model.catalogError {
                            // Without its list Kipple can't name anything: say so, instead of an empty, silent page.
                            HStack(spacing: 12) {
                                Label("Kipple's list of what fills a Mac didn't load. Reinstalling Kipple fixes this.",
                                      systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(Paper.red)
                                Spacer(minLength: 8)
                                Button("Tell Daniel") { model.support.start(with: "The catalog didn't load: \(problem)\n\n") }
                                    .buttonStyle(.plain).foregroundStyle(Paper.accent)
                            }
                            .card()
                        }
                        if case .failed(let message) = model.phase {
                            HStack(spacing: 12) {
                                Label("Kipple couldn't finish looking: \(message)", systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(Paper.red)
                                Spacer(minLength: 8)
                                Button("Tell Daniel") {
                                    model.support.start(with: "The scan stopped with: \(model.scanErrorDetail ?? message)\n\n")
                                }
                                    .buttonStyle(.plain).foregroundStyle(Paper.accent)
                                Button("Try Again") { model.startScan() }
                                    .buttonStyle(LineButtonStyle(compact: true))
                            }
                            .card()
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                    .frame(maxWidth: StageLayout.wide.size.width + 48)
                    .frame(maxWidth: .infinity)
                    .environment(\.contentWidth, viewport.map { min($0, StageLayout.wide.size.width + 48) - 48 })
                }
                .background { WidthReader(width: $viewport) }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewport = $0 }
                .onChange(of: model.jar.scrollRequest) { _, target in
                    guard let target else { return }
                    withAnimation(.easeInOut(duration: 0.45)) { proxy.scrollTo(target, anchor: .top) }
                    model.jar.scrollRequest = nil
                }
            }
        }
        .background(Paper.background)
        .searchable(text: $query, placement: .toolbar, prompt: "Search what Kipple found")
        .animation(Motion.spring(.spring(duration: 0.45)), value: model.isEmergency)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    openWindow(id: WindowID.log)
                } label: {
                    Label("Removal Log", systemImage: "clock.arrow.circlepath")
                }
                .help("Everything Kipple moved to the Trash, with Put Back")

                if model.phase == .scanning {
                    Button { model.cancelScan() } label: { Label("Stop", systemImage: "stop.fill") }
                        .help("Stop looking")
                } else {
                    Button { model.startScan() } label: { Label("Scan Again", systemImage: "arrow.clockwise") }
                        .help("Look again (⌘R)")
                        .disabled(model.aiIsRunning)
                }
            }
        }
        .navigationTitle("Kipple")
    }
}

// MARK: - Sections & rows

struct RiskSection: View {
    let risk: RiskLevel
    let results: [CulpritResult]

    var body: some View {
        if !results.isEmpty {
            let total = results.filter(\.sizeIsKnown).reduce(Int64(0)) { $0 + $1.totalBytes }
            let largest = results.map(\.totalBytes).max() ?? 1
            VStack(alignment: .leading, spacing: 10) {
                // One heading for the whole list: with uv or Claude in it, "Apple's own tools" isn't true for all of it.
                let mixed = results.contains { $0.culprit.hasOwnTool }
                SectionHeader(title: mixed ? "Tidy up with their own tools" : risk.sectionTitle,
                              subtitle: mixed ? "Kipple never touches these. It shows you the safe way." : risk.sectionSubtitle,
                              trailing: total > 0 ? total.byteString : nil, tint: risk.color, symbol: risk.symbol)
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
}

struct CulpritRow: View {
    let result: CulpritResult
    let largest: Int64
    @Environment(AppModel.self) private var model

    private var culprit: Culprit { result.culprit }

    var body: some View {
        HStack(spacing: 14) {
            SymbolTile(name: culprit.symbol, size: 42, tint: culprit.category.color)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(culprit.name).font(.headline)
                    if culprit.needsAdmin && culprit.fix != .guide {
                        Image(systemName: "key.fill").font(.caption).foregroundStyle(Paper.muted)
                            .help("macOS will ask for your password")
                            .accessibilityLabel("Needs your password")
                    }
                    if result.status == .found && result.items.count > 1 {
                        Text("\(result.items.count) items").font(.caption).foregroundStyle(Paper.muted)
                    }
                }
                Text(result.status == .unreadable ? "macOS keeps this private, so no app can measure it." : culprit.summary)
                    .foregroundStyle(Paper.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if result.status == .found && result.sizeIsKnown && largest > 0 {
                    ShareBar(fraction: Double(result.totalBytes) / Double(largest), color: culprit.category.color)
                        .frame(maxWidth: 240)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 16)
            VStack(alignment: .trailing, spacing: 8) {
                if result.status == .found {
                    SizeText(result: result, font: .title3)
                }
                actionButton
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Paper.muted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .hoverHighlight()
        .onTapGesture { model.sheet = .detail(result.id) }
        // The row opens its details from the keyboard too, and its own button (Clean, Review…) stays a separate,
        // reachable element instead of being merged away.
        .focusable(interactions: .activate)
        .onKeyPress(keys: [.space, .return]) { _ in
            model.sheet = .detail(result.id)
            return .handled
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(culprit.name + (result.status == .found && result.sizeIsKnown ? ", \(result.totalBytes.byteString)" : ""))
        .accessibilityAction { model.sheet = .detail(result.id) }
        .accessibilityHint("Shows what's inside and how to fix it")
    }

    private var actionLabel: String {
        switch culprit.action {
        case .emptyTrash: "Empty"
        case .simctlDeleteUnavailable, .simctlDeleteRuntimes, .tmutilDeleteSnapshots: "Remove"
        case .dockerPrune: "Clean"
        case nil: "Clean"
        }
    }

    @ViewBuilder private var actionButton: some View {
        switch culprit.risk {
        case .guideOnly:
            Button(AppModel.isAI(culprit) ? "See why" : "Show me how") { model.sheet = .detail(result.id) }
                .buttonStyle(LineButtonStyle(compact: true))
        case .review:
            Button("Review…") { model.sheet = .detail(result.id) }
                .buttonStyle(LineButtonStyle(compact: true))
        case .safe:
            Button {
                model.fixTapped(result)
            } label: {
                if model.isPro {
                    Text(actionLabel)
                } else {
                    Label(actionLabel, systemImage: "lock.fill")
                }
            }
            .buttonStyle(InkButtonStyle(compact: true))
            .disabled(!model.canClean)
        }
    }
}

// MARK: - Banners & cards

struct EmergencyBanner: View {
    @Environment(AppModel.self) private var model
    static let deepRed = Color(nsColor: Paper.hex(0xAE3A31))

    var body: some View {
        let plans = model.emergencyPlans
        let total = plans.reduce(Int64(0)) { $0 + $1.totalBytes }
        let left = model.disk?.availableBytes.byteString ?? "very little"
        let inTrash = model.jar.trashBytes
        let trashFirst = model.trashComesFirst
        HStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title)
                .symbolRenderingMode(.hierarchical)
            VStack(alignment: .leading, spacing: 2) {
                Text("Your Mac is almost full").font(.headline)
                Text(trashFirst
                     ? "Only \(left) left. \(inTrash.byteString) is waiting in the Trash: empty it to get that room back now."
                     : !plans.isEmpty && !model.isPro
                     ? "Only \(left) left. \(plans[0].culprit.name) is the biggest safe thing to remove: Kipple shows you how."
                     : plans.isEmpty
                     ? "Only \(left) left. Apps may misbehave until you free some."
                     : "Only \(left) left. Clearing \(ListFormatter.localizedString(byJoining: plans.map(\.culprit.name))) makes about \(total.byteString) of room.")
                    .opacity(0.92)
            }
            Spacer()
            if !model.isPro && (trashFirst || !plans.isEmpty) {
                // Free: the steps to do it by hand, for the biggest thing first. Pro does it in one click.
                Button {
                    model.openCulprit(trashFirst ? "trash" : plans[0].culprit.id)
                } label: {
                    Text("Show Me How").fontWeight(.semibold).padding(.horizontal, 6)
                }
                .buttonStyle(InkButtonStyle(fill: .white, text: Self.deepRed))
            } else if trashFirst {
                Button {
                    model.emptyTrashTapped()
                } label: {
                    Text("Empty Trash…").fontWeight(.semibold).padding(.horizontal, 6)
                }
                .buttonStyle(InkButtonStyle(fill: .white, text: Self.deepRed))
            } else if !plans.isEmpty && model.report != nil {
                Button {
                    model.startEmergencyFix()
                } label: {
                    Text("Free up space now").fontWeight(.semibold).padding(.horizontal, 6)
                }
                .buttonStyle(InkButtonStyle(fill: .white, text: Self.deepRed))
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        // A deep red in both modes: white on dark mode's lighter red measured only 3:1.
        .background(LinearGradient(colors: [Self.deepRed, Self.deepRed.opacity(0.88)], startPoint: .leading, endPoint: .trailing))
    }
}

struct FullDiskAccessBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            SymbolTile(name: "lock.shield.fill", size: 46, tint: Paper.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text("Kipple can check \(model.hiddenByFullDiskAccess.count) more place\(model.hiddenByFullDiskAccess.count == 1 ? "" : "s")")
                    .font(.headline)
                Text(names + ": private until you allow Full Disk Access.")
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Tell me more…") { model.sheet = .fullDiskAccess }
                .buttonStyle(LineButtonStyle())
            Button {
                withAnimation(.easeOut(duration: 0.2)) { model.accessBannerClosed = true }
            } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(Paper.muted)
                    .frame(width: 24, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Hide until next launch")
            .accessibilityLabel("Close")
        }
        .card()
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Paper.accent.opacity(0.25), lineWidth: 1))
    }

    private var names: String {
        let hidden = model.hiddenByFullDiskAccess.map(\.culprit.name)
        let shown = hidden.prefix(3).joined(separator: ", ")
        return hidden.count > 3 ? "\(shown) and \(hidden.count - 3) more" : shown
    }
}

struct AllTidyCard: View {
    @Environment(AppModel.self) private var model

    /// Tidy as far as Kipple's list goes; big folders it doesn't recognize may still be there.
    private var detail: String {
        let folders = model.unexplainedUnknownRows.count
        guard folders > 0 else { return "Your Mac looks tidy. Kipple will spot new space hogs next time you look." }
        return "\(folders) big folder\(folders == 1 ? "" : "s") Kipple doesn't recognize \(folders == 1 ? "is" : "are") listed below."
    }

    var body: some View {
        HStack(spacing: 16) {
            SymbolTile(name: "sparkles", size: 46, tint: Paper.accent)
            VStack(alignment: .leading, spacing: 3) {
                Text("Nothing big to clean up").font(.headline)
                Text(detail)
                    .foregroundStyle(Paper.muted)
            }
        }
        .card()
    }
}

/// Everything that isn't on Kipple's list, place by place: what macOS, your folders and your apps' data take, with the
/// biggest things in each.
struct UnexplainedCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let report = model.report, report.unexplainedBytes > 0 {
            let places = report.places
            HStack(alignment: .top, spacing: 16) {
                SymbolTile(name: report.fullDiskAccess ? "internaldrive.fill" : "lock.fill", size: 46,
                           tint: Color(nsColor: StoneColors.group(.macOS).dark))
                VStack(alignment: .leading, spacing: 10) {
                    Text(places.isEmpty ? (report.fullDiskAccess ? "macOS and everything else" : "macOS and private folders")
                         : "The rest of your Mac").font(.headline)
                    VStack(spacing: 6) {
                        part("gearshape.fill", "macOS itself", report.macOSBytes, note: "locked, nothing to clean")
                        if report.hiddenBytes > 0 {
                            part(report.fullDiskAccess ? "square.stack.3d.up.fill" : "lock.fill", report.privateTitle, report.hiddenBytes,
                                 note: !report.fullDiskAccess ? "hidden until you allow access"
                                    : bigFolders ? "app data, system files and big folders" : "app data and system files")
                        }
                    }
                    ForEach(places) { PlaceSection(place: $0) }
                    if !report.fullDiskAccess || bigFolders {
                        HStack(spacing: 14) {
                            if !report.fullDiskAccess {
                                Button("Let Kipple Look…") { model.sheet = .fullDiskAccess }
                                    .buttonStyle(LineButtonStyle(compact: true))
                            }
                            // Some of it is big folders Kipple can see but doesn't recognize: listed above.
                            if bigFolders {
                                Button {
                                    model.jar.scrollRequest = "section-unknown"
                                } label: {
                                    Label("See the biggest folders Kipple doesn't recognize", systemImage: "arrow.up")
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(Paper.accent)
                                .font(.callout)
                            }
                        }
                    }
                }
            }
            .card()
        }
    }

    /// Some of it is big folders nothing explains yet: listed under "Kipple doesn't recognize these".
    private var bigFolders: Bool { !model.unexplainedUnknownRows.isEmpty }

    private func part(_ symbol: String, _ name: String, _ bytes: Int64, note: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(Paper.muted).frame(width: 18)
            Text(name).foregroundStyle(Paper.ink)
            Text(note).font(.caption).foregroundStyle(Paper.muted)
            Spacer(minLength: 8)
            Text(bytes.byteString).monospacedDigit().foregroundStyle(Paper.muted)
        }
        .font(.callout)
    }
}

/// One place in the card above: its name and size, and the biggest folders in it. A click shows a folder in Finder.
private struct PlaceSection: View {
    let place: RestPlace
    @State private var showsAll = false

    private static let maxRows = 4
    /// Smaller than this, a folder isn't worth a row.
    private static let minimumRowBytes: Int64 = 500_000_000

    var body: some View {
        // A place that is one thing with the same name gets a sentence about it, not the same line twice.
        let isOneThing = place.parts.count == 1 && place.parts[0].name == place.name
        let big = isOneThing ? [] : place.parts.filter { $0.bytes >= Self.minimumRowBytes }
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: safeSymbol(place.symbol)).font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(nsColor: StoneColors.group(place.kind.group).dark)).frame(width: 18)
                Text(place.name).foregroundStyle(Paper.ink)
                Spacer(minLength: 8)
                Text(place.bytes.byteString).monospacedDigit().foregroundStyle(Paper.muted)
            }
            .help(place.summary)
            .padding(.bottom, big.isEmpty ? 0 : 5)
            if isOneThing {
                Text(place.summary).font(.caption).foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 28).padding(.top, 2)
            }
            if !big.isEmpty {
                VStack(spacing: 0) {
                    ForEach(showsAll ? big : Array(big.prefix(Self.maxRows))) { SpacePartRow(part: $0, showsPath: true) }
                    if big.count > Self.maxRows && !showsAll {
                        Button("Show \(big.count - Self.maxRows) more") { showsAll = true }
                            .buttonStyle(.plain).foregroundStyle(Paper.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6)
                            .overlay(alignment: .top) { Rectangle().fill(Paper.line).frame(height: 1) }
                    }
                }
                .padding(.leading, 28)
            }
        }
        .font(.callout)
    }
}

struct ScanFooter: View {
    let report: ScanReport
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack {
            Text("\(report.fullDiskAccess ? "Looked at everything" : "Looked everywhere macOS allows") in \(max(1, Int(report.duration.rounded()))) second\(max(1, Int(report.duration.rounded())) == 1 ? "" : "s"), \(report.finishedAt.formatted(date: .omitted, time: .shortened)). \(model.privacyLine)")
            Spacer()
            Button("Removal Log") { openWindow(id: WindowID.log) }
                .buttonStyle(.plain).foregroundStyle(Paper.accent)
        }
        .font(.caption)
        .foregroundStyle(Paper.muted)
        .padding(.horizontal, 4)
    }
}
