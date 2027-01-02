import SwiftUI
import KippleCore

/// "Kipple 1.0.1 is ready", in the bottom corner of the window. One click on Update does the rest: the same card shows
/// the download, and Kipple opens again as the new version.
struct UpdateCard: View {
    @Environment(UpdaterModel.self) private var updater
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsNotes: Bool
    @State private var notesHeight: CGFloat = 0

    /// Screenshots open the notes.
    init(showsNotes: Bool = false) { _showsNotes = State(initialValue: showsNotes) }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if let card = updater.card {
                HStack(alignment: .top, spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable().frame(width: 40, height: 40)
                        .accessibilityHidden(true)
                    content(card).frame(maxWidth: .infinity, alignment: .leading)
                    if canClose(card) { closeButton(card) }
                }
                .card(padding: 14)
                .shadow(color: .black.opacity(0.14), radius: 18, y: 8)
                .frame(width: 340)
                .accessibilityElement(children: .contain)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.28), value: updater.card == nil)
        .animation(.easeOut(duration: 0.2), value: showsNotes)
        .onChange(of: updater.offer) { showsNotes = false }
    }

    @ViewBuilder private func content(_ card: UpdaterModel.Card) -> some View {
        switch card {
        case .checking:
            words("Checking for updates…")
        case .upToDate(let version):
            words("You're up to date", "Kipple \(version) is the newest version.")
        case .updated(let version):
            words("Updated to Kipple \(version)", "Your license, settings and History are all here.")
        case .ready(let offer):
            VStack(alignment: .leading, spacing: 10) {
                words("Kipple \(offer.version) is ready",
                      offer.page == nil ? "One click: Kipple updates and opens again." : "Download it from the website and drag it to Applications.")
                if showsNotes { notes(offer.notes) }
                HStack(spacing: 14) {
                    Button(offer.page == nil ? "Update" : "Download") { updater.update() }
                        .buttonStyle(InkButtonStyle(compact: true))
                    if !offer.notes.isEmpty {
                        Button(showsNotes ? "Show less" : "What's new") { showsNotes.toggle() }
                            .buttonStyle(.plain).font(.callout).foregroundStyle(Paper.accent)
                    }
                }
            }
        case .downloading(let version, let fraction):
            VStack(alignment: .leading, spacing: 8) {
                words("Updating to Kipple \(version)", fraction == 1 ? "Almost there…" : "Downloading…")
                ShareBar(fraction: fraction ?? 0, color: Paper.accent, height: 6)
                    .accessibilityHidden(false)
                    .accessibilityLabel("Download")
                    .accessibilityValue("\(Int((fraction ?? 0) * 100)) percent")
            }
        case .waiting(let version):
            words("Kipple \(version) is ready", "Kipple restarts as soon as it's done with what it's doing.")
        case .installing(let version):
            words("Updating to Kipple \(version)", "Kipple opens again in a moment.")
        case .failed(let failure):
            VStack(alignment: .leading, spacing: 10) {
                switch failure {
                case .check: words("Couldn't check for updates", "Is your Mac online? Kipple tries again by itself tomorrow.")
                case .update: words("The update didn't finish", "Your Kipple works as before. Try again, or download the new one from the website.")
                }
                HStack(spacing: 14) {
                    Button("Try Again") { updater.tryAgain() }
                        .buttonStyle(InkButtonStyle(compact: true))
                    if failure == .update {
                        Button("Open the Website") { updater.openDownloadPage() }
                            .buttonStyle(.plain).font(.callout).foregroundStyle(Paper.accent)
                    }
                }
            }
        }
    }

    private func words(_ title: String, _ text: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline).foregroundStyle(Paper.ink)
            if let text {
                Text(text).font(.callout).foregroundStyle(Paper.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func notes(_ lines: [String]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line).font(.callout).foregroundStyle(Paper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { notesHeight = $0 }
        }
        .frame(height: notesHeight > 0 ? min(170, notesHeight) : 170)   // long notes scroll, short ones leave no gap
    }

    /// Nothing to close while Kipple restarts.
    private func canClose(_ card: UpdaterModel.Card) -> Bool {
        switch card {
        case .waiting, .installing: false
        case .downloading(_, let fraction): fraction != 1
        default: true
        }
    }

    private func closeButton(_ card: UpdaterModel.Card) -> some View {
        let label = switch card {
        case .ready: "Later. Kipple asks again tomorrow"
        case .checking, .downloading: "Cancel"
        default: "Close"
        }
        return Button { updater.close() } label: {
            Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Paper.muted)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}
