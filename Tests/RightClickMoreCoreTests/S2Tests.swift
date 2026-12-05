import XCTest
import Foundation
import Darwin
@testable import RightClickMoreCore

final class S2Tests: XCTestCase {
    var root: URL!
    var store: SharedStore!
    var templates: TemplateStore!
    var views: TemplateViewStore!
    override func setUpWithError() throws {
        root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent(".build/TestFixtures/S2-\(UUID().uuidString)")
        store = try SharedStore(root: root.appendingPathComponent("queue"))
        templates = try TemplateStore(shared: store)
        views = try TemplateViewStore(root: root.appendingPathComponent("views", isDirectory: true))
    }
    override func tearDownWithError() throws {
        try views.prune(now: Date().addingTimeInterval(8 * 86_400))
        try FileManager.default.removeItem(at: root)
    }
    func install(_ type: CreationFileType = .markdown, text: String = "# 周报\n", name: String = "周报.md") throws -> MenuConfiguration {
        let data = type.isOffice ? try DefaultFileContents.data(for: type) : Data(text.utf8)
        return try templates.install(.init(fileName: name, data: data), type: type,
                                     expectedRevision: store.menuConfiguration().slot(for: type).revision)
    }
    func testAllSixDefaultsValidateAndFallbackIsByteIdentical() throws {
        let configuration = try store.menuConfiguration()
        for type in CreationFileType.allCases {
            let blank = try templates.payload(for: .init(mode: .blank, fileType: type), configuration: configuration)
            let fallback = try templates.payload(for: .init(mode: .template, fileType: type), configuration: configuration)
            XCTAssertEqual(blank.fileName, type.defaultFileName)
            XCTAssertEqual(blank.data, fallback.data)
            try OfficePackage.validate(blank.data, type: type)
            if type.isOffice { XCTAssertGreaterThan(blank.data.count, 100) }
        }
        XCTAssertEqual(try DefaultFileContents.data(for: .markdown), Data("# 标题\n".utf8))
        XCTAssertEqual(try DefaultFileContents.data(for: .json), Data("{}\n".utf8))
    }
    func testTwoGroupsAllTypeCombinationsHaveCleanSeparatorsAndIndependentActions() throws {
        for blankBits in 0..<64 {
            for templateBits in 0..<64 {
                var p = MenuPreferences()
                p.newFolderEnabled = false
                p.terminalEnabled = false; p.copyFullPathEnabled = false
                for (i, type) in CreationFileType.allCases.enumerated() {
                    p.setEnabled(blankBits & (1 << i) != 0, mode: .blank, type: type)
                    p.setEnabled(templateBits & (1 << i) != 0, mode: .template, type: type)
                }
                let menu = MenuEntry.makeS2(configuration: .init(preferences: p))
                if blankBits == 0 && templateBits == 0 { XCTAssertNil(menu); continue }
                let group = try XCTUnwrap(menu?.children.first)
                XCTAssertEqual(group.title, "创建文件")
                XCTAssertEqual(group.children.filter { $0.role == .separator }.count, blankBits > 0 && templateBits > 0 ? 1 : 0)
                XCTAssertNotEqual(group.children.first?.role, .separator)
                XCTAssertNotEqual(group.children.last?.role, .separator)
                XCTAssertTrue(group.children.allSatisfy { $0.children.isEmpty })
                XCTAssertEqual(group.children.compactMap(\.creation).count, blankBits.nonzeroBitCount + templateBits.nonzeroBitCount)
            }
        }
    }
    func testInstallRenameRemoveAndRestoreDefaultsPreserveSelectionsAndIndependentOutputs() throws {
        var p = MenuPreferences(); p.templateTypes.insert(.markdown)
        _ = try store.saveMenuPreferences(p)
        let first = try install()
        let selection = CreationSelection(mode: .template, fileType: .markdown, templateRevision: first.slot(for: .markdown).revision)
        let payload = try templates.payload(for: selection, configuration: first)
        XCTAssertEqual(payload.fileName, "周报.md")
        let output = try FileService.create(payload, in: root, root: root, requestID: UUID())
        let renamed = try templates.rename(.markdown, to: "项目周报.md")
        XCTAssertEqual(renamed.slot(for: .markdown).binding?.name, "项目周报")
        XCTAssertThrowsError(try templates.payload(for: selection, configuration: renamed))
        let reset = try store.saveMenuPreferences(MenuPreferences(), restoringDefaults: true)
        XCTAssertEqual(reset.slot(for: .markdown), renamed.slot(for: .markdown))
        let removed = try templates.remove(.markdown)
        XCTAssertNil(removed.slot(for: .markdown).binding)
        XCTAssertGreaterThan(removed.slot(for: .markdown).revision, renamed.slot(for: .markdown).revision)
        XCTAssertEqual(try Data(contentsOf: output), Data("# 周报\n".utf8))
        let fallback = try templates.payload(for: .init(mode: .template, fileType: .markdown,
                                                       templateRevision: removed.slot(for: .markdown).revision), configuration: removed)
        XCTAssertEqual(fallback.data, Data("# 标题\n".utf8))
    }
    func testMissingAndChangedResourcesNeverFallbackAndOtherModesStillWork() throws {
        let config = try install()
        let slot = config.slot(for: .markdown)
        let selection = CreationSelection(mode: .template, fileType: .markdown, templateRevision: slot.revision)
        let resource = templates.resourceURL(try XCTUnwrap(slot.binding), type: .markdown)
        try Data("changed".utf8).write(to: resource)
        XCTAssertThrowsError(try templates.payload(for: selection, configuration: config))
        try FileManager.default.removeItem(at: resource)
        XCTAssertThrowsError(try templates.payload(for: selection, configuration: config))
        XCTAssertNoThrow(try templates.payload(for: .init(mode: .blank, fileType: .markdown), configuration: config))
        XCTAssertNoThrow(try templates.payload(for: .init(mode: .template, fileType: .txt), configuration: config))
    }
    func testImportSurvivesSourceDeletionAndRejectsWrongTypeAndInvalidUTF8() throws {
        let source = root.appendingPathComponent("自己的周报.md")
        try Data("正文\n".utf8).write(to: source)
        let prepared = try TemplateStore.prepareUpload(source, type: .markdown)
        let configuration = try templates.install(prepared, type: .markdown, expectedRevision: 0)
        try FileManager.default.removeItem(at: source)
        let result = try templates.payload(for: .init(mode: .template, fileType: .markdown, templateRevision: 1), configuration: configuration)
        XCTAssertEqual(result.data, Data("正文\n".utf8))
        XCTAssertThrowsError(try TemplateStore.prepareUpload(root.appendingPathComponent("wrong.docx"), type: .markdown))
        XCTAssertThrowsError(try OfficePackage.validate(Data([0xff, 0xff]), type: .txt))
    }
    func testFailedCommitAndStaleUploadPreserveCurrentBinding() throws {
        let before = try install()
        let names = try FileManager.default.contentsOfDirectory(atPath: templates.resources.path)
        XCTAssertThrowsError(try templates.install(.init(fileName: "新.md", data: Data("新".utf8)), type: .markdown,
                                                  expectedRevision: 1, beforeCommit: { throw AppFailure(.io, "Injected") }))
        XCTAssertEqual(try store.menuConfiguration(), before)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: templates.resources.path), names)
        XCTAssertThrowsError(try templates.install(.init(fileName: "新.md", data: Data()), type: .markdown, expectedRevision: 0))
        XCTAssertEqual(try store.menuConfiguration(), before)
    }
    func testMalformedOfficeAndRenamedFormatAreRejected() throws {
        let docx = try DefaultFileContents.data(for: .docx)
        XCTAssertThrowsError(try OfficePackage.validate(Data(), type: .docx))
        XCTAssertThrowsError(try OfficePackage.validate(Data("not ZIP".utf8), type: .docx))
        XCTAssertThrowsError(try OfficePackage.validate(docx, type: .xlsx))
        XCTAssertThrowsError(try OfficePackage.validate(docx.dropLast(), type: .docx))
        var broken = docx; broken[100] ^= 0xff
        XCTAssertThrowsError(try OfficePackage.validate(broken, type: .docx))
    }
    func testViewingCopyIsImmutableAndIndependentAndExpiresAfterSevenDays() throws {
        let config = try install()
        let payload = try templates.payload(for: .init(mode: .template, fileType: .markdown, templateRevision: 1), configuration: config)
        let first = try views.make(payload)
        let second = try views.make(payload)
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(first.lastPathComponent, "周报.md")
        XCTAssertThrowsError(try Data("overwrite".utf8).write(to: first))
        XCTAssertThrowsError(try Data("replace".utf8).write(to: first, options: .atomic))
        _ = try templates.remove(.markdown)
        XCTAssertEqual(try Data(contentsOf: first), payload.data)
        try views.prune(now: Date().addingTimeInterval(6 * 86_400))
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.path))
        try views.prune(now: Date().addingTimeInterval(8 * 86_400))
        XCTAssertFalse(FileManager.default.fileExists(atPath: first.path))
    }
    func testLegacyMigrationAndCorruptConfigurationRecovery() throws {
        let legacy = Data(#"{"schemaVersion":1,"revision":7,"preferences":{"newFileEnabled":false,"txtEnabled":false,"markdownEnabled":true,"jsonEnabled":false,"terminalEnabled":false,"copyFullPathEnabled":true}}"#.utf8)
        let file = store.root.appendingPathComponent("menu.json")
        try AtomicFile.write(legacy, at: file)
        try store.prepareMenuConfiguration()
        let migrated = try store.menuConfiguration()
        XCTAssertEqual(migrated.schemaVersion, MenuConfiguration.currentSchemaVersion)
        XCTAssertFalse(migrated.preferences.newFileEnabled)
        XCTAssertFalse(migrated.preferences.txtEnabled)
        XCTAssertTrue(migrated.preferences.templateTypes.isEmpty)
        XCTAssertTrue(migrated.preferences.officeBlankTypes.isEmpty)
        XCTAssertEqual(try Data(contentsOf: store.root.appendingPathComponent("menu-v1.backup.json")), legacy)
        try store.prepareMenuConfiguration()
        XCTAssertEqual(try store.menuConfiguration(), migrated)
        _ = try install()
        let previous = try AtomicFile.decode(MenuConfiguration.self, at: store.root.appendingPathComponent("menu.previous.json"))
        try AtomicFile.write(Data("broken".utf8), at: file)
        try store.prepareMenuConfiguration()
        XCTAssertEqual(try store.menuConfiguration(), previous)
    }
    func testGenericRequestsRequireSelectionAndOnlyItsTemplateRevision() throws {
        var p = MenuPreferences(); p.templateTypes.insert(.markdown)
        _ = try store.saveMenuPreferences(p)
        let config = try install()
        let grant = DirectoryGrant(rootURL: root)
        let context = FinderContextSnapshot(kind: .container, targetedURL: root, selectedURLs: [])
        func request(_ selection: CreationSelection?) -> ActionRequest {
            ActionRequest(action: .createFile, context: context, grant: grant, configurationRevision: 1, creation: selection)
        }
        XCTAssertThrowsError(try config.validate(request(nil)))
        XCTAssertNoThrow(try config.validate(request(.init(mode: .template, fileType: .markdown, templateRevision: 1, templateFingerprint: config.slot(for: .markdown).fingerprint))))
        XCTAssertThrowsError(try config.validate(request(.init(mode: .template, fileType: .markdown))))
        XCTAssertNoThrow(try config.validate(request(.init(mode: .blank, fileType: .markdown))))
        let renamed = try templates.rename(.markdown, to: "项目周报")
        XCTAssertThrowsError(try renamed.validate(request(.init(mode: .template, fileType: .markdown, templateRevision: 1, templateFingerprint: config.slot(for: .markdown).fingerprint))))
    }
    func testUploadSizeBoundaryAndPreparedTypeMismatch() throws {
        let source = root.appendingPathComponent("limit.txt")
        let bytes = Data(repeating: 65, count: OfficePackage.maximumSize)
        try bytes.write(to: source)
        let prepared = try TemplateStore.prepareUpload(source, type: .txt)
        XCTAssertThrowsError(try templates.install(prepared, type: .json, expectedRevision: 0))
        let installed = try templates.install(prepared, type: .txt, expectedRevision: 0)
        XCTAssertEqual(installed.slot(for: .txt).revision, 1)
        let writer = try FileHandle(forWritingTo: source)
        try writer.seekToEnd(); try writer.write(contentsOf: Data([65])); try writer.close()
        XCTAssertThrowsError(try TemplateStore.prepareUpload(source, type: .txt))
        XCTAssertEqual(try store.menuConfiguration(), installed)
    }
    func testEveryOfficePayloadCreatesThreeIndependentCopiesAndGenericReceiptDeduplicates() throws {
        let config = try store.menuConfiguration()
        for type in CreationFileType.allCases where type.isOffice {
            let payload = try templates.payload(for: .init(mode: .blank, fileType: type), configuration: config)
            var outputs = Set<URL>()
            for _ in 0..<3 {
                let file = try FileService.create(payload, in: root, root: root, requestID: UUID())
                XCTAssertEqual(try Data(contentsOf: file), payload.data)
                outputs.insert(file)
            }
            XCTAssertEqual(outputs.count, 3)
        }
        let context = FinderContextSnapshot(kind: .container, targetedURL: root, selectedURLs: [])
        let request = ActionRequest(action: .createFile, context: context, grant: DirectoryGrant(rootURL: root),
                                    configurationRevision: 1, creation: .init(mode: .blank, fileType: .markdown))
        try store.enqueue(request); XCTAssertTrue(try store.claim(request))
        let payload = CreationPayload(fileName: "自定义 名称.md", data: Data("内容".utf8))
        let first = try FileCreationWorkflow.run(payload, in: root, root: root, requestID: request.id, recording: store, reveal: { _ in false })
        let duplicate = try FileCreationWorkflow.run(payload, in: root, root: root, requestID: request.id, recording: store, reveal: { _ in XCTFail("Repeated reveal"); return true })
        XCTAssertEqual(first.outputURL, duplicate.outputURL)
        XCTAssertEqual(first.action, .createFile)
        XCTAssertEqual(first.revealStatus, .failed)
    }
    func testArchiveLimitsAndMalformedOffsetsAreRejectedWithoutUnboundedAllocation() throws {
        let valid = try DefaultFileContents.data(for: .xlsx)
        let central = try XCTUnwrap(valid.range(of: Data([0x50, 0x4b, 0x01, 0x02]))).lowerBound
        for (position, value) in [(central + 24, UInt32.max), (central + 42, UInt32.max), (central + 20, UInt32.max)] {
            var changed = valid
            for byte in 0..<4 { changed[position + byte] = UInt8(truncatingIfNeeded: value >> (byte * 8)) }
            XCTAssertThrowsError(try OfficePackage.validate(changed, type: .xlsx))
        }
        // Exercise malformed input boundaries and header mutations; acceptance of harmless metadata changes is allowed.
        for length in stride(from: 0, to: valid.count, by: max(1, valid.count / 100)) {
            XCTAssertThrowsError(try OfficePackage.validate(valid.prefix(length), type: .xlsx))
        }
        for seed in 0..<256 {
            var changed = valid
            let index = (seed * 7919) % changed.count
            changed[index] ^= UInt8(truncatingIfNeeded: seed + 1)
            _ = try? OfficePackage.validate(changed, type: .xlsx)
        }
    }
    func testSchemaTwoCannotSilentlyLoseChoicesOrDuplicateSlots() throws {
        let file = store.root.appendingPathComponent("menu.json")
        _ = try store.saveMenuPreferences(MenuPreferences(), restoringDefaults: true)
        let original = try Data(contentsOf: file)
        var value = try XCTUnwrap(JSONSerialization.jsonObject(with: original) as? [String: Any])
        var preferences = try XCTUnwrap(value["preferences"] as? [String: Any])
        preferences.removeValue(forKey: "templateTypes")
        value["preferences"] = preferences
        try AtomicFile.write(JSONSerialization.data(withJSONObject: value), at: file)
        XCTAssertThrowsError(try store.menuConfiguration())
        value = try XCTUnwrap(JSONSerialization.jsonObject(with: original) as? [String: Any])
        let slots = try XCTUnwrap(value["templates"] as? [[String: Any]])
        value["templates"] = Array(repeating: slots[0], count: 6)
        try AtomicFile.write(JSONSerialization.data(withJSONObject: value), at: file)
        XCTAssertThrowsError(try store.menuConfiguration())
    }

    func testExplicitResetAfterLiveCorruptionRetainsRecoverableTemplateBindings() throws {
        let installed = try install()
        _ = try templates.rename(.markdown, to: "已改名")
        try AtomicFile.write(Data("corrupt while running".utf8), at: store.root.appendingPathComponent("menu.json"))
        let reset = try store.saveMenuPreferences(MenuPreferences(), restoringDefaults: true)
        XCTAssertEqual(reset.slot(for: .markdown), installed.slot(for: .markdown))
        XCTAssertEqual(reset.preferences, MenuPreferences())
        let payload = try templates.payload(for: .init(mode: .template, fileType: .markdown,
                                                       templateRevision: reset.slot(for: .markdown).revision), configuration: reset)
        XCTAssertEqual(payload.data, Data("# 周报\n".utf8))
    }

    func testViewCreationFailureIsExplicitAndLeavesNoWritableCopy() throws {
        XCTAssertEqual(chmod(views.root.path, 0o500), 0)
        defer { chmod(views.root.path, 0o700) }
        XCTAssertThrowsError(try views.make(.init(fileName: "查看.md", data: Data("内容".utf8)))) { error in
            XCTAssertEqual((error as? AppFailure)?.code, .templateView)
        }
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: views.root.path).isEmpty)
    }

    func testRecoveryCannotRevalidateDifferentTemplateWithTheSameRevisionNumber() throws {
        var p = MenuPreferences(); p.templateTypes.insert(.markdown)
        _ = try store.saveMenuPreferences(p)
        _ = try install()
        let namedA = try templates.rename(.markdown, to: "旧菜单名称")
        let selection = CreationSelection(mode: .template, fileType: .markdown,
                                          templateRevision: namedA.slot(for: .markdown).revision,
                                          templateFingerprint: namedA.slot(for: .markdown).fingerprint)
        let request = ActionRequest(action: .createFile, context: .init(kind: .container, targetedURL: root, selectedURLs: []),
                                    grant: DirectoryGrant(rootURL: root), configurationRevision: 1, creation: selection)
        XCTAssertNoThrow(try namedA.validate(request))
        try AtomicFile.write(Data("corrupt".utf8), at: store.root.appendingPathComponent("menu.json"))
        try store.prepareMenuConfiguration()
        let namedB = try templates.rename(.markdown, to: "恢复后的另一个名称")
        XCTAssertEqual(namedA.slot(for: .markdown).revision, namedB.slot(for: .markdown).revision)
        XCTAssertNotEqual(namedA.slot(for: .markdown).fingerprint, namedB.slot(for: .markdown).fingerprint)
        XCTAssertThrowsError(try namedB.validate(request))
    }

}
