import SwiftUI
import KippleCore

/// Before the first scan (and at every launch while it's off): Full Disk Access. Without it macOS hides most of the
/// disk from every app, Kipple included, and the jar would be one big grey "private" stone. So Kipple asks properly,
/// shows the one switch to flip, and carries on by itself the moment access is on.
struct AccessStepView: View {
    @Environment(AppModel.self) private var model
    @State private var opened = false
    @State private var appeared = Motion.isStatic

    var body: some View {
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

                    if opened {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Waiting for the switch…").font(.callout).foregroundStyle(Paper.muted)
                        }
                        .transition(.opacity)
                    }

                    Button("Continue without it") { model.continueWithoutAccess() }
                        .buttonStyle(.plain)
                        .font(.callout)
                        .foregroundStyle(Paper.muted)
                        .padding(.top, 2)
                        .help("Kipple will only see part of your Mac, and asks again next time.")
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 48)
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
}
