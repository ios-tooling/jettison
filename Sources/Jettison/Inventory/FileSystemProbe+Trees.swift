import Foundation

/// A whole tree's allocated size and the date of the newest thing inside it.
struct TreeMeasure: Sendable, Equatable {
    let size: Int64
    let newest: Date
}

extension FileSystemProbe {
    private static let unsearchedNames: Set<String> = [".git", "node_modules"]

    /// Directories called one of `names` anywhere under `root`, hidden ones
    /// included. Doesn't follow symlinks or look inside a match, .git,
    /// node_modules or a file package.
    func directories(named names: Set<String>, under root: URL) throws -> [URL] {
        var matches: [URL] = []
        var pending = [root]
        while let directory = pending.popLast() {
            try Task.checkCancellation()
            for name in subdirectoryNames(of: directory) where !Self.unsearchedNames.contains(name) {
                let child = directory.appending(path: name, directoryHint: .isDirectory)
                if names.contains(name) {
                    matches.append(child)
                } else if !name.contains(".") || !isPackage(child) {
                    pending.append(child)
                }
            }
        }
        return matches
    }

    /// Measures a tree in one walk, giving up with nil as soon as something
    /// newer than `cutoff` turns up. Completed measurements are cached for an hour.
    func staleTree(at url: URL, cutoff: Date) async throws -> TreeMeasure? {
        if let cached = await Self.cache.tree(for: url.path) {
            return cached.newest < cutoff ? cached : nil
        }
        guard let tree = try walkTree(url, cutoff: cutoff) else { return nil }
        await Self.cache.store(tree.size, newest: tree.newest, for: url.path)
        return tree
    }

    private func walkTree(_ url: URL, cutoff: Date) throws -> TreeMeasure? {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey, .contentModificationDateKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: Array(keys)) else { return nil }
        var size: Int64 = 0
        var newest: Date?
        for case let child as URL in enumerator {
            try Task.checkCancellation()
            guard let values = try? child.resourceValues(forKeys: keys) else { continue }
            if let modified = values.contentModificationDate {
                guard modified < cutoff else { return nil }
                newest = max(newest ?? modified, modified)
            }
            if values.isRegularFile == true { size += Int64(values.totalFileAllocatedSize ?? 0) }
        }
        return newest.map { TreeMeasure(size: size, newest: $0) }
    }

    private func isPackage(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isPackageKey]))?.isPackage == true
    }

    /// Straight readdir: FileManager makes a URL for every file, which is
    /// several times slower over a folder of projects.
    private func subdirectoryNames(of url: URL) -> [String] {
        guard let stream = opendir(url.path) else { return [] }
        defer { closedir(stream) }
        var names: [String] = []
        while let entry = readdir(stream) {
            guard entry.pointee.d_type == DT_DIR else { continue }
            let name = withUnsafeBytes(of: &entry.pointee.d_name) {
                String(decoding: $0.prefix(Int(entry.pointee.d_namlen)), as: UTF8.self)
            }
            if name != ".", name != ".." { names.append(name) }
        }
        return names
    }
}
