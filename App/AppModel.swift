import AppKit
import Combine
import FinderSync
import RightClickMoreCore
import UniformTypeIdentifiers

enum SettingsSection: String, CaseIterable, Identifiable {
    case statusAndPermissions, newFile, terminal, copyPath
    var id: Self { self }
    var title: String {
        switch self {
        case .statusAndPermissions: return "状态与授权"
        case .newFile: return "创建文件"
        case .terminal: return "打开终端"
        case .copyPath: return "复制路径"
        }
    }
    var symbol: String {
        switch self {
        case .statusAndPermissions: return "checkmark.shield"
        case .newFile: return "doc.badge.plus"
        case .terminal: return "terminal"
        case .copyPath: return "link"
        }
    }
}

@MainActor final class AppModel: ObservableObject {
    @Published var directory: URL?
    @Published var message = "请授权内置磁盘根目录 /，授权后即可在普通本地目录使用。"
    @Published var extensionEnabled = false
    @Published var connectionMessage = "尚未确认扩展通信"
    @Published var recent: [ActionResult] = []
    @Published var sharedReady = false
    @Published var recoveryDirectory: URL?
    @Published var selectedSection: SettingsSection = .statusAndPermissions
    @Published private(set) var menuConfiguration: MenuConfiguration?
    @Published private(set) var menuSettingsError: String?
    @Published private(set) var connectionCheckedAt: Date?
    @Published private(set) var unrecordedOutput: URL?

    @Published private(set) var templateMessage: String?
    @Published private(set) var busyTemplateTypes = Set<CreationFileType>()
    @Published private(set) var templateProblems: [CreationFileType: String] = [:]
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
    private var permissions: PermissionCoordinator?
    private var diagnostics: Diagnostics?
    private var monitors: [DirectoryMonitor] = []
    private var processing = Set<UUID>()
    private var queuedURLs: [URL] = []
    private var draining = false
    private var menuReadFailed = false

    init(store suppliedStore: SharedStore? = nil) {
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
            // Verification stores must never read or modify the user's private bookmark file.
            permissions = try PermissionCoordinator(shared: store,
                bookmarkFile: suppliedStore == nil ? nil : store.root.appendingPathComponent("verification-grant.json"))
            diagnostics = try Diagnostics(directory: store.root.appendingPathComponent("diagnostics"))
            try store.recoverInterruptedRequests()
            try store.pruneOldRecords()
            try diagnostics?.prune()
            for directory in [store.root, store.results, store.notices] {
                monitors.append(try DirectoryMonitor(url: directory) { [weak self] in self?.refresh() })
            }
            sharedReady = true
            refresh()
            if let directory {
                message = directory.path == "/" ? "已恢复根目录授权记录，实际操作时将再次验证。" : "已恢复原目录授权记录。点击“授权根目录 /…”可扩大到整个内置磁盘。"
            }
        } catch {
            message = friendly(error).message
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
            directory = configuration.grant?.rootURL
            recent = try shared.recentResults()
            if let connection = shared.connection() {
                let versionMatches = connection.configurationRevision == configuration.revision
                let menuMatches = menuConfiguration.map { connection.menuRevision == $0.revision } ?? false
                connectionCheckedAt = connection.checkedAt
                connectionMessage = versionMatches && menuMatches ? "已收到扩展连接记录（不代表持续在线）" : "等待扩展读取最新配置"
            } else {
                connectionCheckedAt = nil
                connectionMessage = "尚未确认扩展通信"
            }
            if let notice = try shared.recentNotice(),
               notice.recordedAt > (recent.first?.completedAt ?? .distantPast) {
                message = notice.failure.message
            }
        } catch { message = friendly(error).message }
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
        guard let binding = menuConfiguration?.slot(for: type).binding else { return "未上传模板，将使用默认空白内容" }
        if let problem = templateProblems[type] { return problem }
        if templates?.hasResource(binding, type: type) != true { return "模板资源缺失，请重新上传或移除" }
        return "已上传 · \(binding.name).\(type.fileExtension)"
    }

    func uploadTemplate(_ type: CreationFileType) {
        guard !busyTemplateTypes.contains(type), let configuration = menuConfiguration else { return }
        let panel = NSOpenPanel()
        panel.title = "上传\(type.displayName)模板"
        panel.message = "每种类型只保留一个模板，最多 20 MiB。上传成功会替换原模板及名称。"
        panel.prompt = "上传模板"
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
        alert.messageText = "使用隐藏文件名？"
        alert.informativeText = "以点开头的文件在 Finder 中默认可能不显示。"
        alert.addButton(withTitle: "继续")
        alert.addButton(withTitle: "取消")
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

    func authorizeRootDirectory() {
        guard let permissions else { return }
        let panel = NSOpenPanel()
        panel.title = "授权内置磁盘根目录"
        panel.message = "请选择启动磁盘根目录 /。授权后自动覆盖普通本地目录；云盘、外接盘、网络盘、废纸篓和系统保护目录仍不支持。"
        panel.prompt = "授权根目录"
        panel.directoryURL = URL(fileURLWithPath: "/", isDirectory: true)
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.resolvesAliases = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                guard url.standardizedFileURL.path == "/" else {
                    throw AppFailure(.outsideScope, "请选择内置启动磁盘的根目录 /。原有授权保持不变。")
                }
                try permissions.authorize(url)
                message = "已保存根目录 / 授权。实际操作时将再次验证权限和支持范围。"
                recoveryDirectory = nil
                refresh()
            } catch { message = friendly(error).message }
        }
    }

    func revokeDirectory() {
        do {
            try permissions?.revoke()
            recoveryDirectory = nil
            message = "已移除目录授权。已创建的文件保留。"
            refresh()
        } catch { message = friendly(error).message }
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
        guard let id = WakeURL.parse(url), let shared, let permissions else {
            message = "无法处理此操作入口。请从 Finder 的 Right Click More 菜单重试。"
            showWindow?()
            return
        }
        guard !processing.contains(id) else { return }
        let start = Date()
        var request: ActionRequest?
        do {
            if let previous = try shared.result(id) {
                message = previous.message
                refresh()
                if previous.status != .succeeded || previous.revealStatus == .failed || previous.revealStatus == .pending {
                    showWindow?()
                }
                return
            }
            let incoming = try shared.request(id)
            request = incoming
            let configuration = try shared.configuration()
            try incoming.validate(expectedID: id, configuration: configuration)
            guard try shared.claim(incoming) else {
                message = "请求已在处理中。请查看结果，不要重复触发。"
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
            let current = try shared.configuration()
            try incoming.validate(expectedID: id, configuration: current)
            let root = try permissions.startAccess(configuration: current)
            defer { root.stopAccessingSecurityScopedResource() }
            let target = try ContextResolver.resolve(incoming.context, action: incoming.action, root: root)
            try ScopePolicy.validateActionTarget(target, action: incoming.action)
            try shared.menuConfiguration().validate(incoming)
            let result: ActionResult
            switch incoming.action {
            case .createTXT, .createMarkdown, .createJSON:
                result = try FileCreationWorkflow.run(incoming.action.fileType!, in: target, root: root,
                                                    requestID: id, recording: shared, reveal: FinderPresenter.select)
            case .createFile:
                guard let payload = creationPayload else { throw AppFailure(.invalidRequest, "缺少创建文件参数。") }
                result = try FileCreationWorkflow.run(payload, in: target, root: root, requestID: id,
                                                    recording: shared, reveal: FinderPresenter.select)
            case .copyFullPath:
                // Authorization and target validation finish before changing the clipboard.
                NSPasteboard.general.clearContents()
                guard NSPasteboard.general.setString(target.path, forType: .string) else {
                    throw AppFailure(.io, "无法写入剪贴板，请稍后重试。")
                }
                result = ActionResult(id: id, action: incoming.action, status: .succeeded, message: "完整路径已复制。")
            case .openTerminal, .openTerminalApplication:
                let selection = incoming.terminal ?? TerminalSelection(application: .terminal, mode: .window)
                recoveryDirectory = target
                try await terminalAdapter.open(selection, at: target) {
                    try incoming.validate(expectedID: id, configuration: shared.configuration())
                    try shared.menuConfiguration().validate(incoming)
                }
                result = ActionResult(id: id, action: incoming.action, status: .succeeded,
                                      message: "\(selection.application.displayName) 打开请求已提交。")
            }
            if incoming.action.fileType == nil && incoming.action != .createFile {
                do { try shared.finish(result) }
                catch {
                    message = "动作可能已完成，但结果未保存。请检查目录或终端，不要直接重做。"
                    showWindow?()
                    return
                }
            }
            try? diagnostics?.record(result: result, startedAt: start)
            message = result.message
            refresh()
            if result.revealStatus == .failed || result.revealStatus == .pending { showWindow?() }
        } catch let failure as CreationReceiptFailure {
            unrecordedOutput = failure.outputURL
            message = "文件已创建，但结果未保存。请检查输出，不要重复创建。"
            refresh()
            showWindow?()
        } catch {
            let failure = friendly(error)
            message = failure.message
            if let request {
                let status: OperationStatus = failure.code == .interrupted ? .unconfirmed : .failed
                let result = ActionResult(id: id, action: request.action, status: status,
                                          failure: failure, message: failure.message)
                try? shared.finish(result)
                try? diagnostics?.record(result: result, startedAt: start)
            }
            refresh()
            if failure.code == .templateInvalid, let type = request?.creation?.fileType {
                templateProblems[type] = failure.message
            }
            showWindow?()
        }
    }

    func copyRecoveryDirectory() {
        guard let shared, let permissions, let recoveryDirectory else { return }
        do {
            let configuration = try shared.configuration()
            try permissions.withAccess(configuration: configuration) { root in
                guard ContextResolver.contains(recoveryDirectory, in: root) else {
                    throw AppFailure(.outsideScope, "恢复目录不在当前授权范围内。")
                }
                try ScopePolicy.validateLocation(recoveryDirectory)
                try ScopePolicy.rejectSymlinkAncestors(of: recoveryDirectory)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(recoveryDirectory.path, forType: .string)
            }
            message = "目录路径已复制。"
        } catch { message = friendly(error).message }
    }

    func reveal(_ url: URL) {
        withRecoveryAccess(to: url) { _ in
            guard FinderPresenter.select(url) else {
                throw AppFailure(.io, "未能定位文件，请尝试打开所在目录。")
            }
            message = "定位请求已完成。"
        }
    }

    func openContainingDirectory(of url: URL) {
        withRecoveryAccess(to: url) { root in
            let directory = url.deletingLastPathComponent()
            try ScopePolicy.validateActionTarget(directory, action: .openTerminal)
            guard ContextResolver.contains(directory, in: root) else {
                throw AppFailure(.outsideScope, "所在目录不在当前授权范围内。")
            }
            FinderPresenter.openDirectory(directory) { [weak self] error in
                self?.message = error == nil ? "已请求打开所在目录。" : "未能打开所在目录，请检查目录是否仍存在。"
            }
        }
    }

    func openRecoveryDirectory(_ directory: URL) {
        withRecoveryAccess(to: directory) { _ in
            try ScopePolicy.validateActionTarget(directory, action: .openTerminal)
            FinderPresenter.openDirectory(directory) { [weak self] error in
                self?.message = error == nil ? "已请求打开待检查目录，请确认上次操作的实际结果。" : "未能打开待检查目录。"
            }
        }
    }

    private func withRecoveryAccess(to url: URL, _ body: (URL) throws -> Void) {
        guard let shared, let permissions else { return }
        do {
            try permissions.withAccess(configuration: shared.configuration()) { root in
                guard ContextResolver.contains(url, in: root) else {
                    throw AppFailure(.outsideScope, "恢复目标不在当前授权范围内。")
                }
                try ScopePolicy.validateActionTarget(url, action: .copyFullPath)
                try body(root)
            }
        } catch { message = friendly(error).message }
    }

    func clearConfirmedRecords() {
        do {
            try shared?.redactConfirmedResults()
            try diagnostics?.clear()
            refresh()
            message = "已清理已确认结果的路径和诊断记录；请求去重凭据保留。"
        } catch { message = friendly(error).message }
    }

    private func friendly(_ error: Error) -> AppFailure {
        if let failure = error as? AppFailure { return failure }
        let nsError = error as NSError
        if nsError.domain == NSPOSIXErrorDomain {
            switch nsError.code {
            case Int(EACCES), Int(EPERM), Int(EROFS):
                return AppFailure(.permission, "目录不可写或访问被拒绝。请检查权限，或重新选择目录。")
            case Int(ENOSPC):
                return AppFailure(.io, "磁盘空间不足。原有文件未被覆盖，请释放空间后重试。")
            case Int(ENOENT):
                return AppFailure(.missingTarget, "目标已删除或移动，请重新打开 Finder 菜单。")
            default: break
            }
        }
        return AppFailure(.io, "本地操作失败。请检查目录、磁盘空间及本机签名配置后重试。")
    }
}
