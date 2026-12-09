import SwiftUI
import Charts
import KippleCore

struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            if model.isEmergency {
                EmergencyBanner()
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    OverviewCard()

                    if model.phase == .finished || model.report != nil {
                        if !model.fullDiskAccess && !model.hiddenByFullDiskAccess.isEmpty {
                            FullDiskAccessBanner()
                        }
                        culpritSection
                        guideSection
                        UnexplainedCard()
                    }
                    if case .failed(let message) = model.phase {
                        Card { Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                    }
                }
                .padding(20)
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    openWindow(id: WindowID.log)
                } label: {
                    Label("Removal Log", systemImage: "list.bullet.rectangle")
                }
                .help("Everything Kipple moved to the Trash")

                if model.phase == .scanning {
                    Button { model.cancelScan() } label: { Label("Stop", systemImage: "stop.circle") }
                } else {
                    Button { model.startScan() } label: { Label("Scan Again", systemImage: "arrow.clockwise") }
                        .help("Look again")
                }
            }
        }
        .navigationTitle("Kipple")
    }

    @ViewBuilder private var culpritSection: some View {
        let results = model.fixableResults
        if !results.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("What's using space").font(.title2.weight(.semibold))
                Text("Biggest first. Click anything to see what's inside.")
                    .foregroundStyle(.secondary)
                VStack(spacing: 0) {
                    ForEach(results) { result in
                        CulpritRow(result: result)
                        if result.id != results.last?.id { Divider().padding(.leading, 56) }
                    }
                }
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        } else if model.phase == .finished {
            Card {
                Label("Nothing big to clean up. Your Mac looks tidy!", systemImage: "sparkles")
                    .font(.title3)
            }
        }
    }

    @ViewBuilder private var guideSection: some View {
        let results = model.guideResults
        if !results.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Things to tidy with Apple's own tools").font(.title2.weight(.semibold))
                Text("Kipple never touches these. It shows you how to shrink them safely.")
                    .foregroundStyle(.secondary)
                VStack(spacing: 0) {
                    ForEach(results) { result in
                        CulpritRow(result: result)
                        if result.id != results.last?.id { Divider().padding(.leading, 56) }
                    }
                }
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }
}

// MARK: - Overview

struct UsageSlice: Identifiable {
    var id: String
    var name: String
    var bytes: Int64
}

struct OverviewCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card {
            HStack(alignment: .center, spacing: 28) {
                donut
                    .frame(width: 200, height: 200)
                VStack(alignment: .leading, spacing: 12) {
                    if let disk = model.disk {
                        Text("\(disk.availableBytes.byteString) free")
                            .font(.system(size: 34, weight: .semibold, design: .rounded))
                        Text("\(disk.usedBytes.byteString) used of \(disk.totalBytes.byteString)")
                            .foregroundStyle(.secondary)
                    }
                    if model.phase == .scanning {
                        ScanningStatus()
                    } else if let report = model.report {
                        legend
                        Text("Looked around in \(Int(report.duration.rounded())) seconds.")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var slices: [UsageSlice] {
        guard let report = model.report else { return [] }
        var byCategory: [CulpritCategory: Int64] = [:]
        for r in report.found where r.sizeIsKnown {
            byCategory[r.culprit.category, default: 0] += r.totalBytes
        }
        var out = byCategory
            .filter { $0.value > 0 }
            .map { UsageSlice(id: $0.key.rawValue, name: $0.key.displayName, bytes: $0.value) }
            .sorted { $0.bytes > $1.bytes }
        out += report.context.filter { $0.bytes > 0 }.map { UsageSlice(id: $0.id, name: $0.name, bytes: $0.bytes) }
        if report.unexplainedBytes > 0 {
            out.append(UsageSlice(id: "unexplained", name: "macOS & other", bytes: report.unexplainedBytes))
        }
        return out
    }

    @ViewBuilder private var donut: some View {
        let data = slices
        if data.isEmpty {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 28)
                if model.phase == .scanning {
                    ProgressView(value: model.progress.fraction).progressViewStyle(.circular)
                }
            }
            .padding(14)
        } else {
            Chart(data) { slice in
                SectorMark(angle: .value("Size", Double(slice.bytes)), innerRadius: .ratio(0.62), angularInset: 1.5)
                    .cornerRadius(3)
                    .foregroundStyle(by: .value("What", slice.name))
            }
            .chartLegend(.hidden)
            .chartBackground { _ in
                if let disk = model.disk {
                    VStack(spacing: 2) {
                        Text(disk.usedBytes.byteString).font(.headline.monospacedDigit())
                        Text("used").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var legend: some View {
        let data = slices.prefix(7)
        return Chart(Array(data)) { slice in
            BarMark(x: .value("Size", Double(slice.bytes)), y: .value("What", slice.name))
                .foregroundStyle(by: .value("What", slice.name))
                .annotation(position: .trailing) {
                    Text(slice.bytes.byteString).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
        }
        .chartLegend(.hidden)
        .chartXAxis(.hidden)
        .frame(height: CGFloat(data.count) * 22 + 8)
    }
}

struct ScanningStatus: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ProgressView(value: model.progress.fraction)
                .frame(maxWidth: 320)
            Text(model.progress.currentName.isEmpty ? "Looking around…" : "Looking at \(model.progress.currentName)…")
                .foregroundStyle(.secondary)
            Text("\(model.progress.filesVisited.formatted()) files · \(model.progress.bytesMeasured.byteString) measured")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.tertiary)
            Button("Stop") { model.cancelScan() }
                .controlSize(.small)
        }
    }
}

// MARK: - Rows

struct CulpritRow: View {
    let result: CulpritResult
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            SymbolIcon(name: result.culprit.symbol, size: 32, tint: result.culprit.risk.color)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(result.culprit.name).font(.headline)
                    RiskBadge(risk: result.culprit.risk)
                }
                Text(result.status == .unreadable ? "macOS keeps this private, so no app can measure it." : result.culprit.summary)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 12)
            if result.status == .found { SizeText(result: result) }
            fixButton
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture { model.sheet = .detail(result.id) }
    }

    @ViewBuilder private var fixButton: some View {
        switch result.culprit.risk {
        case .guideOnly:
            Button("Show me how") { model.sheet = .detail(result.id) }
        case .review:
            Button("Review…") { model.sheet = .detail(result.id) }
        case .safe:
            Button {
                model.fixTapped(result)
            } label: {
                if model.isPro { Text("Fix") } else { Label("Fix", systemImage: "lock.fill") }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

// MARK: - Banners

struct EmergencyBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let plans = model.emergencyPlans
        let total = plans.reduce(Int64(0)) { $0 + $1.totalBytes }
        HStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 2) {
                Text("Your Mac is almost full").font(.headline).foregroundStyle(.white)
                Text(plans.isEmpty
                     ? "Only \(model.disk?.availableBytes.byteString ?? "a little") left. Apps may stop working until some space is freed."
                     : "Only \(model.disk?.availableBytes.byteString ?? "a little") left. Kipple can free about \(total.byteString) right now with \(plans.count) quick, safe fixes.")
                    .foregroundStyle(.white.opacity(0.9))
            }
            Spacer()
            if !plans.isEmpty {
                Button("Free up space now") { model.startEmergencyFix() }
                    .buttonStyle(.borderedProminent)
                    .tint(.white)
                    .foregroundStyle(.red)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.red.gradient)
    }
}

struct FullDiskAccessBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card {
            HStack(spacing: 14) {
                SymbolIcon(name: "lock.shield", size: 36, tint: .blue)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(model.hiddenByFullDiskAccess.count) more places Kipple can check")
                        .font(.headline)
                    Text(model.hiddenByFullDiskAccess.prefix(4).map(\.culprit.name).joined(separator: ", ")
                         + (model.hiddenByFullDiskAccess.count > 4 ? " and more" : "")
                         + ". macOS keeps these private until you allow it.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("Tell me more") { model.sheet = .fullDiskAccess }
            }
        }
    }
}

struct UnexplainedCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let report = model.report, report.unexplainedBytes > 0 {
            Card {
                HStack(alignment: .top, spacing: 14) {
                    SymbolIcon(name: "questionmark.circle", size: 36, tint: .secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("What we can't explain: about \(report.unexplainedBytes.byteString)")
                            .font(.headline)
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
                                .padding(.top, 4)
                        }
                    }
                }
            }
        }
    }
}
