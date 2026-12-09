import SwiftUI
import KippleCore

// MARK: - Treemap layout

enum Squarify {
    /// Squarified treemap: rectangles with areas proportional to `values`, as square as possible.
    static func layout(_ values: [Double], in bounds: CGRect) -> [CGRect] {
        let total = values.reduce(0, +)
        guard total > 0, bounds.width > 0, bounds.height > 0 else { return values.map { _ in .zero } }
        let scale = bounds.width * bounds.height / total
        var areas = values.enumerated().map { (index: $0.offset, area: $0.element * scale) }
        var result = [CGRect](repeating: .zero, count: values.count)
        var rect = bounds
        var row: [(index: Int, area: Double)] = []

        func worst(_ row: [(index: Int, area: Double)], _ side: Double) -> Double {
            let s = row.reduce(0) { $0 + $1.area }
            guard s > 0, let mx = row.map(\.area).max(), let mn = row.map(\.area).min(), mn > 0 else { return .infinity }
            return max(side * side * mx / (s * s), (s * s) / (side * side * mn))
        }
        func lay(_ row: [(index: Int, area: Double)]) {
            let s = row.reduce(0) { $0 + $1.area }
            if rect.width >= rect.height {
                let w = s / rect.height
                var y = rect.minY
                for item in row {
                    let h = item.area / w
                    result[item.index] = CGRect(x: rect.minX, y: y, width: w, height: h)
                    y += h
                }
                rect = CGRect(x: rect.minX + w, y: rect.minY, width: rect.width - w, height: rect.height)
            } else {
                let h = s / rect.width
                var x = rect.minX
                for item in row {
                    let w = item.area / h
                    result[item.index] = CGRect(x: x, y: rect.minY, width: w, height: h)
                    x += w
                }
                rect = CGRect(x: rect.minX, y: rect.minY + h, width: rect.width, height: rect.height - h)
            }
        }
        while let next = areas.first {
            let side = min(rect.width, rect.height)
            if row.isEmpty || worst(row + [next], side) <= worst(row, side) {
                row.append(next)
                areas.removeFirst()
            } else {
                lay(row)
                row = []
            }
        }
        if !row.isEmpty { lay(row) }
        return result
    }
}

// MARK: - Space map

/// Everything Kipple found, as tiles sized by the space they use. Click a tile to see inside.
struct SpaceMap: View {
    let results: [CulpritResult]
    @Environment(AppModel.self) private var model
    @State private var appeared = Motion.isStatic
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tiles: [CulpritResult] {
        Array(results.filter { $0.sizeIsKnown && $0.totalBytes > 0 }.sorted { $0.totalBytes > $1.totalBytes }.prefix(14))
    }

    var body: some View {
        let tiles = self.tiles
        GeometryReader { geo in
            let rects = Squarify.layout(tiles.map { Double($0.totalBytes) }, in: CGRect(origin: .zero, size: geo.size))
            ZStack(alignment: .topLeading) {
                ForEach(Array(tiles.enumerated()), id: \.element.id) { index, result in
                    let r = rects[index].insetBy(dx: 2.5, dy: 2.5)
                    SpaceTile(result: result, size: r.size)
                        .frame(width: max(0, r.width), height: max(0, r.height))
                        .offset(x: r.minX, y: r.minY)
                        .scaleEffect(appeared ? 1 : 0.5, anchor: .center)
                        .opacity(appeared ? 1 : 0)
                        .animation(reduceMotion ? nil : .spring(duration: 0.7, bounce: 0.3).delay(Double(index) * 0.045), value: appeared)
                        .onTapGesture { model.sheet = .detail(result.id) }
                }
            }
        }
        .frame(height: 300)
        .onAppear { if !appeared { appeared = true } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Space map")
    }
}

struct SpaceTile: View {
    let result: CulpritResult
    let size: CGSize
    @State private var hovering = false

    private var color: Color { result.culprit.category.color }
    private var compact: Bool { size.width < 120 || size.height < 70 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: [.white.opacity(0.14), .black.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing))
                )
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.22), lineWidth: 1)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .top) {
                    Image(systemName: safeSymbol(result.culprit.symbol))
                        .font(.system(size: compact ? 12 : 15, weight: .semibold))
                    Spacer(minLength: 0)
                    if !compact && size.width > 160 {
                        Text(result.culprit.risk.shortLabel)
                            .font(.system(size: 9.5, weight: .heavy))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.white.opacity(0.28), in: Capsule())
                    }
                }
                Spacer(minLength: 0)
                if size.height > 46 {
                    Text(result.culprit.name)
                        .font(.system(size: compact ? 10.5 : 12.5, weight: .semibold))
                        .lineLimit(compact ? 1 : 2)
                }
                Text(result.totalBytes.byteString)
                    .font(.system(size: compact ? 13 : 20, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.2), radius: 1, y: 1)
            .padding(compact ? 7 : 11)
        }
        .scaleEffect(hovering ? 1.025 : 1)
        .shadow(color: color.opacity(hovering ? 0.45 : 0), radius: 12, y: 6)
        .zIndex(hovering ? 1 : 0)
        .animation(.spring(duration: 0.3), value: hovering)
        .onHover { hovering = $0 }
        .help("\(result.culprit.name): \(result.totalBytes.byteString). Click to see inside.")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

extension RiskLevel {
    var shortLabel: String {
        switch self {
        case .safe: "SAFE"
        case .review: "REVIEW"
        case .guideOnly: "GUIDE"
        }
    }
}

// MARK: - Scanning animation

/// Radar rings around the disk while Kipple looks, with what it finds popping in.
struct ScanningRadar: View {
    @Environment(AppModel.self) private var model
    private let dots: [(CulpritCategory, Double, Double)] = [
        (.caches, 0.1, 0.55), (.developer, 0.35, 0.8), (.backups, 0.6, 0.62), (.appData, 0.85, 0.9),
        (.aiModels, 0.22, 0.95), (.photosAndMessages, 0.72, 0.45), (.leftovers, 0.5, 0.98), (.system, 0.95, 0.7),
    ]

    var body: some View {
        VStack(spacing: 18) {
            TimelineView(.animation(paused: Motion.isStatic)) { context in
                let t = Motion.isStatic ? 1.2 : context.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(0..<3, id: \.self) { i in
                        let phase = (t / 2.4 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                        Circle()
                            .stroke(Color.accentColor.opacity(0.5 * (1 - phase)), lineWidth: 2)
                            .frame(width: 70 + 230 * phase, height: 70 + 230 * phase)
                    }
                    // Sweep
                    Circle()
                        .trim(from: 0, to: 0.18)
                        .stroke(AngularGradient(colors: [Color.accentColor.opacity(0), Color.accentColor.opacity(0.7)], center: .center),
                                style: StrokeStyle(lineWidth: 110, lineCap: .butt))
                        .frame(width: 110, height: 110)
                        .rotationEffect(.degrees(t * 120))
                        .blur(radius: 6)
                        .opacity(0.5)
                    // Found things
                    ForEach(Array(dots.enumerated()), id: \.offset) { i, dot in
                        let angle = dot.1 * 2 * .pi
                        let visible = model.progress.fraction >= Double(i) / Double(dots.count) * 0.9
                        Circle()
                            .fill(dot.0.color)
                            .frame(width: 14, height: 14)
                            .shadow(color: dot.0.color.opacity(0.6), radius: 6)
                            .offset(x: cos(angle) * 125 * dot.2, y: sin(angle) * 125 * dot.2)
                            .scaleEffect(visible ? 1 : 0.01)
                            .animation(.spring(duration: 0.5, bounce: 0.5), value: visible)
                    }
                    Image(systemName: "internaldrive.fill")
                        .font(.system(size: 40))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.tint)
                        .frame(width: 84, height: 84)
                        .background(Circle().fill(Color(nsColor: .controlBackgroundColor)))
                        .overlay(Circle().strokeBorder(Color.accentColor.opacity(0.3)))
                        .shadow(color: .black.opacity(0.1), radius: 10, y: 4)
                }
                .frame(height: 300)
            }
            VStack(spacing: 4) {
                Text(model.progress.currentName.isEmpty ? "Looking around…" : "Looking at \(model.progress.currentName)")
                    .font(.title3.weight(.semibold))
                    .contentTransition(.opacity)
                Text("\(model.progress.filesVisited.formatted()) files · \(model.progress.bytesMeasured.byteString)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .card(padding: 20, radius: 18)
    }
}

// MARK: - Welcome art

/// Loops: grey "System Data" splits into colours, then messy files drop into a folder.
struct WelcomeArt: View {
    @State private var step = Motion.isStatic ? 1 : 0
    private let colors: [Color] = [.orange, .yellow, .purple, .green, .blue, .pink]

    var body: some View {
        VStack(spacing: 22) {
            // Storage bar
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(Array(colors.enumerated()), id: \.offset) { i, c in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(step >= 1 ? c : Color.gray.opacity(0.45))
                            .frame(width: (geo.size.width - 10) * [0.3, 0.2, 0.17, 0.1, 0.09, 0.14][i])
                            .animation(.spring(duration: 0.6).delay(Double(i) * 0.07), value: step)
                    }
                }
            }
            .frame(width: 320, height: 22)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay {
                Text("System Data ?")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.white)
                    .opacity(step == 0 ? 1 : 0)
                    .animation(.easeOut(duration: 0.3), value: step)
            }

            // Files into a folder
            ZStack {
                Image(systemName: "folder.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(LinearGradient(colors: [Color(red: 0.5, green: 0.8, blue: 0.98), Color(red: 0.29, green: 0.66, blue: 0.94)],
                                                    startPoint: .top, endPoint: .bottom))
                    .offset(y: 30)
                    .symbolEffect(.bounce, value: step == 2)
                ForEach(0..<3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Color.primary.opacity(0.15)))
                        .frame(width: 30, height: 38)
                        .rotationEffect(.degrees(step >= 2 ? 0 : Double(i - 1) * 18))
                        .offset(x: step >= 2 ? 0 : CGFloat(i - 1) * 70, y: step >= 2 ? 26 : -34)
                        .scaleEffect(step >= 2 ? 0.4 : 1)
                        .opacity(step >= 2 ? 0 : 1)
                        .animation(.spring(duration: 0.7, bounce: 0.25).delay(Double(i) * 0.12), value: step)
                }
            }
            .frame(height: 110)
        }
        .task {
            guard !Motion.isStatic else { step = 1; return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.2)); step = 1
                try? await Task.sleep(for: .seconds(1.6)); step = 2
                try? await Task.sleep(for: .seconds(2.0)); step = 0
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Reading animation (Tidy)

/// A document with a scan line passing over it.
struct ReadingDoc: View {
    var body: some View {
        TimelineView(.animation(paused: Motion.isStatic)) { ctx in
            let t = Motion.isStatic ? 0.4 : (ctx.date.timeIntervalSinceReferenceDate / 1.4).truncatingRemainder(dividingBy: 1)
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.14)))
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(0..<6, id: \.self) { i in
                        Capsule().fill(Color.primary.opacity(0.14)).frame(width: [44, 36, 40, 28, 38, 22][i], height: 4)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                Rectangle()
                    .fill(LinearGradient(colors: [Color.accentColor.opacity(0), Color.accentColor.opacity(0.55), Color.accentColor.opacity(0)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(height: 16)
                    .offset(y: 64 * t)
                    .blendMode(.plusLighter)
            }
            .frame(width: 60, height: 76)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
        }
    }
}

// MARK: - Stacked copies (Duplicates)

struct CopiesStack: View {
    let url: URL
    let count: Int

    var body: some View {
        ZStack {
            ForEach(0..<min(count, 3), id: \.self) { i in
                Image(nsImage: TidyModel.icon(for: url))
                    .resizable()
                    .frame(width: 30, height: 30)
                    .rotationEffect(.degrees(Double(i) * 8 - 8))
                    .offset(x: CGFloat(i) * 6, y: CGFloat(-i) * 2)
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
            }
        }
        .frame(width: 46, height: 38)
    }
}
