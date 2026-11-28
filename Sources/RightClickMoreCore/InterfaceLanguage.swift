import Foundation

public enum InterfaceLanguage: String, CaseIterable {
    case system, english = "en", simplifiedChinese = "zh-Hans"

    public static let sharedDefaults = UserDefaults(suiteName: Product.groupID) ?? .standard
    private static let preferenceKey = "interfaceLanguage"

    public static func preference(in defaults: UserDefaults = sharedDefaults) -> Self {
        defaults.string(forKey: preferenceKey).flatMap(Self.init(rawValue:)) ?? .system
    }

    public func save(in defaults: UserDefaults) {
        defaults.set(rawValue, forKey: Self.preferenceKey)
    }

    public func resolved(preferredLanguages: [String] = Locale.preferredLanguages) -> Self {
        guard self == .system else { return self }
        for tag in preferredLanguages {
            switch Locale(identifier: tag).language.languageCode?.identifier {
            case "zh": return .simplifiedChinese
            case "en": return .english
            default: continue
            }
        }
        return .english
    }

    public var locale: Locale {
        Locale(identifier: resolved().rawValue)
    }

    public func text(_ key: String) -> String {
        guard resolved() == .english else { return key }
        return Self.englishBundle?.localizedString(forKey: key, value: key, table: nil) ?? key
    }

    public func format(_ key: String, _ values: String...) -> String {
        String(format: text(key), locale: locale, arguments: values)
    }

    public func message(_ stored: String) -> String {
        guard resolved() == .english else { return stored }
        // C4: Older receipts contain rendered Chinese text. Preserve variable system error details.
        for (prefix, translated) in Self.messagePrefixes where stored.hasPrefix(prefix) {
            let detail = String(stored.dropFirst(prefix.count))
            return translated + detail
        }
        return Self.renderedMessages[stored] ?? text(stored)
    }

    public func menuTitle(_ entry: MenuEntry) -> String {
        if let type = entry.creation?.fileType {
            return text(type.displayName) + " ." + type.fileExtension
        }
        if let mode = entry.terminal?.mode {
            return text(mode.menuTitle) + (entry.isEnabled ? "" : text("（默认终端不可用，请到设置选择）"))
        }
        return text(entry.title)
    }

    private static let englishBundle: Bundle? = {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle(for: LanguageBundleToken.self)
        #endif
        return bundle.url(forResource: "en", withExtension: "lproj").flatMap(Bundle.init(url:))
    }()

    private static let renderedMessages: [String: String] = {
        var messages = [String: String]()
        func add(_ pattern: String, _ value: String) {
            messages[simplifiedChinese.format(pattern, value)] = english.format(pattern, value)
        }
        for app in TerminalApplication.allCases {
            for pattern in ["默认终端 %@ 不可用，请在“打开终端”设置中重新选择。",
                            "%@ 目录服务未确认完成。请检查终端与系统服务设置，勿重复点击；可复制目录路径。",
                            "%@ 打开结果未确认，请检查终端，勿重复点击。", "%@ 打开请求已提交。"] {
                add(pattern, app.displayName)
            }
        }
        for type in CreationFileType.allCases { add("请选择 .%@ 格式的模板。", type.fileExtension) }
        return messages
    }()

    private static let messagePrefixes: [(String, String)] = {
        let preview = "默认程序未能打开只读查看副本：%@"
        let terminal = "%@ 未能打开目标目录。%@"
        return [(simplifiedChinese.format(preview, ""), english.format(preview, ""))] +
            TerminalApplication.allCases.map {
                (simplifiedChinese.format(terminal, $0.displayName, ""), english.format(terminal, $0.displayName, ""))
            }
    }()
}

private final class LanguageBundleToken: NSObject {}
