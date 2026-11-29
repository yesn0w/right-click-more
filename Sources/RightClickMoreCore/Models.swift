import Foundation

public enum Product {
    public static let name = "Right Click More"
    public static let version = "0.4.0"
    public static let bundleID = "com.yesn0w.rightclickmore"
    public static let extensionID = "com.yesn0w.rightclickmore.finder"
    public static let groupID = "K6927C9BS8.com.yesn0w.rightclickmore"
    public static let protocolVersion = 2
    public static let requestLifetime: TimeInterval = 300
}

public enum ActionKind: String, Codable, CaseIterable {
    case createMarkdown, copyFullPath, openTerminal
    case createTXT, createJSON, createFile, createFolder
    case openTerminalApplication

    public var fileType: BuiltinFileType? {
        switch self {
        case .createTXT: return .txt
        case .createMarkdown: return .markdown
        case .createJSON: return .json
        case .copyFullPath, .openTerminal, .createFile, .createFolder, .openTerminalApplication: return nil
        }
    }
}

public enum BuiltinFileType: String, Codable, CaseIterable {
    case txt, markdown, json

    public var displayName: String {
        switch self {
        case .txt: return "文本文档"
        case .markdown: return "Markdown"
        case .json: return "JSON"
        }
    }

    public var fileExtension: String { self == .markdown ? "md" : rawValue }
    public var menuTitle: String { "\(displayName) .\(fileExtension)" }
    public var defaultFileName: String { "未命名.\(fileExtension)" }
    public var content: Data {
        switch self {
        case .txt: return Data()
        case .markdown: return Data("# 标题\n".utf8)
        case .json: return Data("{}\n".utf8)
        }
    }
    public var contentDescription: String {
        switch self {
        case .txt: return "空白文件"
        case .markdown: return "初始内容：# 标题"
        case .json: return "初始内容：{}"
        }
    }
    public var action: ActionKind {
        switch self {
        case .txt: return .createTXT
        case .markdown: return .createMarkdown
        case .json: return .createJSON
        }
    }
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
    public func startupDiskRoot() throws -> URL {
        guard schemaVersion == Product.protocolVersion, grant?.rootURL == ScopePolicy.startupDisk else {
            throw AppFailure(.invalidRequest, "启动磁盘范围尚未就绪，请打开主应用后重试。")
        }
        return ScopePolicy.startupDisk
    }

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
    public let creation: CreationSelection?
    public let terminal: TerminalSelection?

    public init(id: UUID = UUID(), action: ActionKind, context: FinderContextSnapshot,
                grant: DirectoryGrant, configurationRevision: Int, createdAt: Date = Date(),
                creation: CreationSelection? = nil, terminal: TerminalSelection? = nil) {
        schemaVersion = Product.protocolVersion
        self.id = id
        self.action = action
        self.context = context
        grantID = grant.id
        self.configurationRevision = configurationRevision
        self.createdAt = createdAt
        self.creation = creation
        self.terminal = terminal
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
            throw AppFailure(.permission, "Finder 操作范围已更新，请重新打开右键菜单。")
        }
    }
}

public enum OperationStatus: String, Codable {
    case pending, executing, succeeded, failed, unconfirmed
}

public enum FailureCode: String, Codable {
    case diskPrivacy
    case invalidRequest, expiredRequest, permission, outsideScope, unsupportedContext
    case missingTarget, io, interrupted, launchFailed, automationDenied, terminalFailed
    case featureDisabled, menuConfiguration, templateInvalid, templateChanged, templateView
    case terminalChanged
}

public struct AppFailure: Error, LocalizedError, Codable {
    public let code: FailureCode
    public let message: String
    public init(_ code: FailureCode, _ message: String) { self.code = code; self.message = message }
    public var errorDescription: String? { message }
}

public enum RevealStatus: String, Codable { case pending, selected, failed }

public struct ActionResult: Codable, Identifiable {
    public let id: UUID
    public let action: ActionKind
    public let status: OperationStatus
    public let outputURL: URL?
    public let failure: AppFailure?
    public let message: String
    public let completedAt: Date
    public let revealStatus: RevealStatus?
    public let terminal: TerminalSelection?
    public let terminalDirectory: URL?
    public let hiddenFromHistory: Bool?

    public var needsVerification: Bool {
        status == .unconfirmed || status == .executing || status == .pending || revealStatus == .pending
    }

    public init(id: UUID, action: ActionKind, status: OperationStatus, outputURL: URL? = nil,
                failure: AppFailure? = nil, message: String, completedAt: Date = Date(),
                revealStatus: RevealStatus? = nil, terminal: TerminalSelection? = nil,
                terminalDirectory: URL? = nil, hiddenFromHistory: Bool? = nil) {
        self.id = id; self.action = action; self.status = status; self.outputURL = outputURL
        self.failure = failure; self.message = message; self.completedAt = completedAt
        self.revealStatus = revealStatus; self.terminal = terminal
        self.terminalDirectory = terminalDirectory; self.hiddenFromHistory = hiddenFromHistory
    }
}

public struct ExecutionClaim: Codable {
    public let id: UUID
    public let action: ActionKind
    public let startedAt: Date
    public var proposedOutputURL: URL?
    public var terminal: TerminalSelection?
    public var terminalDirectory: URL?
}

public struct ExtensionConnection: Codable {
    public let instanceID: UUID
    public let checkedAt: Date
    public let configurationRevision: Int
    public let menuRevision: Int?
    public init(instanceID: UUID, configurationRevision: Int, menuRevision: Int? = nil) {
        self.instanceID = instanceID; self.configurationRevision = configurationRevision
        self.menuRevision = menuRevision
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
    public enum Role: Equatable { case normal, heading, separator }
    public let children: [MenuEntry]
    public let role: Role
    public let creation: CreationSelection?
    public let terminal: TerminalSelection?
    public let isEnabled: Bool
    public init(_ title: String, action: ActionKind? = nil, children: [MenuEntry] = [],
                role: Role = .normal, creation: CreationSelection? = nil,
                terminal: TerminalSelection? = nil, isEnabled: Bool = true) {
        self.title = title; self.action = action; self.children = children
        self.role = role; self.creation = creation
        self.terminal = terminal; self.isEnabled = isEnabled
    }

    public static let s0 = MenuEntry(Product.name, children: [
        MenuEntry("新建文件", children: [MenuEntry("Markdown .md", action: .createMarkdown)]),
        MenuEntry("在此打开终端", action: .openTerminal),
        MenuEntry("复制完整路径", action: .copyFullPath)
    ])

    public static func makeS1(preferences: MenuPreferences) -> MenuEntry? {
        var children: [MenuEntry] = []
        let types = BuiltinFileType.allCases.filter { preferences.isEnabled($0.action) }
        if !types.isEmpty {
            children.append(MenuEntry("新建文件", children: types.map { MenuEntry($0.menuTitle, action: $0.action) }))
        }
        if preferences.terminalEnabled { children.append(MenuEntry("在此打开终端", action: .openTerminal)) }
        if preferences.copyFullPathEnabled { children.append(MenuEntry("复制完整路径", action: .copyFullPath)) }
        return children.isEmpty ? nil : MenuEntry(Product.name, children: children)
    }
}
