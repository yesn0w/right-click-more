import AppKit
import Combine
import FinderSync
import RightClickMoreCore

enum SettingsSection: String, CaseIterable, Identifiable {
    case statusAndPermissions, newFile, terminal, copyPath
    var id: Self { self }
    var title: String {
        switch self {
        case .statusAndPermissions: return "状态与授权"
        case .newFile: return "新建文件"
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
        do {
            let store = try suppliedStore ?? SharedStore.applicationGroup()
            shared = store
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
            try shared.menuConfiguration().preferences.validate(incoming.action)
            if incoming.action == .openTerminal {
                recoveryDirectory = try permissions.withAccess(configuration: configuration) { root in
                    let target = try ContextResolver.resolve(incoming.context, action: incoming.action, root: root)
                    try ScopePolicy.validateActionTarget(target, action: incoming.action)
                    return target
                }
                try await TerminalAdapter.prepare()
            }
            // Authorization may change while Terminal launches. Validate again before any side effect.
            let currentConfiguration = try shared.configuration()
            try incoming.validate(expectedID: id, configuration: currentConfiguration)
            let result = try permissions.withAccess(configuration: currentConfiguration) { root -> ActionResult in
                let target = try ContextResolver.resolve(incoming.context, action: incoming.action, root: root)
                try ScopePolicy.validateActionTarget(target, action: incoming.action)
                try shared.menuConfiguration().preferences.validate(incoming.action)
                switch incoming.action {
                case .createTXT, .createMarkdown, .createJSON:
                    return try FileCreationWorkflow.run(incoming.action.fileType!, in: target, root: root,
                                                        requestID: id, recording: shared, reveal: FinderPresenter.select)
                case .copyFullPath:
                    // Authorization and target validation finish before changing the clipboard.
                    NSPasteboard.general.clearContents()
                    guard NSPasteboard.general.setString(target.path, forType: .string) else {
                        throw AppFailure(.io, "无法写入剪贴板，请稍后重试。")
                    }
                    return ActionResult(id: id, action: incoming.action, status: .succeeded, message: "完整路径已复制。")
                case .openTerminal:
                    recoveryDirectory = target
                    try TerminalAdapter.submit(at: target)
                    return ActionResult(id: id, action: incoming.action, status: .succeeded,
                                        message: "Terminal 命令已提交。请在终端核对实际工作目录。")
                }
            }
            if incoming.action.fileType == nil {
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
