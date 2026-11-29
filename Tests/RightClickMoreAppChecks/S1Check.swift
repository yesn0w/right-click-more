import AppKit
import SwiftUI
import RightClickMoreCore

@main @MainActor enum S1Check {
    static var monitor: DirectoryMonitor?
    static var lastCommand = ""
    static func require(_ condition: Bool, _ message: String) {
        if !condition { fatalError(message) }
    }
    static func waitFor(_ body: () throws -> Bool) async throws {
        for _ in 0..<100 {
            if try body() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        fatalError("Timed out waiting for action receipt")
    }
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let fixture = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let store = try SharedStore(root: fixture.appendingPathComponent("queue"))
        let files = fixture.appendingPathComponent("files", isDirectory: true)
        try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
        let model = AppModel(store: store, languageDefaults: .standard)
        // C6: Verify the created item without opening its folder in Finder.
        model.revealCreatedItem = { FileManager.default.fileExists(atPath: $0.path) }
        let scope = try store.configuration()
        guard let grant = scope.grant else { fatalError("Startup scope missing") }
        let delegate = AppDelegate(model: model, showsInDock: false)
        app.delegate = delegate
        Task { @MainActor in
            do {
                model.selectedSection = .newFile
                model.setMenuPreference(\.jsonEnabled, to: false)
                require(try store.menuConfiguration().preferences.jsonEnabled == false, "Immediate save failed")
                require(try store.configuration().revision == scope.revision, "Menu changed grant revision")
                let committed = model.menuConfiguration
                chmod(store.root.path, 0o555)
                model.setMenuPreference(\.txtEnabled, to: false)
                chmod(store.root.path, 0o755)
                require(model.menuConfiguration == committed && model.menuSettingsError != nil, "Save failure did not roll back")
                model.restoreDefaultMenuSettings()
                require(model.menuConfiguration?.preferences == MenuPreferences(), "Restore defaults failed")
                var disabled = MenuPreferences()
                disabled.newFileEnabled = false
                disabled.newFolderEnabled = false
                disabled.terminalEnabled = false
                disabled.copyFullPathEnabled = false
                try store.saveMenuPreferences(disabled)
                let clipboardBefore = NSPasteboard.general.changeCount
                for action in ActionKind.allCases {
                    let request = ActionRequest(action: action, context: .init(kind: .container, targetedURL: files, selectedURLs: []),
                                                grant: grant, configurationRevision: scope.revision,
                                                creation: action == .createFile ? .init(mode: .blank, fileType: .markdown) : nil,
                                                terminal: action == .openTerminalApplication ? .init(application: .terminal, mode: .tab) : nil)
                    try store.enqueue(request)
                    model.selectedSection = .newFile
                    model.handle(WakeURL.make(request.id))
                    try await waitFor { try store.result(request.id) != nil }
                    require(try store.result(request.id)?.failure?.code == .featureDisabled, "Disabled action reached another side effect")
                    require(model.selectedSection == .statusAndPermissions, "Failure did not route to status page")
                }
                require(NSPasteboard.general.changeCount == clipboardBefore, "Disabled actions changed clipboard")
                require(try FileManager.default.contentsOfDirectory(atPath: files.path).isEmpty, "Disabled actions created files")
                model.restoreDefaultMenuSettings()
                require(model.setDefaultFolderName("项目资料"), "Folder name was not saved")
                require(!model.setDefaultFolderName("../invalid"), "Invalid folder name was accepted")
                for expected in ["项目资料", "项目资料 2"] {
                    let folderRequest = ActionRequest(action: .createFolder,
                        context: .init(kind: .container, targetedURL: files, selectedURLs: []),
                        grant: grant, configurationRevision: scope.revision)
                    try store.enqueue(folderRequest)
                    model.handle(WakeURL.make(folderRequest.id))
                    try await waitFor { try store.result(folderRequest.id) != nil }
                    let result = try store.result(folderRequest.id)
                    require(result?.status == .succeeded && result?.outputURL?.lastPathComponent == expected,
                            "Host failed to create the expected folder")
                    require(try FileMetadataReader().kind(of: files.appendingPathComponent(expected)) == .directory,
                            "Output was not a directory")
                }
                model.setMenuPreference(\.terminalEnabled, to: false)
                let request = ActionRequest(action: .createJSON, context: .init(kind: .container, targetedURL: files, selectedURLs: []),
                                            grant: grant, configurationRevision: scope.revision)
                try store.enqueue(request)
                model.handle(WakeURL.make(request.id))
                try await waitFor { try store.result(request.id) != nil }
                require(try store.result(request.id)?.status == .succeeded, "Unrelated switch incorrectly disabled JSON")
                model.restoreDefaultMenuSettings()
                model.refresh()
                let benchmarks = fixture.appendingPathComponent("benchmarks", isDirectory: true)
                try FileManager.default.createDirectory(at: benchmarks, withIntermediateDirectories: true)
                var creationSamples: [Double] = []
                var menuSamples: [Double] = []
                var leafCount = 0
                for index in 0..<200 {
                    let type = BuiltinFileType.allCases[index % 3]
                    let start = DispatchTime.now().uptimeNanoseconds
                    _ = try FileService.create(type, in: benchmarks, root: benchmarks, requestID: UUID())
                    creationSamples.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
                    let menuStart = DispatchTime.now().uptimeNanoseconds
                    leafCount += MenuEntry.makeS1(preferences: MenuPreferences())?.children.count ?? 0
                    menuSamples.append(Double(DispatchTime.now().uptimeNanoseconds - menuStart) / 1_000_000)
                }
                require(leafCount == 600, "Menu benchmark did not construct all menus")
                require(app.activationPolicy() == .accessory, "Verification app must never participate in Dock")
                func p95(_ samples: [Double]) -> Double { samples.sorted()[189] }
                let metrics: [String: Any] = ["sampleCount": 200, "fileServiceP95Ms": p95(creationSamples),
                    "menuModelP95Ms": p95(menuSamples), "endToEndFinderMeasured": false]
                try JSONSerialization.data(withJSONObject: metrics, options: [.prettyPrinted,.sortedKeys])
                    .write(to: fixture.appendingPathComponent("core-baseline.json"))
                let results: [String: Any] = ["immediateSave":true,"saveFailureRollback":true,"grantRevisionPreserved":true,
                    "allFiveDisabledActionsRejected":true,"clipboardUnchanged":true,"noCreatedFiles":true,
                    "unrelatedToggleDoesNotRejectAction":true,"failureSelectsStatusPage":true,
                    "verificationRemainsAccessory":true]
                try JSONSerialization.data(withJSONObject: results, options: [.prettyPrinted,.sortedKeys])
                    .write(to: fixture.appendingPathComponent("model-checks.json"))
                guard CommandLine.arguments.contains("--interactive") else { app.terminate(nil); return }
                _ = delegate.applicationShouldHandleReopen(app, hasVisibleWindows: false)
                try Data().write(to: fixture.appendingPathComponent("control"))
                monitor = try DirectoryMonitor(url: fixture.appendingPathComponent("control")) {
                    let commandURL = fixture.appendingPathComponent("control")
                    guard let command = try? String(contentsOf: commandURL, encoding: .utf8), command != lastCommand else { return }
                    lastCommand = command
                    guard let window = app.windows.first(where: { $0.title == Product.name }) else { return }
                    switch command {
                    case "dark": window.appearance = NSAppearance(named: .darkAqua)
                    case "light": window.appearance = NSAppearance(named: .aqua)
                    case "minimum": window.setContentSize(NSSize(width: 760, height: 520))
                    case "normal": window.setContentSize(NSSize(width: 820, height: 600))
                    case "keyboard":
                    func outline(in view: NSView) -> NSOutlineView? {
                        if let outline = view as? NSOutlineView { return outline }
                        return view.subviews.lazy.compactMap { outline(in: $0) }.first
                    }
                    guard let root = window.contentView, let list = outline(in: root) else { return }
                    model.selectedSection = .statusAndPermissions
                    window.makeFirstResponder(list)
                    list.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
                    if let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                   windowNumber: window.windowNumber, context: nil,
                                                   characters: "\u{F701}", charactersIgnoringModifiers: "\u{F701}",
                                                   isARepeat: false, keyCode: 125) { list.keyDown(with: event) }
                    DispatchQueue.main.async {
                        try? Data((model.selectedSection == .newFile ? "passed" : "not confirmed").utf8)
                            .write(to: fixture.appendingPathComponent("keyboard-check.txt"))
                    }
                    case "reopen":
                        _ = delegate.applicationShouldHandleReopen(app, hasVisibleWindows: false)
                        require(app.windows.filter { $0.title == Product.name }.count == 1, "Duplicate main window")
                        require(app.activationPolicy() == .accessory, "Verification app entered Dock")
                        try? Data("passed".utf8).write(to: fixture.appendingPathComponent("reopen-check.txt"))
                    case "quit": app.terminate(nil)
                    default: break
                    }
                }
            } catch { fatalError("S1 model checks failed: \(error)") }
        }
        withExtendedLifetime(delegate) { app.run() }
    }
}
