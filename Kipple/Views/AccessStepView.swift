import SwiftUI
import KippleCore

/// Before the first scan (and at every launch while it's off): Full Disk Access. Without it macOS hides most of the
/// disk from every app, Kipple included, and the jar would be one big grey "private" stone. So Kipple asks properly,
/// explains what it reads, and carries on by itself the moment access is on.
struct AccessStepView: View {
    @Environment(AppModel.self) private var model
    @State private var opened = false
    @State private var appeared = Motion.isStatic

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                SymbolTile(name: "lock.shield.fill", size: 66, tint: Paper.accent)
                    .scaleEffect(appeared ? 1 : 0.9)
                    .opacity(appeared ? 1 : 0)

                VStack(spacing: 10) {
                    (Text("Let Kipple see ") + Text("your whole Mac").foregroundStyle(Paper.accent))
                        .font(.serif(34))
                        .foregroundStyle(Paper.ink)
                        .multilineTextAlignment(.center)
                    Text("macOS keeps Desktop, Documents, Mail, Messages, backups and more private from every app. Without Full Disk Access, Kipple can't tell what fills most of your disk.")
                        .font(.title3)
                        .foregroundStyle(Paper.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 560)
                }

                VStack(alignment: .leading, spacing: 14) {
                    point("eye.fill", Color(nsColor: Paper.hex(0x8475BD)), "Kipple only reads names and sizes",
                          "It never opens your photos, messages, emails or documents to look at them.")
                    point("lock.fill", Paper.accent, "Nothing leaves your Mac",
                          "Kipple goes online only to check its license and updates.")
                    point("arrow.uturn.backward.circle.fill", Paper.amber, "You stay in charge",
                          "Nothing is removed without your OK, and everything goes to the Trash first.")
                }
                .frame(maxWidth: 520, alignment: .leading)
                .card(padding: 18, radius: 14)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Three clicks").font(.headline)
                    NumberedSteps(steps: [
                        "Click Open System Settings.",
                        "Turn on Kipple in the list. If it isn't there, click +, then pick Kipple in Applications.",
                        "If macOS offers to Quit & Reopen Kipple, choose it. Kipple carries on by itself.",
                    ])
                }
                .frame(maxWidth: 520, alignment: .leading)

                VStack(spacing: 12) {
                    Button {
                        opened = true
                        model.openFullDiskAccessSettings()
                    } label: {
                        Text("Open System Settings").frame(minWidth: 220)
                    }
                    .buttonStyle(InkButtonStyle(fill: Paper.accent))
                    .keyboardShortcut(.defaultAction)

                    if opened {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Waiting for access. Kipple notices by itself.")
                                .font(.callout).foregroundStyle(Paper.muted)
                        }
                        .transition(.opacity)
                    }

                    Button("Continue without it") { model.continueWithoutAccess() }
                        .buttonStyle(.plain)
                        .font(.callout)
                        .foregroundStyle(Paper.muted)
                        .padding(.top, 4)
                        .help("Kipple will only see part of your Mac, and asks again next time.")
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 44)
            .frame(maxWidth: .infinity)
        }
        .background(Paper.background)
        .animation(.easeInOut(duration: 0.25), value: opened)
        .onAppear {
            guard !appeared else { return }
            withAnimation(.spring(duration: 0.6, bounce: 0.3)) { appeared = true }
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

    private func point(_ symbol: String, _ tint: Color, _ title: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: symbol).foregroundStyle(tint).font(.title3).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(Paper.ink)
                Text(text).foregroundStyle(Paper.muted).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
