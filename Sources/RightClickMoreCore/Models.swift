import Foundation

public enum Product {
    public static let name = "Right Click More"
    public static let version = "0.1.1"
    public static let bundleID = "com.yesn0w.rightclickmore"
    public static let extensionID = "com.yesn0w.rightclickmore.finder"
    public static let groupID = "K6927C9BS8.com.yesn0w.rightclickmore"
    public static let protocolVersion = 1
    public static let requestLifetime: TimeInterval = 300
}

public enum ActionKind: String, Codable, CaseIterable {
    case createMarkdown, copyFullPath, openTerminal
}

public enum MenuKind: String, Codable {
    case container, items
}

public struct FinderContextSnapshot: Codable, Equatable {
    public let kind: MenuKind
    public let targetedURL: URL?
    public let selectedURLs: [URL]
    public let capturedAt: Date

    public init(kind: MenuKind, targetedURL: URL?, selectedURLs: [URL], capturedAt: Date = Date()) {
        self.kind = kind
        self.targetedURL = targetedURL
        self.selectedURLs = selectedURLs
        self.capturedAt = capturedAt
    }
}

public struct DirectoryGrant: Codable, Equatable {
    public let id: UUID
    public let rootURL: URL
    public init(id: UUID = UUID(), rootURL: URL) {
        self.id = id
        self.rootURL = rootURL.standardizedFileURL
    }
}

public struct ScopeConfiguration: Codable, Equatable {
    public let schemaVersion: Int
    public let revision: Int
    public let grant: DirectoryGrant?
    public init(revision: Int, grant: DirectoryGrant?) {
        schemaVersion = Product.protocolVersion
        self.revision = revision
        self.grant = grant
    }
}

public struct ActionRequest: Codable {
    public let schemaVersion: Int
    public let id: UUID
    public let action: ActionKind
    public let context: FinderContextSnapshot
    public let grantID: UUID
    public let configurationRevision: Int
    public let createdAt: Date

    public init(id: UUID = UUID(), action: ActionKind, context: FinderContextSnapshot,
                grant: DirectoryGrant, configurationRevision: Int, createdAt: Date = Date()) {
        schemaVersion = Product.protocolVersion
        self.id = id
        self.action = action
        self.context = context
        grantID = grant.id
        self.configurationRevision = configurationRevision
        self.createdAt = createdAt
    }

    public func validate(expectedID: UUID, configuration: ScopeConfiguration, now: Date = Date()) throws {
        guard schemaVersion == Product.protocolVersion, id == expectedID,
              context.selectedURLs.count <= 1024 else {
            throw AppFailure(.invalidRequest, "请求格式无效，请重新从 Finder 操作。")
        }
        guard now.timeIntervalSince(createdAt) <= Product.requestLifetime,
              createdAt.timeIntervalSince(now) <= 60,
              now.timeIntervalSince(context.capturedAt) <= Product.requestLifetime else {
            throw AppFailure(.expiredRequest, "此菜单请求已过期，请重新打开右键菜单。")
        }
        guard configuration.schemaVersion == Product.protocolVersion,
              configuration.grant?.id == grantID,
              configuration.revision == configurationRevision else {
            throw AppFailure(.permission, "目录授权已改变，请重新打开菜单或重新选择目录。")
        }
    }
}

public enum OperationStatus: String, Codable {
    case pending, executing, succeeded, failed, unconfirmed
}

public enum FailureCode: String, Codable {
    case invalidRequest, expiredRequest, permission, outsideScope, unsupportedContext
    case missingTarget, io, interrupted, launchFailed, automationDenied, terminalFailed
}

public struct AppFailure: Error, LocalizedError, Codable {
    public let code: FailureCode
    public let message: String
    public init(_ code: FailureCode, _ message: String) { self.code = code; self.message = message }
    public var errorDescription: String? { message }
}

public struct ActionResult: Codable, Identifiable {
    public let id: UUID
    public let action: ActionKind
    public let status: OperationStatus
    public let outputURL: URL?
    public let failure: AppFailure?
    public let message: String
    public let completedAt: Date

    public init(id: UUID, action: ActionKind, status: OperationStatus, outputURL: URL? = nil,
                failure: AppFailure? = nil, message: String, completedAt: Date = Date()) {
        self.id = id; self.action = action; self.status = status; self.outputURL = outputURL
        self.failure = failure; self.message = message; self.completedAt = completedAt
    }
}

public struct ExecutionClaim: Codable {
    public let id: UUID
    public let action: ActionKind
    public let startedAt: Date
    public var proposedOutputURL: URL?
}

public struct ExtensionConnection: Codable {
    public let instanceID: UUID
    public let checkedAt: Date
    public let configurationRevision: Int
    public init(instanceID: UUID, configurationRevision: Int) {
        self.instanceID = instanceID; self.configurationRevision = configurationRevision
        checkedAt = Date()
    }
}

public enum WakeURL {
    public static func make(_ id: UUID) -> URL {
        URL(string: "rightclickmore://execute/\(id.uuidString)")!
    }

    public static func parse(_ url: URL) -> UUID? {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme == "rightclickmore", parts.host == "execute",
              parts.user == nil, parts.password == nil, parts.port == nil,
              parts.query == nil, parts.fragment == nil else { return nil }
        let path = parts.path
        guard path.hasPrefix("/"), path.dropFirst().count == 36 else { return nil }
        return UUID(uuidString: String(path.dropFirst()))
    }
}

public struct MenuEntry: Equatable {
    public let title: String
    public let action: ActionKind?
    public let children: [MenuEntry]
    public init(_ title: String, action: ActionKind? = nil, children: [MenuEntry] = []) {
        self.title = title; self.action = action; self.children = children
    }

    public static let s0 = MenuEntry(Product.name, children: [
        MenuEntry("新建文件", children: [MenuEntry("Markdown .md", action: .createMarkdown)]),
        MenuEntry("在此打开终端", action: .openTerminal),
        MenuEntry("复制完整路径", action: .copyFullPath)
    ])
}
