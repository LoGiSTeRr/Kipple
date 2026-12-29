import XCTest
@testable import KippleCore

/// Kipple's own look inside a folder: what the AI can never overrule, and what the user reads before ticking.
final class FolderCheckTests: XCTestCase {
    private let longAgo = Date().addingTimeInterval(-90 * 86_400)

    private func look(_ home: TempHome, _ path: String, leavingOut: [String] = []) -> FolderCheck {
        FolderCheck.look(at: home.path(path), home: home.url,
                         originals: OriginalFiles(home: home.url, leavingOut: leavingOut.map { home.path($0).path }))
    }

    /// A file last changed three months ago.
    @discardableResult
    private func old(_ home: TempHome, _ path: String, bytes: Int = 1_000) throws -> URL {
        let file = try home.makeFile(path, bytes: bytes)
        try FileManager.default.setAttributes([.modificationDate: longAgo], ofItemAtPath: file.path)
        return file
    }

    private func write(_ home: TempHome, _ path: String, _ text: String) throws {
        let file = home.path(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: longAgo], ofItemAtPath: file.path)
    }

    // MARK: Nothing to say

    func testAPlainBuildFolderIsFine() throws {
        let home = try TempHome()
        try old(home, "Projects/site/out/main.js", bytes: 300_000)
        try old(home, "Projects/site/out/icons/logo.png", bytes: 20_000)   // an icon, not a photo
        let check = look(home, "Projects/site/out")
        XCTAssertNil(check.keep)
        XCTAssertEqual(check.cautions, [])
        XCTAssertNil(check.caution)
        XCTAssertGreaterThanOrEqual(check.bytes, 320_000)
        XCTAssertEqual(check.newest, longAgo.timeIntervalSince1970, accuracy: 2)
        XCTAssertTrue(check.sawEverything)
        XCTAssertEqual(check.bytes, SizeMeasurer.measure(home.path("Projects/site/out")).allocatedBytes, "the same size as the scan's")
    }

    // MARK: Never removable

    func testWhatIsNeverRemovable() throws {
        let cases: [(file: String, says: String)] = [
            ("deep/inside/Family.photoslibrary/database/Photos.sqlite", "library"),
            ("Edits.fcpbundle/project.bin", "library"),
            ("Song.logicx/data.bin", "library"),
            ("catalog.lrcat", "library"),
            ("backup/id_ed25519", "keys"),
            ("vault.kdbx", "keys"),
            ("coins/wallet.dat", "keys"),
            ("cert.p12", "keys"),
            ("Default/Login Data", "passwords"),
            ("profile/logins.json", "passwords"),
            ("Archive.mbox/mbox", "emails"),
            ("old/outlook.pst", "emails"),
            ("Windows 11.pvm/disk.bin", "virtual machine"),
            ("disk.qcow2", "virtual machine"),
            ("Backup.sparsebundle/bands/0", "virtual machine"),
        ]
        for (file, says) in cases {
            let home = try TempHome()
            try old(home, "Stuff/junk.bin", bytes: 500_000)
            try old(home, "Stuff/\(file)", bytes: 5_000)
            let check = look(home, "Stuff")
            XCTAssertTrue(check.keep?.contains(says) == true, "\(file): \(check.keep ?? "nothing")")
            XCTAssertEqual(check.cautions, [], "\(file): kept is all there is to say")
        }
    }

    func testTheFolderItselfCanBeALibrary() throws {
        let home = try TempHome()
        try old(home, "Movies/Holiday.imovielibrary/clip.bin", bytes: 5_000)
        XCTAssertNotNil(look(home, "Movies/Holiday.imovielibrary").keep)
    }

    func testMostlyTheUsersOwnFiles() throws {
        let home = try TempHome()
        try old(home, "Trip/IMG_0001.jpg", bytes: 300_000)
        try old(home, "Trip/IMG_0002.HEIC", bytes: 300_000)
        try old(home, "Trip/cache.bin", bytes: 200_000)
        XCTAssertEqual(look(home, "Trip").keep, "Most of it looks like your own files: photos, videos, music or documents.")
        XCTAssertEqual(look(home, "Trip/IMG_0001.jpg").keep, "It looks like one of your own files.")

        try old(home, "Mixed/IMG_0001.jpg", bytes: 150_000)
        try old(home, "Mixed/cache.bin", bytes: 900_000)
        let mixed = look(home, "Mixed")
        XCTAssertNil(mixed.keep)
        XCTAssertEqual(mixed.cautions, ["One file in it looks like your own (\u{201C}IMG_0001.jpg\u{201D})."])
    }

    func testPlacesWhereAppsKeepHistoryAndSaves() throws {
        let home = try TempHome()
        try old(home, ".claude/projects/a.jsonl", bytes: 5_000)
        try old(home, "Library/Application Support/Code/User/workspaceStorage/x/state.vscdb", bytes: 5_000)
        try old(home, "Library/Application Support/Code/CachedExtensionVSIXs/x.vsix", bytes: 5_000)
        try old(home, ".config/sometool/cache.bin", bytes: 5_000)
        XCTAssertNotNil(look(home, ".claude").keep)
        XCTAssertNotNil(look(home, ".claude/projects").keep)
        XCTAssertNotNil(look(home, "Library/Application Support/Code/User/workspaceStorage").keep)
        XCTAssertNotNil(look(home, "Library/Application Support/Code").keep, "it holds the User folder")
        XCTAssertNil(look(home, "Library/Application Support/Code/CachedExtensionVSIXs").keep)
        XCTAssertNotNil(look(home, ".config").keep)
        XCTAssertNil(look(home, ".config/sometool").keep, "one tool's folder in it is judged by what's inside")
    }

    func testChatsOfAIToolsAreKept() throws {
        let home = try TempHome()
        try old(home, ".grok/agent-host-daemon/sessions/a.db", bytes: 5_000)
        try old(home, ".cursor/worktrees/shop/a1b2/index.ts", bytes: 5_000)
        try old(home, ".copilot/session-state/a/events.jsonl", bytes: 5_000)
        try old(home, ".local/share/opencode/opencode.db", bytes: 5_000)
        try old(home, ".local/share/sometool/cache.bin", bytes: 5_000)
        for path in [".grok", ".grok/agent-host-daemon", ".grok/agent-host-daemon/sessions", ".cursor/worktrees",
                     ".cursor/worktrees/shop", ".copilot/session-state", ".local/share/opencode", ".local/share"] {
            XCTAssertNotNil(look(home, path).keep, path)
        }
        XCTAssertNil(look(home, ".local/share/sometool").keep, "one tool's folder next to it is judged by what's inside")
    }

    func testStoresOfSyncAppsAreKept() throws {
        let home = try TempHome()
        try old(home, "Library/Application Support/Google/DriveFS/1234/content_cache/d1/5", bytes: 5_000)
        try old(home, "Library/Application Support/Google/Other/cache.bin", bytes: 5_000)
        try old(home, ".pcloud/Cache/cached", bytes: 5_000)
        XCTAssertNotNil(look(home, "Library/Application Support/Google/DriveFS").keep)
        XCTAssertNotNil(look(home, "Library/Application Support/Google/DriveFS/1234/content_cache").keep)
        XCTAssertNotNil(look(home, "Library/Application Support/Google").keep, "it holds Drive's store")
        XCTAssertNil(look(home, "Library/Application Support/Google/Other").keep)
        XCTAssertNotNil(look(home, ".pcloud/Cache").keep)
    }

    // MARK: Code projects

    private let first = String(repeating: "a", count: 40)
    private let second = String(repeating: "b", count: 40)

    func testACodeProjectThatWasNeverUploadedIsKept() throws {
        let home = try TempHome()
        try write(home, "Old/app/.git/config", "[core]\n\tbare = false\n")
        try write(home, "Old/app/.git/refs/heads/main", first + "\n")
        let check = look(home, "Old")
        XCTAssertEqual(check.keep, "There's a code project in it that may exist only on this Mac (\u{201C}app\u{201D}).")
    }

    func testACodeProjectThatIsOnAServerIsOnlyACaution() throws {
        let home = try TempHome()
        try write(home, "Old/app/.git/config", "[core]\n[remote \"origin\"]\n\turl = https://example.com/app.git\n")
        try write(home, "Old/app/.git/refs/heads/main", first + "\n")
        try write(home, "Old/app/.git/refs/remotes/origin/main", first + "\n")
        try write(home, "Old/app/.git/refs/remotes/origin/HEAD", "ref: refs/remotes/origin/main\n")
        let uploaded = look(home, "Old")
        XCTAssertNil(uploaded.keep)
        XCTAssertEqual(uploaded.cautions, ["There's a code project in it (\u{201C}app\u{201D})."])

        // A commit that isn't on the server.
        try write(home, "Old/app/.git/refs/heads/feature/login", second + "\n")
        XCTAssertNotNil(look(home, "Old").keep)
    }

    func testPackedBranchesAndStashedWork() throws {
        let home = try TempHome()
        try write(home, "app/.git/config", "[remote \"origin\"]\n")
        try write(home, "app/.git/packed-refs",
                  "# pack-refs with: peeled fully-peeled sorted\n\(first) refs/heads/main\n\(first) refs/remotes/origin/main\n")
        XCTAssertNil(look(home, "app").keep)
        // The loose file is newer than the packed line.
        try write(home, "app/.git/refs/heads/main", second + "\n")
        XCTAssertNotNil(look(home, "app").keep)
        try write(home, "app/.git/refs/remotes/origin/main", second + "\n")
        XCTAssertNil(look(home, "app").keep)
        try write(home, "app/.git/refs/stash", first + "\n")
        XCTAssertNotNil(look(home, "app").keep, "work was set aside")
    }

    // MARK: Other people's files

    func testToolFoldersAreOtherPeoplesFiles() throws {
        let home = try TempHome()
        try old(home, "app/node_modules/pkg/docs/screenshot.png", bytes: 900_000)
        try old(home, "app/node_modules/pkg/test/key.p12", bytes: 2_000)
        try write(home, "app/node_modules/pkg/.git/config", "[core]\n")
        try old(home, "app/node_modules/pkg/.env")
        for path in ["app/node_modules", "app/node_modules/pkg", "app"] {
            let check = look(home, path)
            XCTAssertNil(check.keep, path)
            XCTAssertEqual(check.cautions, [], path)
        }
        // After such a folder, the rest is looked at as closely as before.
        try old(home, "app/zz/id_rsa")
        XCTAssertNotNil(look(home, "app").keep)
    }

    func testCopiesOfFilesThatAreStillInTheProjectDontCount() throws {
        let home = try TempHome()
        try write(home, "Videos/package.json", "{}")
        let clip = try old(home, "Videos/public/intro.mp4", bytes: 400_000)
        let logo = try old(home, "Videos/src/logo.png", bytes: 150_000)
        for bundle in ["bundle-1", "bundle-2"] {
            try old(home, "Videos/out/\(bundle)/main.js", bytes: 200_000)
            for (from, to) in [(clip, "public/intro.mp4"), (logo, "logo.3f9ac2.png")] {
                let copy = home.path("Videos/out/\(bundle)/\(to)")
                try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
                try FileManager.default.copyItem(at: from, to: copy)
            }
        }
        let check = look(home, "Videos/out/bundle-1", leavingOut: ["Videos/out/bundle-1", "Videos/out/bundle-2"])
        XCTAssertNil(check.keep, "a build's copies of public/ and src/")
        XCTAssertEqual(check.cautions, [])

        // Without the originals, these are the only ones: kept. The other bundle's copy is no original.
        try FileManager.default.removeItem(at: home.path("Videos/public"))
        XCTAssertNotNil(look(home, "Videos/out/bundle-1", leavingOut: ["Videos/out/bundle-1"]).keep)
    }

    // MARK: Cautions

    func testCautions() throws {
        let home = try TempHome()
        try old(home, "A/big.bin", bytes: 500_000)
        try old(home, "A/.env.example")
        XCTAssertEqual(look(home, "A").cautions, [], "an example isn't a secret")
        try old(home, "A/.env")
        XCTAssertEqual(look(home, "A").cautions, ["There may be passwords or keys in it (\u{201C}.env\u{201D})."])

        try old(home, "B/Cookies", bytes: 5_000)
        XCTAssertEqual(look(home, "B").cautions, ["An app keeps its sign-ins in it, so you may have to sign in again."])

        try home.makeFile("C/today.bin", bytes: 5_000)
        XCTAssertEqual(look(home, "C").cautions, ["Something in it changed in the last two days, so it may still be in use."])

        try old(home, "Dropbox/renders/x.bin", bytes: 5_000)
        XCTAssertEqual(look(home, "Dropbox/renders").cautions,
                       ["It syncs with Dropbox, so removing it here can remove it on your other devices too."])
        XCTAssertTrue(["A", "B", "C", "Dropbox/renders"].allSatisfy { look(home, $0).keep == nil })
    }

    func testOnlyAKindOfCautionTheUserHasntReadIsNew() {
        let shown = "12 files in it look like your own, like \u{201C}a.jpg\u{201D}. It syncs with Dropbox, so removing it here can remove it on your other devices too."
        XCTAssertFalse(FolderCheck.isNew("3 files in it look like your own, like \u{201C}b.jpg\u{201D}.", shown: shown))
        XCTAssertFalse(FolderCheck.isNew("One file in it looks like your own (\u{201C}b.jpg\u{201D}).", shown: shown))
        XCTAssertTrue(FolderCheck.isNew("There's a code project in it (\u{201C}x\u{201D}).", shown: shown))
        XCTAssertTrue(FolderCheck.isNew(FolderCheck.incompleteText, shown: ""))
        XCTAssertFalse(FolderCheck.isNew(FolderCheck.incompleteText, shown: FolderCheck.incompleteText))
    }

    func testLinksAreNeverFollowed() throws {
        let home = try TempHome()
        let outside = try TempHome()
        try old(outside, "keys/id_rsa")
        try old(home, "Stuff/a.bin", bytes: 5_000)
        try FileManager.default.createSymbolicLink(at: home.path("Stuff/link"), withDestinationURL: outside.path("keys"))
        XCTAssertNil(look(home, "Stuff").keep)
    }

    // MARK: Places by name

    func testSyncedFolders() throws {
        let home = try TempHome()
        func service(_ path: String) -> String? { SyncedFolder.service(of: home.path(path), home: home.url) }
        XCTAssertEqual(service("Dropbox (Personal)/a"), "Dropbox")
        XCTAssertEqual(service("OneDrive - Work/a"), "OneDrive")
        XCTAssertEqual(service("Library/CloudStorage/GoogleDrive-someone@example.com/My Drive/a"), "Google Drive")
        XCTAssertEqual(service("Library/Mobile Documents/com~apple~CloudDocs/a"), "iCloud Drive")
        XCTAssertNil(service("Projects/dropbox-clone/out"), "only right in the home folder")
        XCTAssertNil(service("Movies/a"))
        try home.makeDir("Shared/.stfolder")
        try home.makeDir("Shared/renders/a")
        XCTAssertEqual(service("Shared/renders/a"), "Syncthing")
    }

    func testPrivatePlaces() throws {
        let home = try TempHome()
        func name(_ path: String) -> String? { PrivatePlaces.name(for: home.path(path), home: home.url) }
        XCTAssertEqual(name("Library/Application Support/Exodus"), "Exodus")
        XCTAssertEqual(name("Library/Application Support/Signal/attachments.noindex"), "Signal")
        XCTAssertEqual(name("Library/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram/stable/account-1/postbox"), "Telegram")
        XCTAssertEqual(name("Library/Group Containers/2BUA8C4S2C.com.1password/Library"), "1Password")
        XCTAssertEqual(name("Library/Thunderbird/Profiles"), "Thunderbird")
        XCTAssertNil(name("Library/Application Support/Slack"))
        XCTAssertNil(name("Library/Application Support"))
        XCTAssertNil(name("Projects/Signal/out"))
    }
}

// MARK: - Findings and the Fixer

final class AISafetyTests: XCTestCase {
    private func verdict(_ id: String, _ kind: AIVerdictKind = .rebuildable, comesBack: String = "The next build.") -> AIVerdict {
        AIVerdict(id: id, title: "Title \(id)", whatItIs: "What \(id) is.", verdict: kind, confidence: .high,
                  comesBack: comesBack, advice: "Remove it.")
    }

    private func folder(_ id: String, _ url: URL) -> SpaceCandidate {
        SpaceCandidate(id: id, kind: .folder, url: url, members: [url], bytes: 1,
                       memberIdentities: SpaceCandidate.identities(of: [url]))
    }

    private func items(_ result: AIFindingsResult, _ id: String) -> [ScanItem] {
        result.results.first { $0.culprit.id == id }?.items ?? []
    }

    func testKippleOverrulesTheAI() throws {
        let home = try TempHome()
        try home.makeFile("A/big.js", bytes: 50_000)
        try home.makeFile("B/big.js", bytes: 50_000)
        try home.makeFile("B/id_rsa", bytes: 500)
        let result = AIFindings.build(candidates: [folder("c1", home.path("A")), folder("c2", home.path("B"))],
                                      verdicts: [verdict("c1"), verdict("c2")], home: home.url)
        XCTAssertEqual(items(result, AIFindings.reviewCulpritID).map(\.title), ["Title c1"])
        XCTAssertEqual(result.culprits.first?.paths, [home.path("A").path], "the path guard never lets B through")
        let kept = try XCTUnwrap(items(result, AIFindings.keepCulpritID).first)
        XCTAssertEqual(kept.title, "Title c2")
        XCTAssertEqual(kept.subtitle, AIFindings.keptSubtitle)
        XCTAssertEqual(kept.explanation, "What c2 is. There are passwords or keys in it (\u{201C}id_rsa\u{201D}). Kipple leaves it alone.",
                       "no \u{201C}comes back\u{201D} and no \u{201C}remove it\u{201D}")
        let shown = try XCTUnwrap(items(result, AIFindings.reviewCulpritID).first)
        XCTAssertTrue(shown.caution?.contains("changed in the last two days") == true)
        XCTAssertEqual(shown.token, FolderWalk.identity(home.path("A")))
    }

    func testRebuildableWithoutSayingHowIsNotRemovable() throws {
        let home = try TempHome()
        try home.makeFile("A/big.js", bytes: 50_000)
        let result = AIFindings.build(candidates: [folder("c1", home.path("A"))], verdicts: [verdict("c1", comesBack: " ")], home: home.url)
        XCTAssertTrue(items(result, AIFindings.reviewCulpritID).isEmpty)
        XCTAssertEqual(items(result, AIFindings.keepCulpritID).first?.subtitle, "AI isn't sure")
    }

    func testAFolderMadeAgainIsNotTheOneThatWasAnalyzed() throws {
        let home = try TempHome()
        try home.makeFile("A/big.js", bytes: 50_000)
        try home.makeDir("Spare")   // so the new folder can't get the old one's number
        let candidate = folder("c1", home.path("A"))
        try FileManager.default.moveItem(at: home.path("A"), to: home.path("Elsewhere"))
        try home.makeFile("A/thesis.txt", bytes: 50_000)
        let result = AIFindings.build(candidates: [candidate], verdicts: [verdict("c1")], home: home.url)
        XCTAssertTrue(result.results.isEmpty)
    }

    func testTheFixerLooksInsideAgain() async throws {
        let home = try TempHome()
        for name in ["same", "key", "swapped", "fresh"] {
            let file = try home.makeFile("\(name)/big.js", bytes: 50_000)
            try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-90 * 86_400)], ofItemAtPath: file.path)
        }
        let candidates = ["same", "key", "swapped", "fresh"].enumerated().map { folder("c\($0 + 1)", home.path($1)) }
        let found = AIFindings.build(candidates: candidates, verdicts: (1...4).map { verdict("c\($0)") }, home: home.url)
        let review = try XCTUnwrap(found.results.first { $0.culprit.id == AIFindings.reviewCulpritID })
        XCTAssertEqual(review.items.count, 4)
        XCTAssertTrue(review.items.allSatisfy { $0.caution == nil })

        // Between the list and the click: a key turns up, a folder is swapped, another one is being written to.
        try home.makeFile("key/id_ed25519", bytes: 400)
        try FileManager.default.moveItem(at: home.path("swapped"), to: home.path("elsewhere"))
        try home.makeFile("swapped/thesis.txt", bytes: 50_000)
        try home.makeFile("fresh/now.js", bytes: 5_000)

        let trasher = FakeTrasher()
        let fixer = Fixer(pathGuard: PathGuard(culprits: found.culprits, home: home.url), trasher: trasher, privileged: nil,
                          runner: NoCommands(), log: RemovalLog(fileURL: home.path("log.json")), home: home.url)
        let report = await fixer.execute(FixPlan(culprit: review.culprit, items: review.items))
        XCTAssertEqual(trasher.trashed.map(\.lastPathComponent), ["same"])
        XCTAssertEqual(report.succeeded.compactMap { $0.url?.lastPathComponent }, ["same"])
        let reasons = Dictionary(uniqueKeysWithValues: report.failed.map { ($0.item.url?.lastPathComponent ?? "", $0.reason) })
        XCTAssertTrue(reasons["key"]?.contains("id_ed25519") == true, reasons["key"] ?? "no reason")
        XCTAssertTrue(reasons["swapped"]?.contains("isn't the folder AI analysis looked at") == true)
        XCTAssertTrue(reasons["fresh"]?.contains("changed in the last two days") == true)

        // Seen and chosen with that note: it goes.
        let again = AIFindings.build(candidates: [candidates[3]], verdicts: [verdict("c4")], home: home.url)
        let noted = try XCTUnwrap(again.results.first)
        XCTAssertNotNil(noted.items.first?.caution)
        let second = await fixer.execute(FixPlan(culprit: noted.culprit, items: noted.items))
        XCTAssertEqual(second.succeeded.count, 1, second.failed.first?.reason ?? "")
    }
}

// MARK: - Groups that look alike inside

final class LookAlikeTests: XCTestCase {
    private func finder(_ home: TempHome) -> UnknownSpaceFinder {
        UnknownSpaceFinder(home: home.url, catalog: CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: []),
                           report: nil, fullDiskAccess: true, minimumBytes: 64_000)
    }

    func testSameFirstWordButDifferentInsideIsNoGroup() async throws {
        let home = try TempHome()
        // Three files each: a folder with one big file would be replaced by that file.
        for file in ["client-album/intro.wav", "client-album/middle.wav", "client-album/outro.wav",
                     "client-website/index.js", "client-website/style.css", "client-website/robots.bin",
                     "client-taxes/forms.dat", "client-taxes/scan.tif", "client-taxes/letter.doc"] {
            try home.makeFile("Work/out/\(file)", bytes: 30_000)
        }
        let found = try await finder(home).find()
        XCTAssertEqual(found.map(\.kind), [.folder, .folder, .folder], "one answer can't be right for all three")
        XCTAssertEqual(Set(found.map(\.url.lastPathComponent)), ["client-album", "client-website", "client-taxes"])
    }

    func testTheOddOneOutIsLookedAtOnItsOwn() async throws {
        let home = try TempHome()
        for n in 1...3 {
            for file in ["index.html", "\(n)29.bundle.js", "main.3f9ac\(n)d2.css"] {
                try home.makeFile("Work/out/bundle-\(n)/\(file)", bytes: 40_000)
            }
        }
        try home.makeFile("Work/out/bundle-4/Family photos/a.bin", bytes: 90_000)
        let found = try await finder(home).find()
        XCTAssertEqual(found.count, 2)
        let group = try XCTUnwrap(found.first { $0.kind == .group })
        XCTAssertEqual(group.members.map(\.lastPathComponent).sorted(), ["bundle-1", "bundle-2", "bundle-3"])
        XCTAssertEqual(group.memberIdentities, group.members.map { FolderWalk.identity($0) ?? "" })
        XCTAssertTrue(found.contains { $0.kind == .folder && $0.url.path.contains("bundle-4") })
    }

    func testNumbersAndHashesInNamesDontCount() {
        typealias Look = UnknownSpaceFinder.Look
        XCTAssertEqual(Look.folded("129.bundle.js"), "#.bundle.js")
        XCTAssertEqual(Look.folded("main.3fa9c1d2.css"), "main.#.css")
        XCTAssertEqual(Look.folded("IMG_0412.JPG"), "img_#.jpg")
        XCTAssertEqual(Look.folded("Resources"), "resources")
        XCTAssertEqual(Look.folded("facade"), "facade", "a word of hex letters without a digit is a word")
        let videos = Look(names: ["trip.mp4", "beach.mp4"], types: ["mp4"])
        XCTAssertTrue(videos.isLike(Look(names: ["party.mp4"], types: ["mp4"])), "nothing but videos in both")
        XCTAssertFalse(videos.isLike(Look(names: ["party.mp4", "raw"], types: nil)))
        XCTAssertFalse(videos.isLike(Look(names: [], types: [])))
    }

    func testPrivateAppsAreNeverInAGroup() async throws {
        let home = try TempHome()
        for name in ["Session", "Session-1", "Session-2", "Session-3"] {
            try home.makeFile("Library/Application Support/\(name)/data.bin", bytes: 80_000)
        }
        let found = try await finder(home).find()
        XCTAssertTrue(found.filter { $0.kind == .group }.allSatisfy { !$0.members.map(\.lastPathComponent).contains("Session") })
    }

    func testIdentitiesSurviveSaving() throws {
        let url = URL(fileURLWithPath: "/tmp/x")
        let candidate = SpaceCandidate(id: "c1", kind: .folder, url: url, members: [url], bytes: 1, memberIdentities: ["42"])
        let back = try JSONDecoder().decode(SpaceCandidate.self, from: JSONEncoder().encode(candidate))
        XCTAssertEqual(back, candidate)
        let old = #"{"id":"c1","kind":"folder","url":"file:///tmp/x","members":["file:///tmp/x"],"bytes":1}"#
        XCTAssertEqual(try JSONDecoder().decode(SpaceCandidate.self, from: Data(old.utf8)).memberIdentities, [])
    }
}
