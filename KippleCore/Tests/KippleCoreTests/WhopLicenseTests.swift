import XCTest
@testable import KippleCore

final class WhopLicenseTests: XCTestCase {
    private let server = URL(string: "https://license.test")!
    private let machine = String(repeating: "a", count: 64)

    /// A scripted license server: answers in order, records what it was asked.
    actor FakeServer: LicenseTransport {
        var replies: [(Int, String)]
        var unreachable = false
        private(set) var requests: [(url: URL, body: [String: String])] = []

        init(_ replies: [(Int, String)]) { self.replies = replies }

        func setUnreachable(_ value: Bool) { unreachable = value }

        func post(_ url: URL, body: Data) async throws -> (status: Int, data: Data) {
            requests.append((url, (try? JSONDecoder().decode([String: String].self, from: body)) ?? [:]))
            if unreachable { throw URLError(.notConnectedToInternet) }
            let (status, json) = replies.isEmpty ? (500, "{}") : replies.removeFirst()
            return (status, Data(json.utf8))
        }
    }

    /// A clock the test moves.
    final class Clock: @unchecked Sendable {
        var now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        func advance(days: Double) { now = now.addingTimeInterval(days * 86_400) }
    }

    private func store() -> UserDefaultsLicenseStore {
        let suite = "kipple.tests.license.\(UUID().uuidString)"
        return UserDefaultsLicenseStore(defaults: UserDefaults(suiteName: suite)!)
    }

    private let ok = (200, #"{"ok":true,"status":"completed","expiresAt":null}"#)

    func testActivatingAGoodKeyUnlocksProAndRemembersIt() async throws {
        let fake = FakeServer([ok])
        let store = store()
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store, transport: fake)
        let state = try await service.activate(key: "  K-ABCDE-12345 \n")
        XCTAssertEqual(state, .pro(licensee: "key ending 2345"))
        XCTAssertEqual(store.load()?.key, "K-ABCDE-12345", "trimmed before it's stored")
        let requests = await fake.requests
        XCTAssertEqual(requests.first?.url.absoluteString, "https://license.test/v1/activate")
        XCTAssertEqual(requests.first?.body, ["key": "K-ABCDE-12345", "machine": machine])
    }

    func testTheServersRefusalsBecomeClearErrors() async {
        let cases: [((Int, String), LicenseError)] = [
            ((404, #"{"ok":false,"reason":"unknown_key"}"#), .invalidKey),
            ((403, #"{"ok":false,"reason":"inactive","status":"canceled"}"#), .inactive),
            ((409, #"{"ok":false,"reason":"other_mac"}"#), .inUseElsewhere),
        ]
        for (reply, expected) in cases {
            let service = WhopLicenseService(endpoint: server, machine: machine, store: store(), transport: FakeServer([reply]))
            do {
                _ = try await service.activate(key: "K-ABCDE-12345")
                XCTFail("expected \(expected)")
            } catch {
                XCTAssertEqual(error as? LicenseError, expected)
            }
        }
    }

    func testServerTroubleIsNeverReportedAsABadKey() async {
        for reply in [(502, #"{"ok":false,"reason":"upstream"}"#), (503, "{}"), (404, "<html>not here</html>"), (200, "nope")] {
            let service = WhopLicenseService(endpoint: server, machine: machine, store: store(), transport: FakeServer([reply]))
            do {
                _ = try await service.activate(key: "K-ABCDE-12345")
                XCTFail("expected a network error for \(reply)")
            } catch {
                guard case .network? = error as? LicenseError else { return XCTFail("\(reply) gave \(error)") }
            }
        }
    }

    func testTyposAreCaughtWithoutAsking() async {
        let fake = FakeServer([ok])
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store(), transport: fake)
        for bad in ["", "abc", "x/../y", "kéy-with-accent"] {
            do {
                _ = try await service.activate(key: bad)
                XCTFail("accepted \(bad)")
            } catch {
                XCTAssertEqual(error as? LicenseError, .invalidKey)
            }
        }
        let asked = await fake.requests.count
        XCTAssertEqual(asked, 0)
    }

    func testAKeyPastedWithALineBreakInsideStillWorks() async throws {
        let fake = FakeServer([ok])
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store(), transport: fake)
        let state = try await service.activate(key: "K-ABCDE-\n12345 ")
        XCTAssertEqual(state, .pro(licensee: "key ending 2345"))
    }

    func testProWorksOfflineAndReconfirmsAboutWeekly() async throws {
        let fake = FakeServer([ok, ok])
        let clock = Clock()
        let store = store()
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store, transport: fake, now: { clock.now })
        _ = try await service.activate(key: "K-ABCDE-12345")

        clock.advance(days: 3)
        let early = await service.currentState()
        XCTAssertTrue(early.isPro)
        let afterThreeDays = await fake.requests.count
        XCTAssertEqual(afterThreeDays, 1, "no network inside the week")

        clock.advance(days: 5)
        let reconfirmed = await service.currentState()
        XCTAssertTrue(reconfirmed.isPro)
        let afterEightDays = await fake.requests.count
        XCTAssertEqual(afterEightDays, 2, "re-confirmed after a week")
        XCTAssertEqual(store.load()?.lastConfirmed, clock.now)
    }

    func testOfflineGraceLastsAMonth() async throws {
        let fake = FakeServer([ok])
        let clock = Clock()
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store(), transport: fake, now: { clock.now })
        _ = try await service.activate(key: "K-ABCDE-12345")
        await fake.setUnreachable(true)

        clock.advance(days: 20)
        let offlineButInGrace = await service.currentState()
        XCTAssertTrue(offlineButInGrace.isPro, "a trip without Wi-Fi doesn't lock you out")

        clock.advance(days: 15)
        let pastGrace = await service.currentState()
        XCTAssertFalse(pastGrace.isPro, "after a month without any check, Pro waits for one")
    }

    func testARefundTurnsProOffAtTheNextCheck() async throws {
        let fake = FakeServer([ok, (403, #"{"ok":false,"reason":"inactive","status":"canceled"}"#)])
        let clock = Clock()
        let store = store()
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store, transport: fake, now: { clock.now })
        _ = try await service.activate(key: "K-ABCDE-12345")
        clock.advance(days: 8)
        let state = await service.currentState()
        XCTAssertEqual(state, .free)
        XCTAssertEqual(store.load()?.refused, "inactive", "the key is kept, with the reason")
        let problem = await service.problem()
        XCTAssertEqual(problem, .inactive)
    }

    func testARefusalFromAServerHiccupHealsTheNextDay() async throws {
        let fake = FakeServer([ok, (404, #"{"ok":false,"reason":"unknown_key"}"#), ok])
        let clock = Clock()
        let store = store()
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store, transport: fake, now: { clock.now })
        _ = try await service.activate(key: "K-ABCDE-12345")
        clock.advance(days: 8)
        let refused = await service.currentState()
        XCTAssertEqual(refused, .free)
        XCTAssertEqual(store.load()?.key, "K-ABCDE-12345", "a refusal never deletes the key")

        clock.advance(days: 0.5)
        let sameDay = await service.currentState()
        XCTAssertEqual(sameDay, .free)
        let asked = await fake.requests.count
        XCTAssertEqual(asked, 2, "not asked again within the day")

        clock.advance(days: 1)
        let healed = await service.currentState()
        XCTAssertTrue(healed.isPro)
        XCTAssertNil(store.load()?.refused)
        let noProblem = await service.problem()
        XCTAssertNil(noProblem)
    }

    func testAClockSetBackDoesNotSkipTheWeeklyCheck() async throws {
        let fake = FakeServer([ok, (403, #"{"ok":false,"reason":"inactive"}"#)])
        let clock = Clock()
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store(), transport: fake, now: { clock.now })
        _ = try await service.activate(key: "K-ABCDE-12345")
        clock.advance(days: -400)
        let state = await service.currentState()
        XCTAssertEqual(state, .free, "a negative age is overdue: the server was asked")
    }

    func testAKeyRestoredOntoAnotherMacIsCheckedRightAway() async throws {
        let fake = FakeServer([ok, (409, #"{"ok":false,"reason":"other_mac"}"#)])
        let clock = Clock()
        let store = store()
        let first = WhopLicenseService(endpoint: server, machine: machine, store: store, transport: fake, now: { clock.now })
        _ = try await first.activate(key: "K-ABCDE-12345")
        let clone = WhopLicenseService(endpoint: server, machine: String(repeating: "b", count: 64), store: store, transport: fake, now: { clock.now })
        clock.advance(days: 1)
        let state = await clone.currentState()
        XCTAssertEqual(state, .free, "no free week on a copied Mac")
        let problem = await clone.problem()
        XCTAssertEqual(problem, .inUseElsewhere)
    }

    func testDeactivateFreesTheKeyAndForgetsIt() async throws {
        let fake = FakeServer([ok, (200, #"{"ok":true}"#)])
        let store = store()
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store, transport: fake)
        _ = try await service.activate(key: "K-ABCDE-12345")
        let freed = await service.deactivate()
        XCTAssertTrue(freed)
        let requests = await fake.requests
        XCTAssertEqual(requests.last?.url.absoluteString, "https://license.test/v1/deactivate")
        XCTAssertNil(store.load())
        let state = await service.currentState()
        XCTAssertEqual(state, .free)
    }

    func testDeactivateOfflineKeepsTheKeyAndSaysSo() async throws {
        let fake = FakeServer([ok])
        let store = store()
        let service = WhopLicenseService(endpoint: server, machine: machine, store: store, transport: fake)
        _ = try await service.activate(key: "K-ABCDE-12345")
        await fake.setUnreachable(true)
        let freed = await service.deactivate()
        XCTAssertFalse(freed, "the server still binds the key to this Mac")
        XCTAssertNotNil(store.load(), "so it stays here, and the user can try again online")
    }

    func testAKeyTheKeychainWontKeepIsAnErrorNotPro() async {
        struct Refusing: LicenseStore {
            func load() -> LicenseRecord? { nil }
            func save(_ record: LicenseRecord?) -> Bool { false }
        }
        let service = WhopLicenseService(endpoint: server, machine: machine, store: Refusing(), transport: FakeServer([ok]))
        do {
            _ = try await service.activate(key: "K-ABCDE-12345")
            XCTFail("activation must not look successful")
        } catch {
            XCTAssertEqual(error as? LicenseError, .couldNotSave)
        }
    }

    func testAReleaseWithoutAServerNeverUnlocks() async {
        let service = UnconfiguredLicenseService()
        let state = await service.currentState()
        XCTAssertEqual(state, .free)
        do {
            _ = try await service.activate(key: "K-ABCDE-12345")
            XCTFail("unlocked without a server")
        } catch {
            XCTAssertEqual(error as? LicenseError, .notConfigured)
        }
    }

    func testSettingsNeverShowsTheWholeKey() {
        XCTAssertEqual(WhopLicenseService.label("K-ABCDE-12345"), "key ending 2345")
    }
}
