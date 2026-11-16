import AppKit
import SwiftUI
import RightClickMoreCore

@main @MainActor enum S3Check {
    static func require(_ value: Bool, _ message: String) { if !value { fatalError(message) } }
    static func option(_ name: String) -> String? {
        guard let i = CommandLine.arguments.firstIndex(of: name), i + 1 < CommandLine.arguments.count else { return nil }
        return CommandLine.arguments[i + 1]
    }
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let signedGroup = CommandLine.arguments.contains("--signed-group")
        let fixture = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        if signedGroup {
            guard let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Product.groupID) else {
                fatalError("Missing signed App Group")
            }
            let probe = group.appendingPathComponent("check-\(UUID())", isDirectory: true)
            _ = try SharedStore(root: probe)
            try FileManager.default.removeItem(at: probe)
        }
        try FileManager.default.createDirectory(at: fixture, withIntermediateDirectories: true)
        let store = try SharedStore(root: fixture.appendingPathComponent("queue"))
        let model = AppModel(store: store)
        let delegate = AppDelegate(model: model, showsInDock: false)
        app.delegate = delegate
        Task { @MainActor in
            do {
                var report: [String: Any] = ["fixture": fixture.path, "signedGroup": signedGroup]
                for (code, expected) in [(EPERM, FailureCode.diskPrivacy), (EACCES, .permission),
                                         (EROFS, .io), (ENOENT, .missingTarget)] {
                    let underlying = NSError(domain: NSPOSIXErrorDomain, code: Int(code))
                    let wrapped = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError,
                                          userInfo: [NSUnderlyingErrorKey: underlying])
                    require(PermissionCoordinator.fileAccessFailure(wrapped)?.code == expected, "Wrong file access recovery")
                }
                report["fileAccessRecovery"] = true
                let clipboardBefore = NSPasteboard.general.changeCount
                let installed = TerminalAdapter.installedApplications()
                report["installed"] = TerminalApplication.allCases.filter { installed.contains($0) }.map(\.rawValue)
                for application in installed {
                    model.setDefaultTerminal(application)
                    require(model.menuConfiguration?.preferences.defaultTerminal == application, "Default save failed")
                }
                model.restoreDefaultMenuSettings()
                require(model.menuConfiguration?.preferences.defaultTerminal == .terminal, "Default reset failed")
                var adapter = TerminalAdapter()
                adapter.applicationURL = { _ in URL(fileURLWithPath: "/Applications/Fixture.app") }
                adapter.isRunning = { _ in true }
                var services: [String] = []
                let special = fixture.appendingPathComponent("中文 space'\"$`&#+%\nend", isDirectory: true)
                try FileManager.default.createDirectory(at: special, withIntermediateDirectories: true)
                adapter.performService = { name, board in
                    services.append(name)
                    require(board.name != .general, "Used general clipboard")
                    let items = board.pasteboardItems ?? []
                    require(items.count == 1 && board.string(forType: .string) == nil, "Duplicated directory input")
                    if name.contains("iTerm2") {
                        require(board.propertyList(forType: .init("NSFilenamesPboardType")) as? [String] == [special.path], "Wrong filename array")
                    } else {
                        require(items[0].types == [.fileURL], "Wrong Terminal input type")
                    }
                    let urls = board.readObjects(forClasses: [NSURL.self]) as? [URL]
                    require(urls?.map(\.path) == [special.path], "Service did not receive exactly one target")
                    return true
                }
                for application in [TerminalApplication.terminal, .iTerm2] {
                    for mode in TerminalOpenMode.allCases { try await adapter.open(.init(application: application, mode: mode), at: special, validate: {}) }
                }
                require(services == ["New Terminal at Folder", "New Terminal Tab at Folder", "New iTerm2 Window Here", "New iTerm2 Tab Here"], "Wrong service")
                let count = services.count
                do {
                    try await adapter.open(.init(application: .terminal, mode: .window), at: special) { throw AppFailure(.permission, "fixture denied") }
                    fatalError("Ignored permission")
                } catch { require(services.count == count, "Submitted before validation") }
                adapter.performService = { _, _ in false }
                do {
                    try await adapter.open(.init(application: .terminal, mode: .tab), at: special, validate: {})
                    fatalError("Service failure ignored")
                } catch { require((error as? AppFailure)?.code == .interrupted, "Service failure was falsely confirmed") }
                adapter.isRunning = { _ in false }
                adapter.performService = { name, _ in services.append(name); return true }
                var coldLaunches = 0
                adapter.openURL = { url, _, completion in
                    require(url.path == special.path, "Cold launch lost the directory")
                    coldLaunches += 1
                    completion(nil)
                }
                for application in [TerminalApplication.terminal, .iTerm2] {
                    for mode in TerminalOpenMode.allCases {
                        try await adapter.open(.init(application: application, mode: mode), at: special, validate: {})
                    }
                }
                require(coldLaunches == 2 && Array(services.dropFirst(count)) == ["New Terminal at Folder", "New Terminal at Folder"],
                        "Cold launch used the wrong transport or submitted twice")
                var warpCalls = 0
                adapter.openURL = { url, application, completion in
                    warpCalls += 1
                    require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == special.path, "Warp URL lost path")
                    completion(nil)
                }
                for mode in TerminalOpenMode.allCases { try await adapter.open(.init(application: .warp, mode: mode), at: special, validate: {}) }
                adapter.openURL = { _, _, completion in warpCalls += 1; completion(AppFailure(.launchFailed, "fixture failure")) }
                do {
                    try await adapter.open(.init(application: .warp, mode: .window), at: special, validate: {})
                    fatalError("Warp failure ignored")
                } catch { require((error as? AppFailure)?.code == .terminalFailed, "Wrong Warp failure") }
                require(warpCalls == 3, "Retried request")
                adapter.timeoutNanoseconds = 1_000_000
                adapter.openURL = { _, _, _ in warpCalls += 1 }
                do {
                    try await adapter.open(.init(application: .warp, mode: .tab), at: special, validate: {})
                    fatalError("Timeout ignored")
                } catch { require((error as? AppFailure)?.code == .interrupted, "Timeout falsely confirmed") }
                require(warpCalls == 4, "Timeout retried")
                adapter.applicationURL = { _ in nil }
                do {
                    try await adapter.open(.init(application: .warp, mode: .tab), at: special, validate: {})
                    fatalError("Missing app ignored")
                } catch { require((error as? AppFailure)?.code == .terminalFailed, "Missing app not reported") }
                require(NSPasteboard.general.changeCount == clipboardBefore, "Clipboard changed")
                report["privatePasteboardAndSpecialPaths"] = true
                report["preflightRejectionNeverSubmits"] = true
                report["serviceFailureUnconfirmed"] = true
                report["warpSuccessFailureAndNoRetry"] = true
                report["defaultSaveAndReset"] = true
                if installed.contains(.iTerm2) {
                    let saved = try store.menuConfiguration()
                    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: store.root.path)
                    model.setDefaultTerminal(.iTerm2)
                    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: store.root.path)
                    require(model.menuConfiguration == saved, "Failed save changed published preference")
                    require(try store.menuConfiguration() == saved, "Failed save changed disk preference")
                    require(model.menuSettingsError != nil, "Save failure not shown")
                    model.restoreDefaultMenuSettings()
                }
                let scope = try store.configuration()
                guard let grant = scope.grant else { fatalError("Startup scope missing") }
                let request = ActionRequest(action: .openTerminalApplication,
                    context: .init(kind: .container, targetedURL: special, selectedURLs: []),
                    grant: grant, configurationRevision: scope.revision, terminal: .init(application: .terminal, mode: .tab))
                var submissions = 0
                var testAdapter = TerminalAdapter()
                testAdapter.performService = { _, _ in submissions += 1; return true }
                model.terminalAdapter = testAdapter
                try store.enqueue(request)
                model.handle(WakeURL.make(request.id))
                for _ in 0..<500 {
                    if try store.result(request.id) != nil { break }
                    try await Task.sleep(nanoseconds: 10_000_000)
                }
                require(try store.result(request.id)?.status == .succeeded, "Terminal failed without a bookmark")
                model.handle(WakeURL.make(request.id))
                try await Task.sleep(nanoseconds: 50_000_000)
                require(submissions == 1, "Terminal was not submitted exactly once")
                let next = ActionRequest(action: request.action, context: request.context, grant: grant,
                                         configurationRevision: scope.revision, terminal: request.terminal)
                try store.enqueue(next)
                model.handle(WakeURL.make(next.id))
                for _ in 0..<500 {
                    if try store.result(next.id) != nil { break }
                    try await Task.sleep(nanoseconds: 10_000_000)
                }
                require(try store.result(next.id)?.status == .succeeded && submissions == 2, "Independent click was lost")
                report["independentClicks"] = true
                report["failedSaveRollsBack"] = true
                report["terminalWorksWithoutBookmark"] = true
                report["duplicateRequestHasNoSideEffects"] = true
                report["warpTimeoutUnconfirmedNoRetry"] = true
                report["clipboardUnchanged"] = true
                if let raw = option("--open-terminal"), let application = TerminalApplication(rawValue: raw) {
                    require(application != .warp, "Real Warp validation is disabled at user request")
                    let mode = TerminalOpenMode(rawValue: option("--mode") ?? "window")!
                    let directory = option("--directory").map { URL(fileURLWithPath: $0, isDirectory: true) } ?? special
                    let before = NSPasteboard.general.changeCount
                    do {
                        try await TerminalAdapter().open(.init(application: application, mode: mode), at: directory, validate: {})
                        report["realOpen"] = ["application": raw, "mode": mode.rawValue, "directory": directory.path, "submitted": true]
                    } catch {
                        report["realOpen"] = ["application": raw, "mode": mode.rawValue, "directory": directory.path, "submitted": false, "error": error.localizedDescription]
                    }
                    require(NSPasteboard.general.changeCount == before, "Real transport changed clipboard")
                }
                model.selectedSection = .terminal
                let view = SettingsView(model: model).frame(width: 820, height: 600)
                let host = NSHostingView(rootView: view)
                host.frame = NSRect(x: 0, y: 0, width: 820, height: 600)
                host.layoutSubtreeIfNeeded()
                if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                    host.cacheDisplay(in: host.bounds, to: rep)
                    try rep.representation(using: .png, properties: [:])?.write(to: fixture.appendingPathComponent("terminal-settings.png"))
                }
                let data = try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys])
                print(String(decoding: data, as: UTF8.self)); fflush(stdout)
                if CommandLine.arguments.contains("--interactive") { _ = delegate.applicationShouldHandleReopen(app, hasVisibleWindows: false) }
                else { app.terminate(nil) }
            } catch { fatalError("S3 check failed: \(error)") }
        }
        app.run()
    }
}
