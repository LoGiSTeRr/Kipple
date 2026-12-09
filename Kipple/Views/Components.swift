import SwiftUI
import AppKit
import KippleCore

extension RiskLevel {
    var badgeText: String {
        switch self {
        case .safe: "Safe to remove"
        case .review: "Have a look first"
        case .guideOnly: "Use Apple's tools"
        }
    }

    var color: Color {
        switch self {
        case .safe: .green
        case .review: .orange
        case .guideOnly: .blue
        }
    }

    var symbol: String {
        switch self {
        case .safe: "checkmark.shield"
        case .review: "eye"
        case .guideOnly: "book"
        }
    }
}

struct RiskBadge: View {
    let risk: RiskLevel
    var body: some View {
        Label(risk.badgeText, systemImage: risk.symbol)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(risk.color)
            .background(risk.color.opacity(0.12), in: Capsule())
            .fixedSize()
    }
}

/// SF Symbol with a safe fallback, since newer symbol names don't exist on older macOS.
struct SymbolIcon: View {
    let name: String
    var size: CGFloat = 28
    var tint: Color = .accentColor

    var body: some View {
        Image(systemName: NSImage(systemSymbolName: name, accessibilityDescription: nil) == nil ? "folder" : name)
            .font(.system(size: size * 0.5, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
    }
}

struct ItemIcon: View {
    let item: ScanItem
    let fallbackSymbol: String
    @Environment(AppModel.self) private var model

    var body: some View {
        if let identity = model.identity.identity(for: item.bundleID) {
            Image(nsImage: identity.icon)
                .resizable()
                .frame(width: 22, height: 22)
        } else {
            Image(systemName: NSImage(systemSymbolName: fallbackSymbol, accessibilityDescription: nil) == nil ? "folder" : fallbackSymbol)
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
        }
    }
}

struct SizeText: View {
    let result: CulpritResult
    var body: some View {
        if result.sizeIsKnown {
            Text(result.totalBytes.byteString)
                .font(.body.monospacedDigit().weight(.semibold))
        } else {
            Text("\(result.items.count) found")
                .font(.body.weight(.semibold))
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct NumberedSteps: View {
    let steps: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.callout.weight(.bold).monospacedDigit())
                        .frame(width: 22, height: 22)
                        .background(Color.accentColor.opacity(0.15), in: Circle())
                    Text(step)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
