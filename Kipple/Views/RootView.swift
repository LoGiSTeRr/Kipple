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
                AppShell()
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

/// Sidebar + content.
struct AppShell: View {
    @Environment(AppModel.self) private var model
    @Environment(TidyModel.self) private var tidy

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 210, ideal: 230, max: 280)
        } detail: {
            switch model.sidebarSelection ?? .storage {
            case .storage:
                MainView()
            case .tidy(let path):
                TidyView(folder: tidy.folders.first { $0.path == path } ?? TidyFolder(path: path))
                    .id(path)
            case .duplicates:
                DuplicatesView()
            case .history:
                HistoryView()
            }
        }
    }
}

struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @Environment(TidyModel.self) private var tidy

    var body: some View {
        @Bindable var model = model
        @Bindable var tidy = tidy
        List(selection: $model.sidebarSelection) {
            Section("Space") {
                Label("Storage", systemImage: "internaldrive")
                    .badge(model.freeableBytes > 0 ? Text(model.freeableBytes.byteString) : nil)
                    .tag(SidebarItem.storage)
            }
            Section("Tidy") {
                ForEach(tidy.folders) { folder in
                    Label(folder.name, systemImage: folder.symbol)
                        .badge(tidy.pendingCount(folder))
                        .tag(SidebarItem.tidy(folder.path))
                        .contextMenu {
                            if tidy.folders.count > 1 {
                                Button("Remove from Sidebar") { tidy.folders.removeAll { $0 == folder } }
                            }
                        }
                }
                Button {
                    tidy.addFolder()
                } label: {
                    Label("Add Folder…", systemImage: "plus")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            Section("Clean up") {
                Label("Duplicates", systemImage: "plus.square.on.square")
                    .badge(tidy.duplicateGroups.isEmpty ? nil : Text(tidy.duplicateWaste.byteString))
                    .tag(SidebarItem.duplicates)
                Label("History", systemImage: "clock.arrow.circlepath")
                    .tag(SidebarItem.history)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                AutoTidyCard()
                if !model.isPro {
                    Button {
                        model.sheet = .license
                    } label: {
                        HStack {
                            Image(systemName: "sparkles")
                            Text("Get Kipple Pro · $27").fontWeight(.semibold)
                            Spacer()
                        }
                        .padding(10)
                        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
        }
    }
}

struct AutoTidyCard: View {
    @Environment(AppModel.self) private var model
    @Environment(TidyModel.self) private var tidy

    var body: some View {
        @Bindable var tidy = tidy
        HStack(spacing: 10) {
            Image(systemName: "bolt.fill")
                .foregroundStyle(tidy.autoTidyEnabled ? Color.yellow : Color.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text("Auto-tidy Downloads").font(.callout.weight(.medium))
                Text(tidy.autoTidyEnabled ? "New files get sorted" : (model.isPro ? "Off" : "Pro"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: $tidy.autoTidySwitch)
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.mini)
        }
        .padding(10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
            WelcomeArt()
                .padding(.vertical, 14)
                .padding(.horizontal, 30)
                .background(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(LinearGradient(colors: [Color.accentColor.opacity(0.16), Color.accentColor.opacity(0.03)],
                                             startPoint: .top, endPoint: .bottom))
                )
                .scaleEffect(appeared ? 1 : 0.9)
                .opacity(appeared ? 1 : 0)

            VStack(spacing: 10) {
                (Text("Make room. ") + Text("Make order.").foregroundColor(.accentColor))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                Text("See what's filling your Mac. Let messy files name and sort themselves.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 520)
            }

            HStack(spacing: 12) {
                promise("internaldrive", .blue, "Explains space")
                promise("text.viewfinder", .purple, "Names files")
                promise("arrow.uturn.backward", .green, "Undo anything")
                promise("lock.fill", .orange, "Stays on your Mac")
            }

            Button {
                model.finishWelcome()
            } label: {
                Text("Start")
                    .font(.headline)
                    .frame(minWidth: 200)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)

            Text("About a minute. Nothing changes while Kipple looks.")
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

    private func promise(_ symbol: String, _ tint: Color, _ title: String) -> some View {
        VStack(spacing: 10) {
            SymbolTile(name: symbol, size: 44, tint: tint)
            Text(title).font(.callout.weight(.semibold)).lineLimit(1)
        }
        .frame(width: 132)
        .padding(.vertical, 16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }
}
