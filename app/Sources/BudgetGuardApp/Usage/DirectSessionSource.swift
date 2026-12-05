import Foundation
import WebKit
import BudgetGuardCore

/// Asks claude.ai's two JSON endpoints with the login session WebKit already holds, without loading the page:
/// about ten times less CPU than `WebSessionSource`. The cookies are only held in memory and only sent to claude.ai.
@MainActor
final class DirectSessionSource: UsageSource {
    private static let base = URL(string: "https://claude.ai")!
    private static let maxBody = 64 * 1024

    func fetchSnapshot() async throws -> UsageSnapshot {
        let cookies = await WKWebsiteDataStore.default().httpCookieStore.allCookies()
            .filter { Self.base.host!.hasSuffix($0.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))) }
        guard cookies.contains(where: { $0.name == "sessionKey" }) else { throw UsageFetchError.notLoggedIn }
        let cookieHeader = HTTPCookie.requestHeaderFields(with: cookies)["Cookie"] ?? ""

        let cfg = URLSessionConfiguration.ephemeral
        cfg.httpCookieStorage = nil
        cfg.httpShouldSetCookies = false
        let session = URLSession(configuration: cfg)
        defer { session.finishTasksAndInvalidate() }

        return try await UsageFetcher.snapshot { path in
            var request = URLRequest(url: Self.base.appendingPathComponent(path), timeoutInterval: 15)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
            let data: Data, response: URLResponse
            do { (data, response) = try await session.data(for: request) }
            catch { throw UsageFetchError.network }
            guard let http = response as? HTTPURLResponse else { throw UsageFetchError.network }
            return (http.statusCode, String(decoding: data.prefix(Self.maxBody), as: UTF8.self))
        }
    }
}
