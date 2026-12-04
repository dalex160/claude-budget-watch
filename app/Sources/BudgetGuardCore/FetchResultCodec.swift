import Foundation

/// The one-line message a disposable fetch process prints for the menu bar app.
public enum FetchResultCodec {
    private struct Wire: Codable {
        var snapshot: UsageSnapshot?
        var error: UsageFetchError?
    }

    public static func encode(_ result: Result<UsageSnapshot, UsageFetchError>) -> String {
        var wire = Wire()
        switch result {
        case .success(let s): wire.snapshot = s
        case .failure(let e): wire.error = e
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let data = (try? encoder.encode(wire)) ?? Data(#"{"error":"malformed"}"#.utf8)
        return String(decoding: data, as: UTF8.self)
    }

    /// Anything unreadable (crash, empty output, killed process) counts as a network failure.
    public static func decode(_ output: Data) -> Result<UsageSnapshot, UsageFetchError> {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let line = output.split(separator: UInt8(ascii: "\n")).last.map { Data($0) } ?? Data()
        guard let wire = try? decoder.decode(Wire.self, from: line) else { return .failure(.network) }
        if let s = wire.snapshot { return .success(s) }
        return .failure(wire.error ?? .network)
    }
}
