import XCTest
@testable import BudgetGuardCore

final class UsageFetcherTests: XCTestCase {
    private let orgs = #"[{"uuid":"11111111-2222-3333-4444-555555555555","capabilities":["chat"]}]"#
    private let usage = #"{"seven_day":{"utilization":40.4,"resets_at":"2026-12-06T13:59:59Z"}}"#

    func testTwoCallsGiveSnapshot() async throws {
        var paths: [String] = []
        let s = try await UsageFetcher.snapshot { path in
            paths.append(path)
            return (200, path.hasSuffix("/usage") ? self.usage : self.orgs)
        }
        XCTAssertEqual(s.weeklyPercent, 40)
        XCTAssertEqual(paths, ["/api/organizations", "/api/organizations/11111111-2222-3333-4444-555555555555/usage"])
    }

    func testRefusedSessionIsNotLoggedIn() async {
        do {
            _ = try await UsageFetcher.snapshot { _ in (403, #"{"error":{"details":{"error_code":"account_session_invalid"}}}"#) }
            XCTFail("expected an error")
        } catch { XCTAssertEqual(error as? UsageFetchError, .notLoggedIn) }
    }

    func testTransportErrorPassesThrough() async {
        do {
            _ = try await UsageFetcher.snapshot { _ in throw UsageFetchError.network }
            XCTFail("expected an error")
        } catch { XCTAssertEqual(error as? UsageFetchError, .network) }
    }

    func testPageFallbackOnlyWhenAPageCanHelp() {
        XCTAssertTrue(UsageFetchError.notLoggedIn.retryWithFullPage)
        XCTAssertTrue(UsageFetchError.cloudflare.retryWithFullPage)
        XCTAssertFalse(UsageFetchError.network.retryWithFullPage)
        XCTAssertFalse(UsageFetchError.rateLimited.retryWithFullPage)
    }
}
