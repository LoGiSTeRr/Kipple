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
                (Text("Make room. ") + Text("Make order.").foregroundColor(.accentColor))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                Text("Kipple finds what's filling your Mac, including the mysterious \"System Data\", and gives messy files clear names and the right folders.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 560)
            }

            VStack(alignment: .leading, spacing: 16) {
                promise("internaldrive", .blue, "See what's using space", "and why, in plain English.")
                promise("text.viewfinder", .purple, "Files that name themselves.", "Kipple reads PDFs, scans and screenshots on your Mac.")
                promise("arrow.uturn.backward", .green, "Nothing is lost.", "Every change can be undone, and removals go to the Trash.")
                promise("lock.fill", .orange, "No account, no cloud.", "Nothing ever leaves your Mac.")
            }
            .frame(maxWidth: 500, alignment: .leading)
            .card(padding: 22, radius: 16)
            .frame(maxWidth: 540)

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

            Text("First, Kipple looks at what's using space. That takes about a minute and changes nothing.")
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
