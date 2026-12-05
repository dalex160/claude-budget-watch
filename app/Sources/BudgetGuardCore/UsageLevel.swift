import Foundation

public enum UsageLevel: Equatable {
    case normal, warning, critical

    public init(percent: Int) {
        switch percent {
        case ..<70: self = .normal
        case 70..<90: self = .warning
        default: self = .critical
        }
    }
}

public enum UsageFetchError: String, Error, Equatable, Codable {
    case notLoggedIn, network, cloudflare, rateLimited, unsupportedPlan, malformed

    /// A direct request was refused in a way a real page load can fix (browser check, session to renew).
    /// Offline, rate limits and unsupported plans would fail the same way, so they are not retried.
    public var retryWithFullPage: Bool {
        switch self {
        case .notLoggedIn, .cloudflare, .malformed: return true
        case .network, .rateLimited, .unsupportedPlan: return false
        }
    }
}
