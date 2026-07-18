import Foundation

/// Minimal async wrapper around Process. Pipes are drained on a background
/// thread so multi-megabyte simctl JSON can't deadlock the 64 KB pipe buffer,
/// and nothing blocks the cooperative pool.
enum ProcessRunner {
    struct Output: Sendable {
        let exitCode: Int32
        let stdout: Data
        let stderr: String
    }

    struct Failure: Error, LocalizedError {
        let command: String
        let exitCode: Int32
        let stderr: String
        var errorDescription: String? { "\(command) failed (\(exitCode)): \(stderr)" }
    }

    static func run(_ executable: String, _ arguments: [String]) async throws -> Output {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = arguments
                let out = Pipe()
                let err = Pipe()
                process.standardOutput = out
                process.standardError = err
                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                    return
                }
                let stdout = out.fileHandleForReading.readDataToEndOfFile()
                let stderrData = err.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: Output(
                    exitCode: process.terminationStatus,
                    stdout: stdout,
                    stderr: String(data: stderrData, encoding: .utf8) ?? ""))
            }
        }
    }

    @discardableResult
    static func runChecked(_ executable: String, _ arguments: [String]) async throws -> Output {
        let output = try await run(executable, arguments)
        guard output.exitCode == 0 else {
            throw Failure(command: ([executable] + arguments).joined(separator: " "),
                          exitCode: output.exitCode, stderr: output.stderr)
        }
        return output
    }
}
