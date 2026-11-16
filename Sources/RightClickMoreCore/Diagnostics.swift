import Foundation

public struct DiagnosticEntry: Codable {
    public let id: UUID
    public let action: ActionKind
    public let status: OperationStatus
    public let elapsedMilliseconds: Double
    public let failureCode: FailureCode?
    public let version: String
    public let recordedAt: Date
}

public final class Diagnostics {
    private let directory: URL
    public init(directory: URL) throws {
        self.directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    public func record(result: ActionResult, startedAt: Date) throws {
        let entry = DiagnosticEntry(id: result.id, action: result.action, status: result.status,
                    elapsedMilliseconds: Date().timeIntervalSince(startedAt) * 1000,
                    failureCode: result.failure?.code, version: Product.version, recordedAt: Date())
        try AtomicFile.save(entry, at: directory.appendingPathComponent(result.id.uuidString + ".json"))
        try prune()
    }

    public func prune(now: Date = Date()) throws {
        let threshold = now.addingTimeInterval(-7 * 24 * 3600)
        for url in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            where url.pathExtension == "json" {
            if let entry = try? AtomicFile.decode(DiagnosticEntry.self, at: url), entry.recordedAt < threshold {
                try FileManager.default.removeItem(at: url)
            }
        }
    }

    public func clearConfirmed(in store: SharedStore) throws {
        for url in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            guard let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent),
                  try store.result(id)?.hiddenFromHistory == true else { continue }
            try FileManager.default.removeItem(at: url)
        }
    }
}
