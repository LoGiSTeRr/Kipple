import SwiftUI
import AppKit
import KippleCore

/// Before the first scan (and at every launch while it's off): Full Disk Access. Without it macOS hides most of the
/// disk from every app, Kipple included, and the jar would be one big grey "private" stone. So Kipple asks properly,
/// shows the one switch to flip, and carries on by itself the moment access is on.
struct AccessStepView: View {
    @Environment(AppModel.self) private var model
    @State private var opened = false
    @State private var appeared = Motion.isStatic
    @State private var askingToSkip = false
    @State private var askingForHelp = false
    @State private var waitedLong = false
    /// macOS 27.3 and later: Kipple is added with +, not switched on in a list.
    private let addedByHand: Bool

    init(addedByHand: Bool = FullDiskAccess.isAddedByHand) {
        self.addedByHand = addedByHand
    }

    var body: some View {
        // Centred in the window like the welcome screen; it scrolls only when the window is too short.
        GeometryReader { window in
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    (Text("Let Kipple see ") + Text("your whole Mac").foregroundStyle(Paper.accent))
                        .font(.serif(34))
                        .foregroundStyle(Paper.ink)
                        .multilineTextAlignment(.center)
                    Text("macOS hides most of your disk from apps until you say it's OK.")
                        .font(.title3)
                        .foregroundStyle(Paper.muted)
                        .multilineTextAlignment(.center)
                }

                AccessExplainer()
                    .scaleEffect(appeared ? 1 : 0.96)
                    .opacity(appeared ? 1 : 0)

                VStack(spacing: 12) {
                    Button {
                        opened = true
                        model.openFullDiskAccessSettings()
                    } label: {
                        Text("Open System Settings").frame(minWidth: 220)
                    }
                    .buttonStyle(InkButtonStyle(fill: Paper.accent))
                    .keyboardShortcut(.defaultAction)

                    if addedByHand {
                        Text("Near the bottom, click Full Disk Access, then +. Choose Kipple in Applications and click Add.")
                            .font(.callout.weight(.medium)).foregroundStyle(Paper.ink)
                            .multilineTextAlignment(.center)
                    }

                    // What macOS does next, so a password prompt from "some app" doesn't scare anyone off.
                    Label(addedByHand
                          ? "macOS asks more than once if you're sure, and for your password: that's normal. If it offers Quit & Reopen, click it."
                          : "macOS asks for your Mac's password: that's normal. If it offers Quit & Reopen, click it.",
                          systemImage: "lock.shield")
                        .font(.callout).foregroundStyle(Paper.muted)
                        .multilineTextAlignment(.center)

                    if opened {
                        VStack(spacing: 4) {
                            HStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text("Waiting for the switch…").font(.callout).foregroundStyle(Paper.muted)
                            }
                            // macOS ties the switch to this exact copy of Kipple: after an update or a reinstall an
                            // old "on" can be stale, and only flipping it again counts.
                            Text("Kipple already switched on? Turn it off and on again.")
                                .font(.caption).foregroundStyle(Paper.muted)
                            // Not in the list at all (it happens after moving or reinstalling): add it by hand.
                            HStack(spacing: 4) {
                                Text(addedByHand ? "Can't find Kipple in Applications?" : "Kipple not in the list? Click + under it and choose Kipple in Applications,")
                                    .font(.caption).foregroundStyle(Paper.muted)
                                Button(addedByHand ? "Show it in Finder" : "or drag it in from here") {
                                    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                                }
                                .buttonStyle(.plain).font(.caption.weight(.semibold)).foregroundStyle(Paper.accent)
                            }
                            // Sometimes the switch only counts after Kipple starts again (Later on Quit & Reopen).
                            if waitedLong {
                                Button("Switched it on? Restart Kipple") { AppMover.relaunch() }
                                    .buttonStyle(LineButtonStyle(compact: true))
                                    .padding(.top, 6)
                            }
                        }
                        .transition(.opacity)
                        .task {
                            try? await Task.sleep(for: .seconds(20))
                            withAnimation { waitedLong = true }
                        }
                    }

                    Button("Continue without it") { askingToSkip = true }
                        .buttonStyle(.plain)
                        .font(.callout)
                        .foregroundStyle(Paper.muted)
                        .padding(.top, 2)
                        .help("Kipple will only see part of your Mac, and asks again next time.")

                    // Stuck here is exactly when someone needs a person: Daniel is one click away.
                    Button {
                        askingForHelp = true
                    } label: {
                        Label("Stuck? Write to Daniel", systemImage: "bubble.left.and.text.bubble.right")
                    }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Paper.accent)
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 48)
            .frame(maxWidth: .infinity, minHeight: window.size.height)
        }
        }
        .background(Paper.background)
        .sheet(isPresented: $askingForHelp) {
            HelpSheet()
        }
        .sheet(isPresented: $askingToSkip) {
            SkipAccessView(
                turnOn: {
                    askingToSkip = false
                    opened = true
                    model.openFullDiskAccessSettings()
                },
                skip: {
                    askingToSkip = false
                    model.continueWithoutAccess()
                })
        }
        .animation(.easeInOut(duration: 0.25), value: opened)
        .onAppear {
            guard !appeared else { return }
            withAnimation(Motion.spring(.spring(duration: 0.6, bounce: 0.3))) { appeared = true }
        }
        .task {
            guard !model.isPreview else { return }
            // macOS doesn't announce the switch: look once a second while this step is up.
            while !Task.isCancelled {
                model.refreshFullDiskAccess()
                if model.fullDiskAccess {
                    model.accessGranted()
                    return
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

/// "Continue without it": are you sure? Two jars side by side say why Kipple really needs it.
struct SkipAccessView: View {
    let turnOn: () -> Void
    let skip: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 6) {
                Text("Continue without it?").font(.serif(26)).foregroundStyle(Paper.ink)
                Text("Kipple would see only a small part of your Mac.").foregroundStyle(Paper.muted)
            }
            .multilineTextAlignment(.center)

            HStack(alignment: .top, spacing: 18) {
                side(title: "Without it", hidden: true, tint: Paper.muted, facts: [
                    Fact("eye.slash.fill", "Desktop, Documents hidden", tint: Paper.muted),
                    Fact("eye.slash.fill", "Backups and Mail hidden", tint: Paper.muted),
                    Fact("questionmark.circle.fill", "Most of the disk: grey", tint: Paper.muted),
                ])
                side(title: "With it", hidden: false, tint: Paper.accent, facts: [
                    Fact("checkmark.circle.fill", "Every big thing named"),
                    Fact("sparkles", "Biggest hogs found"),
                    Fact("eye.fill", "Still nothing leaves your Mac"),
                ])
            }

            HStack(spacing: 10) {
                Button("Continue Anyway", action: skip)
                    .buttonStyle(LineButtonStyle())
                Spacer()
                Button(action: turnOn) {
                    Text("Turn It On").frame(minWidth: 140)
                }
                .buttonStyle(InkButtonStyle(fill: Paper.accent))
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 560)
        .background(Paper.background)
        .onExitCommand { dismiss() }   // Esc: back to the access step
    }

    private func side(title: String, hidden: Bool, tint: Color, facts: [Fact]) -> some View {
        VStack(spacing: 12) {
            Text(title).font(.headline).foregroundStyle(tint)
            MiniJar(hidden: hidden)
                .frame(width: 110, height: 150)
                .opacity(hidden ? 0.9 : 1)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(facts, id: \.text) { FactChip(fact: $0) }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(hidden ? Paper.ink.opacity(0.1) : Paper.accent.opacity(0.5), lineWidth: hidden ? 1 : 1.5))
    }
}

/// Talk to Daniel in a sheet, for screens that cover the whole window (the welcome and Full Disk Access steps),
/// where the sidebar's Talk to Daniel can't be reached.
struct HelpSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SupportView()
            .frame(width: 640, height: min(620, SheetScroller<EmptyView>.limit))
            .overlay(alignment: .topTrailing) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(Paper.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
                .keyboardShortcut(.cancelAction)
                .padding(14)
            }
    }
}
