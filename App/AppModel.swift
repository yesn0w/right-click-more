import AppKit
import Combine
import FinderSync
import RightClickMoreCore
import UniformTypeIdentifiers

enum SettingsSection: String, CaseIterable, Identifiable {
    case statusAndPermissions, newFile, newFolder, terminal, copyPath
    var id: Self { self }
    var title: String {
        switch self {
        case .statusAndPermissions: return "状态与授权"
        case .newFile: return "创建文件"
        case .newFolder: return "新建文件夹"
        case .terminal: return "打开终端"
        case .copyPath: return "复制路径"
        }
    }
    var symbol: String {
        switch self {
        case .statusAndPermissions: return "checkmark.shield"
        case .newFile: return "doc.badge.plus"
        case .newFolder: return "folder.badge.plus"
        case .terminal: return "terminal"
        case .copyPath: return "link"
        }
    }
}

@MainActor final class AppModel: ObservableObject {
    private let languageDefaults: UserDefaults
    @Published var language: InterfaceLanguage {
        didSet { language.save(in: languageDefaults) }
    }

    @Published var permissionFeedback: String?
    @Published private(set) var configurationError: String?
    @Published private(set) var historyFeedback: String?
    @Published private(set) var historyReadError: String?
    @Published var extensionEnabled = false
    @Published var connectionMessage = "尚未确认扩展通信"
    @Published private(set) var recent: [RecentOperation] = []
    private var unsavedResults: [UUID: ActionResult] = [:]
    @Published var sharedReady = false
    @Published var selectedSection: SettingsSection = .statusAndPermissions
    @Published private(set) var menuConfiguration: MenuConfiguration?
    @Published private(set) var menuSettingsError: String?
    @Published private(set) var connectionCheckedAt: Date?

    @Published private(set) var templateMessage: String?
    @Published private(set) var busyTemplateTypes = Set<CreationFileType>()
    @Published private(set) var templateProblems: [CreationFileType: String] = [:]
    var revealCreatedItem: (URL) -> Bool = FinderPresenter.select
    var templateViewOpener: (URL, @escaping (Error?) -> Void) -> Void = { url, completion in
        guard NSWorkspace.shared.urlForApplication(toOpen: url) != nil else {
            completion(AppFailure(.templateView, "未找到此格式的默认程序，请先设置默认打开程序。")); return
        }
        let options = NSWorkspace.OpenConfiguration()
        options.addsToRecentItems = false
        NSWorkspace.shared.open(url, configuration: options) { _, error in completion(error) }
    }
    @Published private(set) var installedTerminals = Set<TerminalApplication>()
    var terminalAdapter = TerminalAdapter()
    func refreshTerminals() { installedTerminals = TerminalAdapter.installedApplications() }
    func setDefaultTerminal(_ application: TerminalApplication) {
        guard installedTerminals.contains(application), let shared else { return }
        do {
            var preferences = try shared.menuConfiguration().preferences
            preferences.defaultTerminal = application
            menuConfiguration = try shared.saveMenuPreferences(preferences)
            menuSettingsError = nil
        } catch { menuSettingsError = "默认终端未保存，请重试。" }
    }
    private var templates: TemplateStore?
    private var templateViews: TemplateViewStore?

    var showWindow: (() -> Void)?
    private var shared: SharedStore?
    private var diagnostics: Diagnostics?
    private var monitors: [DirectoryMonitor] = []
    private var processing = Set<UUID>()
    private var queuedURLs: [URL] = []
    private var draining = false
    private var menuReadFailed = false

    init(store suppliedStore: SharedStore? = nil, languageDefaults: UserDefaults = InterfaceLanguage.sharedDefaults) {
        self.languageDefaults = languageDefaults
        language = InterfaceLanguage.preference(in: languageDefaults)
        refreshTerminals()
        do {
            let store = try suppliedStore ?? SharedStore.applicationGroup()
            shared = store
            do { try store.prepareMenuConfiguration() }
            catch { menuSettingsError = "菜单配置无法恢复，请检查备份或显式恢复设置。" }
            templates = try TemplateStore(shared: store)
            templateViews = try TemplateViewStore(root: store.root.appendingPathComponent("template-views", isDirectory: true))
            try? templates?.prune()
            try? templateViews?.prune()
            try store.prepareStartupDiskScope()
            diagnostics = try Diagnostics(directory: store.root.appendingPathComponent("diagnostics"))
            try store.recoverInterruptedRequests()
            try store.pruneOldRecords()
            try diagnostics?.prune()
            for directory in [store.root, store.results, store.notices] {
                monitors.append(try DirectoryMonitor(url: directory) { [weak self] in self?.refresh() })
            }
            sharedReady = true
            refresh()
        } catch {
            configurationError = friendly(error).message
        }
    }

    func refresh() {
        extensionEnabled = FIFinderSyncController.isExtensionEnabled
        guard let shared else { return }
        do {
            menuConfiguration = try shared.menuConfiguration()
            if menuReadFailed { menuSettingsError = nil }
            menuReadFailed = false
        } catch {
            menuConfiguration = nil
            menuReadFailed = true
            menuSettingsError = "菜单配置无法读取，请恢复全部菜单默认设置。"
        }
        do {
            let configuration = try shared.configuration()
            _ = try configuration.startupDiskRoot()
            if sharedReady { configurationError = nil }
            if let connection = shared.connection() {
                let versionMatches = connection.configurationRevision == configuration.revision
                let menuMatches = menuConfiguration.map { connection.menuRevision == $0.revision } ?? false
                connectionCheckedAt = connection.checkedAt
                connectionMessage = versionMatches && menuMatches ? "已收到扩展连接记录（不代表持续在线）" : "等待扩展读取最新配置"
            } else {
                connectionCheckedAt = nil
                connectionMessage = "尚未确认扩展通信"
            }
        } catch { configurationError = friendly(error).message }
        do {
            recent = try shared.recentOperations(unsaved: Array(unsavedResults.values))
            historyReadError = nil
        } catch { historyReadError = friendly(error).message }
    }

    func setMenuPreference(_ keyPath: WritableKeyPath<MenuPreferences, Bool>, to enabled: Bool) {
        guard let shared, let current = menuConfiguration else { return }
        var next = current.preferences
        next[keyPath: keyPath] = enabled
        do {
            menuConfiguration = try shared.saveMenuPreferences(next)
            menuSettingsError = nil
        } catch {
            // Keep the last committed values published; SwiftUI bindings therefore roll back.
            menuSettingsError = "设置未保存，请重试。"
        }
    }

    func setDefaultFolderName(_ name: String) -> Bool {
        guard let shared else { return false }
        do {
            var preferences = try shared.menuConfiguration().preferences
            preferences.defaultFolderName = name
            menuConfiguration = try shared.saveMenuPreferences(preferences)
            menuSettingsError = nil
            return true
        } catch {
            menuSettingsError = (error as? AppFailure)?.message ?? "文件夹名称未保存，请重试。"
            return false
        }
    }

    func restoreDefaultMenuSettings() {
        guard let shared else { return }
        do {
            menuConfiguration = try shared.saveMenuPreferences(MenuPreferences(), restoringDefaults: true)
            menuSettingsError = nil
            menuReadFailed = false
        } catch { menuSettingsError = "设置未保存，请重试。" }
    }

    func setCreationType(_ type: CreationFileType, mode: CreationMode, enabled: Bool) {
        guard let shared else { return }
        do {
            var preferences = try shared.menuConfiguration().preferences
            preferences.setEnabled(enabled, mode: mode, type: type)
            menuConfiguration = try shared.saveMenuPreferences(preferences)
            menuSettingsError = nil
        } catch { menuSettingsError = "类型选择未保存，请重试。" }
    }

    func templateStatus(_ type: CreationFileType) -> String {
        guard let binding = menuConfiguration?.slot(for: type).binding else { return language.text("未上传模板，将使用默认空白内容") }
        if let problem = templateProblems[type] { return language.message(problem) }
        if templates?.hasResource(binding, type: type) != true { return language.text("模板资源缺失，请重新上传或移除") }
        return language.format("已上传 · %@", "\(binding.name).\(type.fileExtension)")
    }

    func uploadTemplate(_ type: CreationFileType) {
        guard !busyTemplateTypes.contains(type), let configuration = menuConfiguration else { return }
        let panel = NSOpenPanel()
        panel.title = language.format("上传%@模板", language.text(type.displayName))
        panel.message = language.text("每种类型只保留一个模板，最多 20 MiB。上传成功会替换原模板及名称。")
        panel.prompt = language.text("上传模板")
        panel.allowedContentTypes = [UTType(filenameExtension: type.fileExtension) ?? .data]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if url.deletingPathExtension().lastPathComponent.hasPrefix("."), !confirmHiddenName() { return }
        let accessing = url.startAccessingSecurityScopedResource()
        busyTemplateTypes.insert(type)
        let expected = configuration.slot(for: type).revision
        Task {
            defer {
                if accessing { url.stopAccessingSecurityScopedResource() }
                busyTemplateTypes.remove(type)
            }
            do {
                let prepared = try await Task.detached { try TemplateStore.prepareUpload(url, type: type) }.value
                try commitTemplateUpload(prepared, type: type, expectedRevision: expected)
            } catch { templateMessage = friendly(error).message }
        }
    }

    func commitTemplateUpload(_ prepared: PreparedTemplate, type: CreationFileType, expectedRevision: Int) throws {
        guard let templates else { throw AppFailure(.templateInvalid, "模板库尚不可用。") }
        menuConfiguration = try templates.install(prepared, type: type, expectedRevision: expectedRevision)
        templateProblems[type] = nil
        templateMessage = "模板已上传；类型选择保持不变。"
    }

    func removeTemplate(_ type: CreationFileType) {
        guard let templates, !busyTemplateTypes.contains(type) else { return }
        do {
            menuConfiguration = try templates.remove(type)
            templateProblems[type] = nil
            templateMessage = "模板已移除；此类型将使用默认空白内容。"
        } catch { templateMessage = friendly(error).message }
    }

    @discardableResult func renameTemplate(_ type: CreationFileType, to name: String, confirmsHidden: Bool = true) -> Bool {
        guard let templates, !busyTemplateTypes.contains(type) else { return false }
        if name.hasPrefix("."), confirmsHidden, !confirmHiddenName() { return false }
        do {
            menuConfiguration = try templates.rename(type, to: name)
            templateMessage = "模板名称已保存。"
            return true
        } catch { templateMessage = friendly(error).message; return false }
    }

    private func confirmHiddenName() -> Bool {
        let alert = NSAlert()
        alert.messageText = language.text("使用隐藏文件名？")
        alert.informativeText = language.text("以点开头的文件在 Finder 中默认可能不显示。")
        alert.addButton(withTitle: language.text("继续"))
        alert.addButton(withTitle: language.text("取消"))
        return alert.runModal() == .alertFirstButtonReturn
    }

    func viewTemplate(_ type: CreationFileType) {
        guard let configuration = menuConfiguration, configuration.slot(for: type).binding != nil,
              let templates, let templateViews, !busyTemplateTypes.contains(type) else { return }
        busyTemplateTypes.insert(type)
        let selection = CreationSelection(mode: .template, fileType: type,
                                          templateRevision: configuration.slot(for: type).revision)
        Task {
            defer { busyTemplateTypes.remove(type) }
            do {
                let url = try await Task.detached {
                    try templateViews.make(templates.payload(for: selection, configuration: configuration))
                }.value
                templateViewOpener(url) { [weak self] error in
                    Task { @MainActor in
                        if let error {
                            self?.templateMessage = (error as? AppFailure)?.message
                                ?? "默认程序未能打开只读查看副本：\(error.localizedDescription)"
                        } else {
                            self?.templateMessage = "已使用默认程序打开只读查看副本；另存不会更新模板。"
                        }
                    }
                }
            } catch {
                let failure = friendly(error)
                templateMessage = failure.message
                if failure.code == .templateInvalid { templateProblems[type] = failure.message }
            }
        }
    }

    func openFullDiskAccessSettings() {
        permissionFeedback = nil
        Task {
            do { try await PermissionCoordinator.openFullDiskAccessSettings() }
            catch { permissionFeedback = "请手动打开“系统设置 → 隐私与安全性 → 完全磁盘访问权限”。" }
        }
    }

    func showApplicationInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    func showExtensionSettings() {
        FIFinderSyncController.showExtensionManagementInterface()
    }

    func handle(_ url: URL) {
        queuedURLs.append(url)
        guard !draining else { return }
        draining = true
        Task {
            defer { draining = false }
            while !queuedURLs.isEmpty { await process(queuedURLs.removeFirst()) }
        }
    }

    private func process(_ url: URL) async {
        guard let id = WakeURL.parse(url), let shared, sharedReady else {
            historyFeedback = "无法处理此操作入口。请从 Finder 的 Right Click More 菜单重试。"
            showWindow?()
            return
        }
        guard !processing.contains(id) else { return }
        let start = Date()
        var request: ActionRequest?
        var terminalDirectory: URL?
        do {
            if let previous = try shared.result(id) {
                guard previous.hiddenFromHistory != true else { return }
                refresh()
                if previous.status != .succeeded || previous.revealStatus == .failed || previous.revealStatus == .pending {
                    showWindow?()
                }
                return
            }
            if unsavedResults[id] != nil { return }
            let incoming = try shared.request(id)
            historyFeedback = nil
            request = incoming
            let configuration = try shared.configuration()
            try incoming.validate(expectedID: id, configuration: configuration)
            guard try shared.claim(incoming) else {
                return
            }
            processing.insert(id)
            defer { processing.remove(id) }
            let menu = try shared.menuConfiguration()
            try menu.validate(incoming)
            var creationPayload: CreationPayload?
            if incoming.action == .createFile, let selection = incoming.creation, let templates {
                creationPayload = try await Task.detached { try templates.payload(for: selection, configuration: menu) }.value
            }
            let result: ActionResult
            let current = try shared.configuration()
            try incoming.validate(expectedID: id, configuration: current)
            let root = try current.startupDiskRoot()
            // Check the selection itself before a file or package is reduced to its parent.
            let selected = try ContextResolver.selectedTarget(incoming.context)
            try ScopePolicy.validateActionTarget(selected, action: .copyFullPath)
            let target = try ContextResolver.resolve(incoming.context, action: incoming.action, root: root)
            try ScopePolicy.validateActionTarget(target, action: incoming.action)
            let currentMenu = try shared.menuConfiguration()
            try currentMenu.validate(incoming)
            switch incoming.action {
            case .openTerminal, .openTerminalApplication:
                let selection = incoming.terminal ?? TerminalSelection(application: .terminal, mode: .window)
                terminalDirectory = target
                try shared.recordTerminalDirectory(target, selection: selection, for: id)
                try await terminalAdapter.open(selection, at: target) {
                    try incoming.validate(expectedID: id, configuration: shared.configuration())
                    try shared.menuConfiguration().validate(incoming)
                }
                result = ActionResult(id: id, action: incoming.action, status: .succeeded,
                                      message: "\(selection.application.displayName) 打开请求已提交。", terminal: selection)
            case .createTXT, .createMarkdown, .createJSON:
                result = try FileCreationWorkflow.run(incoming.action.fileType!, in: target, root: root,
                    requestID: id, recording: shared, reveal: revealCreatedItem)
            case .createFolder:
                result = try FileCreationWorkflow.createFolder(named: currentMenu.preferences.defaultFolderName,
                    in: target, root: root, requestID: id, recording: shared, reveal: revealCreatedItem)
            case .createFile:
                guard let payload = creationPayload else { throw AppFailure(.invalidRequest, "缺少创建文件参数。") }
                result = try FileCreationWorkflow.run(payload, in: target, root: root, requestID: id,
                    recording: shared, reveal: revealCreatedItem)
            case .copyFullPath:
                NSPasteboard.general.clearContents()
                guard NSPasteboard.general.setString(target.path, forType: .string) else {
                    throw AppFailure(.io, "无法写入剪贴板，请稍后重试。")
                }
                result = ActionResult(id: id, action: incoming.action, status: .succeeded, message: "完整路径已复制。")
            }
            if result.outputURL == nil {
                do { try shared.finish(result) }
                catch {
                    unsavedResults[id] = ActionResult(id: id, action: incoming.action, status: .unconfirmed,
                        message: "操作已提交，但回执未保存。请核实结果。", terminal: result.terminal,
                        terminalDirectory: terminalDirectory)
                    refresh()
                    showWindow?()
                    return
                }
            }
            try? diagnostics?.record(result: result, startedAt: start)
            refresh()
            if result.revealStatus == .failed || result.revealStatus == .pending { showWindow?() }
        } catch let failure as CreationReceiptFailure {
            if let request {
                unsavedResults[id] = ActionResult(id: id, action: request.action, status: .succeeded,
                    outputURL: failure.outputURL, message: request.action == .createFolder ? "文件夹已创建，但回执未保存。" : "文件已创建，但回执未保存。请检查输出文件。", revealStatus: .pending)
            }
            refresh()
            showWindow?()
        } catch {
            let failure = friendly(error)
            if let request {
                let status: OperationStatus = failure.code == .interrupted ? .unconfirmed : .failed
                let result = ActionResult(id: id, action: request.action, status: status,
                                          failure: failure, message: failure.message,
                                          terminal: request.terminal, terminalDirectory: terminalDirectory)
                do { try shared.finish(result) }
                catch { unsavedResults[id] = result }
                try? diagnostics?.record(result: result, startedAt: start)
            } else { historyFeedback = failure.message }
            refresh()
            if failure.code == .templateInvalid, let type = request?.creation?.fileType {
                templateProblems[type] = failure.message
            }
            showWindow?()
        }
    }

    func copyRecoveryDirectory(_ directory: URL) {
        withRecoveryAccess(to: directory) { _ in
            try ScopePolicy.validateActionTarget(directory, action: .openTerminal)
            NSPasteboard.general.clearContents()
            guard NSPasteboard.general.setString(directory.path, forType: .string) else {
                throw AppFailure(.io, "无法复制目录路径。")
            }
            historyFeedback = "目录路径已复制。"
        }
    }

    func reveal(_ url: URL) {
        withRecoveryAccess(to: url) { _ in
            guard FinderPresenter.select(url) else {
                throw AppFailure(.io, "未能定位文件，请尝试打开所在目录。")
            }
            historyFeedback = "定位请求已完成。"
        }
    }

    func openContainingDirectory(of url: URL) {
        withRecoveryAccess(to: url) { root in
            let directory = url.deletingLastPathComponent()
            try ScopePolicy.validateActionTarget(directory, action: .openTerminal)
            guard ContextResolver.contains(directory, in: root) else {
                throw AppFailure(.outsideScope, "所在目录不在当前操作范围内。")
            }
            FinderPresenter.openDirectory(directory) { [weak self] error in
                self?.historyFeedback = error == nil ? "已请求打开所在目录。" : "未能打开所在目录，请检查目录是否仍存在。"
            }
        }
    }

    func openRecoveryDirectory(_ directory: URL) {
        withRecoveryAccess(to: directory) { _ in
            try ScopePolicy.validateActionTarget(directory, action: .openTerminal)
            FinderPresenter.openDirectory(directory) { [weak self] error in
                self?.historyFeedback = error == nil ? "已请求打开待检查目录，请确认上次操作的实际结果。" : "未能打开待检查目录。"
            }
        }
    }

    private func withRecoveryAccess(to url: URL, _ body: (URL) throws -> Void) {
        guard let shared, sharedReady else { return }
        do {
            let root = try shared.configuration().startupDiskRoot()
            try ScopePolicy.validateActionTarget(url, action: .copyFullPath)
            try body(root)
        } catch { historyFeedback = friendly(error).message }
    }

    func clearConfirmedRecords() {
        guard let shared else { return }
        defer { refresh() }
        do {
            try shared.redactConfirmedResults()
            for result in unsavedResults.values where !result.needsVerification {
                // Save the hidden receipt before dropping the in-memory replay guard.
                let receipt = ActionResult(id: result.id, action: result.action, status: result.status,
                                           message: "", completedAt: result.completedAt, hiddenFromHistory: true)
                try shared.finish(receipt)
                unsavedResults.removeValue(forKey: result.id)
            }
            try diagnostics?.clearConfirmed(in: shared)
            historyFeedback = "已清理已确认的操作记录。"
        } catch { historyFeedback = friendly(error).message }
    }

    private func friendly(_ error: Error) -> AppFailure {
        if let failure = error as? AppFailure { return failure }
        if let failure = PermissionCoordinator.fileAccessFailure(error as NSError) { return failure }
        return AppFailure(.io, "本地操作失败。请检查目录、磁盘空间及本机签名配置后重试。")
    }
}
