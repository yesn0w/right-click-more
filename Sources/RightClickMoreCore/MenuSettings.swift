import Foundation

public struct MenuPreferences: Codable, Equatable {
    public var newFolderEnabled = true
    public var defaultFolderName = FolderName.defaultName
    public var newFileEnabled = true
    public var txtEnabled = true
    public var markdownEnabled = true
    public var jsonEnabled = true
    public var terminalEnabled = true
    public var copyFullPathEnabled = true
    public var officeBlankTypes: Set<CreationFileType> = []
    public var templateTypes: Set<CreationFileType> = []
    public var defaultTerminal: TerminalApplication = .terminal

    public init() {}
    private enum CodingKeys: String, CodingKey {
        case newFileEnabled, txtEnabled, markdownEnabled, jsonEnabled, terminalEnabled, copyFullPathEnabled
        case newFolderEnabled, defaultFolderName
        case officeBlankTypes, templateTypes
        case defaultTerminal
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        newFolderEnabled = try c.decodeIfPresent(Bool.self, forKey: .newFolderEnabled) ?? true
        defaultFolderName = try c.decodeIfPresent(String.self, forKey: .defaultFolderName) ?? FolderName.defaultName
        try FolderName.validate(defaultFolderName)
        newFileEnabled = try c.decode(Bool.self, forKey: .newFileEnabled)
        txtEnabled = try c.decode(Bool.self, forKey: .txtEnabled)
        markdownEnabled = try c.decode(Bool.self, forKey: .markdownEnabled)
        jsonEnabled = try c.decode(Bool.self, forKey: .jsonEnabled)
        terminalEnabled = try c.decode(Bool.self, forKey: .terminalEnabled)
        copyFullPathEnabled = try c.decode(Bool.self, forKey: .copyFullPathEnabled)
        officeBlankTypes = try c.decodeIfPresent(Set<CreationFileType>.self, forKey: .officeBlankTypes) ?? []
        templateTypes = try c.decodeIfPresent(Set<CreationFileType>.self, forKey: .templateTypes) ?? []
        defaultTerminal = try c.decodeIfPresent(TerminalApplication.self, forKey: .defaultTerminal) ?? .terminal
        guard officeBlankTypes.allSatisfy(\.isOffice) else {
            throw AppFailure(.menuConfiguration, "空白文件类型配置无效。")
        }
    }
    public func isEnabled(_ action: ActionKind) -> Bool {
        switch action {
        case .createFolder: return newFolderEnabled
        case .createTXT: return newFileEnabled && txtEnabled
        case .createMarkdown: return newFileEnabled && markdownEnabled
        case .createJSON: return newFileEnabled && jsonEnabled
        case .openTerminal: return terminalEnabled
        case .openTerminalApplication: return false // A new terminal action requires a validated selection.
        case .copyFullPath: return copyFullPathEnabled
        case .createFile: return false // Generic creation always requires a validated selection.
        }
    }
    public func isEnabled(mode: CreationMode, type: CreationFileType) -> Bool {
        guard newFileEnabled else { return false }
        if mode == .template { return templateTypes.contains(type) }
        switch type {
        case .txt: return txtEnabled
        case .markdown: return markdownEnabled
        case .json: return jsonEnabled
        default: return officeBlankTypes.contains(type)
        }
    }
    public mutating func setEnabled(_ enabled: Bool, mode: CreationMode, type: CreationFileType) {
        if mode == .template {
            if enabled { templateTypes.insert(type) } else { templateTypes.remove(type) }
        } else {
            switch type {
            case .txt: txtEnabled = enabled
            case .markdown: markdownEnabled = enabled
            case .json: jsonEnabled = enabled
            default:
                if enabled { officeBlankTypes.insert(type) } else { officeBlankTypes.remove(type) }
            }
        }
    }
    public func validate(_ action: ActionKind) throws {
        guard isEnabled(action) else { throw AppFailure(.featureDisabled, "此功能已关闭，请重新打开 Finder 菜单。") }
    }
}

public struct MenuConfiguration: Codable, Equatable {
    public static let currentSchemaVersion = 4
    public let schemaVersion: Int
    public let revision: Int
    public let preferences: MenuPreferences
    public let templates: [TemplateSlot]

    public init(revision: Int = 0, preferences: MenuPreferences = MenuPreferences(), templates: [TemplateSlot]? = nil) {
        schemaVersion = Self.currentSchemaVersion
        self.revision = revision; self.preferences = preferences
        self.templates = templates ?? CreationFileType.allCases.map { TemplateSlot(fileType: $0) }
    }
    private enum CodingKeys: String, CodingKey { case schemaVersion, revision, preferences, templates }
    private enum RequiredPreferenceKeys: String, CodingKey { case officeBlankTypes, templateTypes, defaultTerminal, newFolderEnabled, defaultFolderName }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
        revision = try c.decode(Int.self, forKey: .revision)
        preferences = try c.decode(MenuPreferences.self, forKey: .preferences)
        if schemaVersion >= 2 {
            let fields = try c.nestedContainer(keyedBy: RequiredPreferenceKeys.self, forKey: .preferences)
            guard fields.contains(.officeBlankTypes), fields.contains(.templateTypes) else {
                throw AppFailure(.menuConfiguration, "新版本菜单配置缺少类型选择。")
            }
            if schemaVersion >= 3 {
                // A null/invalid value in a new snapshot is corruption, never a reset to Terminal.
                _ = try fields.decode(TerminalApplication.self, forKey: .defaultTerminal)
            }
            if schemaVersion >= 4 {
                _ = try fields.decode(Bool.self, forKey: .newFolderEnabled)
                _ = try fields.decode(String.self, forKey: .defaultFolderName)
            }
        }
        if schemaVersion == 1 {
            templates = CreationFileType.allCases.map { TemplateSlot(fileType: $0) }
        } else {
            templates = try c.decode([TemplateSlot].self, forKey: .templates)
        }
        guard (1...Self.currentSchemaVersion).contains(schemaVersion), revision >= 0,
              templates.count == CreationFileType.allCases.count,
              Set(templates.map(\.fileType)).count == templates.count else {
            throw AppFailure(.menuConfiguration, "菜单配置版本或模板记录无效。")
        }
        for slot in templates {
            guard slot.revision >= 0 else { throw AppFailure(.menuConfiguration, "模板修订无效。") }
            if let binding = slot.binding {
                try TemplateName.validate(binding.name)
                guard binding.sha256.count == 64, binding.sha256.allSatisfy({ $0.isHexDigit }) else {
                    throw AppFailure(.menuConfiguration, "模板校验记录无效。")
                }
            }
        }
    }
    public func slot(for type: CreationFileType) -> TemplateSlot {
        templates.first { $0.fileType == type } ?? TemplateSlot(fileType: type)
    }
    public func validate(_ request: ActionRequest) throws {
        if request.action == .openTerminalApplication {
            guard preferences.terminalEnabled else { throw AppFailure(.featureDisabled, "打开终端已关闭，请重新打开菜单。") }
            guard request.creation == nil, let selection = request.terminal else {
                throw AppFailure(.invalidRequest, "缺少终端选择或操作参数不匹配。")
            }
            try selection.validate(preferences: preferences)
            return
        }
        guard request.terminal == nil else { throw AppFailure(.invalidRequest, "操作参数不匹配。") }
        if request.action != .createFile {
            guard request.creation == nil else { throw AppFailure(.invalidRequest, "操作参数不匹配。") }
            try preferences.validate(request.action)
            return
        }
        guard preferences.newFileEnabled else { throw AppFailure(.featureDisabled, "创建文件已关闭，请重新打开 Finder 菜单。") }
        guard let selection = request.creation else { throw AppFailure(.invalidRequest, "缺少创建文件类型。") }
        guard preferences.isEnabled(mode: selection.mode, type: selection.fileType) else {
            throw AppFailure(.featureDisabled, "此文件类型已关闭，请重新打开 Finder 菜单。")
        }
        if selection.mode == .template {
            let slot = slot(for: selection.fileType)
            guard selection.templateRevision == slot.revision, selection.templateFingerprint == slot.fingerprint else {
                throw AppFailure(.templateChanged, "模板已更新，请重新打开右键菜单。")
            }
        }
    }
}
