import Foundation

/// Filesystem measurements with a TTL cache, so background estimates don't
/// re-walk directory trees the interactive scan just measured.
struct FileSystemProbe: Sendable {
    static let cache = SizeCache()

    func children(of url: URL, directoriesOnly: Bool = false) -> [URL] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .contentModificationDateKey]
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return [] }
        guard directoriesOnly else { return entries }
        return entries.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
    }

    func modificationDate(of url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    func fileSize(of url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey])
        return Int64(values?.totalFileAllocatedSize ?? values?.fileSize ?? 0)
    }

    func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    /// Allocated size of a file or directory tree, cached for an hour.
    func allocatedSize(of url: URL) async -> Int64 {
        guard isDirectory(url) else { return fileSize(of: url) }
        if let cached = await Self.cache.size(for: url.path) { return cached }
        let size = walkSize(url)
        await Self.cache.store(size, for: url.path)
        return size
    }

    private func walkSize(_ url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: Array(keys),
            options: [.skipsPackageDescendants]) else { return 0 }
        var total: Int64 = 0
        for case let child as URL in enumerator {
            guard let values = try? child.resourceValues(forKeys: keys),
                  values.isRegularFile == true else { continue }
            total += Int64(values.totalFileAllocatedSize ?? 0)
        }
        return total
    }
}

actor SizeCache {
    private struct Entry { let size: Int64; let newest: Date?; let measuredAt: Date }
    private var entries: [String: Entry] = [:]
    private let ttl: TimeInterval = 3600

    func size(for path: String) -> Int64? { entry(for: path)?.size }

    func tree(for path: String) -> TreeMeasure? {
        guard let entry = entry(for: path), let newest = entry.newest else { return nil }
        return TreeMeasure(size: entry.size, newest: newest)
    }

    func store(_ size: Int64, newest: Date? = nil, for path: String) {
        entries[path] = Entry(size: size, newest: newest, measuredAt: Date())
    }

    func invalidate(pathPrefix: String) {
        entries = entries.filter { !$0.key.hasPrefix(pathPrefix) }
    }

    private func entry(for path: String) -> Entry? {
        guard let entry = entries[path], Date().timeIntervalSince(entry.measuredAt) < ttl else { return nil }
        return entry
    }
}
