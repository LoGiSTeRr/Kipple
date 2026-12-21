import SwiftUI
import AppKit

// Small visual pieces that say things at a glance instead of in paragraphs:
// fact chips, a "Why?" for the long version, and a picture of the Full Disk Access switch.

// MARK: - Fact chips

/// A fact in two to five words, with an icon. Several of them wrap like tags.
struct Fact {
    let symbol: String
    let text: String
    var tint: Color = Paper.accent

    init(_ symbol: String, _ text: String, tint: Color = Paper.accent) {
        self.symbol = symbol
        self.text = text
        self.tint = tint
    }
}

struct FactChip: View {
    let fact: Fact

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: fact.symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(fact.tint)
            Text(fact.text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Paper.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(fact.tint.opacity(0.1), in: Capsule())
        .overlay(Capsule().strokeBorder(fact.tint.opacity(0.2)))
        .accessibilityElement(children: .combine)
    }
}

struct FactRow: View {
    let facts: [Fact]
    var centered = false

    var body: some View {
        FlowLayout(centered: centered) {
            ForEach(facts, id: \.text) { FactChip(fact: $0) }
        }
    }
}

/// Lays chips out in lines, wrapping when a line is full.
struct FlowLayout: Layout {
    var centered = false
    var spacing: CGFloat = 7
    var lineSpacing: CGFloat = 7

    private func lines(_ subviews: Subviews, width: CGFloat) -> [[(index: Int, size: CGSize)]] {
        var out: [[(index: Int, size: CGSize)]] = [[]]
        var x: CGFloat = 0
        for (i, s) in subviews.enumerated() {
            let size = s.sizeThatFits(.unspecified)
            // A pixel of slack: the width we reported comes back rounded, and an exact fit must not wrap.
            if x > 0 && x + size.width > width + 1 {
                out.append([])
                x = 0
            }
            out[out.count - 1].append((i, size))
            x += size.width + spacing
        }
        return out
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = lines(subviews, width: width)
        let widest = rows.map { row in row.reduce(0) { $0 + $1.size.width } + spacing * CGFloat(max(0, row.count - 1)) }.max() ?? 0
        let height = rows.reduce(0) { $0 + ($1.map(\.size.height).max() ?? 0) } + lineSpacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: (proposal.width.map { min($0, widest) } ?? widest).rounded(.up), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in lines(subviews, width: bounds.width) {
            let rowWidth = row.reduce(0) { $0 + $1.size.width } + spacing * CGFloat(max(0, row.count - 1))
            var x = centered ? bounds.minX + (bounds.width - rowWidth) / 2 : bounds.minX
            let rowHeight = row.map(\.size.height).max() ?? 0
            for item in row {
                subviews[item.index].place(at: CGPoint(x: x, y: y + (rowHeight - item.size.height) / 2),
                                           proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += rowHeight + lineSpacing
        }
    }
}

// MARK: - The long version, only if you want it

struct WhyToggle: View {
    var label = "Why?"
    let text: String
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { open.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Text(open ? "Less" : label)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .font(.callout.weight(.medium))
                .foregroundStyle(Paper.accent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open {
                Text(inline: text)
                    .font(.callout)
                    .foregroundStyle(Paper.muted)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
    }
}

// MARK: - Full Disk Access, shown instead of described

/// A small System Settings window: Privacy & Security › Full Disk Access, and Kipple's switch turning on.
struct AccessPicture: View {
    @State private var on = Motion.isStatic

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach([0xEE6A5F, 0xF5BD4F, 0x61C454] as [UInt32], id: \.self) { c in
                    Circle().fill(Color(nsColor: Paper.hex(c))).frame(width: 9, height: 9)
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .frame(height: 26)

            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    sidebarRow("wifi", "Wi-Fi", 0x4A90E2, selected: false)
                    sidebarRow("bell.badge.fill", "Notifications", 0xE5553F, selected: false)
                    sidebarRow("hand.raised.fill", "Privacy & Security", 0x4A7BD0, selected: true)
                    sidebarRow("gearshape.fill", "General", 0x8E8E93, selected: false)
                    Spacer(minLength: 0)
                }
                .padding(8)
                .frame(width: 176)   // wide enough for the whole "Privacy & Security"
                .background(Paper.ink.opacity(0.04))

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left").font(.system(size: 9, weight: .bold)).foregroundStyle(Paper.muted)
                        Text("Full Disk Access").font(.system(size: 12, weight: .bold)).foregroundStyle(Paper.ink)
                    }
                    VStack(spacing: 0) {
                        // Another app, kept neutral: the picture is about Kipple's switch, nothing else.
                        appRow(icon: AnyView(Image(systemName: "app.fill").font(.system(size: 11)).foregroundStyle(.white)
                                    .frame(width: 20, height: 20).background(Color(nsColor: Paper.hex(0xB5AEA2)), in: RoundedRectangle(cornerRadius: 5))),
                               name: "Other app", on: false, highlight: false)
                            .opacity(0.55)
                        Divider().padding(.leading, 34)
                        appRow(icon: AnyView(Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 20, height: 20)),
                               name: "Kipple", on: on, highlight: true)
                    }
                    .background(Paper.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Paper.line))
                    Spacer(minLength: 0)
                }
                .padding(12)
            }
        }
        .frame(width: 466, height: 176)
        .background(Paper.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Paper.ink.opacity(0.12)))
        .shadow(color: .black.opacity(0.12), radius: 16, y: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("System Settings, Privacy and Security, Full Disk Access: turn on Kipple.")
        .task {
            guard !on else { return }
            if Motion.reduced { on = true; return }   // Reduce Motion: just the end state
            // Off, then on, once: the one thing to do. It stays on, so it never looks like it switched itself off.
            try? await Task.sleep(for: .seconds(1.1))
            withAnimation(.spring(duration: 0.45, bounce: 0.3)) { on = true }
        }
    }

    private func sidebarRow(_ symbol: String, _ name: String, _ color: UInt32, selected: Bool) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 9, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(Color(nsColor: Paper.hex(color)), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            Text(name).font(.system(size: 11, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? .white : Paper.ink).lineLimit(1)
        }
        .padding(.horizontal, 6).padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? Color(nsColor: Paper.hex(0x4A7BD0)) : .clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func appRow(icon: AnyView, name: String, on: Bool, highlight: Bool) -> some View {
        HStack(spacing: 8) {
            icon
            Text(name).font(.system(size: 12, weight: highlight ? .semibold : .regular)).foregroundStyle(Paper.ink)
            Spacer()
            MiniSwitch(on: on)
                .overlay(alignment: .bottomTrailing) {
                    if highlight {
                        Image(systemName: "cursorarrow")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(.black)
                            .shadow(color: .white, radius: 0.5)
                            .offset(x: 10, y: 14)
                    }
                }
        }
        .padding(.horizontal, 8).padding(.vertical, 7)
        .background(highlight ? Paper.accent.opacity(on ? 0.1 : 0.04) : .clear)
    }
}

/// The macOS switch, drawn small.
struct MiniSwitch: View {
    let on: Bool

    var body: some View {
        Capsule()
            .fill(on ? Paper.accent : Paper.ink.opacity(0.18))
            .frame(width: 30, height: 17)
            .overlay(alignment: on ? .trailing : .leading) {
                Circle().fill(.white).frame(width: 14, height: 14).padding(1.5)
                    .shadow(color: .black.opacity(0.2), radius: 1, y: 0.5)
            }
    }
}

/// The picture, its three steps as short labels, and the three promises as chips.
struct AccessExplainer: View {
    var body: some View {
        VStack(spacing: 16) {
            AccessPicture()
            HStack(spacing: 18) {
                step(1, "Open Settings")
                step(2, "Turn on Kipple")
                step(3, "Kipple carries on")
            }
            FactRow(facts: [
                Fact("eye.fill", "Looks, never uploads"),
                Fact("lock.fill", "Never leaves your Mac"),
                Fact("trash.fill", "Asks before removing anything"),
            ], centered: true)
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(spacing: 6) {
            Text("\(n)").font(.system(size: 11, weight: .bold)).foregroundStyle(Paper.onAccent)
                .frame(width: 18, height: 18).background(Paper.accent, in: Circle())
            Text(text).font(.callout.weight(.medium)).foregroundStyle(Paper.ink)
        }
    }
}
