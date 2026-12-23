import XCTest
@testable import KippleCore

/// The "never touch protected paths" guard. If any of these fail, do not ship.
final class PathGuardTests: XCTestCase {
    var home: TempHome!
    var culprits: [Culprit]!
    var pathGuard: PathGuard!

    override func setUpWithError() throws {
        home = try TempHome()
        for dir in ["Library/Caches", "Library/Developer/Xcode/DerivedData", "Library/Application Support",
                    "Library/Keychains", "Library/Mail", "Library/Messages", "Documents", "Pictures",
                    "Library/Containers/com.apple.mail/Data/Library/Mail Downloads",
                    "Library/Containers/com.apple.mail/Data/Library/Mail"] {
            try home.makeDir(dir)
        }
        culprits = [
            Culprit(id: "caches", name: "Caches", summary: "s", detector: .appCaches, paths: ["~/Library/Caches"]),
            Culprit(id: "dd", name: "DD", summary: "s", itemize: .children, paths: ["~/Library/Developer/Xcode/DerivedData"]),
            Culprit(id: "leftovers", name: "L", summary: "s", risk: .review, detector: .leftovers,
                    paths: ["~/Library/Application Support"]),
            Culprit(id: "mail", name: "Mail", summary: "s", risk: .review, itemize: .children,
                    paths: ["~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads"]),
            Culprit(id: "installers", name: "I", summary: "s", paths: ["/Applications/Install macOS *.app"]),
            // A hostile catalog entry: the guard must still refuse it.
            Culprit(id: "evil", name: "Evil", summary: "s", itemize: .children,
                    paths: ["/System/Library", "~/Library/Keychains", "~/Pictures", "~/Library/Messages"]),
            Culprit(id: "guide", name: "Photos", summary: "s", risk: .guideOnly, fix: .guide,
                    paths: ["~/Pictures/*.photoslibrary"]),
        ]
        pathGuard = PathGuard(culprits: culprits, home: home.url)
    }

    private func check(_ relative: String, _ culprit: String) -> PathGuard.Verdict {
        pathGuard.check(home.path(relative), culpritID: culprit)
    }

    // MARK: Allowed

    func testAllowsKnownCulpritItems() {
        XCTAssertEqual(check("Library/Caches/com.example.app", "caches"), .allowed)
        XCTAssertEqual(check("Library/Developer/Xcode/DerivedData/MyApp-abcdef", "dd"), .allowed)
        XCTAssertEqual(check("Library/Application Support/com.gone.app", "leftovers"), .allowed)
        XCTAssertEqual(check("Library/Containers/com.apple.mail/Data/Library/Mail Downloads/ABC", "mail"), .allowed)
        XCTAssertEqual(pathGuard.check(URL(fileURLWithPath: "/Applications/Install macOS Sonoma.app"),
                                       culpritID: "installers"), .allowed)
    }

    // MARK: Outside the allow-list

    func testKeysAndCredentialsAreAlwaysProtected() throws {
        for path in [".ssh/id_ed25519", ".gnupg/pubring.kbx", ".aws/credentials", ".kube/config", ".netrc",
                     ".config/gcloud/credentials.db", ".docker/config.json"] {
            try home.makeFile(path, bytes: 1)
            XCTAssertTrue(PathGuard.isAlwaysProtected(home.path(path).path, home: home.url), path)
        }
        try home.makeFile(".npm/_cacache/index", bytes: 1)
        XCTAssertFalse(PathGuard.isAlwaysProtected(home.path(".npm/_cacache").path, home: home.url))
    }

    func testACulpritsOwnExclusionsAreRefusedToo() throws {
        let caches = Culprit(id: "caches2", name: "Caches", summary: "s", detector: .appCaches, paths: ["~/Library/Caches"],
                             excludePaths: ["~/Library/Caches/com.apple.*", "~/Library/Caches/JetBrains"])
        let guarded = PathGuard(culprits: [caches], home: home.url)
        XCTAssertEqual(guarded.check(home.path("Library/Caches/com.example.app"), culpritID: "caches2"), .allowed)
        XCTAssertNotEqual(guarded.check(home.path("Library/Caches/JetBrains"), culpritID: "caches2"), .allowed)
        XCTAssertNotEqual(guarded.check(home.path("Library/Caches/com.apple.Safari"), culpritID: "caches2"), .allowed)
    }

    func testAFolderHoldingAnExclusionIsRefusedAsAWhole() throws {
        let caches = Culprit(id: "caches3", name: "Caches", summary: "s", detector: .appCaches, paths: ["~/Library/Caches"],
                             excludePaths: ["~/Library/Caches/Google/AndroidStudio*"])
        let guarded = PathGuard(culprits: [caches], home: home.url)
        try home.makeFile("Library/Caches/Google/Chrome/x", bytes: 1)
        XCTAssertEqual(guarded.check(home.path("Library/Caches/Google"), culpritID: "caches3"), .allowed)
        try home.makeFile("Library/Caches/Google/AndroidStudio2025.2/x", bytes: 1)
        XCTAssertNotEqual(guarded.check(home.path("Library/Caches/Google"), culpritID: "caches3"), .allowed)
        XCTAssertNotEqual(guarded.check(home.path("Library/Caches/Google/AndroidStudio2025.2"), culpritID: "caches3"), .allowed)
        XCTAssertEqual(guarded.check(home.path("Library/Caches/Google/Chrome"), culpritID: "caches3"), .allowed)
    }

    func testRefusesPathsOutsideTheAllowList() {
        XCTAssertFalse(check("Documents/thesis.pages", "caches").isAllowed)
        XCTAssertFalse(check("Desktop/photo.jpg", "dd").isAllowed)
        XCTAssertFalse(pathGuard.check(URL(fileURLWithPath: "/Applications/Safari.app"), culpritID: "installers").isAllowed)
        XCTAssertFalse(pathGuard.check(URL(fileURLWithPath: "/etc/hosts"), culpritID: "caches").isAllowed)
    }

    func testRefusesOtherCulpritsPaths() {
        // Allowed for "dd", but not for "caches".
        XCTAssertFalse(check("Library/Developer/Xcode/DerivedData/MyApp-abcdef", "caches").isAllowed)
    }

    func testRefusesUnknownAndGuideOnlyCulprits() {
        XCTAssertFalse(check("Library/Caches/com.example.app", "no-such-culprit").isAllowed)
        XCTAssertFalse(check("Pictures/Photos Library.photoslibrary", "guide").isAllowed)
    }

    func testRefusesTheContainerFoldersThemselves() {
        XCTAssertFalse(check("Library/Caches", "caches").isAllowed)
        XCTAssertFalse(check("Library/Developer/Xcode/DerivedData", "dd").isAllowed)
        XCTAssertFalse(check("Library", "caches").isAllowed)
        XCTAssertFalse(pathGuard.check(home.url, culpritID: "caches").isAllowed)
        XCTAssertFalse(check("Library/Application Support", "leftovers").isAllowed)
    }

    // MARK: Protected areas win, whatever the catalog says

    func testNeverTouchesProtectedAreasEvenIfCatalogAllowsThem() {
        XCTAssertFalse(pathGuard.check(URL(fileURLWithPath: "/System/Library/Caches"), culpritID: "evil").isAllowed)
        XCTAssertFalse(pathGuard.check(URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"), culpritID: "evil").isAllowed)
        XCTAssertFalse(check("Library/Keychains/login.keychain-db", "evil").isAllowed)
        XCTAssertFalse(check("Pictures/Photos Library.photoslibrary", "evil").isAllowed)
        XCTAssertFalse(check("Library/Messages/chat.db", "evil").isAllowed)
    }

    func testNeverTouchesMailDatabaseButAllowsMailDownloads() {
        XCTAssertFalse(check("Library/Containers/com.apple.mail/Data/Library/Mail/V10", "mail").isAllowed)
        XCTAssertFalse(check("Library/Mail/V10/INBOX.mbox", "leftovers").isAllowed)
        XCTAssertEqual(check("Library/Containers/com.apple.mail/Data/Library/Mail Downloads/X", "mail"), .allowed)
    }

    func testNeverTouchesAppleDataInsideAllowedAreas() {
        // ~/Library/Application Support/* is allowed for leftovers, but these are protected.
        XCTAssertFalse(check("Library/Application Support/AddressBook", "leftovers").isAllowed)
        XCTAssertFalse(check("Library/Application Support/com.apple.TCC", "leftovers").isAllowed)
        XCTAssertFalse(check("Library/Application Support/Kipple", "leftovers").isAllowed)
    }

    func testNeverTouchesPhotosLibraryAnywhere() {
        XCTAssertFalse(check("Library/Caches/Old.photoslibrary", "caches").isAllowed)
        XCTAssertFalse(check("Library/Caches/x/Photos Library.photoslibrary/database", "caches").isAllowed)
    }

    // MARK: Tricks

    func testRefusesRelativePathTricks() {
        let sneaky = URL(fileURLWithPath: home.url.path + "/Library/Caches/../Keychains/login.keychain-db")
        XCTAssertFalse(pathGuard.check(sneaky, culpritID: "caches").isAllowed)
        let dot = URL(fileURLWithPath: home.url.path + "/Library/Caches/./com.example")
        XCTAssertFalse(pathGuard.check(dot, culpritID: "caches").isAllowed)
    }

    func testResolvesSymlinkedParentFolders() throws {
        try home.makeFile("Documents/secret.txt", bytes: 10)
        try FileManager.default.createSymbolicLink(at: home.path("Library/Caches/sneaky"),
                                                   withDestinationURL: home.path("Documents"))
        // Looks like it's in Caches, but really is in Documents.
        XCTAssertFalse(check("Library/Caches/sneaky/secret.txt", "caches").isAllowed)
        // The symlink itself may go (moving a link never touches its target).
        XCTAssertEqual(check("Library/Caches/sneaky", "caches"), .allowed)
    }

    func testIsCaseInsensitive() {
        XCTAssertFalse(check("library/KEYCHAINS/login.keychain-db", "evil").isAllowed)
        XCTAssertFalse(pathGuard.check(URL(fileURLWithPath: "/system/library/x"), culpritID: "evil").isAllowed)
    }

    func testUnicodeSpellingsOfTheSameNameMatch() {
        // "Café" typed as one character (NFC) or as e + accent (NFD): the same folder to macOS and to the guard.
        XCTAssertEqual(check("Library/Caches/Caf\u{E9}.app", "caches"), .allowed)
        XCTAssertEqual(check("Library/Caches/Cafe\u{301}.app", "caches"), .allowed)
    }

    func testPrivateLibraryFoldersAreProtectedEvenIfACulpritReachesThem() {
        let wide = Culprit(id: "wide", name: "Wide", summary: "s", itemize: .children, paths: ["~/Library"])
        let guarded = PathGuard(culprits: [wide], home: home.url)
        for name in ["Cookies", "Accounts", "IdentityServices", "Sharing", "Suggestions", "Biome"] {
            XCTAssertFalse(guarded.check(home.path("Library/\(name)"), culpritID: "wide").isAllowed, name)
        }
    }

    func testRefusesNonFileURLs() {
        XCTAssertFalse(pathGuard.check(URL(string: "https://example.com/x")!, culpritID: "caches").isAllowed)
    }

    // MARK: Fixer integration

    func testFixerRefusesPathsOutsideAllowListAndLeavesThemAlone() async throws {
        let secret = try home.makeFile("Documents/secret.txt", bytes: 100)
        let cache = try home.makeFile("Library/Caches/com.example.app/blob", bytes: 100)
        let trasher = FakeTrasher()
        let log = RemovalLog(fileURL: home.path("log.json"))
        let fixer = Fixer(pathGuard: pathGuard, trasher: trasher, privileged: nil, runner: NoCommands(),
                          log: log, home: home.url)
        let culprit = try XCTUnwrap(culprits.first { $0.id == "caches" })

        let plan = FixPlan(culprit: culprit, items: [
            ScanItem(id: "bad", title: "secret", url: secret, bytes: 100),
            ScanItem(id: "keychain", title: "keychain", url: home.path("Library/Keychains/login.keychain-db")),
            ScanItem(id: "system", title: "system", url: URL(fileURLWithPath: "/System/Library")),
            ScanItem(id: "good", title: "blob", url: cache.deletingLastPathComponent(), bytes: 100),
        ])
        let report = await fixer.execute(plan)

        XCTAssertEqual(report.succeeded.map(\.id), ["good"])
        XCTAssertEqual(Set(report.failed.map(\.item.id)), ["bad", "keychain", "system"])
        XCTAssertEqual(trasher.trashed.map(\.lastPathComponent), ["com.example.app"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: secret.path))

        let entries = await log.entries()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.originalPath, cache.deletingLastPathComponent().path)
        XCTAssertEqual(entries.first?.bytes, 100)
        XCTAssertEqual(entries.first?.method, .trash)
    }

    func testAFolderAndSomethingInsideItAreTrashedOnceAndBothCountAsDone() async throws {
        let inner = try home.makeFile("Library/Caches/com.example.app/blob", bytes: 100)
        let folder = inner.deletingLastPathComponent()
        let trasher = FakeTrasher()
        let fixer = Fixer(pathGuard: pathGuard, trasher: trasher, privileged: nil, runner: NoCommands(),
                          log: RemovalLog(fileURL: home.path("log.json")), home: home.url)
        let culprit = try XCTUnwrap(culprits.first { $0.id == "caches" })
        let report = await fixer.execute(FixPlan(culprit: culprit, items: [
            ScanItem(id: "inner", title: "blob", url: inner, bytes: 100),
            ScanItem(id: "folder", title: "app", url: folder, bytes: 100),
        ]))
        XCTAssertEqual(trasher.trashed.map(\.path), [folder.path], "only the folder is moved")
        XCTAssertEqual(Set(report.succeeded.map(\.id)), ["inner", "folder"])
        XCTAssertTrue(report.failed.isEmpty, "the inner item is not reported as 'already gone'")
    }

    func testFixerNeverTrashesGuideOnlyCulprits() async throws {
        let lib = try home.makeDir("Pictures/Photos Library.photoslibrary")
        let trasher = FakeTrasher()
        let fixer = Fixer(pathGuard: pathGuard, trasher: trasher, privileged: nil, runner: NoCommands(),
                          log: RemovalLog(fileURL: home.path("log.json")), home: home.url)
        let culprit = try XCTUnwrap(culprits.first { $0.id == "guide" })
        let report = await fixer.execute(FixPlan(culprit: culprit, items: [ScanItem(id: "p", title: "Photos", url: lib)]))
        XCTAssertTrue(report.succeeded.isEmpty)
        XCTAssertTrue(trasher.trashed.isEmpty)
    }

    func testBundledCatalogItemsAreAllowedAndProtectedOnesAreNot() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        let real = PathGuard(culprits: catalog.culprits, home: home.url)
        XCTAssertEqual(real.check(home.path("Library/Caches/com.example.app"), culpritID: "app-caches"), .allowed)
        XCTAssertEqual(real.check(home.path("Library/Developer/Xcode/DerivedData/X-abc"), culpritID: "xcode-derived-data"), .allowed)
        XCTAssertFalse(real.check(home.path("Library/Messages/Attachments/aa"), culpritID: "messages-attachments").isAllowed)
        XCTAssertFalse(real.check(home.path("Pictures/Photos Library.photoslibrary"), culpritID: "photos-library").isAllowed)
        XCTAssertFalse(real.check(home.path("Library/Mobile Documents/com~apple~CloudDocs"), culpritID: "cloud-folders").isAllowed)
    }
}
