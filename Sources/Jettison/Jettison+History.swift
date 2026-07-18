import Foundation

extension Jettison {
    public var lifetimeFreedBytes: Int64 {
        history.reduce(0) { $0 + $1.freedBytes }
    }

    func appendHistory(_ report: CleanReport) {
        history.append(report)
        guard let directory = historyDirectory else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let name = "clean-\(Int(report.startedAt.timeIntervalSince1970)).json"
            try encoder.encode(report).write(to: directory.appendingPathComponent(name))
            pruneHistoryFiles(in: directory)
        } catch {
            // History is best-effort; a failed write never fails the clean.
        }
    }

    func loadHistory() {
        guard let directory = historyDirectory,
              let files = try? FileManager.default.contentsOfDirectory(at: directory,
                                                                       includingPropertiesForKeys: nil)
        else {
            history = []
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        history = files.filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(CleanReport.self, from: Data(contentsOf: $0)) }
            .sorted { $0.startedAt < $1.startedAt }
        pruneHistory()
    }

    private func pruneHistory() {
        let cutoff = now().addingTimeInterval(-365 * 86_400)
        history.removeAll { $0.startedAt < cutoff }
    }

    private func pruneHistoryFiles(in directory: URL) {
        pruneHistory()
        let cutoff = now().addingTimeInterval(-365 * 86_400)
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory,
                                                                       includingPropertiesForKeys: [.creationDateKey])
        else { return }
        for file in files where file.pathExtension == "json" {
            let created = (try? file.resourceValues(forKeys: [.creationDateKey]))?.creationDate
            if let created, created < cutoff {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }
}
