import Foundation

/// Asks git whether a folder is disposable output. Read-only commands, run in
/// the containing folder so the innermost repo or worktree answers.
struct GitClient: Sendable {
    static let git = "/usr/bin/git"

    func standing(of folder: URL) async -> DiscoveredEntry.GitStanding {
        let name = folder.lastPathComponent
        let container = folder.deletingLastPathComponent().path

        // Case-insensitive: "build" on disk can be tracked as "Build".
        guard let tracked = try? await ProcessRunner.runChecked(
            Self.git, ["--icase-pathspecs", "-C", container, "ls-files", "--", name])
        else { return .unconfirmed }
        guard tracked.stdout.isEmpty else { return .tracked }

        // Prints whichever of the two paths are ignored; exits 1 when neither is.
        guard let output = try? await ProcessRunner.runChecked(
            Self.git, ["-C", container, "check-ignore", "--", ".", name])
        else { return .unconfirmed }
        let ignored = String(decoding: output.stdout, as: UTF8.self).split(separator: "\n")
        if ignored.contains(".") { return .insideIgnored }
        // A separate clone that happens to be called "build" isn't output.
        let isRepo = FileManager.default.fileExists(atPath: folder.appending(path: ".git").path)
        return ignored.contains(Substring(name)) && !isRepo ? .ignored : .unconfirmed
    }
}
