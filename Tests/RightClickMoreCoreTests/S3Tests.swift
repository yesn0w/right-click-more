import XCTest
import Foundation
@testable import RightClickMoreCore

final class S3Tests: XCTestCase {
    func request(_ selection: TerminalSelection?, action: ActionKind = .openTerminalApplication) -> ActionRequest {
        let root = URL(fileURLWithPath: "/Users/example/Projects")
        return ActionRequest(action: action, context: .init(kind: .container, targetedURL: root, selectedURLs: []),
                             grant: DirectoryGrant(rootURL: root), configurationRevision: 1, terminal: selection)
    }

    func testSecondaryTerminalActionsForEveryInstallationCombination() throws {
        for bits in 0..<8 {
            let installed = Set(TerminalApplication.allCases.enumerated().compactMap { bits & (1 << $0.offset) != 0 ? $0.element : nil })
            for application in TerminalApplication.allCases {
                var preferences = MenuPreferences()
                preferences.defaultTerminal = application
                let menu = try XCTUnwrap(MenuEntry.makeS3(configuration: .init(preferences: preferences), installedTerminals: installed))
                let actions = menu.children.filter { $0.action == .openTerminalApplication }
                XCTAssertEqual(actions.count, 2)
                XCTAssertEqual(actions.compactMap(\.terminal).map(\.mode), [.tab, .window])
                XCTAssertTrue(actions.allSatisfy { $0.children.isEmpty && $0.terminal?.application == application })
                XCTAssertTrue(actions.allSatisfy { $0.isEnabled == installed.contains(application) })
                if installed.contains(application) {
                    XCTAssertEqual(actions.map(\.title), ["打开终端于新标签页", "打开终端于新窗口"])
                } else { XCTAssertTrue(actions.allSatisfy { $0.title.contains("默认终端不可用") }) }
                preferences.terminalEnabled = false
                let disabled = MenuEntry.makeS3(configuration: .init(preferences: preferences), installedTerminals: installed)
                XCTAssertFalse(disabled?.children.contains { $0.terminal != nil } ?? false)
            }
        }
        XCTAssertFalse(MenuEntry.makeS3(configuration: .init(), installedTerminals: [.terminal], allowsTerminal: false)!
            .children.contains { $0.terminal != nil })
    }

    func testCapturedDefaultChangesInvalidateOnlyTerminalActions() throws {
        var preferences = MenuPreferences()
        preferences.defaultTerminal = .iTerm2
        let action = request(.init(application: .iTerm2, mode: .tab))
        try MenuConfiguration(preferences: preferences).validate(action)
        preferences.txtEnabled = false
        try MenuConfiguration(revision: 100, preferences: preferences).validate(action)
        preferences.defaultTerminal = .warp
        XCTAssertThrowsError(try MenuConfiguration(preferences: preferences).validate(action)) {
            XCTAssertEqual(($0 as? AppFailure)?.code, .terminalChanged)
        }
        preferences.terminalEnabled = false
        XCTAssertThrowsError(try MenuConfiguration(preferences: preferences).validate(action)) {
            XCTAssertEqual(($0 as? AppFailure)?.code, .featureDisabled)
        }
    }

    func testMalformedSelectionsAndLegacyRequests() throws {
        let configuration = MenuConfiguration()
        XCTAssertThrowsError(try configuration.validate(request(nil)))
        for action in [ActionKind.copyFullPath, .createMarkdown, .createFile, .openTerminal] {
            XCTAssertThrowsError(try configuration.validate(request(.init(application: .terminal, mode: .tab), action: action)))
        }
        var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(request(nil, action: .openTerminal))) as! [String: Any]
        legacy.removeValue(forKey: "terminal")
        let decoded = try JSONDecoder().decode(ActionRequest.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertNil(decoded.terminal)
        try configuration.validate(decoded)
        var new = try JSONSerialization.jsonObject(with: JSONEncoder().encode(request(.init(application: .terminal, mode: .window)))) as! [String: Any]
        new["terminal"] = ["application": "unknown", "mode": "window"]
        XCTAssertThrowsError(try JSONDecoder().decode(ActionRequest.self, from: JSONSerialization.data(withJSONObject: new)))
    }

    func testWarpURLRoundTripsEverySpecialCharacterAsOneQueryValue() throws {
        let path = "/Users/example/中文 space'\"$`&#+%?=\nend"
        for mode in TerminalOpenMode.allCases {
            let selection = TerminalSelection(application: .warp, mode: mode)
            let url = try selection.warpURL(directory: URL(fileURLWithPath: path))
            let parts = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            XCTAssertEqual(parts.scheme, "warp"); XCTAssertEqual(parts.host, "action")
            XCTAssertEqual(parts.path, mode == .window ? "/new_window" : "/new_tab")
            XCTAssertNil(parts.fragment)
            XCTAssertEqual(parts.queryItems?.count, 1)
            XCTAssertEqual(parts.queryItems?.first?.name, "path")
            XCTAssertEqual(parts.queryItems?.first?.value, path)
            XCTAssertFalse(url.absoluteString.contains("\n"))
            XCTAssertTrue(url.absoluteString.contains("%2B"))
        }
    }

    func testLegacyMenuGainsIndependentFolderActionAndPersistsName() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try SharedStore(root: root)
        var prefs = MenuPreferences()
        prefs.newFileEnabled = false
        prefs.defaultTerminal = .iTerm2
        let snapshot = MenuConfiguration(revision: 5, preferences: prefs)
        var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as! [String: Any]
        legacy["schemaVersion"] = 3
        var fields = legacy["preferences"] as! [String: Any]
        fields.removeValue(forKey: "newFolderEnabled")
        fields.removeValue(forKey: "defaultFolderName")
        legacy["preferences"] = fields
        try JSONSerialization.data(withJSONObject: legacy).write(to: root.appendingPathComponent("menu.json"))
        try store.prepareMenuConfiguration()
        XCTAssertEqual(try store.menuConfiguration().preferences, prefs)
        XCTAssertEqual(prefs.defaultFolderName, "未命名文件夹")
        let folderRequest = request(nil, action: .createFolder)
        let menu = MenuEntry.makeS3(configuration: try store.menuConfiguration(), installedTerminals: [])
        XCTAssertTrue(menu?.children.contains { $0.action == .createFolder && $0.isEnabled } == true)
        try store.menuConfiguration().validate(folderRequest)
        prefs.defaultFolderName = "项目资料"
        prefs.newFolderEnabled = false
        try store.saveMenuPreferences(prefs)
        let reopened = try SharedStore(root: root).menuConfiguration()
        XCTAssertEqual(reopened.preferences, prefs)
        XCTAssertFalse(MenuEntry.makeS3(configuration: reopened, installedTerminals: [])!.children.contains { $0.action == .createFolder })
        XCTAssertThrowsError(try reopened.validate(folderRequest))
    }

    func testSchemaTwoMigrationPreservesTemplateAndPreferencesAndBacksUpOriginal() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("S3-migrate-\(UUID())")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try SharedStore(root: root)
        var preferences = MenuPreferences()
        preferences.txtEnabled = false; preferences.terminalEnabled = false
        preferences.templateTypes = [.markdown]
        let binding = TemplateBinding(resourceID: UUID(), name: "周报", sha256: String(repeating: "a", count: 64))
        var slots = CreationFileType.allCases.map { TemplateSlot(fileType: $0) }
        slots[1] = TemplateSlot(fileType: .markdown, revision: 3, binding: binding)
        let initial = MenuConfiguration(revision: 7, preferences: preferences, templates: slots)
        var object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(initial)) as! [String: Any]
        object["schemaVersion"] = 2
        var oldPreferences = object["preferences"] as! [String: Any]
        oldPreferences.removeValue(forKey: "defaultTerminal"); object["preferences"] = oldPreferences
        let data = try JSONSerialization.data(withJSONObject: object)
        try data.write(to: root.appendingPathComponent("menu.json"))
        try store.prepareMenuConfiguration()
        let migrated = try store.menuConfiguration()
        XCTAssertEqual(migrated.schemaVersion, MenuConfiguration.currentSchemaVersion)
        XCTAssertEqual(migrated.preferences, preferences)
        XCTAssertEqual(migrated.templates, initial.templates)
        XCTAssertEqual(try Data(contentsOf: root.appendingPathComponent("menu-v2.backup.json")), data)
        try store.prepareMenuConfiguration()
        XCTAssertEqual(try store.menuConfiguration(), migrated)
        var changed = migrated.preferences; changed.defaultTerminal = .warp
        try store.saveMenuPreferences(changed)
        XCTAssertEqual(try SharedStore(root: root).menuConfiguration().preferences.defaultTerminal, .warp)
        let restored = try store.saveMenuPreferences(MenuPreferences(), restoringDefaults: true)
        XCTAssertEqual(restored.preferences.defaultTerminal, .terminal)
        XCTAssertEqual(restored.templates, migrated.templates)
    }

    func testNewTerminalRequestClaimIsExclusiveAndRoundTrips() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("S3-request-\(UUID())")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try SharedStore(root: root)
        let value = request(.init(application: .warp, mode: .tab))
        try store.enqueue(value)
        XCTAssertEqual(try store.request(value.id).terminal, value.terminal)
        XCTAssertTrue(try store.claim(value)); XCTAssertFalse(try store.claim(value))
    }

    func testRecentOperationsMergeBeforeLimitingAndClearWithoutReplaying() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try SharedStore(root: root)
        XCTAssertTrue(try store.recentOperations().isEmpty)
        let now = Date()
        for index in 0..<6 {
            try store.finish(.init(id: UUID(), action: .copyFullPath, status: .succeeded,
                                   message: "copied", completedAt: now.addingTimeInterval(Double(index - 10))))
        }
        let id = UUID()
        let unresolved = ActionResult(id: id, action: .openTerminalApplication, status: .unconfirmed,
                                      message: "unconfirmed", terminal: .init(application: .terminal, mode: .tab),
                                      terminalDirectory: root)
        let notice = TransportNotice(id: id, failure: .init(.interrupted, "waiting"))
        try store.saveNotice(notice)
        XCTAssertEqual(try store.recentOperations().first?.message, "waiting")
        XCTAssertEqual(try store.recentOperations(unsaved: [unresolved]).first?.message, "unconfirmed")
        try store.finish(unresolved)
        try store.saveNotice(notice)
        let recent = try store.recentOperations()
        XCTAssertEqual(recent.count, 5)
        XCTAssertEqual(recent.first?.title, "打开终端于新标签页")
        XCTAssertEqual(recent.filter { $0.id == id }.count, 1)
        let confirmed = request(.init(application: .terminal, mode: .window))
        try store.finish(.init(id: confirmed.id, action: confirmed.action, status: .failed,
                               message: "failure with a path", terminalDirectory: root))
        try store.redactConfirmedResults()
        try store.saveNotice(.init(id: confirmed.id, failure: .init(.interrupted, "late")))
        try store.pruneOldRecords(now: Date().addingTimeInterval(8 * 24 * 3600))
        let reopened = try SharedStore(root: root)
        XCTAssertEqual(try reopened.recentOperations().map(\.id), [id])
        XCTAssertEqual(try reopened.result(id)?.terminalDirectory, root)
        XCTAssertNil(try reopened.result(confirmed.id)?.terminalDirectory)
        XCTAssertFalse(try reopened.claim(confirmed))
    }

    func testInterruptedTerminalKeepsItsOwnRecoveryDirectory() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try SharedStore(root: directory)
        let selection = TerminalSelection(application: .iTerm2, mode: .tab)
        let value = request(selection)
        XCTAssertTrue(try store.claim(value))
        try store.recordTerminalDirectory(directory, selection: selection, for: value.id)
        try store.recoverInterruptedRequests()
        let receipt = try store.result(value.id)
        XCTAssertEqual(receipt?.status, .unconfirmed)
        XCTAssertEqual(receipt?.terminalDirectory, directory)
        XCTAssertEqual(receipt?.terminal, selection)
        XCTAssertFalse(try store.claim(value))
    }

    func testLegacyReceiptSurvivesAndPendingRevealIsPreserved() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try SharedStore(root: root)
        let id = UUID()
        let old: [String: Any] = ["id": id.uuidString, "action": "createFile", "status": "succeeded",
                                  "outputURL": root.absoluteString, "message": "created", "completedAt": 0,
                                  "revealStatus": "pending"]
        let receipt = try JSONDecoder().decode(ActionResult.self, from: JSONSerialization.data(withJSONObject: old))
        try store.finish(receipt)
        try store.redactConfirmedResults()
        XCTAssertEqual(try store.recentOperations().first?.id, id)
        XCTAssertEqual(try store.result(id)?.outputURL, root)
    }

    func testCorruptDefaultTerminalDoesNotSilentlyResetToTerminal() throws {
        let original = try JSONSerialization.jsonObject(with: JSONEncoder().encode(MenuConfiguration())) as! [String: Any]
        for invalid in [NSNull(), "unknown"] as [Any] {
            var snapshot = original
            var preferences = snapshot["preferences"] as! [String: Any]
            preferences["defaultTerminal"] = invalid
            snapshot["preferences"] = preferences
            XCTAssertThrowsError(try JSONDecoder().decode(MenuConfiguration.self, from: JSONSerialization.data(withJSONObject: snapshot)))
        }
    }
}
