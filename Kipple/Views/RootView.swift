import SwiftUI
import KippleCore

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    /// Above the bar with the button at the bottom of Duplicates, and the field for a message to Daniel.
    private var updateCardLift: CGFloat {
        switch model.sidebarSelection {
        case .duplicates: 88
        case .support: 156
        default: 20
        }
    }

    var body: some View {
        @Bindable var model = model
        ZStack {
            if !model.hasSeenWelcome {
                WelcomeView()
                    .transition(.opacity)
            } else if model.needsAccessStep {
                AccessStepView()
                    .transition(.opacity)
            } else {
                AppShell()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: model.hasSeenWelcome)
        .animation(.easeInOut(duration: 0.3), value: model.needsAccessStep)
        // As big as the window, whatever the screen inside wants: a taller one would push the card out of sight.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) {
            UpdateCard().padding(.trailing, 24).padding(.bottom, updateCardLift)
        }
        .sheet(item: $model.sheet) { sheet in
            SheetContent(sheet: sheet)
                .background(Paper.background)
                .tint(Paper.accent)
        }
        .tint(Paper.accent)
        .onAppear {
            // A notification can bring the window back after it was closed (Kipple kept running in the menu bar).
            let open = openWindow
            AppDelegate.openMainWindow = { open(id: WindowID.main) }
            if AppDelegate.startsQuietly {
                AppDelegate.launchedAtLogin = false
                dismissWindow(id: WindowID.main)
                return
            }
            // Without Full Disk Access the access step comes first; it starts the scan itself.
            if model.hasSeenWelcome && model.phase == .idle && !model.needsAccessStep { model.startScan() }
        }
        .onOpenURL { model.handle(url: $0) }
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
            case .support:
                SupportView()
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
                    // The same number the Storage header calls safe to clean.
                    .badge(model.safeFoundBytes > 0 ? Text(model.safeFoundBytes.byteString) : nil)
                    .tag(SidebarItem.storage)
            }
            Section("Tidy") {
                ForEach(tidy.folders) { folder in
                    Label(folder.name, systemImage: folder.symbol)
                        .badge(tidy.pendingCount(folder))
                        .tag(SidebarItem.tidy(folder.path))
                        .contextMenu {
                            if tidy.folders.count > 1 && tidy.phases[folder.path] != .applying && tidy.phases[folder.path] != .reading {
                                Button("Remove from Sidebar") { tidy.removeFolder(folder) }
                            }
                        }
                }
                Button {
                    tidy.addFolder()
                } label: {
                    Label("Add Folder…", systemImage: "plus")
                        .foregroundStyle(Paper.muted)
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
            Section("Help") {
                Label("Talk to Daniel", systemImage: "bubble.left.and.text.bubble.right")
                    .badge(model.support.unread)
                    .tag(SidebarItem.support)
            }
        }
        .listStyle(.sidebar)
        // Drop a folder here to tidy it.
        .dropDestination(for: URL.self) { urls, _ in tidy.addFolders(urls) }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                AutoTidyCard()
                if !model.isPro {
                    Button {
                        model.sheet = .license
                    } label: {
                        HStack {
                            Image(systemName: "sparkles")
                            Text("Get Kipple Pro · $27 once").fontWeight(.semibold)
                            Spacer()
                        }
                        .padding(10)
                        .background(Paper.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .foregroundStyle(Paper.accent)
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
                .foregroundStyle(tidy.autoTidyEnabled ? Paper.accent : Paper.muted)
            VStack(alignment: .leading, spacing: 1) {
                Text("Auto-tidy Downloads").font(.callout.weight(.medium))
                if tidy.autoTidyEnabled, let note = tidy.autoTidyNote {
                    Text(note).font(.caption).foregroundStyle(Paper.amber).lineLimit(2).help(note)
                } else {
                    Text(tidy.autoTidyEnabled ? (model.isPro ? "New files get sorted" : "Paused: needs Pro") : (model.isPro ? "Off" : "Pro"))
                        .font(.caption).foregroundStyle(Paper.muted)
                }
            }
            Spacer()
            Toggle("", isOn: $tidy.autoTidySwitch)
            .labelsHidden()
            .accessibilityLabel("Auto-tidy Downloads")
            .toggleStyle(.switch)
            .controlSize(.mini)
        }
        .padding(10)
        .background(Paper.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
            } else {
                // A rescan replaced the item while the sheet opened: close it rather than show an empty sheet
                // with no way out.
                Color.clear.frame(width: 1, height: 1)
                    .onAppear { model.sheet = nil }
            }
        case .confirm(let plans):
            FixConfirmationView(plans: plans)
        case .result(let summary):
            FixResultView(summary: summary)
        case .fullDiskAccess:
            FullDiskAccessView()
        case .license:
            LicenseView()
        case .help:
            HelpSheet()
        case .aiConsent(let analyzeAfter):
            AIConsentView(analyzeAfter: analyzeAfter)
        case .aiCredits(let reason):
            AICreditsView(reason: reason)
        }
    }
}

struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @State private var appeared = Motion.isStatic
    @State private var askingForHelp = false

    var body: some View {
        // A small window gets the same page drawn tighter; the smallest one scrolls. Nothing is ever cut off.
        ViewThatFits(in: .vertical) {
            page(roomy: true)
            page(roomy: false)
            ScrollView { page(roomy: false) }
        }
        .sheet(isPresented: $askingForHelp) {
            HelpSheet()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Paper.background)
        .onAppear {
            guard !appeared else { return }
            withAnimation(Motion.spring(.spring(duration: 0.7, bounce: 0.35))) { appeared = true }
        }
    }

    private func page(roomy: Bool) -> some View {
        VStack(spacing: roomy ? 26 : 16) {
            Spacer(minLength: roomy ? 20 : 0)
            WelcomeArt()
                .scaleEffect(roomy ? 1 : 0.8, anchor: .bottom)
                .frame(height: roomy ? nil : 138, alignment: .bottom)
                .scaleEffect(appeared ? 1 : 0.94)
                .opacity(appeared ? 1 : 0)

            VStack(spacing: 10) {
                (Text("Room to ") + Text("breathe.").foregroundStyle(Paper.accent) + Text(" Files in their place."))
                    .font(.serif(38))
                    .foregroundStyle(Paper.ink)
                    .multilineTextAlignment(.center)
                Text(AIServices.isOffered
                    ? "AI says what's filling your Mac. Messy files name and sort themselves."
                    : "See what's filling your Mac. Let messy files name and sort themselves.")
                    .font(.title3)
                    .foregroundStyle(Paper.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 520)
            }

            HStack(spacing: 12) {
                if AIServices.isOffered {
                    promise("sparkles", Paper.accent, "AI explains space")
                } else {
                    promise("internaldrive", Paper.accent, "Explains space")
                }
                promise("tray.and.arrow.down.fill", Color(nsColor: Paper.hex(0x8475BD)), "Sorts Downloads")
                promise("arrow.uturn.backward", Color(nsColor: Paper.hex(0x6C956D)), "Undo built in")
                // AI analysis sends folder names and sizes (never files), so not "stays on your Mac" where it's offered.
                promise("lock.fill", Paper.amber, AIServices.isOffered ? "No file uploads" : "Stays on your Mac")
            }

            if AIServices.isOffered {
                startWithAI
            } else {
                Button {
                    model.finishWelcome()
                } label: {
                    Text("Start").frame(minWidth: 170)
                }
                .buttonStyle(InkButtonStyle())
                .keyboardShortcut(.defaultAction)
            }

            VStack(spacing: 6) {
                Text("A minute or two. Nothing changes while Kipple looks.")
                    .font(.caption)
                    .foregroundStyle(Paper.muted)
                // A real person, one click away, before anything else happens.
                Button {
                    askingForHelp = true
                } label: {
                    Label("Questions first? Ask Daniel, who made Kipple", systemImage: "bubble.left.fill")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Paper.accent)
            }
            Spacer(minLength: roomy ? 20 : 0)
        }
        .padding(.horizontal, 40)
        .padding(.vertical, roomy ? 40 : 20)
        .frame(maxWidth: .infinity)
    }

    /// AI is part of the first look, and this is the yes to it: what AI gets is said right under the button, and
    /// starting without it is the button beside it.
    private var startWithAI: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                Button {
                    model.finishWelcome(withAI: true)
                } label: {
                    Label("Start with AI", systemImage: "sparkles").frame(minWidth: 170)
                }
                .buttonStyle(InkButtonStyle())
                .keyboardShortcut(.defaultAction)
                Button("Start without AI") { model.finishWelcome() }
                    .buttonStyle(LineButtonStyle())
            }
            VStack(spacing: 4) {
                Text("For big folders Kipple doesn't know, AI (Anthropic's Claude) gets their place, their size and a few file names. Never what's inside your files. \(model.isPro ? "It uses about 1 credit." : "The first time is free.")")
                    .font(.callout)
                    .foregroundStyle(Paper.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 520)
                Button("See exactly what's sent") { model.sheet = .aiConsent(analyzeAfter: true) }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Paper.accent)
            }
        }
    }

    private func promise(_ symbol: String, _ tint: Color, _ title: String) -> some View {
        VStack(spacing: 10) {
            SymbolTile(name: symbol, size: 44, tint: tint)
            Text(title).font(.callout.weight(.semibold)).foregroundStyle(Paper.ink).lineLimit(1)
        }
        .frame(width: 140)
        .padding(.vertical, 16)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Paper.line))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }
}
