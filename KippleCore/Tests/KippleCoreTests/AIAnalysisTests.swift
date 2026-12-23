import XCTest
@testable import KippleCore

// MARK: - Digests

final class DigestBuilderTests: XCTestCase {
    private func utc(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func setDate(_ date: Date, _ url: URL) throws {
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
    }

    /// ~/Projects/site/out with a few typed files, project files around it, and fixed dates.
    private func site(_ home: TempHome) throws -> URL {
        let late = utc(2026, 11, 20, 12)
        let early = utc(2026, 10, 23, 23, 30)   // still the 23rd in UTC, whatever the Mac's time zone
        for (name, bytes) in [("main.js", 200_000), ("main.js.map", 100_000), ("style.css", 50_000),
                              ("logo.png", 30_000), ("README", 10_000), ("tsconfig.json", 1_000)] {
            let file = try home.makeFile("Projects/site/out/\(name)", bytes: bytes)
            try setDate(name == "main.js" ? late : early, file)
        }
        try home.makeFile("Projects/site/package.json", bytes: 100)
        try home.makeFile("Projects/site/.git/HEAD", bytes: 10)
        try home.makeFile("Projects/remotion.config.ts", bytes: 100)
        try home.makeFile("package.json", bytes: 10)   // in home itself: never reported
        return home.path("Projects/site/out")
    }

    func testAFolderDigestDescribesTypesDatesSamplesAndMarkers() throws {
        let home = try TempHome()
        let out = try site(home)
        let candidate = SpaceCandidate(id: "c1", kind: .folder, url: out, members: [out], bytes: 123_456)
        let d = DigestBuilder.digest(for: candidate, home: home.url, names: [])

        XCTAssertEqual(d.id, "c1")
        XCTAssertEqual(d.kind, .folder)
        XCTAssertEqual(d.path, "~/Projects/site/out")
        XCTAssertNil(d.groupPattern)
        XCTAssertNil(d.memberCount)
        XCTAssertEqual(d.bytes, 123_456, "the candidate's measured size")
        XCTAssertEqual(d.fileCount, 6)
        XCTAssertEqual(d.folderCount, 0)
        XCTAssertEqual(d.types.map(\.ext), ["js", "map", "css", "png", "", "json"])
        XCTAssertEqual(d.types.reduce(0) { $0 + $1.share }, 1, accuracy: 0.0001)
        XCTAssertTrue(d.types.allSatisfy { (0...1).contains($0.share) && $0.count == 1 })
        XCTAssertEqual(d.newest, "2026-11-20")
        XCTAssertEqual(d.oldest, "2026-10-23")
        XCTAssertEqual(d.samples.first, "main.js", "the biggest file first")
        XCTAssertEqual(Set(d.samples), ["main.js", "main.js.map", "style.css", "logo.png", "README", "tsconfig.json"])
        XCTAssertEqual(d.markers, ["tsconfig.json", "../.git", "../package.json", "../../remotion.config.ts"])
        XCTAssertFalse(d.inCloud)
    }

    func testAtMostEightTypesAndSamplesPreferringDistinctTypes() throws {
        let home = try TempHome()
        for (i, ext) in ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"].enumerated() {
            try home.makeFile("Mixed/file\(i).\(ext)", bytes: 10_000 + i * 5_000)
        }
        for i in 0..<5 { try home.makeFile("Mixed/huge\(i).zz", bytes: 200_000) }
        let url = home.path("Mixed")
        let d = DigestBuilder.digest(for: SpaceCandidate(id: "c1", kind: .folder, url: url, members: [url], bytes: 1),
                                     home: home.url, names: [])
        XCTAssertEqual(d.types.count, DigestBuilder.maxTypes)
        XCTAssertEqual(d.types.first?.ext, "zz")
        XCTAssertLessThanOrEqual(d.types.reduce(0) { $0 + $1.share }, 1.0001)
        XCTAssertEqual(d.samples.count, DigestBuilder.maxSamples)
        XCTAssertEqual(d.samples.filter { $0.hasSuffix(".zz") }.count, 1, "one of each type before more of the same")
    }

    func testAGroupDigestCarriesItsPatternAndCountsItsMembers() throws {
        let home = try TempHome()
        _ = try site(home)
        let members = try (1...3).map { i -> URL in
            try home.makeFile("Projects/site/dist/bundle-\(i)/chunk.js", bytes: 5_000)
            return home.path("Projects/site/dist/bundle-\(i)")
        }
        let candidate = SpaceCandidate(id: "c2", kind: .group, url: home.path("Projects/site/dist"), members: members,
                                       pattern: "bundle-*", bytes: 15_000)
        let d = DigestBuilder.digest(for: candidate, home: home.url, names: [])
        XCTAssertEqual(d.kind, .group)
        XCTAssertEqual(d.path, "~/Projects/site/dist")
        XCTAssertEqual(d.groupPattern, "bundle-*")
        XCTAssertEqual(d.memberCount, 3)
        XCTAssertEqual(d.fileCount, 3)
        XCTAssertEqual(d.folderCount, 3)
        XCTAssertEqual(d.samples, ["chunk.js"])
        // Levels count from the members: the group folder is "../".
        XCTAssertEqual(d.markers, ["../../.git", "../../package.json", "../../../remotion.config.ts"])

        let json = try XCTUnwrap(String(data: JSONEncoder().encode(d), encoding: .utf8))
        XCTAssertTrue(json.contains(#""groupPattern":"bundle-*""#))
        XCTAssertTrue(json.contains(#""kind":"group""#))
        XCTAssertTrue(json.contains(#""memberCount":3"#))
    }

    func testFolderJSONLeavesOutGroupFieldsAndSendsUnknownDatesAsNull() throws {
        let home = try TempHome()
        let empty = try home.makeDir("Empty")
        let d = DigestBuilder.digest(for: SpaceCandidate(id: "c3", kind: .folder, url: empty, members: [empty], bytes: 0),
                                     home: home.url, names: [])
        XCTAssertNil(d.newest)
        let json = try XCTUnwrap(String(data: JSONEncoder().encode(d), encoding: .utf8))
        XCTAssertFalse(json.contains("groupPattern"))
        XCTAssertFalse(json.contains("memberCount"))
        XCTAssertTrue(json.contains(#""newest":null"#))
        XCTAssertTrue(json.contains(#""oldest":null"#))
        XCTAssertEqual(try JSONDecoder().decode(FolderDigest.self, from: Data(json.utf8)), d)
    }

    func testTheWalkStopsAtItsFileLimit() throws {
        let home = try TempHome()
        for i in 0..<10 { try home.makeFile("Many/f\(i).bin", bytes: 100) }
        let url = home.path("Many")
        let d = DigestBuilder.digest(for: SpaceCandidate(id: "c1", kind: .folder, url: url, members: [url], bytes: 1),
                                     home: home.url, names: [], maxFiles: 4, seconds: 20)
        XCTAssertEqual(d.fileCount, 4, "the counts say what was looked at")
    }

    func testTheWalkNeverFollowsSymlinks() throws {
        let home = try TempHome()
        let outside = try TempHome()
        try outside.makeFile("secret/passwords.txt", bytes: 1_000)
        try home.makeFile("Stuff/a.bin", bytes: 1_000)
        try FileManager.default.createSymbolicLink(at: home.path("Stuff/link"), withDestinationURL: outside.path("secret"))
        let url = home.path("Stuff")
        let d = DigestBuilder.digest(for: SpaceCandidate(id: "c1", kind: .folder, url: url, members: [url], bytes: 1),
                                     home: home.url, names: [])
        XCTAssertEqual(d.samples, ["a.bin"])
        XCTAssertEqual(d.fileCount, 1)
    }

    // MARK: Redaction

    func testRedactionHidesHomeAndTheUsersNameInAnyCase() {
        let home = URL(fileURLWithPath: "/Users/jdoe")
        let names = ["jdoe", "Jane", "Doe"]
        XCTAssertEqual(DigestBuilder.redact("/Users/jdoe/Projects/JaneDoe-site/doe.txt", home: home, names: names),
                       "~/Projects/<user><user>-site/<user>.txt")
        XCTAssertEqual(DigestBuilder.redact("/Users/jdoe", home: home, names: names), "~")
        XCTAssertEqual(DigestBuilder.redact("/Volumes/JANE/x", home: home, names: names), "/Volumes/<user>/x")
        XCTAssertEqual(DigestBuilder.redact("/Users/jdoes-other/x", home: home, names: []), "/Users/jdoes-other/x",
                       "only home itself becomes ~")
        XCTAssertEqual(DigestBuilder.redact("/x/user/y", home: home, names: ["user", "use"]), "/x/<user>/y",
                       "one pass: <user> is never replaced again")
        XCTAssertEqual(DigestBuilder.redact("/x/Alpha", home: home, names: ["Al"]), "/x/Alpha", "names under 3 characters are ignored")
    }

    func testDefaultRedactionsAreTheUsersNames() {
        let names = DigestBuilder.defaultRedactions()
        XCTAssertTrue(names.allSatisfy { $0.count >= 3 })
        if NSUserName().count >= 3 { XCTAssertTrue(names.contains(NSUserName())) }
        XCTAssertEqual(names.count, Set(names.map { $0.lowercased() }).count, "no duplicates")
    }

    func testDigestsAreRedactedAndClamped() throws {
        let home = try TempHome()
        try home.makeFile("Clients/JANE/renders/jane-final.mov", bytes: 1_000)
        let long = String(repeating: "a", count: 120) + ".bin"
        try home.makeFile("Clients/JANE/renders/\(long)", bytes: 500)
        let url = home.path("Clients/JANE/renders")
        let d = DigestBuilder.digest(for: SpaceCandidate(id: "c1", kind: .folder, url: url, members: [url], bytes: 1),
                                     home: home.url, names: ["jane"])
        XCTAssertEqual(d.path, "~/Clients/<user>/renders")
        XCTAssertTrue(d.samples.contains("<user>-final.mov"))
        XCTAssertTrue(d.samples.allSatisfy { $0.utf16.count <= 80 })
        XCTAssertFalse(d.samples.joined().lowercased().contains("jane"))
    }

    func testClampCountsLikeTheServer() {
        XCTAssertEqual(AIWire.clamp("short", 10), "short")
        XCTAssertEqual(AIWire.clamp(String(repeating: "x", count: 100), 10).utf16.count, 10)
        XCTAssertLessThanOrEqual(AIWire.clamp(String(repeating: "🙂", count: 50), 9).utf16.count, 9)
        let path = AIWire.clampKeepingEnd("/" + String(repeating: "p", count: 400) + "/folder", 300)
        XCTAssertEqual(path.utf16.count, 300)
        XCTAssertTrue(path.hasSuffix("/folder"))
    }

    func testMarkerNames() {
        XCTAssertTrue(DigestBuilder.isMarker("package.json"))
        XCTAssertTrue(DigestBuilder.isMarker("Kipple.xcodeproj"))
        XCTAssertTrue(DigestBuilder.isMarker(".git"))
        XCTAssertFalse(DigestBuilder.isMarker(".xcodeproj"))
        XCTAssertFalse(DigestBuilder.isMarker("notes.txt"))
    }
}

// MARK: - Client

final class AIAnalysisClientTests: XCTestCase {
    private let server = URL(string: "https://license.test")!
    private let machine = String(repeating: "a", count: 64)

    /// A scripted license server: answers in order, records what it was asked.
    actor FakeServer: LicenseTransport {
        var replies: [(Int, String)]
        let unreachable: Bool
        private(set) var requests: [(url: URL, body: Data)] = []

        init(_ replies: [(Int, String)], unreachable: Bool = false) {
            self.replies = replies
            self.unreachable = unreachable
        }

        func post(_ url: URL, body: Data) async throws -> (status: Int, data: Data) {
            requests.append((url, body))
            if unreachable { throw URLError(.notConnectedToInternet) }
            let (status, json) = replies.isEmpty ? (500, "{}") : replies.removeFirst()
            return (status, Data(json.utf8))
        }
    }

    private let quotaJSON = #"{"limit":3,"used":1,"remaining":2,"resetsAt":"2027-01-01T00:00:00Z"}"#

    private var newYear: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: DateComponents(year: 2027, month: 1, day: 1))!
    }

    private func digest(_ id: String = "c1") -> FolderDigest {
        FolderDigest(id: id, path: "~/Projects/x/out", kind: .group, groupPattern: "bundle-*", memberCount: 3,
                     bytes: 5_000_000_000, fileCount: 10, folderCount: 3,
                     types: [TypeShare(ext: "js", share: 0.75, count: 7)], newest: "2026-11-20", oldest: nil,
                     samples: ["a.js"], markers: ["../../package.json"], inCloud: false)
    }

    private func json(_ data: Data) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testQuotaAsksTheRightPlaceAndReadsTheAnswer() async throws {
        let fake = FakeServer([(200, #"{"ok":true,"quota":\#(quotaJSON)}"#)])
        let client = AIAnalysisClient(endpoint: server, transport: fake, appVersion: "1.1.0")
        let quota = try await client.quota(key: "K-ABCDE-12345", machine: machine)
        XCTAssertEqual(quota, AIQuota(limit: 3, used: 1, remaining: 2, resetsAt: newYear))
        let requests = await fake.requests
        XCTAssertEqual(requests.first?.url.absoluteString, "https://license.test/v1/ai/quota")
        let body = try json(try XCTUnwrap(requests.first?.body))
        XCTAssertEqual(body["key"] as? String, "K-ABCDE-12345")
        XCTAssertEqual(body["machine"] as? String, machine)
        XCTAssertEqual(body.count, 2)
    }

    func testDatesWithFractionalSecondsAreReadToo() async throws {
        let fake = FakeServer([(200, #"{"ok":true,"quota":{"limit":3,"used":0,"remaining":3,"resetsAt":"2027-01-01T00:00:00.000Z"}}"#)])
        let quota = try await AIAnalysisClient(endpoint: server, transport: fake).quota(key: "K-ABCDE-12345", machine: machine)
        XCTAssertEqual(quota.resetsAt, newYear)
    }

    func testAnalyzeSendsTheDigestsAndReadsTheVerdicts() async throws {
        let reply = #"""
        {"ok":true,"model":"claude-opus-5-5","quota":\#(quotaJSON),"verdicts":[
          {"id":"c1","title":"Render bundles","whatItIs":"Copies Remotion builds.","verdict":"not_needed",
           "confidence":"high","comesBack":"Built again next render.","advice":"Safe to remove."},
          {"id":"c2","title":"Odd","whatItIs":"?","verdict":"maybe","confidence":"high","comesBack":"","advice":""}
        ]}
        """#
        let fake = FakeServer([(200, reply)])
        let client = AIAnalysisClient(endpoint: server, transport: fake, appVersion: "1.1.0")
        let answer = try await client.analyze(key: "K-ABCDE-12345", machine: machine, digests: [digest(), digest("c2")])
        XCTAssertEqual(answer.verdicts, [AIVerdict(id: "c1", title: "Render bundles", whatItIs: "Copies Remotion builds.",
                                                   verdict: .notNeeded, confidence: .high,
                                                   comesBack: "Built again next render.", advice: "Safe to remove.")],
                       "a verdict this build can't read is skipped")
        XCTAssertEqual(answer.quota.remaining, 2)

        let requests = await fake.requests
        XCTAssertEqual(requests.first?.url.absoluteString, "https://license.test/v1/ai/analyze")
        let body = try json(try XCTUnwrap(requests.first?.body))
        XCTAssertEqual(Set(body.keys), ["key", "machine", "appVersion", "digests"])
        XCTAssertEqual(body["appVersion"] as? String, "1.1.0")
        let digests = try XCTUnwrap(body["digests"] as? [[String: Any]])
        XCTAssertEqual(digests.count, 2)
        let first = try XCTUnwrap(digests.first)
        XCTAssertEqual(first["id"] as? String, "c1")
        XCTAssertEqual(first["path"] as? String, "~/Projects/x/out")
        XCTAssertEqual(first["kind"] as? String, "group")
        XCTAssertEqual(first["groupPattern"] as? String, "bundle-*")
        XCTAssertEqual(first["memberCount"] as? Int, 3)
        XCTAssertEqual((first["bytes"] as? NSNumber)?.int64Value, 5_000_000_000)
        XCTAssertEqual(first["newest"] as? String, "2026-11-20")
        XCTAssertTrue(first["oldest"] is NSNull)
        XCTAssertEqual(first["samples"] as? [String], ["a.js"])
        XCTAssertEqual(first["markers"] as? [String], ["../../package.json"])
        XCTAssertEqual(first["inCloud"] as? Bool, false)
        let types = try XCTUnwrap(first["types"] as? [[String: Any]])
        XCTAssertEqual(types.first?["ext"] as? String, "js")
        XCTAssertEqual(types.first?["share"] as? Double, 0.75)
        XCTAssertEqual(types.first?["count"] as? Int, 7)
    }

    func testNothingToAnalyzeNeverAsks() async {
        let fake = FakeServer([])
        do {
            _ = try await AIAnalysisClient(endpoint: server, transport: fake).analyze(key: "K-ABCDE-12345", machine: machine, digests: [])
            XCTFail("expected nothingToAnalyze")
        } catch {
            XCTAssertEqual(error as? AIAnalysisError, .nothingToAnalyze)
        }
        let asked = await fake.requests.count
        XCTAssertEqual(asked, 0)
    }

    func testEveryServerAnswerBecomesAClearError() async {
        let quota = AIQuota(limit: 3, used: 3, remaining: 0, resetsAt: newYear)
        let cases: [((Int, String), AIAnalysisError)] = [
            ((429, #"{"ok":false,"reason":"quota","quota":{"limit":3,"used":3,"remaining":0,"resetsAt":"2027-01-01T00:00:00Z"}}"#),
             .quotaUsedUp(quota)),
            ((429, #"{"ok":false,"reason":"slow_down"}"#), .tooBusy),
            ((503, #"{"ok":false,"reason":"not_configured"}"#), .notConfigured),
            ((422, #"{"ok":false,"reason":"refused"}"#), .refused),
            ((403, #"{"ok":false,"reason":"not_this_mac"}"#), .notThisMac),
            ((403, #"{"ok":false,"reason":"inactive"}"#), .inactive),
            ((404, #"{"ok":false,"reason":"unknown_key"}"#), .unknownKey),
            ((400, #"{"ok":false,"reason":"bad_request"}"#), .server),
            ((502, #"{"ok":false,"reason":"upstream"}"#), .server),
            ((404, "<html>not here</html>"), .server),
            ((200, "nope"), .server),
            ((200, #"{"ok":false}"#), .server),
            ((200, #"{"ok":true,"verdicts":[]}"#), .server),   // no quota: not a real answer
        ]
        for (reply, expected) in cases {
            let client = AIAnalysisClient(endpoint: server, transport: FakeServer([reply]))
            do {
                _ = try await client.analyze(key: "K-ABCDE-12345", machine: machine, digests: [digest()])
                XCTFail("expected \(expected) for \(reply)")
            } catch {
                XCTAssertEqual(error as? AIAnalysisError, expected, "\(reply)")
            }
        }
        // The quota endpoint maps the same way.
        do {
            _ = try await AIAnalysisClient(endpoint: server, transport: FakeServer([(403, #"{"ok":false,"reason":"not_this_mac"}"#)]))
                .quota(key: "K-ABCDE-12345", machine: machine)
            XCTFail("expected notThisMac")
        } catch {
            XCTAssertEqual(error as? AIAnalysisError, .notThisMac)
        }
    }

    func testBeingOfflineIsANetworkError() async {
        let client = AIAnalysisClient(endpoint: server, transport: FakeServer([], unreachable: true))
        do {
            _ = try await client.analyze(key: "K-ABCDE-12345", machine: machine, digests: [digest()])
            XCTFail("expected network")
        } catch {
            XCTAssertEqual(error as? AIAnalysisError, .network)
        }
    }

    func testAQuotaAnswerWithoutTheQuotaStillSaysWhenTheNextOneComes() {
        let now = DateComponents(calendar: Calendar(identifier: .gregorian), timeZone: TimeZone(secondsFromGMT: 0)!,
                                 year: 2026, month: 12, day: 23).date!
        XCTAssertEqual(AIAnalysisClient.error(status: 429, reason: "quota", quota: nil, now: now),
                       .quotaUsedUp(AIQuota(limit: 3, used: 3, remaining: 0, resetsAt: newYear)))
    }

    func testABodyTooBigForTheServerIsTrimmed() throws {
        // Names in a script that takes 3 bytes a character: 20 full digests no longer fit in 64 KB.
        var big = digest()
        big.samples = (0..<8).map { _ in String(repeating: "漢", count: 80) }
        big.markers = (0..<12).map { _ in "../../package.json" }
        let digests = (1...20).map { i -> FolderDigest in
            var d = big
            d.id = "c\(i)"
            d.path = "~/" + String(repeating: "漢", count: 290)
            return d
        }
        let untrimmed = try AIAnalysisClient.encoder().encode(
            AIAnalysisClient.AnalyzeRequest(key: "K", machine: machine, appVersion: "1", digests: digests))
        XCTAssertGreaterThan(untrimmed.count, AIAnalysisClient.maxBodyBytes, "the test needs a body that's too big")
        let body = try AIAnalysisClient.analyzeBody(key: "K", machine: machine, appVersion: "1", digests: digests)
        XCTAssertLessThanOrEqual(body.count, AIAnalysisClient.maxBodyBytes)
        struct Sent: Decodable { var digests: [FolderDigest] }
        let sent = try JSONDecoder().decode(Sent.self, from: body)
        XCTAssertEqual(sent.digests.count, 20, "every folder is still asked about")
        XCTAssertTrue(sent.digests.allSatisfy { $0.samples.count < 8 }, "samples go first")
    }

    func testErrorsSpeakPlainEnglish() {
        let quota = AIQuota(limit: 3, used: 3, remaining: 0, resetsAt: newYear)
        let message = AIAnalysisError.quotaUsedUp(quota).errorDescription ?? ""
        XCTAssertTrue(message.hasPrefix("You've used this month's 3 AI analyses. The next one is ready on "), message)
        XCTAssertTrue(message.contains("1"), "the day of the month: \(message)")
        let all: [AIAnalysisError] = [.notPro, .notConfigured, .unknownKey, .inactive, .notThisMac, .quotaUsedUp(quota),
                                      .refused, .network, .server, .nothingToAnalyze, .tooBusy]
        for error in all {
            let text = error.errorDescription ?? ""
            XCTAssertFalse(text.isEmpty, "\(error)")
            XCTAssertTrue(text.hasSuffix("."), "\(error): \(text)")
        }
        XCTAssertTrue(AIAnalysisError.refused.errorDescription?.contains("No analysis was used") == true)
    }

    func testTheRemainingCountComesBackWhenTheMonthTurnsOver() {
        let quota = AIQuota(limit: 3, used: 3, remaining: 0, resetsAt: newYear)
        XCTAssertEqual(quota.remaining(at: newYear.addingTimeInterval(-1)), 0)
        XCTAssertEqual(quota.remaining(at: newYear), 3)
        XCTAssertEqual(quota.remaining(at: newYear.addingTimeInterval(40 * 86_400)), 3)
        XCTAssertEqual(AIQuota(limit: 3, used: 1, remaining: 2, resetsAt: newYear).remaining(at: newYear.addingTimeInterval(-86_400)), 2)
    }

    func testTheLicenseTransportTimeoutIsAParameter() {
        XCTAssertEqual(URLSessionLicenseTransport().timeout, 15)
        XCTAssertEqual(URLSessionLicenseTransport(timeout: 150).timeout, 150)
    }
}

// MARK: - Findings

final class AIFindingsTests: XCTestCase {
    private func verdict(_ id: String, _ kind: AIVerdictKind, _ confidence: AIConfidence,
                         comesBack: String = "It comes back next time.") -> AIVerdict {
        AIVerdict(id: id, title: "Title \(id)", whatItIs: "What \(id) is.", verdict: kind, confidence: confidence,
                  comesBack: comesBack, advice: "Advice for \(id).")
    }

    private func folder(_ id: String, _ url: URL) -> SpaceCandidate {
        SpaceCandidate(id: id, kind: .folder, url: url, members: [url], bytes: 1)
    }

    private func items(_ result: AIFindingsResult, _ culpritID: String) -> [ScanItem] {
        result.results.first { $0.culprit.id == culpritID }?.items ?? []
    }

    private func names(_ items: [ScanItem]) -> Set<String> { Set(items.compactMap { $0.url?.lastPathComponent }) }

    func testOnlyRebuildableOrNotNeededWithEnoughConfidenceBecomeRemovable() throws {
        let home = try TempHome()
        for name in ["bundle-1", "bundle-2"] { try home.makeFile("Renders/out/\(name)/chunk.js", bytes: 20_000) }
        for name in ["keepme", "low", "unsure", "medium", "notasked"] { try home.makeFile("Projects/\(name)/f.bin", bytes: 10_000) }
        let out = home.path("Renders/out")
        let candidates = [
            SpaceCandidate(id: "c1", kind: .group, url: out,
                           members: [out.appendingPathComponent("bundle-1"), out.appendingPathComponent("bundle-2"),
                                     out.appendingPathComponent("bundle-gone")],
                           pattern: "bundle-*", bytes: 40_000),
            folder("c2", home.path("Projects/keepme")),
            folder("c3", home.path("Projects/low")),
            folder("c4", home.path("Projects/unsure")),
            folder("c5", home.path("Projects/medium")),
            folder("c6", home.path("Projects/notasked")),
        ]
        let verdicts = [
            verdict("c1", .rebuildable, .high),
            verdict("c2", .keep, .high),
            verdict("c2", .rebuildable, .high),      // a second verdict for the same id: ignored
            verdict("c3", .notNeeded, .low),
            verdict("c4", .unsure, .medium),
            verdict("c5", .notNeeded, .medium, comesBack: ""),
            verdict("c99", .rebuildable, .high),     // never asked about: ignored
        ]
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let result = AIFindings.build(candidates: candidates, verdicts: verdicts, analyzedAt: date, home: home.url)
        XCTAssertEqual(result.analyzedAt, date)
        XCTAssertEqual(result.results.map(\.culprit.id), [AIFindings.reviewCulpritID, AIFindings.keepCulpritID])

        let review = items(result, AIFindings.reviewCulpritID)
        XCTAssertEqual(names(review), ["bundle-1", "bundle-2", "medium"], "the missing member is dropped")
        let keep = items(result, AIFindings.keepCulpritID)
        XCTAssertEqual(names(keep), ["keepme", "low", "unsure"], "c6 had no verdict: not shown at all")

        let all = result.results.flatMap(\.items)
        XCTAssertTrue(all.allSatisfy { !$0.isSuggested }, "AI findings are never pre-selected")
        XCTAssertTrue(all.allSatisfy { $0.bytes > 0 }, "measured when built")
        XCTAssertTrue(all.allSatisfy { $0.modified != nil })

        let bundle = try XCTUnwrap(review.first { $0.url?.lastPathComponent == "bundle-1" })
        XCTAssertEqual(bundle.title, "Title c1: bundle-1")
        XCTAssertEqual(bundle.subtitle, "Rebuildable · Comes back by itself")
        XCTAssertEqual(bundle.explanation, "What c1 is. It comes back next time. Advice for c1.")
        XCTAssertEqual(bundle.id, bundle.url?.path)
        let medium = try XCTUnwrap(review.first { $0.url?.lastPathComponent == "medium" })
        XCTAssertEqual(medium.title, "Title c5")
        XCTAssertEqual(medium.subtitle, "Not needed")
        XCTAssertEqual(keep.first { $0.url?.lastPathComponent == "keepme" }?.subtitle, "AI says keep")
        XCTAssertEqual(keep.first { $0.url?.lastPathComponent == "low" }?.subtitle, "AI isn't sure")
    }

    func testTheCulpritsAreReviewAndGuideOnlyNeverSafe() throws {
        let home = try TempHome()
        try home.makeFile("A/f.bin", bytes: 10_000)
        try home.makeFile("B/f.bin", bytes: 10_000)
        let result = AIFindings.build(candidates: [folder("c1", home.path("A")), folder("c2", home.path("B"))],
                                      verdicts: [verdict("c1", .rebuildable, .high), verdict("c2", .keep, .high)],
                                      home: home.url)
        let review = try XCTUnwrap(result.results.first { $0.culprit.id == AIFindings.reviewCulpritID }?.culprit)
        XCTAssertEqual(review.risk, .review)
        XCTAssertEqual(review.fix, .trash)
        XCTAssertEqual(review.category, .aiAnalysis)
        XCTAssertEqual(review.detector, .paths)
        XCTAssertEqual(review.itemize, .whole)
        XCTAssertEqual(review.symbol, "sparkles")
        XCTAssertEqual(review.paths, [home.path("A").path])
        XCTAssertTrue(review.summary.hasSuffix("."))
        XCTAssertTrue(review.explanation.contains("Trash"))
        let keep = try XCTUnwrap(result.results.first { $0.culprit.id == AIFindings.keepCulpritID }?.culprit)
        XCTAssertEqual(keep.risk, .guideOnly)
        XCTAssertEqual(keep.fix, .guide)
        XCTAssertFalse(keep.guideSteps.isEmpty)
        XCTAssertTrue(result.results.allSatisfy { $0.culprit.risk != .safe }, "never part of Clean up safe items")
        XCTAssertTrue(result.results.allSatisfy { $0.status == .found })
        XCTAssertEqual(result.culprits.map(\.id), [AIFindings.reviewCulpritID])
        XCTAssertEqual(CulpritCategory.aiAnalysis.displayName, "Found by AI analysis")
    }

    func testPathGuardAllowsExactlyTheAnalyzedFolders() throws {
        let home = try TempHome()
        for name in ["bundle-1", "bundle-2", "bundle-3"] { try home.makeFile("Renders/out/\(name)/chunk.js", bytes: 1_000) }
        try home.makeFile(".ssh/id_ed25519", bytes: 100)
        let out = home.path("Renders/out")
        let group = SpaceCandidate(id: "c1", kind: .group, url: out,
                                   members: [out.appendingPathComponent("bundle-1"), out.appendingPathComponent("bundle-2")],
                                   pattern: "bundle-*", bytes: 2_000)
        let result = AIFindings.build(candidates: [group], verdicts: [verdict("c1", .rebuildable, .high)], home: home.url)
        let pathGuard = PathGuard(culprits: result.culprits, home: home.url)
        func check(_ relative: String) -> Bool {
            pathGuard.check(home.path(relative), culpritID: AIFindings.reviewCulpritID).isAllowed
        }
        XCTAssertTrue(check("Renders/out/bundle-1"))
        XCTAssertTrue(check("Renders/out/bundle-2"))
        XCTAssertFalse(check("Renders/out"), "nothing above")
        XCTAssertFalse(check("Renders"))
        XCTAssertFalse(check("Renders/out/bundle-3"), "nothing beside")
        XCTAssertFalse(check(".ssh/id_ed25519"))
        XCTAssertFalse(check("Documents/thesis.pages"))
        XCTAssertEqual(Set(result.culprits.first?.paths ?? []), Set(group.members.map(\.path)))
        XCTAssertTrue((result.culprits.first?.paths ?? []).allSatisfy { !PathPattern.hasGlob($0) })
    }

    func testWhatPathGuardRefusesIsNeverRemovableWhateverTheAISays() throws {
        let home = try TempHome()
        try home.makeFile("Documents/a.txt", bytes: 1_000)
        try home.makeFile(".ssh/id_ed25519", bytes: 1_000)
        try home.makeFile("Library/Application Support/Kipple/RemovalLog.json", bytes: 1_000)
        try home.makeFile("Fine/f.bin", bytes: 1_000)
        let candidates = [
            folder("c1", home.path("Documents")),
            folder("c2", home.path(".ssh")),
            folder("c3", home.path("Library/Application Support/Kipple")),
            folder("c4", home.url),
            folder("c5", home.path("Fine")),
        ]
        let verdicts = (1...5).map { verdict("c\($0)", .notNeeded, .high) }
        let result = AIFindings.build(candidates: candidates, verdicts: verdicts, home: home.url)
        XCTAssertEqual(names(items(result, AIFindings.reviewCulpritID)), ["Fine"])
        XCTAssertEqual(items(result, AIFindings.keepCulpritID).count, 4, "explained, never removable")
        XCTAssertEqual(result.culprits.first?.paths, [home.path("Fine").path])
    }

    func testNamesWithGlobCharactersCantWidenTheAllowList() throws {
        let home = try TempHome()
        for name in ["bundle[1]", "bundle1", "take*", "takeover", "back\\slash"] {
            try home.makeFile("Renders/\(name)/f.bin", bytes: 1_000)
        }
        let candidates = ["bundle[1]", "take*", "back\\slash"].enumerated().map { i, name in
            folder("c\(i + 1)", home.path("Renders/\(name)"))
        }
        let verdicts = (1...3).map { verdict("c\($0)", .rebuildable, .high) }
        let result = AIFindings.build(candidates: candidates, verdicts: verdicts, home: home.url)
        XCTAssertTrue(items(result, AIFindings.reviewCulpritID).isEmpty)
        XCTAssertEqual(names(items(result, AIFindings.keepCulpritID)), ["bundle[1]", "take*", "back\\slash"])
        XCTAssertTrue(result.culprits.isEmpty)
        let pathGuard = PathGuard(culprits: result.culprits, home: home.url)
        for sibling in ["bundle1", "takeover"] {
            XCTAssertFalse(pathGuard.check(home.path("Renders/\(sibling)"), culpritID: AIFindings.reviewCulpritID).isAllowed)
        }
    }

    func testNoVerdictsMeansNothing() throws {
        let home = try TempHome()
        try home.makeFile("A/f.bin", bytes: 1_000)
        let result = AIFindings.build(candidates: [folder("c1", home.path("A"))], verdicts: [], home: home.url)
        XCTAssertTrue(result.results.isEmpty, "missing verdicts mean not analyzed, not safe")
        XCTAssertTrue(result.culprits.isEmpty)
    }

    func testACatalogCantPoseAsAIAnalysis() {
        let fake = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "fake", name: "Fake", category: .aiAnalysis, summary: "s", risk: .review, paths: ["~/x"]),
        ])
        XCTAssertThrowsError(try CatalogLoader.validate(fake))
        let borrowed = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: AIFindings.reviewCulpritID, name: "Fake", summary: "s", risk: .review, paths: ["~/x"]),
        ])
        XCTAssertThrowsError(try CatalogLoader.validate(borrowed))
        XCTAssertNoThrow(try CatalogLoader.decode(CatalogLoader.bundledData()), "the bundled list still loads")
    }
}

// MARK: - Saving

final class AIAnalysisStoreTests: XCTestCase {
    func testARecordSurvivesARestart() throws {
        let home = try TempHome()
        let store = AIAnalysisStore(url: home.path("Support/Kipple/ai-analysis.json"))   // folder doesn't exist yet
        XCTAssertNil(store.load())
        let url = home.path("Renders/out")
        let record = AIAnalysisRecord(
            analyzedAt: Date(timeIntervalSince1970: 1_800_000_123.456),
            candidates: [SpaceCandidate(id: "c1", kind: .group, url: url, members: [url.appendingPathComponent("bundle-1")],
                                        pattern: "bundle-*", bytes: 5_000_000_000,
                                        newestModification: Date(timeIntervalSince1970: 1_790_000_000))],
            verdicts: [AIVerdict(id: "c1", title: "T", whatItIs: "W", verdict: .notNeeded, confidence: .medium,
                                 comesBack: "", advice: "A")]
        )
        XCTAssertTrue(store.save(record))
        XCTAssertEqual(AIAnalysisStore(url: store.url).load(), record)
        XCTAssertTrue(store.save(nil))
        XCTAssertNil(store.load())
        XCTAssertTrue(store.save(nil), "forgetting twice is fine")
    }

    func testACorruptFileIsNoRecord() throws {
        let home = try TempHome()
        let file = home.path("ai-analysis.json")
        try Data("{ not json".utf8).write(to: file)
        XCTAssertNil(AIAnalysisStore(url: file).load())
    }

    func testVerdictsUseTheWireNames() throws {
        let v = AIVerdict(id: "c1", title: "T", whatItIs: "W", verdict: .notNeeded, confidence: .low, comesBack: "", advice: "")
        let json = try XCTUnwrap(String(data: JSONEncoder().encode(v), encoding: .utf8))
        XCTAssertTrue(json.contains(#""verdict":"not_needed""#))
        XCTAssertTrue(json.contains(#""confidence":"low""#))
    }
}

// MARK: - Scan items

final class ScanItemExplanationTests: XCTestCase {
    func testOldScanItemsWithoutAnExplanationStillDecode() throws {
        let old = #"{"id":"a","title":"A","bytes":5,"placeholderBytes":0,"isSuggested":true}"#
        let item = try JSONDecoder().decode(ScanItem.self, from: Data(old.utf8))
        XCTAssertEqual(item.id, "a")
        XCTAssertNil(item.explanation)
        XCTAssertNil(item.url)
    }

    func testTheExplanationRoundTrips() throws {
        let item = ScanItem(id: "b", title: "B", isSuggested: false, explanation: "What it is.")
        let back = try JSONDecoder().decode(ScanItem.self, from: JSONEncoder().encode(item))
        XCTAssertEqual(back, item)
        XCTAssertEqual(back.explanation, "What it is.")
        XCTAssertNil(ScanItem(id: "c", title: "C").explanation, "nil for catalog items")
    }
}
