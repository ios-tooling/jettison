import Foundation

/// The real deletion executor. Owning tools first; raw file operations only
/// for the steps whose targets have no tool.
public struct SystemExecutor: DeletionExecuting {
    struct ExecutionError: Error, LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    public init() {}

    public func execute(_ step: CleanPlan.Step, dryRun: Bool) async throws -> Int64 {
        switch step.method {
        case .simctlDeviceDelete(let udid):
            guard !dryRun else { return step.estimatedBytes }
            try await ProcessRunner.runChecked(SimctlClient.xcrun, ["simctl", "delete", udid])

        case .simctlRuntimeDelete(let identifier):
            var arguments = ["simctl", "runtime", "delete", identifier]
            if dryRun { arguments.append("--dry-run") }
            try await ProcessRunner.runChecked(SimctlClient.xcrun, arguments)

        case .simctlDeleteUnavailable:
            guard !dryRun else { return 0 }
            try await sweepUnavailableDevices()

        case .dyldCacheSweep:
            guard !dryRun else { return 0 }
            return await sweepOrphanedDyldCaches()

        case .truncateInPlace(let path):
            guard !dryRun else { return step.estimatedBytes }
            let freed = FileSystemProbe().fileSize(of: URL(fileURLWithPath: path))
            guard let handle = FileHandle(forWritingAtPath: path) else {
                throw ExecutionError(message: "Can't open \(path) for truncation")
            }
            try handle.truncate(atOffset: 0)
            try handle.close()
            await invalidateCache(for: path)
            return freed

        case .trash(let path):
            guard !dryRun else { return step.estimatedBytes }
            try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
            await invalidateCache(for: path)

        case .remove(let path):
            guard !dryRun else { return step.estimatedBytes }
            try FileManager.default.removeItem(atPath: path)
            await invalidateCache(for: path)

        case .removeIfUntouched(let path, let since):
            guard !dryRun else { return step.estimatedBytes }
            await invalidateCache(for: path)    // measure what's there now, not what the scan saw
            guard try await FileSystemProbe().staleTree(at: URL(fileURLWithPath: path), cutoff: since) != nil else {
                throw ExecutionError(message: "Changed since the scan, so it wasn't removed")
            }
            try FileManager.default.removeItem(atPath: path)
            await invalidateCache(for: path)
        }
        return step.estimatedBytes
    }

    /// Runtime deletion propagates to device availability asynchronously, so a
    /// sweep fired immediately after `runtime delete` finds nothing stranded.
    /// Wait (bounded) for CoreSimulatorService to notice before sweeping.
    private func sweepUnavailableDevices() async throws {
        let client = SimctlClient()
        for attempt in 0..<5 {
            let devices = (try? await client.devices())?.values.flatMap { $0 } ?? []
            if devices.contains(where: { $0.isAvailable == false }) { break }
            if attempt < 4 { try? await Task.sleep(for: .seconds(2)) }
        }
        try await ProcessRunner.runChecked(SimctlClient.xcrun, ["simctl", "delete", "unavailable"])
    }

    private func sweepOrphanedDyldCaches() async -> Int64 {
        let probe = FileSystemProbe()
        var freed: Int64 = 0
        for orphan in await DyldCacheFinder().orphanedCacheDirectories() {
            let size = await probe.allocatedSize(of: orphan)
            do {
                try FileManager.default.removeItem(at: orphan)
                freed += size
            } catch {
                continue    // root-owned leftovers stay; the sweep is best-effort
            }
        }
        return freed
    }

    private func invalidateCache(for path: String) async {
        await FileSystemProbe.cache.invalidate(pathPrefix: path)
    }
}
