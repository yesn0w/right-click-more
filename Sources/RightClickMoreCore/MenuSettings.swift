import Foundation

public struct MenuPreferences: Codable, Equatable {
    public var newFileEnabled = true
    public var txtEnabled = true
    public var markdownEnabled = true
    public var jsonEnabled = true
    public var terminalEnabled = true
    public var copyFullPathEnabled = true

    public init() {}

    public func isEnabled(_ action: ActionKind) -> Bool {
        switch action {
        case .createTXT: return newFileEnabled && txtEnabled
        case .createMarkdown: return newFileEnabled && markdownEnabled
        case .createJSON: return newFileEnabled && jsonEnabled
        case .openTerminal: return terminalEnabled
        case .copyFullPath: return copyFullPathEnabled
        }
    }

    public func validate(_ action: ActionKind) throws {
        guard isEnabled(action) else {
            throw AppFailure(.featureDisabled, "此功能已关闭，请重新打开 Finder 菜单。")
        }
    }
}

public struct MenuConfiguration: Codable, Equatable {
    public static let currentSchemaVersion = 1
    public let schemaVersion: Int
    public let revision: Int
    public let preferences: MenuPreferences

    public init(revision: Int = 0, preferences: MenuPreferences = MenuPreferences()) {
        schemaVersion = Self.currentSchemaVersion
        self.revision = revision
        self.preferences = preferences
    }
}
