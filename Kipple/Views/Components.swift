import SwiftUI
import AppKit
import KippleCore

// MARK: - Palette

extension CulpritCategory {
    /// One colour per category, used in the legend, rows and sheets: the deeper tone of the category's
    /// stone in the jar, so a row and its pebble read as the same thing.
    var color: Color {
        switch self {
        case .developer: Paper.dynamic(0x4579C0, 0x78A9E6)
        case .caches: Paper.dynamic(0xB8793A, 0xE0A35A)
        case .appData: Paper.dynamic(0x45A872, 0x7FD3A0)
        case .backups: Paper.dynamic(0x7A6EB6, 0xA69BDA)
        case .aiModels: Paper.dynamic(0xBB6A8C, 0xE097B4)
        case .games: Paper.dynamic(0x3E9A96, 0x6CC4C0)
        case .cloud: Paper.dynamic(0x4590C2, 0x73B9E6)
        case .leftovers: Paper.dynamic(0x9A8468, 0xC4B098)
        case .photosAndMessages: Paper.dynamic(0xC4785D, 0xE8A387)
        case .system: Paper.dynamic(0xA39D92, 0xC9C3B8)
        case .aiAnalysis: Paper.dynamic(0x6E8C2A, 0xB4CF62)
        }
    }
}

extension RiskLevel {
    var badgeText: String {
        switch self {
        case .safe: "Safe to remove"
        case .review: "Yours to decide"
        case .guideOnly: "Use Apple's tools"
        }
    }

    var sectionTitle: String {
        switch self {
        case .safe: "Safe to remove"
        case .review: "Yours to decide"
        case .guideOnly: "Tidy up with Apple's own tools"
        }
    }

    var sectionSubtitle: String {
        switch self {
        case .safe: "Rebuilt automatically. Goes to the Trash first."
        case .review: "You pick what goes. Most of it goes to the Trash first; what can't is marked in amber."
        case .guideOnly: "Kipple never touches these. It shows you Apple's safe way."
        }
    }

    var color: Color {
        switch self {
        case .safe: Paper.accent
        case .review: Paper.amber
        case .guideOnly: Paper.guide
        }
    }

    var symbol: String {
        switch self {
        case .safe: "checkmark.shield.fill"
        case .review: "eye.fill"
        case .guideOnly: "book.fill"
        }
    }
}

// MARK: - Surfaces

/// A card: system background, 1px edge ring, soft shadow.
struct CardModifier: ViewModifier {
    var padding: CGFloat = 18
    var radius: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Paper.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Paper.line, lineWidth: 1))
            .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
    }
}

extension View {
    func card(padding: CGFloat = 18, radius: CGFloat = 14) -> some View {
        modifier(CardModifier(padding: padding, radius: radius))
    }
}

// MARK: - Badges & icons

struct RiskBadge: View {
    let risk: RiskLevel
    /// "Use Apple's tools" would be wrong for things that aren't Apple's.
    var ownTool = false

    var body: some View {
        Label(ownTool ? "Use its own tool" : risk.badgeText, systemImage: risk.symbol)
            .labelStyle(.titleAndIcon)
            .font(.caption.weight(.semibold))
            .imageScale(.small)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(risk.color)
            .background(risk.color.opacity(0.13), in: Capsule())
            .fixedSize()
    }
}

/// Newer SF Symbol names don't exist on older macOS; fall back instead of showing nothing.
func safeSymbol(_ name: String, fallback: String = "folder.fill") -> String {
    NSImage(systemSymbolName: name, accessibilityDescription: nil) == nil ? fallback : name
}

/// SF Symbol on a tinted rounded tile.
struct SymbolTile: View {
    let name: String
    var size: CGFloat = 36
    var tint: Color = Paper.accent

    var body: some View {
        Image(systemName: safeSymbol(name))
            .font(.system(size: size * 0.46, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).fill(tint.opacity(0.14)))
            .overlay(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).strokeBorder(tint.opacity(0.2), lineWidth: 1))
            .accessibilityHidden(true)
    }
}

struct ItemIcon: View {
    let item: ScanItem
    let fallbackSymbol: String
    var tint: Color = Paper.muted
    @Environment(AppModel.self) private var model

    var body: some View {
        if let identity = model.identity.identity(for: item.bundleID) {
            Image(nsImage: identity.icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 24, height: 24)
        } else {
            Image(systemName: safeSymbol(fallbackSymbol))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
        }
    }
}

struct SizeText: View {
    let result: CulpritResult
    var font: Font = .body

    var body: some View {
        if result.sizeIsKnown {
            Text(result.totalBytes.byteString)
                .font(font.monospacedDigit().weight(.semibold))
                .contentTransition(.numericText())
        } else {
            Text("\(result.items.count) found")
                .font(font.weight(.semibold))
        }
    }
}

/// Thin proportional bar, to compare sizes at a glance.
struct ShareBar: View {
    let fraction: Double
    let color: Color
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            Capsule()
                .fill(color.opacity(0.85))
                .frame(width: max(height, geo.size.width * min(1, max(0, fraction))))
        }
        .frame(height: height)
        .background(Capsule().fill(Paper.ink.opacity(0.06)))
        .accessibilityHidden(true)
    }
}

struct NumberedSteps: View {
    let steps: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.callout.weight(.bold).monospacedDigit())
                        .foregroundStyle(Paper.accent)
                        .frame(width: 24, height: 24)
                        .background(Paper.accent.opacity(0.14), in: Circle())
                    Text(inline: step)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct SectionHeader: View {
    let title: String
    var subtitle: String?
    var trailing: String?
    var tint: Color = Paper.ink
    var symbol: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    if let symbol {
                        Image(systemName: symbol).foregroundStyle(tint)
                    }
                    Text(title).font(.serif(19)).accessibilityAddTraits(.isHeader)
                }
                if let subtitle {
                    Text(subtitle).font(.callout).foregroundStyle(Paper.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Paper.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Subtle highlight for clickable rows.
struct HoverHighlight: ViewModifier {
    @State private var hovering = false
    func body(content: Content) -> some View {
        content
            .background(hovering ? Paper.ink.opacity(0.045) : Color.clear)
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

extension View {
    func hoverHighlight() -> some View { modifier(HoverHighlight()) }
}

/// When the CI screenshot renderer runs, entrance animations are skipped so frames show the final state.
enum Motion {
    static var isStatic: Bool { ProcessInfo.processInfo.environment["KIPPLE_RENDER_SCREENSHOTS"] != nil }
    /// No choreography: screenshots, or the user turned on Reduce Motion.
    @MainActor static var reduced: Bool { isStatic || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// The animation to use, or none at all when Reduce Motion is on: springs and bounces go through here.
    @MainActor static func spring(_ animation: Animation) -> Animation? { reduced ? nil : animation }
}
