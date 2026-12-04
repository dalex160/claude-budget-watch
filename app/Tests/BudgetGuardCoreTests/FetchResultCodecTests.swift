import XCTest
@testable import BudgetGuardCore

final class FetchResultCodecTests: XCTestCase {
    func testSnapshotRoundTrip() {
        let s = UsageSnapshot(weeklyPercent: 34, resetsAt: Date(timeIntervalSince1970: 1_800_000_000),
                              extraUsage: ExtraUsage(isEnabled: false, disabledReason: "x"),
                              fetchedAt: Date(timeIntervalSince1970: 1_799_000_000))
        XCTAssertEqual(FetchResultCodec.decode(Data(FetchResultCodec.encode(.success(s)).utf8)), .success(s))
    }

    func testErrorRoundTrip() {
        for e in [UsageFetchError.notLoggedIn, .cloudflare, .rateLimited, .unsupportedPlan, .malformed, .network] {
            XCTAssertEqual(FetchResultCodec.decode(Data(FetchResultCodec.encode(.failure(e)).utf8)), .failure(e))
        }
    }

    func testGarbageOrEmptyIsNetwork() {
        XCTAssertEqual(FetchResultCodec.decode(Data()), .failure(.network))
        XCTAssertEqual(FetchResultCodec.decode(Data("Segmentation fault".utf8)), .failure(.network))
    }

    func testUsesLastLineWhenWebKitPrintsNoise() {
        let out = "some warning\n" + FetchResultCodec.encode(.failure(.cloudflare)) + "\n"
        XCTAssertEqual(FetchResultCodec.decode(Data(out.utf8)), .failure(.cloudflare))
    }
}
