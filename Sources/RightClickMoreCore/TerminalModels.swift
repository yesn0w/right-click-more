import Foundation

public enum TerminalApplication: String, Codable, CaseIterable, Identifiable {
    case terminal, iTerm2, warp
    public var id: Self { self }
    public var displayName: String {
        switch self { case .terminal: return "Terminal"; case .iTerm2: return "iTerm2"; case .warp: return "Warp" }
    }
    public var bundleIdentifier: String {
        switch self {
        case .terminal: return "com.apple.Terminal"
        case .iTerm2: return "com.googlecode.iterm2"
        case .warp: return "dev.warp.Warp-Stable"
        }
    }
    public func serviceName(for mode: TerminalOpenMode) -> String? {
        switch self {
        case .terminal: return mode == .window ? "New Terminal at Folder" : "New Terminal Tab at Folder"
        case .iTerm2: return mode == .window ? "New iTerm2 Window Here" : "New iTerm2 Tab Here"
        case .warp: return nil
        }
    }
}

public enum TerminalOpenMode: String, Codable, CaseIterable {
    case window, tab
    public var menuTitle: String { self == .tab ? "打开终端于新标签页" : "打开终端于新窗口" }
}

public struct TerminalSelection: Codable, Equatable {
    public let application: TerminalApplication
    public let mode: TerminalOpenMode
    public init(application: TerminalApplication, mode: TerminalOpenMode) {
        self.application = application; self.mode = mode
    }
    public func validate(preferences: MenuPreferences) throws {
        guard preferences.terminalEnabled else { throw AppFailure(.featureDisabled, "打开终端已关闭，请重新打开菜单。") }
        guard application == preferences.defaultTerminal else {
            throw AppFailure(.terminalChanged, "默认终端已改变，请重新打开 Finder 菜单。")
        }
    }
    public func warpURL(directory: URL) throws -> URL {
        guard application == .warp, directory.isFileURL else { throw AppFailure(.invalidRequest, "终端目录参数无效。") }
        var components = URLComponents()
        components.scheme = "warp"; components.host = "action"
        components.path = mode == .window ? "/new_window" : "/new_tab"
        // Encode every delimiter in the query value, including '+', '&', '#' and literal '%'.
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        guard let path = directory.path.addingPercentEncoding(withAllowedCharacters: allowed) else {
            throw AppFailure(.invalidRequest, "无法编码终端目录。")
        }
        components.percentEncodedQuery = "path=" + path
        guard let url = components.url else { throw AppFailure(.invalidRequest, "无法构造终端入口。") }
        return url
    }
}

extension MenuEntry {
    public static func makeS3(configuration: MenuConfiguration, installedTerminals: Set<TerminalApplication>,
                              allowsTerminal: Bool = true) -> MenuEntry? {
        var children = makeS2(configuration: configuration)?.children.filter { $0.action != .openTerminal } ?? []
        if configuration.preferences.terminalEnabled, allowsTerminal {
            let app = configuration.preferences.defaultTerminal
            let available = installedTerminals.contains(app)
            let actions = [TerminalOpenMode.tab, .window].map { mode in
                MenuEntry(available ? mode.menuTitle : mode.menuTitle + "（默认终端不可用，请到设置选择）",
                          action: .openTerminalApplication, terminal: .init(application: app, mode: mode), isEnabled: available)
            }
            let index = children.firstIndex { $0.action == .copyFullPath } ?? children.endIndex
            children.insert(contentsOf: actions, at: index)
        }
        return children.isEmpty ? nil : MenuEntry(Product.name, children: children)
    }
}
