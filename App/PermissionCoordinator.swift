import AppKit
import RightClickMoreCore

@MainActor enum PermissionCoordinator {
    static func openFullDiskAccessSettings() async throws {
        let workspace = NSWorkspace.shared
        let pane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!
        do {
            let _: NSRunningApplication = try await workspace.open(pane, configuration: .init())
        } catch {
            guard let settings = workspace.urlForApplication(withBundleIdentifier: "com.apple.systempreferences") else {
                throw error
            }
            let _: NSRunningApplication = try await workspace.openApplication(at: settings, configuration: .init())
        }
    }

    static func fileAccessFailure(_ error: NSError) -> AppFailure? {
        if let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError,
           let failure = fileAccessFailure(underlying) { return failure }
        guard error.domain == NSPOSIXErrorDomain else { return nil }
        switch error.code {
        case Int(EPERM): return AppFailure(.diskPrivacy, "系统限制了此操作。可在系统设置中检查完全磁盘访问权限。")
        case Int(EACCES): return AppFailure(.permission, "当前用户对目标没有所需的读写权限。")
        case Int(EROFS): return AppFailure(.io, "目标位于只读磁盘，无法写入。")
        case Int(ENOSPC): return AppFailure(.io, "磁盘空间不足，请释放空间后重试。")
        case Int(ENOENT): return AppFailure(.missingTarget, "目标已删除或移动，请重新打开 Finder 菜单。")
        default: return nil
        }
    }
}
