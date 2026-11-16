import Foundation
import CryptoKit

public enum CreationFileType: String, Codable, CaseIterable, Hashable, Sendable {
    case txt, markdown = "md", json, docx, xlsx, pptx
    public var fileExtension: String { rawValue }
    public var displayName: String {
        switch self {
        case .txt: return "文本文档"
        case .markdown: return "Markdown"
        case .json: return "JSON"
        case .docx: return "Word 文档"
        case .xlsx: return "Excel 工作簿"
        case .pptx: return "PowerPoint 演示文稿"
        }
    }
    public var menuTitle: String { "\(displayName) .\(rawValue)" }
    public var defaultFileName: String { "未命名.\(rawValue)" }
    public var isOffice: Bool { [.docx, .xlsx, .pptx].contains(self) }
}

public enum CreationMode: String, Codable, CaseIterable, Sendable { case blank, template }

public struct CreationSelection: Codable, Equatable, Sendable {
    public let mode: CreationMode
    public let fileType: CreationFileType
    public let templateRevision: Int
    public let templateFingerprint: String?
    public init(mode: CreationMode, fileType: CreationFileType, templateRevision: Int = 0, templateFingerprint: String? = nil) {
        self.mode = mode; self.fileType = fileType; self.templateRevision = templateRevision
        self.templateFingerprint = templateFingerprint
    }
}

public struct TemplateBinding: Codable, Equatable, Sendable {
    public let resourceID: UUID
    public var name: String
    public let sha256: String
    public init(resourceID: UUID, name: String, sha256: String) {
        self.resourceID = resourceID; self.name = name; self.sha256 = sha256
    }
}

public struct TemplateSlot: Codable, Equatable, Sendable {
    public let fileType: CreationFileType
    public var revision: Int
    public var binding: TemplateBinding?
    public var fingerprint: String {
        let identity = [fileType.rawValue, String(revision), binding?.resourceID.uuidString ?? "",
                        binding?.name ?? "", binding?.sha256 ?? ""].joined(separator: "\0")
        return SHA256.hash(data: Data(identity.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    public init(fileType: CreationFileType, revision: Int = 0, binding: TemplateBinding? = nil) {
        self.fileType = fileType; self.revision = revision; self.binding = binding
    }
}

public struct CreationPayload: Sendable {
    public let fileName: String
    public let data: Data
    public init(fileName: String, data: Data) { self.fileName = fileName; self.data = data }
}

public enum FolderName {
    public static let defaultName = "未命名文件夹"

    public static func validate(_ name: String) throws {
        let forbidden = CharacterSet.newlines.union(CharacterSet(charactersIn: "/:"))
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              name != ".", name != "..", name.rangeOfCharacter(from: forbidden) == nil,
              !name.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) else {
            throw AppFailure(.menuConfiguration, "请输入有效的文件夹名称，不能使用 /、冒号、换行或控制字符。")
        }
        guard name.utf8.count <= 255 else {
            throw AppFailure(.menuConfiguration, "文件夹名称过长，请缩短后保存。")
        }
    }
}

public enum TemplateName {
    public static func validate(_ name: String) throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              name != ".", name != "..", !name.contains("/"), !name.contains("\0"),
              !name.contains("\n"), !name.contains("\r") else {
            throw AppFailure(.templateInvalid, "名称不能为空，或包含路径分隔符、换行及无效字符。")
        }
    }
    public static func stem(_ name: String, type: CreationFileType) throws -> String {
        var value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffix = ".\(type.fileExtension)"
        if value.lowercased().hasSuffix(suffix) { value = String(value.dropLast(suffix.count)) }
        try validate(value)
        guard (value + suffix).utf8.count <= 255 else {
            throw AppFailure(.templateInvalid, "文件名过长，请缩短后保存。")
        }
        return value
    }
}

public enum DefaultFileContents {
    private static let office: [CreationFileType: Data] = {
        var result: [CreationFileType: Data] = [:]
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle(for: ResourceBundleToken.self)
        #endif
        for type in CreationFileType.allCases where type.isOffice {
            if let url = bundle.url(forResource: "Blank", withExtension: type.fileExtension, subdirectory: "BlankDocuments"),
               let data = try? Data(contentsOf: url), (try? OfficePackage.validate(data, type: type)) != nil {
                result[type] = data
            }
        }
        return result
    }()
    public static func data(for type: CreationFileType) throws -> Data {
        switch type {
        case .txt: return Data()
        case .markdown: return Data("# 标题\n".utf8)
        case .json: return Data("{}\n".utf8)
        default:
            guard let data = office[type] else {
                throw AppFailure(.templateInvalid, "内置空白文档资源不可用，请重新安装匹配版本的应用。")
            }
            return data
        }
    }
}

extension MenuEntry {
    public static func makeS2(configuration: MenuConfiguration) -> MenuEntry? {
        let preferences = configuration.preferences
        var creationItems: [MenuEntry] = []
        for mode in CreationMode.allCases {
            let types = CreationFileType.allCases.filter { preferences.isEnabled(mode: mode, type: $0) }
            guard !types.isEmpty else { continue }
            if !creationItems.isEmpty { creationItems.append(MenuEntry("", role: .separator)) }
            creationItems.append(MenuEntry(mode == .blank ? "创建空白文件" : "创建模板文件", role: .heading))
            creationItems += types.map { type in
                MenuEntry(type.menuTitle, action: .createFile,
                          creation: CreationSelection(mode: mode, fileType: type,
                                                      templateRevision: configuration.slot(for: type).revision,
                                                      templateFingerprint: configuration.slot(for: type).fingerprint))
            }
        }
        var children: [MenuEntry] = []
        if !creationItems.isEmpty { children.append(MenuEntry("创建文件", children: creationItems)) }
        if preferences.newFolderEnabled { children.append(MenuEntry("新建文件夹", action: .createFolder)) }
        if preferences.terminalEnabled { children.append(MenuEntry("在此打开终端", action: .openTerminal)) }
        if preferences.copyFullPathEnabled { children.append(MenuEntry("复制完整路径", action: .copyFullPath)) }
        return children.isEmpty ? nil : MenuEntry(Product.name, children: children)
    }
}

private final class ResourceBundleToken: NSObject {}
