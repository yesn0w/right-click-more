import AppKit
import Darwin
import RightClickMoreCore

@MainActor struct TerminalAdapter {
    var timeoutNanoseconds: UInt64 = 10_000_000_000
    var applicationURL: (TerminalApplication) -> URL? = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0.bundleIdentifier) }
    var performService: (String, NSPasteboard) -> Bool = { NSPerformService($0, $1) }
    var isRunning: (TerminalApplication) -> Bool = {
        NSRunningApplication.runningApplications(withBundleIdentifier: $0.bundleIdentifier).contains { !$0.isTerminated }
    }
    var openURL: (URL, URL, @escaping (Error?) -> Void) -> Void = { url, application, completion in
        let options = NSWorkspace.OpenConfiguration()
        options.promptsUserIfNeeded = false
        options.activates = true
        options.addsToRecentItems = false
        NSWorkspace.shared.open([url], withApplicationAt: application, configuration: options) { _, error in completion(error) }
    }

    static func installedApplications() -> Set<TerminalApplication> {
        Set(TerminalApplication.allCases.filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0.bundleIdentifier) != nil })
    }

    func open(_ selection: TerminalSelection, at directory: URL, validate: () throws -> Void) async throws {
        guard let application = applicationURL(selection.application) else {
            throw AppFailure(.terminalFailed, "默认终端 \(selection.application.displayName) 不可用，请在“打开终端”设置中重新选择。")
        }
        try validate()
        let app = selection.application
        // Terminal's folder service handles both launch states. iTerm2's service also
        // creates its default session on cold launch, so send that app one folder-open event.
        let running = isRunning(app)
        // A cold Terminal may accept its tab service without producing a session.
        let serviceMode: TerminalOpenMode = app == .terminal && !running ? .window : selection.mode
        if let service = app.serviceName(for: serviceMode), app == .terminal || running {
            // The tab service targets the current session window and creates one if needed.
            let pasteboard = NSPasteboard.withUniqueName()
            defer { pasteboard.releaseGlobally() }
            // Multiple equivalent path formats can be delivered as separate service inputs.
            let written: Bool
            if app == .iTerm2 {
                written = pasteboard.setPropertyList([directory.path], forType: .init("NSFilenamesPboardType"))
            } else {
                written = pasteboard.writeObjects([directory as NSURL])
            }
            guard written else {
                throw AppFailure(.terminalFailed, "无法准备终端目录，未提交打开请求。")
            }
            guard performService(service, pasteboard) else {
                throw AppFailure(.interrupted, "\(selection.application.displayName) 目录服务未确认完成。请检查终端与系统服务设置，勿重复点击；可复制目录路径。")
            }
            return
        }
        // A cold iTerm2 starts its first session in the folder from its launch event.
        let url = app == .warp ? try selection.warpURL(directory: directory) : directory
        // Complete once, including when Launch Services replies after the deadline.
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            var completed = false
            openURL(url, application) { error in
                Task { @MainActor in
                    guard !completed else { return }
                    completed = true
                    if let error {
                        if app == .iTerm2, let failure = PermissionCoordinator.fileAccessFailure(error as NSError)
                            ?? directoryAccessFailure(at: directory) {
                            continuation.resume(throwing: failure)
                        } else {
                            continuation.resume(throwing: AppFailure(.terminalFailed,
                                "\(app.displayName) 未能打开目标目录。\(error.localizedDescription)"))
                        }
                    } else { continuation.resume() }
                }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: timeoutNanoseconds)
                guard !completed else { return }
                completed = true
                continuation.resume(throwing: AppFailure(.interrupted, "\(app.displayName) 打开结果未确认，请检查终端，勿重复点击。"))
            }
        }
    }
    // Launch Services may return a generic error. Check the actual target after a
    // failed directory handoff so the user can distinguish access and launch failures.
    private func directoryAccessFailure(at directory: URL) -> AppFailure? {
        let fd = Darwin.open(directory.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else {
            return PermissionCoordinator.fileAccessFailure(AtomicFile.posixFailure())
        }
        Darwin.close(fd)
        return nil
    }
}
