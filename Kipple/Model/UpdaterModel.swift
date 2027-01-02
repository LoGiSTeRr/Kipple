import AppKit
import SwiftUI
import UserNotifications
@preconcurrency import Sparkle
import KippleCore

/// Updates. Sparkle finds, checks, downloads and installs them; what the user sees is Kipple's own card in the corner of
/// the window (`UpdateCard`), not Sparkle's windows: one click on Update, and Kipple comes back as the new version.
@MainActor
@Observable
final class UpdaterModel {
    /// What the card says.
    enum Card: Equatable {
        case checking
        case upToDate(version: String)
        case ready(Offer)
        /// Nil until the size is known.
        case downloading(version: String, fraction: Double?)
        /// Downloaded, but Kipple is in the middle of something: it restarts when that's done.
        case waiting(version: String)
        case installing(version: String)
        /// The first start after an update.
        case updated(version: String)
        case failed(Failure)
    }

    struct Offer: Equatable {
        var version: String
        /// What's new, line by line.
        var notes: [String] = []
        /// Only for a version Kipple can't install itself: the page to download it from.
        var page: URL?
    }

    enum Failure: Equatable { case check, update }

    private(set) var card: Card?

    @ObservationIgnored private var updater: SPUUpdater?
    @ObservationIgnored private var driver: UpdateDriver?
    /// Sparkle waits for one of these: what to do with the update, a stop in the middle, "the user saw it".
    @ObservationIgnored private var answer: ((SPUUserUpdateChoice) -> Void)?
    @ObservationIgnored private var cancel: (() -> Void)?
    @ObservationIgnored private var acknowledge: (() -> Void)?
    @ObservationIgnored private var version = ""
    @ObservationIgnored private var expectedBytes: UInt64 = 0
    @ObservationIgnored private var receivedBytes: UInt64 = 0
    /// Try Again after an update that broke off: the click on Update still counts.
    @ObservationIgnored private var saidYes = false
    /// Set by the app: true while a restart would interrupt something (moving files, AI analysis, an open sheet).
    @ObservationIgnored var isBusy: () -> Bool = { AppDelegate.isBusy() }

    /// Where to get Kipple by hand, if an update ever fails.
    static let downloadPage = URL(string: "https://kippleclean.app")!

    init() {
        guard Self.isConfigured else { return }
        let driver = UpdateDriver()
        driver.model = self
        let updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: driver, delegate: nil)
        do { try updater.start() } catch {
            NSLog("Kipple: updates are off: %@", error.localizedDescription)
            return
        }
        self.driver = driver
        self.updater = updater
        noteUpdated()
        #if DEBUG
        if Self.testLog != nil { updater.checkForUpdatesInBackground() }
        #endif
    }

    /// Only with a real feed and signing key in Info.plist.
    private static var isConfigured: Bool {
        let info = Bundle.main.infoDictionary ?? [:]
        let key = (info["SUPublicEDKey"] as? String) ?? ""
        let feed = (info["SUFeedURL"] as? String) ?? ""
        #if DEBUG
        // Debug builds never check for updates, except CI's update test: it serves one from the same Mac.
        return testLog != nil && !key.isEmpty && feed.hasPrefix("http://127.0.0.1")
        #elseif KIPPLE_TESTBUILD
        return false // nor do testers' builds
        #else
        return !key.isEmpty && !key.hasPrefix("REPLACE") && feed.hasPrefix("https://")
        #endif
    }

    var isAvailable: Bool { updater != nil }

    // MARK: Settings

    /// Sparkle keeps these settings itself, out of SwiftUI's sight: reading this stored number makes the switches
    /// observe it, and every change bumps it, so a click redraws them.
    private var revision = 0

    var automaticallyChecks: Bool {
        get { _ = revision; return updater?.automaticallyChecksForUpdates ?? false }
        set { updater?.automaticallyChecksForUpdates = newValue; revision += 1 }
    }

    /// Downloads updates in the background and installs them when Kipple quits (nothing to click).
    var automaticallyInstalls: Bool {
        get { _ = revision; return updater?.automaticallyDownloadsUpdates ?? false }
        set { updater?.automaticallyDownloadsUpdates = newValue; revision += 1 }
    }

    // MARK: What the user does

    /// Kipple › Check for Updates…, or Check Now in Settings. The card is in the main window, so that comes to the front.
    func checkForUpdates() {
        bringToFront()
        updater?.checkForUpdates()
    }

    /// The one click: download, install, open again.
    func update() {
        guard case .ready(let offer)? = card else { return }
        if let page = offer.page {
            NSWorkspace.shared.open(page)
            close()
            return
        }
        guard let answer else { return }
        self.answer = nil
        show(.downloading(version: version, fraction: nil))
        answer(.install)
    }

    /// Later (Sparkle asks again at its next check, a day on), Cancel, or just closing what the card said.
    func close() {
        let answer = self.answer, cancel = self.cancel
        self.answer = nil
        self.cancel = nil
        show(nil)
        answer?(.dismiss)
        cancel?()
    }

    func tryAgain() {
        saidYes = card == .failed(.update)
        checkForUpdates()
    }

    func openDownloadPage() {
        NSWorkspace.shared.open(Self.downloadPage)
        close()
    }

    /// An update is waiting for a click (the menu bar panel shows it too).
    var offer: Offer? {
        if case .ready(let offer)? = card { return offer }
        return nil
    }

    fileprivate func bringToFront() {
        AppDelegate.openMainWindow()
        NSApp.activate()
    }

    // MARK: What Sparkle says

    fileprivate func checking(cancel: @escaping () -> Void) {
        self.cancel = cancel
        show(.checking)
    }

    fileprivate func found(_ item: SUAppcastItem, userInitiated: Bool, answer: @escaping (SPUUserUpdateChoice) -> Void) {
        cancel = nil
        self.answer = answer
        version = item.displayVersionString
        let offer = Offer(version: version, notes: item.itemDescription.map { UpdateNotes.lines(fromHTML: $0) } ?? [],
                          page: item.isInformationOnlyUpdate ? item.infoURL ?? Self.downloadPage : nil)
        if saidYes && offer.page == nil {
            saidYes = false
            self.answer = nil
            show(.downloading(version: version, fraction: nil))
            answer(.install)
            return
        }
        show(.ready(offer))
        if !userInitiated { notify(offer) }
    }

    fileprivate func foundNothing(acknowledge: @escaping () -> Void) {
        cancel = nil
        saidYes = false
        show(.upToDate(version: Self.currentVersion), hidesAfter: 6)
        finish(acknowledge)
    }

    fileprivate func failed(_ error: any Error, acknowledge: @escaping () -> Void) {
        NSLog("Kipple: update failed: %@", String(describing: error))
        let wasChecking = card == .checking
        answer = nil
        cancel = nil
        saidYes = false
        show(.failed(wasChecking ? .check : .update))
        finish(acknowledge)
    }

    fileprivate func downloading(cancel: @escaping () -> Void) {
        self.cancel = cancel
        expectedBytes = 0
        receivedBytes = 0
        show(.downloading(version: version, fraction: nil))
    }

    fileprivate func expects(_ bytes: UInt64) { expectedBytes = bytes }

    fileprivate func received(_ bytes: UInt64) {
        receivedBytes += bytes
        guard expectedBytes > 0 else { return }
        // Whole percents: hundreds of tiny steps would redraw the card for nothing.
        let fraction = (Double(receivedBytes) / Double(expectedBytes) * 100).rounded(.down) / 100
        show(.downloading(version: version, fraction: min(1, fraction)))
    }

    /// Downloaded: unpacking takes a moment and can't be stopped.
    fileprivate func unpacking() {
        cancel = nil
        show(.downloading(version: version, fraction: 1))
    }

    /// Everything is ready. The click on Update already said yes, so Kipple restarts, but never in the middle of a clean.
    fileprivate func readyToRestart(answer: @escaping (SPUUserUpdateChoice) -> Void) {
        cancel = nil
        self.answer = answer
        Task { await restartWhenIdle() }
    }

    private func restartWhenIdle() async {
        while isBusy() {
            show(.waiting(version: version))
            try? await Task.sleep(for: .seconds(1))
        }
        guard let answer else { return }
        self.answer = nil
        show(.installing(version: version))
        answer(.install)
    }

    fileprivate func installing() { show(.installing(version: version)) }

    /// Sparkle is done with this update, one way or the other. What the card says at the end stays until it's read.
    fileprivate func dismissed() {
        answer = nil
        cancel = nil
        switch card {
        case .upToDate, .updated, .failed: break
        default: show(nil)
        }
    }

    /// Tells Sparkle right away that the card shows it, so the next check isn't held up by a card nobody closed.
    private func finish(_ acknowledge: @escaping () -> Void) {
        self.acknowledge = acknowledge
        Task {
            let done = self.acknowledge
            self.acknowledge = nil
            done?()
        }
    }

    // MARK: The card

    private func show(_ new: Card?, hidesAfter seconds: Double? = nil) {
        guard card != new else { return }
        card = new
        if let seconds {
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                if self.card == new { self.card = nil }
            }
        }
        #if DEBUG
        test(new)
        #endif
    }

    /// With Kipple in the background, macOS's own note says there's an update, once per version. A click opens Kipple.
    private func notify(_ offer: Offer) {
        guard !NSApp.isActive, UserDefaults.standard.string(forKey: Self.notifiedKey) != offer.version else { return }
        UserDefaults.standard.set(offer.version, forKey: Self.notifiedKey)
        let content = UNMutableNotificationContent()
        content.title = "Kipple \(offer.version) is ready"
        content.body = "Click to open Kipple and update."
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "update", content: content, trigger: nil),
                                               withCompletionHandler: nil)
    }

    /// The first start after an update says so: the app just closed and opened by itself.
    private func noteUpdated() {
        let now = Self.currentVersion
        let before = UserDefaults.standard.string(forKey: Self.lastVersionKey)
        guard before != now else { return }
        UserDefaults.standard.set(now, forKey: Self.lastVersionKey)
        if let before, now.compare(before, options: .numeric) == .orderedDescending {
            show(.updated(version: now), hidesAfter: 10)
        }
    }

    private static let notifiedKey = "update.notifiedVersion"
    private static let lastVersionKey = "update.lastVersion"
    private static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    #if DEBUG
    /// Screenshots.
    func preview(_ card: Card) { self.card = card }

    /// CI's update test (`KIPPLE_UPDATE_TEST=/some/file`): a real update from a feed on the same Mac. Every step of the
    /// card goes into the file, and the card's button gets its click.
    private static var testLog: String? { ProcessInfo.processInfo.environment["KIPPLE_UPDATE_TEST"] }

    private func test(_ card: Card?) {
        guard let path = Self.testLog else { return }
        let line = Data("\(card.map { "\($0)" } ?? "closed")\n".utf8)
        if let file = FileHandle(forWritingAtPath: path) {
            _ = try? file.seekToEnd()
            try? file.write(contentsOf: line)
            try? file.close()
        } else {
            try? line.write(to: URL(fileURLWithPath: path))
        }
        if case .ready? = card {
            Task {
                try? await Task.sleep(for: .seconds(6)) // long enough for a picture of the window
                self.update()
            }
        }
    }
    #endif
}

/// Sparkle's questions and news, passed on to the card. Sparkle calls all of this on the main thread.
@MainActor
private final class UpdateDriver: NSObject, SPUUserDriver {
    weak var model: UpdaterModel?

    /// Never asked: Info.plist says Kipple checks for updates, and Settings can turn it off.
    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) { model?.checking(cancel: cancellation) }

    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState,
                         reply: @escaping (SPUUserUpdateChoice) -> Void) {
        guard let model else { return reply(.dismiss) }
        model.found(appcastItem, userInitiated: state.userInitiated, answer: reply)
    }

    // The notes come inside the feed, never as a page of their own.
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        guard let model else { return acknowledgement() }
        model.foundNothing(acknowledge: acknowledgement)
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        guard let model else { return acknowledgement() }
        model.failed(error, acknowledge: acknowledgement)
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) { model?.downloading(cancel: cancellation) }
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) { model?.expects(expectedContentLength) }
    func showDownloadDidReceiveData(ofLength length: UInt64) { model?.received(length) }
    func showDownloadDidStartExtractingUpdate() { model?.unpacking() }
    func showExtractionReceivedProgress(_ progress: Double) {}

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        guard let model else { return reply(.install) }
        model.readyToRestart(answer: reply)
    }

    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool,
                              retryTerminatingApplication: @escaping () -> Void) {
        model?.installing()
    }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }

    func showUpdateInFocus() { model?.bringToFront() }
    func dismissUpdateInstallation() { model?.dismissed() }
}
