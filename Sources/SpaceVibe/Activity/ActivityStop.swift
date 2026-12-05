import Foundation

/// What `activity.stop` answered (activity.md, runtime path 5 and the Stop rules): the process exited, SIGTERM was sent but
/// it still ran after 3 s, the session was no longer running (404: gone, or the pid was reused; nothing sent), or it could not
/// be verified (409: nothing sent; the core's sentence). Any other refusal (403, 500) stays an error: the refused-write toast.
enum ActivityStopAnswer: Equatable, Sendable {
    case stopped
    case stillRunning
    case gone(String)
    case unverified(String)

    /// Runs the call and sorts its answer; rethrows what is not one of the four.
    static func of(_ call: () async throws -> CoreStopResult) async throws -> ActivityStopAnswer {
        do {
            return try await call().exited ? .stopped : .stillRunning
        } catch let error as CoreError where error.status == 404 {
            return .gone(error.message)
        } catch let error as CoreError where error.status == 409 {
            return .unverified(error.message)
        }
    }

    /// The toast after one session's Stop (the mock's `activity-stopped`, `-stop-alive`, `-stop-gone`, `-stop-refused`): nil
    /// for a stop, which shows the write's own label; every other answer is the attention toast, which stays until it is
    /// dismissed (never red: the call itself went through).
    func sentence(title: String, pid: Int) -> String? {
        switch self {
        case .stopped: nil
        case .stillRunning: "SIGTERM sent to pid \(pid). Still running after 3 s. SpaceVibe sends no second signal."
        case .gone: "Not running any more: \(Self.quoted(title)) had already exited. Nothing was sent."
        case .unverified(let reason): reason
        }
    }

    /// Why one of several sessions did not stop, for the partial toast.
    var reason: String? {
        switch self {
        case .stopped: nil
        case .stillRunning: "SIGTERM sent, still running after 3 s."
        case .gone(let message), .unverified(let message): message
        }
    }

    /// A title in curly quotes.
    static func quoted(_ text: String) -> String { "\u{201C}\(text)\u{201D}" }
}
