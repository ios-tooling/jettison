import Foundation
@testable import Jettison

/// A throwaway folder of projects on the real disk, removed with the instance.
final class TemporaryProjects: Sendable {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("jettison-tests-\(UUID().uuidString)")

    init() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: root) }

    func url(_ path: String) -> URL { root.appendingPathComponent(path) }

    /// A build folder holding one file in a subfolder. The folder's own date is
    /// set apart from the age of what's in it.
    func addBuild(_ path: String, daysOld: Int, folderDaysOld: Int? = nil) throws {
        let folder = url(path), objects = folder.appendingPathComponent("objects")
        let file = objects.appendingPathComponent("main.o")
        try FileManager.default.createDirectory(at: objects, withIntermediateDirectories: true)
        try Data(count: 10_000).write(to: file)
        for item in [file, objects] { try age(item, days: daysOld) }
        try age(folder, days: folderDaysOld ?? daysOld)
    }

    func addRepo(_ path: String, ignoring patterns: String = "") async throws {
        try FileManager.default.createDirectory(at: url(path), withIntermediateDirectories: true)
        try await git(path, "init", "-q")
        // Keep the machine's own global ignores out of the result.
        try await git(path, "config", "core.excludesFile", "/dev/null")
        try Data(patterns.utf8).write(to: url(path).appendingPathComponent(".gitignore"))
    }

    func git(_ path: String, _ arguments: String...) async throws {
        try await ProcessRunner.runChecked(GitClient.git, ["-C", url(path).path] + arguments)
    }

    func scan() async throws -> [DiscoveredEntry] {
        let root = root
        return try await DiskInventory(projectRoots: { [root] })
            .projectBuildEntries(settings: Settings(), progress: { _ in })
    }

    func age(_ url: URL, days: Int) throws {
        let date = Date(timeIntervalSinceNow: -Double(days) * 86_400)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
    }
}
