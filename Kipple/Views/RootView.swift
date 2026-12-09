import SwiftUI
import KippleCore

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        ZStack {
            if !model.hasSeenWelcome {
                WelcomeView()
                    .transition(.opacity)
            } else {
                MainView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: model.hasSeenWelcome)
        .sheet(item: $model.sheet) { sheet in
            SheetContent(sheet: sheet)
        }
        .onAppear {
            if model.hasSeenWelcome && model.phase == .idle { model.startScan() }
        }
    }
}

struct SheetContent: View {
    let sheet: ActiveSheet
    @Environment(AppModel.self) private var model

    var body: some View {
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
}

struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @State private var appeared = Motion.isStatic

    var body: some View {
        VStack(spacing: 30) {
            Spacer(minLength: 20)
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [Color.accentColor.opacity(0.25), Color.accentColor.opacity(0.05)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 132, height: 132)
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 54, weight: .regular))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.tint)
            }
            .scaleEffect(appeared ? 1 : 0.85)
            .opacity(appeared ? 1 : 0)

            VStack(spacing: 10) {
                Text("Let's find out what's filling your Mac")
                    .font(.system(size: 30, weight: .bold))
                    .multilineTextAlignment(.center)
                Text("Kipple looks around and explains what it finds in plain English, including the mysterious \"System Data\".")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
            }

            VStack(alignment: .leading, spacing: 16) {
                promise("magnifyingglass", .blue, "Looking is free", "and shows you everything it finds.")
                promise("arrow.uturn.backward", .green, "Nothing is removed without asking", "and things go to the Trash, so you can change your mind.")
                promise("lock.fill", .purple, "No account, no tracking", "and nothing ever leaves your Mac.")
            }
            .frame(maxWidth: 480, alignment: .leading)
            .card(padding: 22, radius: 16)
            .frame(maxWidth: 520)

            Button {
                model.finishWelcome()
            } label: {
                Text("Start looking")
                    .font(.headline)
                    .frame(minWidth: 200)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)

            Text("Takes about a minute. Nothing changes while Kipple looks.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 20)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            guard !appeared else { return }
            withAnimation(.spring(duration: 0.7, bounce: 0.35)) { appeared = true }
        }
    }

    private func promise(_ symbol: String, _ tint: Color, _ title: String, _ rest: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            SymbolTile(name: symbol, size: 32, tint: tint)
            (Text(title).fontWeight(.semibold) + Text(" " + rest).foregroundColor(.secondary))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
