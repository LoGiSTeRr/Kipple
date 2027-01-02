import SwiftUI
import AppKit
import CoreText
import KippleCore

/// The landing page's look: warm paper, a serif for headings, teal for good news, red for trouble.
/// Every colour has a dark-mode twin, so the app still feels like the site at night.
enum Paper {
    static func hex(_ v: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: alpha)
    }
    static func dynamic(_ light: UInt32, _ dark: UInt32, increased: (light: UInt32, dark: UInt32)? = nil) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            // Accessibility › Display › Increase contrast switches to the high-contrast appearances:
            // quiet greys and hairlines get firmer there.
            let match = appearance.bestMatch(from: [.darkAqua, .aqua, .accessibilityHighContrastDarkAqua,
                                                    .accessibilityHighContrastAqua])
            let isDark = match == .darkAqua || match == .accessibilityHighContrastDarkAqua
            let isHigh = match == .accessibilityHighContrastAqua || match == .accessibilityHighContrastDarkAqua
            if let increased, isHigh { return hex(isDark ? increased.dark : increased.light) }
            return isDark ? hex(dark) : hex(light)
        })
    }

    static let background = dynamic(0xF5EFE4, 0x1E1B17)
    static let backgroundDeep = dynamic(0xEFE6D6, 0x191612)
    static let card = dynamic(0xFCFAF6, 0x2A2621)
    static let ink = dynamic(0x2B2721, 0xEFE8DC)
    /// The site's muted ink (#6B6458): 4.9:1 on the paper, readable at caption size.
    static let muted = dynamic(0x6B6458, 0xA39A8C, increased: (0x4F4A41, 0xC4BCAF))
    static let line = dynamic(0xE6DDCC, 0x3A342C, increased: (0xB9AE9A, 0x6A6054))
    static let accent = dynamic(0x0E7468, 0x4FB3A4, increased: (0x0A5A51, 0x74D3C5))
    /// Text on an accent fill: white on the deep light-mode teal, near-black on the brighter dark-mode teal
    /// (white there measured 2.5:1).
    static let onAccent = dynamic(0xFFFFFF, 0x0F1F1C)
    // Red, amber and guide are also text (notes, badges): dark enough in light mode for 4.5:1 on the paper.
    static let red = dynamic(0xB23A33, 0xE0756C, increased: (0x92271F, 0xF29A92))
    static let amber = dynamic(0x8A5A22, 0xE0A45A, increased: (0x6E4515, 0xF2BE7A))
    /// "Clean it with Apple's own tools": a calm, neutral marker.
    static let guide = dynamic(0x6E6455, 0xA89C8A, increased: (0x564E42, 0xC6BBA9))
    static let oakTop = dynamic(0xF1E5CF, 0x5A4A36)
    static let oakEdge = dynamic(0xCDB085, 0x4A3B2A)
    static let kraft = Color(nsColor: hex(0xDCC29A))
}

/// The site's main button: ink on paper. Drawn by hand so it looks the same whether or not the window is in front.
struct InkButtonStyle: ButtonStyle {
    /// Ink by default; amber for actions that can't be undone.
    var fill: Color = Paper.ink
    var text: Color = Paper.background
    /// The small size, for buttons inside list rows.
    var compact = false
    @Environment(\.isEnabled) private var isEnabled

    // Spelled out: the private environment property would make the memberwise init private.
    init(fill: Color = Paper.ink, text: Color = Paper.background, compact: Bool = false) {
        self.fill = fill
        self.text = text
        self.compact = compact
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 11.5 : 13.5, weight: .semibold))
            .foregroundStyle(text)
            .padding(.horizontal, compact ? 11 : 18)
            .padding(.vertical, compact ? 4 : 10)
            .background(fill.opacity(configuration.isPressed ? 0.82 : 1), in: Capsule(style: .circular))
            .shadow(color: .black.opacity(compact ? 0.08 : 0.12), radius: compact ? 3 : 6, y: compact ? 1 : 3)
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(Capsule(style: .circular))
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// The site's secondary button (btn-line): an ink outline on paper, the same size as the ink button beside it.
struct LineButtonStyle: ButtonStyle {
    /// The small size, for buttons inside list rows.
    var compact = false

    init(compact: Bool = false) { self.compact = compact }

    func makeBody(configuration: Configuration) -> some View {
        LineButtonBody(configuration: configuration, compact: compact)
    }
}

private struct LineButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let compact: Bool
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    var body: some View {
        configuration.label
            .font(.system(size: compact ? 11.5 : 13.5, weight: .medium))
            .foregroundStyle(Paper.ink)
            .padding(.horizontal, compact ? 11 : 18)
            .padding(.vertical, compact ? 4 : 10)
            .background(Paper.card.opacity(isEnabled && (hovering || configuration.isPressed) ? 1 : 0), in: Capsule(style: .circular))
            .overlay(Capsule(style: .circular).strokeBorder(Paper.ink.opacity(compact ? 0.5 : 0.78), lineWidth: compact ? 1 : 1.5))
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(Capsule(style: .circular))
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

/// The width the page's content really has: measured on the scroll view itself (its size is the window's,
/// whatever its content does), minus the page padding. Stages pick their layout and scale from it.
private struct ContentWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    var contentWidth: CGFloat? {
        get { self[ContentWidthKey.self] }
        set { self[ContentWidthKey.self] = newValue }
    }
}

/// Reads the width of the view it's on (on appear too, so a width that never changes is still reported).
struct WidthReader: View {
    @Binding var width: CGFloat?

    var body: some View {
        GeometryReader { g in
            Color.clear
                .onAppear { width = g.size.width }
                .onChange(of: g.size.width) { _, w in width = w }
        }
    }
}

/// The site's heading font, Shippori Mincho SemiBold (SIL Open Font License, license in Resources), bundled with the app.
enum BundledFonts {
    static let serifName = "ShipporiMincho-SemiBold"

    /// Call once at launch, before any view draws.
    static func register() {
        for url in Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [] {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// If the font somehow didn't load, headings fall back to Apple's serif (New York), never to plain sans.
    static let hasSerif: Bool = NSFont(name: serifName, size: 12) != nil
}

extension Text {
    /// Catalog text may carry inline Markdown, such as a command in `backticks`: show it styled, not as raw marks.
    init(inline markdown: String) {
        if let styled = try? AttributedString(markdown: markdown,
                                              options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            self.init(styled)
        } else {
            self.init(verbatim: markdown)
        }
    }
}

extension Font {
    /// The heading serif: the site's Shippori Mincho (it has one weight, SemiBold), or New York as a fallback.
    static func serif(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        BundledFonts.hasSerif ? .custom(BundledFonts.serifName, fixedSize: size)
                              : .system(size: size, weight: weight, design: .serif)
    }
}

/// Stone colours. What Kipple found is colourful; your own stuff stays in calm tints.
enum StoneColors {
    struct Look {
        var base: NSColor
        var dark: NSColor
        var light: NSColor { base.blended(withFraction: 0.42, of: .white) ?? base }
    }

    static func look(_ base: UInt32, _ dark: UInt32) -> Look { Look(base: Paper.hex(base), dark: Paper.hex(dark)) }

    static var unknown: Look { look(0xBFB8AD, 0x9A9388) }

    /// Apps, your files and the rest of the Mac: one calm color per row of the legend, so the two read together.
    static var apps: Look { look(0x9AABC6, 0x7387A6) }
    static var files: Look { look(0xDCC08C, 0xBD9B5C) }
    static var hidden: Look { look(0xB99AAE, 0x92708A) }
    static func group(_ group: RestPlace.Group) -> Look {
        switch group {
        case .folders: look(0xE08B8B, 0xB95F5F)
        case .appData: look(0xC493D8, 0x9763B0)
        case .macOS: look(0x8C9BE0, 0x5F6FBE)
        }
    }

    static func look(for pebble: Pebble, iconTint: NSColor?) -> Look {
        switch pebble.kind {
        case .context(let id): return id == "apps" ? apps : files
        case .system: return pebble.isPrivate ? hidden : group(.macOS)
        case .place(let kind): return group(kind.group)
        case .found:
            if let iconTint {
                return Look(base: iconTint, dark: iconTint.blended(withFraction: 0.32, of: .black) ?? iconTint)
            }
            switch pebble.category ?? .caches {
            case .developer: return look(0x78A9E6, 0x4579C0)
            case .caches: return look(0xE0A35A, 0xB8793A)
            case .appData: return look(0x7FD3A0, 0x45A872)
            case .backups: return look(0xA69BDA, 0x7A6EB6)
            case .aiModels: return look(0xE097B4, 0xBB6A8C)
            case .games: return look(0x6CC4C0, 0x3E9A96)
            case .cloud: return look(0x73B9E6, 0x4590C2)
            case .leftovers: return look(0xC4B098, 0x9A8468)
            case .photosAndMessages: return look(0xE8A387, 0xC4785D)
            case .system: return group(.macOS)
            case .aiAnalysis: return look(0xB4CF62, 0x86A23A)
            }
        }
    }
}

/// A muted colour taken from an app's own icon, so its stone matches the app.
@MainActor
enum IconTint {
    private static var cache: [String: NSColor] = [:]

    static func tint(for image: NSImage, key: String) -> NSColor? {
        if let hit = cache[key] { return hit }
        let side = 8
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return nil }
        var r = 0.0, g = 0.0, b = 0.0, weight = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let a = Double(pixels[i + 3]) / 255
            guard a > 0.4 else { continue }
            let pr = Double(pixels[i]) / 255 / a, pg = Double(pixels[i + 1]) / 255 / a, pb = Double(pixels[i + 2]) / 255 / a
            // Favour saturated pixels: they carry the app's colour, not its white or gray background.
            let sat = max(pr, pg, pb) - min(pr, pg, pb)
            let w = a * (0.15 + sat)
            r += pr * w; g += pg * w; b += pb * w; weight += w
        }
        guard weight > 0 else { return nil }
        let raw = NSColor(srgbRed: r / weight, green: g / weight, blue: b / weight, alpha: 1)
        // Mute it towards the paper so the jar stays calm.
        let muted = raw.blended(withFraction: 0.3, of: Paper.hex(0xE8DFCF)) ?? raw
        cache[key] = muted
        return muted
    }
}

/// How full the disk is, said the same way everywhere (headline, big number, level line, Settings).
/// Red only when it really is almost full; "getting full" is amber. Red on every 90%-used Mac is how
/// scare-cleaners talk.
extension DiskInfo {
    var isTight: Bool {
        isCriticallyLow || availableBytes < 15_000_000_000 || Double(availableBytes) < Double(totalBytes) * 0.05
    }

    var isGettingFull: Bool {
        !isTight && Double(usedBytes) / Double(max(1, totalBytes)) > 0.9
    }

    var fillColor: Color { isTight ? Paper.red : isGettingFull ? Paper.amber : Paper.accent }
}
