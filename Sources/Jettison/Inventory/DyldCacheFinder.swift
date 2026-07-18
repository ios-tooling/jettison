import Foundation

/// Finds simulator dyld cache directories no runtime owns anymore: dirs for a
/// runtime build that's gone, and whole dirs keyed to an old macOS host build.
/// These are the only raw-removal territory in the simulator ecosystem.
struct DyldCacheFinder: Sendable {
    let probe = FileSystemProbe()

    func orphanedCacheDirectories() async -> [URL] {
        let root = XcodeLocations.systemDyldCacheRoot
        guard FileManager.default.fileExists(atPath: root.path) else { return [] }

        let hostBuild = await currentHostBuild()
        let installed = await installedRuntimeCacheNames()
        var orphans: [URL] = []

        for hostDir in probe.children(of: root, directoriesOnly: true) {
            if let hostBuild, hostDir.lastPathComponent != hostBuild {
                orphans.append(hostDir)
            } else {
                orphans.append(contentsOf: probe.children(of: hostDir, directoriesOnly: true)
                    .filter { !installed.contains($0.lastPathComponent) })
            }
        }
        return orphans
    }

    private func currentHostBuild() async -> String? {
        guard let output = try? await ProcessRunner.runChecked("/usr/bin/sw_vers", ["-buildVersion"]),
              let build = String(data: output.stdout, encoding: .utf8)?
                  .trimmingCharacters(in: .whitespacesAndNewlines),
              !build.isEmpty else { return nil }
        return build
    }

    /// Cache dirs are named "<runtime identifier>.<build>".
    private func installedRuntimeCacheNames() async -> Set<String> {
        guard let images = try? await SimctlClient().runtimeImages() else { return [] }
        return Set(images.values.compactMap { image in
            guard let identifier = image.runtimeIdentifier, let build = image.build else { return nil }
            return "\(identifier).\(build)"
        })
    }
}
