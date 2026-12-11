import SwiftUI
import KippleCore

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
