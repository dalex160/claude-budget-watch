import AppKit
import BudgetGuardCore

/// Reads usage through a throwaway copy of the app (`--fetch-web`), one per refresh.
/// A web engine kept alive for days can wedge for good; a fresh process every time cannot inherit that state.
final class IsolatedWebSource: UsageSource {
    static let flag = "--fetch-web"
    private static let deadline: TimeInterval = 40

    @MainActor func fetchSnapshot() async throws -> UsageSnapshot {
        guard let exe = Bundle.main.executableURL else { throw UsageFetchError.network }
        let result: Result<UsageSnapshot, UsageFetchError> = await withCheckedContinuation { cont in
            let process = Process()
            let out = Pipe()
            process.executableURL = exe
            process.arguments = [Self.flag]
            process.standardOutput = out
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { _ in
                cont.resume(returning: FetchResultCodec.decode(out.fileHandleForReading.readDataToEndOfFile()))
            }
            do { try process.run() } catch {
                process.terminationHandler = nil
                cont.resume(returning: .failure(.network))
                return
            }
            // Never wait forever: stop politely, then for good.
            DispatchQueue.global().asyncAfter(deadline: .now() + Self.deadline) {
                guard process.isRunning else { return }
                process.terminate()
                DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                    if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                }
            }
        }
        return try result.get()
    }
}

/// The `--fetch-web` side: one fetch, one line on stdout, exit. Never prints identifiers.
@MainActor
enum FetchWorker {
    private static let budget: Double = 30

    static func run() -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        // Last resort if the main thread itself is stuck.
        DispatchQueue.global().asyncAfter(deadline: .now() + budget + 5) {
            emit(.failure(.network))
        }
        Task { @MainActor in
            do {
                emit(.success(try await withTimeout(seconds: budget) {
                    do { return try await DirectSessionSource().fetchSnapshot() }
                    catch let e as UsageFetchError where e.retryWithFullPage {
                        // Loading the real page passes browser checks and lets claude.ai renew the session.
                        return try await WebSessionSource().fetchSnapshot()
                    }
                }))
            } catch let e as UsageFetchError {
                emit(.failure(e))
            } catch {
                emit(.failure(.network))
            }
        }
        while true { RunLoop.main.run(mode: .default, before: .distantFuture) }
    }

    nonisolated private static func emit(_ result: Result<UsageSnapshot, UsageFetchError>) -> Never {
        FileHandle.standardOutput.write(Data((FetchResultCodec.encode(result) + "\n").utf8))
        exit(0)
    }
}
