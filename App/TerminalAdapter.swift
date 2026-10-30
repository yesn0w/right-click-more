import AppKit
import Carbon
import RightClickMoreCore

enum TerminalAdapter {
    @MainActor static func prepare() async throws {
        guard let application = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            throw AppFailure(.terminalFailed, "未找到系统 Terminal。")
        }
        // Launch Services handles cold launch before the ten-second Apple Events operation.
        // This does not submit a shell command or reuse an existing terminal session.
        let options = NSWorkspace.OpenConfiguration()
        options.activates = false
        options.addsToRecentItems = false
        let running: NSRunningApplication
        do { running = try await NSWorkspace.shared.openApplication(at: application, configuration: options) }
        catch { throw AppFailure(.terminalFailed, "Terminal 未能启动，请手动打开后再从 Finder 操作。") }
        guard running.isFinishedLaunching, !running.isTerminated else {
            throw AppFailure(.interrupted, "Terminal 尚未准备好，未提交目录命令。请确认启动完成后重新从 Finder 操作。")
        }
    }

    @MainActor static func submit(at directory: URL) throws {
        guard let scriptURL = Bundle.main.url(forResource: "OpenTerminal", withExtension: "applescript"),
              let source = try? String(contentsOf: scriptURL, encoding: .utf8),
              let script = NSAppleScript(source: source) else {
            throw AppFailure(.terminalFailed, "无法加载系统 Terminal 适配器。")
        }
        // The path is an Apple-event parameter, never interpolated into AppleScript source.
        let event = NSAppleEventDescriptor(eventClass: AEEventClass(kASAppleScriptSuite),
                    eventID: AEEventID(kASSubroutineEvent), targetDescriptor: nil,
                    returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        event.setParam(NSAppleEventDescriptor(string: "openatpath"), forKeyword: AEKeyword(keyASSubroutineName))
        let arguments = NSAppleEventDescriptor.list()
        arguments.insert(NSAppleEventDescriptor(string: directory.path), at: 1)
        event.setParam(arguments, forKeyword: AEKeyword(keyDirectObject))
        var error: NSDictionary?
        _ = script.executeAppleEvent(event, error: &error)
        guard error == nil else {
            let number = error?[NSAppleScript.errorNumber] as? Int
            if number == -1743 {
                throw AppFailure(.automationDenied, "Terminal 自动化权限被拒绝。请在系统设置的“隐私与安全性 → 自动化”中允许 Right Click More 控制 Terminal，或复制目录路径。")
            }
            if number == -1712 {
                throw AppFailure(.interrupted, "Terminal 未在等待时间内返回，结果未确认。请检查终端，不要重复点击。")
            }
            throw AppFailure(.terminalFailed, "Terminal 命令未能提交。请检查自动化权限，或复制目录路径。")
        }
    }
}
