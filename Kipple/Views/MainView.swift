import SwiftUI
import KippleCore

struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            if model.isEmergency {
                EmergencyBanner()
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    StorageHero()

                    if model.phase == .scanning && model.report == nil {
                        ScanningRadar()
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                    if let report = model.report {
                        if !model.fullDiskAccess && !model.hiddenByFullDiskAccess.isEmpty {
                            FullDiskAccessBanner()
                        }
                        if model.fixableResults.isEmpty && model.phase == .finished {
                            AllTidyCard()
                        }
                        if model.foundResults.contains(where: { $0.sizeIsKnown && $0.totalBytes > 0 }) {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionHeader(title: "Space map", subtitle: "Bigger tile, more space. Click one to look inside.",
                                              symbol: "square.grid.3x3.fill")
                                SpaceMap(results: model.foundResults)
                            }
                        }
                        RiskSection(risk: .safe, results: model.safeResults)
                        RiskSection(risk: .review, results: model.reviewResults)
                        RiskSection(risk: .guideOnly, results: model.guideResults)
                        UnexplainedCard()
                        ScanFooter(report: report)
                    }
                    if case .failed(let message) = model.phase {
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .card()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: 980)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.45), value: model.isEmergency)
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
                }
            }
        }
        .navigationTitle("Kipple")
    }
}

// MARK: - Storage hero

struct StorageSegment: Identifiable {
    var id: String
    var name: String
    var bytes: Int64
    var color: Color
}

struct StorageHero: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Macintosh HD", systemImage: "internaldrive.fill")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                    if let disk = model.disk {
                        Text("\(disk.availableBytes.byteString) free")
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .foregroundStyle(disk.isCriticallyLow ? Color.red : Color.primary)
                            .contentTransition(.numericText())
                        Text("\(disk.usedBytes.byteString) used of \(disk.totalBytes.byteString)")
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 12)
                if model.phase == .scanning {
                    ScanningStatus()
                } else if model.report != nil {
                    FreeableSummary()
                }
            }

            StorageBar(segments: segments, total: model.disk?.totalBytes ?? 1)
                .frame(height: 26)

            if !segments.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 10, alignment: .leading)],
                          alignment: .leading, spacing: 8) {
                    ForEach(segments) { segment in
                        HStack(spacing: 7) {
                            Circle().fill(segment.color).frame(width: 9, height: 9)
                            Text(segment.name).lineLimit(1)
                            Text(segment.bytes.byteString)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        .font(.callout)
                    }
                }
            }
        }
        .card(padding: 22, radius: 18)
    }

    /// Used space, by what Kipple found. Free space is the empty part of the bar.
    private var segments: [StorageSegment] {
        guard let report = model.report else { return [] }
        var byCategory: [CulpritCategory: Int64] = [:]
        for r in report.found where r.sizeIsKnown {
            byCategory[r.culprit.category, default: 0] += r.totalBytes
        }
        var out = byCategory
            .filter { $0.value > 0 }
            .map { StorageSegment(id: $0.key.rawValue, name: $0.key.displayName, bytes: $0.value, color: $0.key.color) }
            .sorted { $0.bytes > $1.bytes }
        let contextColors: [String: Color] = ["apps": .indigo, "personal": .teal]
        out += report.context
            .filter { $0.bytes > 0 }
            .map { StorageSegment(id: $0.id, name: $0.name, bytes: $0.bytes, color: contextColors[$0.id] ?? .mint) }
        if report.unexplainedBytes > 0 {
            out.append(StorageSegment(id: "other", name: "macOS & other", bytes: report.unexplainedBytes,
                                      color: Color.secondary.opacity(0.55)))
        }
        return out
    }
}

/// A stacked bar like the one in System Settings › Storage, but every colour is explained.
struct StorageBar: View {
    let segments: [StorageSegment]
    let total: Int64
    @State private var grown = Motion.isStatic
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let usable = geo.size.width - CGFloat(max(0, segments.count - 1)) * 2
            HStack(spacing: 2) {
                ForEach(segments) { segment in
                    Rectangle()
                        .fill(segment.color.gradient)
                        .frame(width: max(3, usable * CGFloat(Double(segment.bytes) / Double(max(total, 1))) * (grown ? 1 : 0)))
                        .help("\(segment.name): \(segment.bytes.byteString)")
                }
                Spacer(minLength: 0)
            }
        }
        .background(Color.primary.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
        .onAppear {
            guard !grown else { return }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.15).delay(0.1)) { grown = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Storage use")
        .accessibilityValue(segments.map { "\($0.name) \($0.bytes.byteString)" }.joined(separator: ", "))
    }
}

struct FreeableSummary: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            // Lead with what's safe right now; mention the rest honestly as "to review".
            let review = max(0, model.freeableBytes - model.safeCleanBytes)
            if model.safeCleanBytes > 0 {
                Text("Safe to clean right now")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(model.safeCleanBytes.byteString)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.green)
                    .contentTransition(.numericText())
                if review > 0 {
                    Text("+ \(review.byteString) more for you to review")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button {
                    model.cleanAllSafe()
                } label: {
                    Label("Clean up safe items", systemImage: model.isPro ? "sparkles" : "lock.fill")
                        .padding(.horizontal, 4)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .help("Moves everything marked \"Safe to remove\" to the Trash, after you confirm")
            } else if model.freeableBytes > 0 {
                Text("For you to review")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(model.freeableBytes.byteString)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.orange)
            }
        }
    }
}

struct ScanningStatus: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(model.progress.currentName.isEmpty ? "Looking around…" : "Looking at \(model.progress.currentName)…")
                    .lineLimit(1)
            }
            .font(.callout.weight(.medium))
            ProgressView(value: model.progress.fraction)
                .frame(width: 260)
            Text("\(model.progress.filesVisited.formatted()) files · \(model.progress.bytesMeasured.byteString)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
        }
    }
}

/// Grey rows while the first scan runs, so the window never looks empty.
struct ScanningPlaceholder: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Looking around your Mac…",
                          subtitle: "This usually takes under a minute. Nothing is changed while Kipple looks.")
            VStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { i in
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.08)).frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Xcode build files and more").font(.headline)
                            Text("Temporary files apps keep around for a while").foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("12.3 GB").font(.title3)
                    }
                    .padding(14)
                    if i < 3 { Divider().padding(.leading, 68) }
                }
            }
            .redacted(reason: .placeholder)
            .card(padding: 0)
        }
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
                SectionHeader(title: risk.sectionTitle, subtitle: risk.sectionSubtitle,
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
                        Image(systemName: "key.fill").font(.caption).foregroundStyle(.secondary)
                            .help("macOS will ask for your password")
                    }
                    if result.status == .found && result.items.count > 1 {
                        Text("\(result.items.count) items").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                Text(result.status == .unreadable ? "macOS keeps this private, so no app can measure it." : culprit.summary)
                    .foregroundStyle(.secondary)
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
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .hoverHighlight()
        .onTapGesture { model.sheet = .detail(result.id) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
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
            Button("Show me how") { model.sheet = .detail(result.id) }
                .controlSize(.small)
        case .review:
            Button("Review…") { model.sheet = .detail(result.id) }
                .controlSize(.small)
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
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
    }
}

// MARK: - Banners & cards

struct EmergencyBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let plans = model.emergencyPlans
        let total = plans.reduce(Int64(0)) { $0 + $1.totalBytes }
        let left = model.disk?.availableBytes.byteString ?? "very little"
        HStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title)
                .symbolRenderingMode(.hierarchical)
            VStack(alignment: .leading, spacing: 2) {
                Text("Your Mac is almost full").font(.headline)
                Text(plans.isEmpty
                     ? "Only \(left) left. Apps may misbehave until some space is freed."
                     : "Only \(left) left. Three quick, safe fixes can free about \(total.byteString) right now.")
                    .opacity(0.92)
            }
            Spacer()
            if !plans.isEmpty && model.report != nil {
                Button {
                    model.startEmergencyFix()
                } label: {
                    Text("Free up space now").fontWeight(.semibold).padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.red)
                .controlSize(.large)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(LinearGradient(colors: [Color.red, Color.red.opacity(0.82)], startPoint: .leading, endPoint: .trailing))
    }
}

struct FullDiskAccessBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            SymbolTile(name: "lock.shield.fill", size: 46, tint: .blue)
            VStack(alignment: .leading, spacing: 4) {
                Text("Kipple can check \(model.hiddenByFullDiskAccess.count) more places")
                    .font(.headline)
                Text(names + ". macOS keeps these folders private until you say it's OK.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Tell me more…") { model.sheet = .fullDiskAccess }
                .controlSize(.large)
        }
        .card()
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.blue.opacity(0.25), lineWidth: 1))
    }

    private var names: String {
        let hidden = model.hiddenByFullDiskAccess.map(\.culprit.name)
        let shown = hidden.prefix(3).joined(separator: ", ")
        return hidden.count > 3 ? "\(shown) and \(hidden.count - 3) more" : shown
    }
}

struct AllTidyCard: View {
    var body: some View {
        HStack(spacing: 16) {
            SymbolTile(name: "sparkles", size: 46, tint: .green)
            VStack(alignment: .leading, spacing: 3) {
                Text("Nothing big to clean up").font(.headline)
                Text("Your Mac looks tidy. Kipple will spot new space hogs next time you look.")
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }
}

struct UnexplainedCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let report = model.report, report.unexplainedBytes > 0 {
            HStack(alignment: .top, spacing: 16) {
                SymbolTile(name: "questionmark.circle.fill", size: 46, tint: .gray)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("What we can't explain").font(.headline)
                        Spacer()
                        Text("about \(report.unexplainedBytes.byteString)")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text(report.unexplainedMessage)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(report.context) { bucket in
                        if let note = bucket.note {
                            Text(note).font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    if !report.fullDiskAccess {
                        Button("Turn on Full Disk Access…") { model.sheet = .fullDiskAccess }
                            .padding(.top, 2)
                    }
                }
            }
            .card()
        }
    }
}

struct ScanFooter: View {
    let report: ScanReport
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack {
            Text("Looked at everything in \(Int(report.duration.rounded())) seconds, \(report.finishedAt.formatted(date: .omitted, time: .shortened)). Nothing leaves your Mac.")
            Spacer()
            Button("Removal Log") { openWindow(id: WindowID.log) }
                .buttonStyle(.link)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
    }
}
