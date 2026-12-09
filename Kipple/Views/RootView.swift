import SwiftUI
import KippleCore

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Group {
            if !model.hasSeenWelcome {
                WelcomeView()
            } else {
                MainView()
            }
        }
        .sheet(item: $model.sheet) { sheet in
            switch sheet {
            case .detail(let id):
                if let result = model.result(id: id) {
                    CulpritDetailView(result: result)
                }
            case .confirm(let plans):
                FixConfirmationView(plans: plans)
            case .result(let summary):
                FixResultView(summary: summary)
            case .fullDiskAccess:
                FullDiskAccessView()
            case .license:
                LicenseView()
            }
        }
        .onAppear {
            if model.hasSeenWelcome && model.phase == .idle { model.startScan() }
        }
    }
}

struct WelcomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            Image(systemName: "internaldrive")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(.tint)
            VStack(spacing: 8) {
                Text("Let's find out what's filling your Mac")
                    .font(.largeTitle.weight(.semibold))
                    .multilineTextAlignment(.center)
                Text("Kipple looks around your Mac and explains, in plain English, what's taking up space.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            VStack(alignment: .leading, spacing: 14) {
                promise("magnifyingglass", "Looking is free, and shows you everything it finds.")
                promise("arrow.uturn.backward", "Nothing is removed without asking. Things go to the Trash, so you can change your mind.")
                promise("lock", "No account. Nothing leaves your Mac.")
            }
            .frame(maxWidth: 460)
            Button {
                model.finishWelcome()
            } label: {
                Text("Start looking").frame(minWidth: 180)
            }
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func promise(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(.tint).frame(width: 20)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}
