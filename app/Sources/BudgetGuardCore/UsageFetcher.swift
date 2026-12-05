import Foundation

/// The two calls behind a reading: find the organization, then ask its usage. Transport-agnostic.
public enum UsageFetcher {
    /// `get` performs one GET on a claude.ai path and returns the raw status and body; it throws `UsageFetchError`.
    public static func snapshot(now: Date = Date(),
                                get: (String) async throws -> (status: Int, body: String)) async throws -> UsageSnapshot {
        let orgs = try await get("/api/organizations")
        if let e = ResponseClassifier.error(status: orgs.status, body: orgs.body) { throw e }
        let uuid: String
        do { uuid = try UsageParser.organizationID(fromOrganizationsJSON: Data(orgs.body.utf8)) }
        catch UsageParseError.noOrganization { throw UsageFetchError.unsupportedPlan }
        catch { throw UsageFetchError.malformed }

        guard OrganizationID.isSafe(uuid) else { throw UsageFetchError.malformed }
        let usage = try await get("/api/organizations/\(uuid)/usage")
        if let e = ResponseClassifier.error(status: usage.status, body: usage.body) { throw e }
        do { return try UsageParser.snapshot(fromUsageJSON: Data(usage.body.utf8), now: now) }
        catch UsageParseError.noWeeklyLimit { throw UsageFetchError.unsupportedPlan }
        catch { throw UsageFetchError.malformed }
    }
}
