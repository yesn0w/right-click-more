import Foundation
import Darwin

public struct TransportNotice: Codable {
    public let id: UUID
    public let failure: AppFailure
    public let recordedAt: Date
    public init(id: UUID, failure: AppFailure) {
        self.id = id; self.failure = failure; recordedAt = Date()
    }
}

public final class SharedStore: CreationRecording {
    public let root: URL
    public let requests: URL
    public let claims: URL
    public let results: URL
    public let notices: URL

    public static func applicationGroup() throws -> SharedStore {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Product.groupID) else {
            throw AppFailure(.permission, "无法取得共享连接，请检查本机构建的签名与扩展状态。")
        }
        return try SharedStore(root: container.appendingPathComponent("S0", isDirectory: true))
    }

    public init(root: URL) throws {
        self.root = root
        requests = root.appendingPathComponent("requests", isDirectory: true)
        claims = root.appendingPathComponent("claims", isDirectory: true)
        results = root.appendingPathComponent("results", isDirectory: true)
        notices = root.appendingPathComponent("notices", isDirectory: true)
        for directory in [root, requests, claims, results, notices] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        // A returned group-container URL alone is not evidence of access.
        let probe = root.appendingPathComponent(".probe-\(UUID().uuidString)")
        let data = Data(UUID().uuidString.utf8)
        try AtomicFile.write(data, at: probe, replacing: false)
        defer { try? FileManager.default.removeItem(at: probe) }
        guard try Data(contentsOf: probe) == data else {
            throw AppFailure(.io, "共享连接读写验证失败。")
        }
    }

    public func configuration() throws -> ScopeConfiguration {
        let url = root.appendingPathComponent("scope.json")
        guard FileManager.default.fileExists(atPath: url.path) else {
            return ScopeConfiguration(revision: 0, grant: nil)
        }
        let config = try AtomicFile.decode(ScopeConfiguration.self, at: url)
        guard config.schemaVersion == Product.protocolVersion else {
            throw AppFailure(.invalidRequest, "配置版本不兼容，请使用匹配的应用与扩展。")
        }
        return config
    }

    public func saveConfiguration(_ configuration: ScopeConfiguration) throws {
        try AtomicFile.save(configuration, at: root.appendingPathComponent("scope.json"))
    }

    public func menuConfiguration() throws -> MenuConfiguration {
        let url = root.appendingPathComponent("menu.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return MenuConfiguration() }
        do { return try AtomicFile.decode(MenuConfiguration.self, at: url) }
        catch { throw AppFailure(.menuConfiguration, "菜单配置无法读取或版本不兼容，请在主应用恢复设置。") }
    }

    /// Main app only. Readers never migrate or repair configuration.
    public func prepareMenuConfiguration() throws {
        let file = root.appendingPathComponent("menu.json")
        do { _ = try menuConfiguration() }
        catch {
            let backup = root.appendingPathComponent("menu.previous.json")
            _ = try AtomicFile.decode(MenuConfiguration.self, at: backup)
            if FileManager.default.fileExists(atPath: file.path) {
                try AtomicFile.write(Data(contentsOf: file), at: root.appendingPathComponent("menu-corrupt-\(UUID().uuidString).json"), replacing: false)
            }
            try AtomicFile.write(Data(contentsOf: backup), at: file)
        }
        let current = try menuConfiguration()
        if current.schemaVersion < MenuConfiguration.currentSchemaVersion {
            let backup = root.appendingPathComponent("menu-v\(current.schemaVersion).backup.json")
            if !FileManager.default.fileExists(atPath: backup.path) {
                try AtomicFile.write(Data(contentsOf: file), at: backup, replacing: false)
            }
            _ = try saveMenuSnapshot(preferences: current.preferences, templates: current.templates)
        }
    }

    @discardableResult public func saveMenuPreferences(_ preferences: MenuPreferences,
                                                       restoringDefaults: Bool = false) throws -> MenuConfiguration {
        let previous = restoringDefaults
            ? ((try? menuConfiguration())
                ?? (try? AtomicFile.decode(MenuConfiguration.self, at: root.appendingPathComponent("menu.previous.json")))
                ?? MenuConfiguration())
            : try menuConfiguration()
        if !restoringDefaults, previous.preferences == preferences { return previous }
        return try saveMenuSnapshot(preferences: preferences, templates: previous.templates,
                                    restoringDefaults: restoringDefaults)
    }

    /// Single main-app writer; resource preparation may run elsewhere, publication must be serialized.
    @discardableResult public func saveMenuSnapshot(preferences: MenuPreferences, templates: [TemplateSlot],
                                                    restoringDefaults: Bool = false) throws -> MenuConfiguration {
        let previous = restoringDefaults
            ? ((try? menuConfiguration())
                ?? (try? AtomicFile.decode(MenuConfiguration.self, at: root.appendingPathComponent("menu.previous.json")))
                ?? MenuConfiguration())
            : try menuConfiguration()
        guard previous.revision < Int.max || restoringDefaults else {
            throw AppFailure(.menuConfiguration, "菜单配置版本已达上限，请恢复配置后重试。")
        }
        let next = MenuConfiguration(revision: previous.revision == Int.max ? 1 : previous.revision + 1,
                                     preferences: preferences, templates: templates)
        let file = root.appendingPathComponent("menu.json")
        if FileManager.default.fileExists(atPath: file.path) {
            let bytes = try Data(contentsOf: file)
            if (try? menuConfiguration()) != nil {
                try AtomicFile.write(bytes, at: root.appendingPathComponent("menu.previous.json"))
            } else {
                try AtomicFile.write(bytes, at: root.appendingPathComponent("menu-corrupt-\(UUID().uuidString).json"), replacing: false)
            }
        }
        try AtomicFile.save(next, at: file)
        return next
    }

    public func enqueue(_ request: ActionRequest) throws {
        try AtomicFile.save(request, at: item(request.id, in: requests), replacing: false)
    }

    public func request(_ id: UUID) throws -> ActionRequest {
        try AtomicFile.decode(ActionRequest.self, at: item(id, in: requests))
    }

    public func result(_ id: UUID) throws -> ActionResult? {
        let url = item(id, in: results)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try AtomicFile.decode(ActionResult.self, at: url)
    }

    public func claim(_ request: ActionRequest) throws -> Bool {
        guard try result(request.id) == nil else { return false }
        let claim = ExecutionClaim(id: request.id, action: request.action, startedAt: Date(), proposedOutputURL: nil)
        do {
            try AtomicFile.save(claim, at: item(request.id, in: claims), replacing: false)
            return true
        } catch let error as NSError where error.domain == NSPOSIXErrorDomain && error.code == Int(EEXIST) {
            return false
        }
    }

    public func recordProposedOutput(_ output: URL, for id: UUID) throws {
        let url = item(id, in: claims)
        var claim = try AtomicFile.decode(ExecutionClaim.self, at: url)
        claim.proposedOutputURL = output
        try AtomicFile.save(claim, at: url)
    }

    public func finish(_ result: ActionResult) throws {
        try AtomicFile.save(result, at: item(result.id, in: results))
        // Keep the result as the deduplication receipt; request payloads are no longer needed.
        try? FileManager.default.removeItem(at: item(result.id, in: requests))
        try? FileManager.default.removeItem(at: item(result.id, in: claims))
        try? FileManager.default.removeItem(at: item(result.id, in: notices))
    }

    public func recoverInterruptedRequests() throws {
        for file in try jsonFiles(in: claims) {
            let claim = try AtomicFile.decode(ExecutionClaim.self, at: file)
            if try result(claim.id) != nil {
                try? FileManager.default.removeItem(at: file)
                continue
            }
            let failure = AppFailure(.interrupted, "上次操作中断，结果未确认。请检查目标目录或终端，不要直接重做。")
            let result = ActionResult(id: claim.id, action: claim.action, status: .unconfirmed,
                                      outputURL: claim.proposedOutputURL?.deletingLastPathComponent(),
                                      failure: failure, message: failure.message)
            try finish(result)
        }
    }

    public func recentResults(limit: Int = 20) throws -> [ActionResult] {
        try jsonFiles(in: results)
            .compactMap { try? AtomicFile.decode(ActionResult.self, at: $0) }
            .sorted { $0.completedAt > $1.completedAt }.prefix(limit).map { $0 }
    }

    public func saveNotice(_ notice: TransportNotice) throws {
        try AtomicFile.save(notice, at: item(notice.id, in: notices))
    }

    public func recentNotice() throws -> TransportNotice? {
        try jsonFiles(in: notices)
            .compactMap { try? AtomicFile.decode(TransportNotice.self, at: $0) }
            .sorted { $0.recordedAt > $1.recordedAt }.first
    }

    public func recordConnection(_ connection: ExtensionConnection) throws {
        try AtomicFile.save(connection, at: root.appendingPathComponent("extension.json"))
    }

    public func connection() -> ExtensionConnection? {
        try? AtomicFile.decode(ExtensionConnection.self, at: root.appendingPathComponent("extension.json"))
    }

    public func redactConfirmedResults() throws {
        for value in try recentResults(limit: Int.max) where value.status != .unconfirmed {
            let redacted = ActionResult(id: value.id, action: value.action, status: value.status,
                                        failure: value.failure, message: value.message, completedAt: value.completedAt,
                                        revealStatus: value.revealStatus)
            try AtomicFile.save(redacted, at: item(value.id, in: results))
        }
    }

    public func pruneOldRecords(now: Date = Date()) throws {
        let threshold = now.addingTimeInterval(-7 * 24 * 3600)
        for directory in [results, notices, requests] {
            for file in try jsonFiles(in: directory) {
                // Recovery evidence must remain until the user resolves an uncertain operation.
                if directory == results,
                   let value = try? AtomicFile.decode(ActionResult.self, at: file),
                   value.status == .unconfirmed { continue }
                let modified = try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                if let modified, modified < threshold {
                    try FileManager.default.removeItem(at: file)
                }
            }
        }
    }

    private func item(_ id: UUID, in directory: URL) -> URL {
        directory.appendingPathComponent(id.uuidString).appendingPathExtension("json")
    }

    private func jsonFiles(in directory: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" && UUID(uuidString: $0.deletingPathExtension().lastPathComponent) != nil }
    }
}
