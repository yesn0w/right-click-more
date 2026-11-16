import XCTest
import Foundation
import Darwin
@testable import RightClickMoreCore

private struct S1Metadata: MetadataReading {
    let node: NodeKind
    func kind(of url: URL) throws -> NodeKind { node }
}

private final class S1Collected<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [T] = []
    func append(_ value: T) { lock.lock(); defer { lock.unlock() }; values.append(value) }
    func read() -> [T] { lock.lock(); defer { lock.unlock() }; return values }
}

private final class FaultingJournal: CreationRecording {
    let store: SharedStore
    let failingFinish: Int
    private var finishes = 0
    init(_ store: SharedStore, failingFinish: Int) { self.store = store; self.failingFinish = failingFinish }
    func result(_ id: UUID) throws -> ActionResult? { try store.result(id) }
    func recordProposedOutput(_ output: URL, for id: UUID) throws { try store.recordProposedOutput(output, for: id) }
    func finish(_ result: ActionResult) throws {
        finishes += 1
        if finishes == failingFinish { throw AppFailure(.io, "Injected receipt failure") }
        try store.finish(result)
    }
}

final class S1Tests: XCTestCase {
    private var temporary: URL!

    override func setUpWithError() throws {
        let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        temporary = project.appendingPathComponent(".build/TestFixtures/S1-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: temporary) }

    private func directory(_ name: String) throws -> URL {
        let url = temporary.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func claimedRequest(_ store: SharedStore, type: BuiltinFileType, root: URL) throws -> ActionRequest {
        let request = ActionRequest(action: type.action,
                                    context: .init(kind: .container, targetedURL: root, selectedURLs: []),
                                    grant: DirectoryGrant(rootURL: root), configurationRevision: 1)
        try store.enqueue(request)
        XCTAssertTrue(try store.claim(request))
        return request
    }

    func testFolderCreationSkipsFilesLinksAndDirectoriesAndReplaysReceipt() throws {
        let store = try SharedStore(root: temporary.appendingPathComponent("queue"))
        let target = try directory("target")
        let request = ActionRequest(action: .createFolder, context: .init(kind: .items, targetedURL: target, selectedURLs: [target]),
                                    grant: DirectoryGrant(rootURL: temporary), configurationRevision: 1)
        let base = "项目.v1"
        let file = target.appendingPathComponent(base)
        try Data([42]).write(to: file)
        try FileManager.default.createSymbolicLink(at: target.appendingPathComponent(base + " 2"), withDestinationURL: file)
        try FileManager.default.createDirectory(at: target.appendingPathComponent(base + " 3"), withIntermediateDirectories: false)
        XCTAssertTrue(try store.claim(request))
        let result = try FileCreationWorkflow.createFolder(named: base, in: target, root: temporary,
                                                          requestID: request.id, recording: store) { _ in true }
        let output = try XCTUnwrap(result.outputURL)
        XCTAssertEqual(output.lastPathComponent, base + " 4")
        XCTAssertEqual(try FileMetadataReader().kind(of: output), .directory)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: output.path).isEmpty)
        XCTAssertEqual(try Data(contentsOf: file), Data([42]))
        let replay = try FileCreationWorkflow.createFolder(named: base, in: target, root: temporary,
                                                          requestID: request.id, recording: store) { _ in
            XCTFail("Duplicate folder request reached Finder"); return false
        }
        XCTAssertEqual(replay.outputURL, output)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: target.path).count, 4)
    }

    func testFolderNameValidationProtectsSettingsAndCreation() throws {
        let store = try SharedStore(root: temporary.appendingPathComponent("queue"))
        let target = try directory("output")
        var prefs = MenuPreferences()
        prefs.defaultFolderName = "项目 👩‍💻"
        let saved = try store.saveMenuPreferences(prefs)
        for invalid in ["", "  ", ".", "..", "../outside", "a/b", "a:b", "a\0b", "a\nb", String(repeating: "目", count: 86)] {
            prefs.defaultFolderName = invalid
            XCTAssertThrowsError(try store.saveMenuPreferences(prefs))
            XCTAssertThrowsError(try FileService.createFolder(named: invalid, in: target, root: temporary))
        }
        XCTAssertEqual(try store.menuConfiguration(), saved)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: target.path).isEmpty)
    }

    func testThreeFormatsHaveExactContentsAndIndependentDefaultNames() throws {
        let expected: [BuiltinFileType: Data] = [.txt: Data(), .markdown: Data("# 标题\n".utf8), .json: Data("{}\n".utf8)]
        for type in BuiltinFileType.allCases {
            let output = try FileService.create(type, in: temporary, root: temporary, requestID: UUID())
            XCTAssertEqual(output.lastPathComponent, type.defaultFileName)
            XCTAssertEqual(try Data(contentsOf: output), expected[type])
            XCTAssertEqual(type.action.fileType, type)
        }
        XCTAssertEqual(try JSONSerialization.jsonObject(with: Data(contentsOf: temporary.appendingPathComponent("未命名.json"))) as? [String: String], [:])
    }

    func testAllFormatsResolveThreeContextsAndPackages() throws {
        let file = temporary.appendingPathComponent("source.txt")
        let folder = temporary.appendingPathComponent("folder", isDirectory: true)
        let package = temporary.appendingPathComponent("Example.app")
        for type in BuiltinFileType.allCases {
            for (kind, target, node, expected) in [(MenuKind.container, temporary!, NodeKind.directory, temporary!),
                                                  (.items, file, .file, temporary!),
                                                  (.items, folder, .directory, folder),
                                                  (.items, package, .package, temporary!)] {
                let snapshot = FinderContextSnapshot(kind: kind, targetedURL: target, selectedURLs: [])
                XCTAssertEqual(try ContextResolver.resolve(snapshot, action: type.action, root: temporary,
                                                           metadata: S1Metadata(node: node)), expected)
            }
        }
    }

    func testNineRealFilesystemContextAndFormatCombinationsCreateAtCapturedTarget() throws {
        for type in BuiltinFileType.allCases {
            for kind in ["blank", "file", "folder"] {
                let root = try directory("\(type.rawValue)-\(kind)")
                let target: URL
                let expected: URL
                switch kind {
                case "file":
                    target = root.appendingPathComponent("source.txt")
                    try Data("source".utf8).write(to: target)
                    expected = root
                case "folder":
                    target = root.appendingPathComponent("nested", isDirectory: true)
                    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
                    expected = target
                default: target = root; expected = root
                }
                let snapshot = FinderContextSnapshot(kind: kind == "blank" ? .container : .items,
                                                     targetedURL: target, selectedURLs: [])
                let destination = try ContextResolver.resolve(snapshot, action: type.action, root: root)
                let output = try FileService.create(type, in: destination, root: root, requestID: UUID())
                XCTAssertEqual(output.deletingLastPathComponent(), expected)
                XCTAssertEqual(try Data(contentsOf: output), type.content)
                if kind == "file" { XCTAssertEqual(try Data(contentsOf: target), Data("source".utf8)) }
            }
        }
    }

    func testTwentySequentialCreationsPerFormatDoNotOverwriteOriginals() throws {
        for type in BuiltinFileType.allCases {
            let root = try directory(type.rawValue)
            let original = root.appendingPathComponent(type.defaultFileName)
            let originalData = Data("Preserve this original".utf8)
            try originalData.write(to: original)
            for number in 2...21 {
                let output = try FileService.create(type, in: root, root: root, requestID: UUID())
                XCTAssertEqual(output.lastPathComponent, "未命名 \(number).\(type.fileExtension)")
                XCTAssertEqual(try Data(contentsOf: output), type.content)
            }
            XCTAssertEqual(try Data(contentsOf: original), originalData)
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.path).count, 21)
        }
    }

    func testTwentyConcurrentCreationsPerFormatAreCompleteAndUnique() throws {
        for type in BuiltinFileType.allCases {
            let root = try directory(type.rawValue)
            let outputs = S1Collected<URL>()
            let errors = S1Collected<String>()
            DispatchQueue.concurrentPerform(iterations: 20) { _ in
                do { outputs.append(try FileService.create(type, in: root, root: root, requestID: UUID())) }
                catch { errors.append(error.localizedDescription) }
            }
            XCTAssertTrue(errors.read().isEmpty)
            XCTAssertEqual(Set(outputs.read()).count, 20)
            for output in outputs.read() { XCTAssertEqual(try Data(contentsOf: output), type.content) }
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.path).count, 20)
        }
    }

    func testDirectoryAndSymlinkNameConflictsAreNeverReplacedForAnyFormat() throws {
        for type in BuiltinFileType.allCases {
            let root = try directory(type.rawValue)
            let original = root.appendingPathComponent("original")
            try Data("keep".utf8).write(to: original)
            try FileManager.default.createDirectory(at: root.appendingPathComponent(type.defaultFileName), withIntermediateDirectories: false)
            let link = root.appendingPathComponent("未命名 2.\(type.fileExtension)")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: original)
            let output = try FileService.create(type, in: root, root: root, requestID: UUID())
            XCTAssertEqual(output.lastPathComponent, "未命名 3.\(type.fileExtension)")
            XCTAssertEqual(try Data(contentsOf: original), Data("keep".utf8))
            XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link.path), original.path)
        }
    }

    func testCaseCollisionFollowsTheActualFilesystemWithoutOverwriting() throws {
        for type in BuiltinFileType.allCases {
            let root = try directory(type.rawValue)
            let original = root.appendingPathComponent("未命名.\(type.fileExtension.uppercased())")
            try Data("keep case".utf8).write(to: original)
            let collides = FileManager.default.fileExists(atPath: root.appendingPathComponent(type.defaultFileName).path)
            let output = try FileService.create(type, in: root, root: root, requestID: UUID())
            XCTAssertEqual(output.lastPathComponent, collides ? "未命名 2.\(type.fileExtension)" : type.defaultFileName)
            XCTAssertEqual(try Data(contentsOf: original), Data("keep case".utf8))
        }
    }

    func testAllFormatsCleanStagingOnPrecommitFailure() throws {
        for type in BuiltinFileType.allCases {
            XCTAssertThrowsError(try FileService.create(type, in: temporary, root: temporary, requestID: UUID()) { _ in
                throw AppFailure(.io, "Injected precommit failure")
            })
        }
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: temporary.path).isEmpty)
    }

    func testAll64MenuCombinationsHaveExactlyTheExpectedActionsAndDepth() {
        for bits in 0..<64 {
            var preferences = MenuPreferences()
            preferences.newFolderEnabled = false
            preferences.newFileEnabled = bits & 1 != 0
            preferences.txtEnabled = bits & 2 != 0
            preferences.markdownEnabled = bits & 4 != 0
            preferences.jsonEnabled = bits & 8 != 0
            preferences.terminalEnabled = bits & 16 != 0
            preferences.copyFullPathEnabled = bits & 32 != 0
            var expected: [ActionKind] = []
            if bits & 1 != 0 {
                if bits & 2 != 0 { expected.append(.createTXT) }
                if bits & 4 != 0 { expected.append(.createMarkdown) }
                if bits & 8 != 0 { expected.append(.createJSON) }
            }
            if bits & 16 != 0 { expected.append(.openTerminal) }
            if bits & 32 != 0 { expected.append(.copyFullPath) }
            let menu = MenuEntry.makeS1(preferences: preferences)
            XCTAssertEqual(menu == nil, expected.isEmpty, "combination \(bits)")
            guard let menu else { continue }
            XCTAssertEqual(menu.title, Product.name)
            XCTAssertNil(menu.action)
            let actions = menu.children.flatMap { entry in entry.action.map { [$0] } ?? entry.children.compactMap(\.action) }
            XCTAssertEqual(actions, expected, "combination \(bits)")
            XCTAssertTrue(menu.children.allSatisfy { $0.action != nil || !$0.children.isEmpty })
            XCTAssertTrue(menu.children.flatMap(\.children).allSatisfy { $0.children.isEmpty })
            for action in ActionKind.allCases { XCTAssertEqual(preferences.isEnabled(action), expected.contains(action)) }
        }
    }

    func testParentSwitchPreservesChildPreferencesAndUnrelatedActions() throws {
        var preferences = MenuPreferences()
        preferences.txtEnabled = false
        preferences.newFileEnabled = false
        XCTAssertThrowsError(try preferences.validate(.createJSON)) { XCTAssertEqual(($0 as? AppFailure)?.code, .featureDisabled) }
        XCTAssertNoThrow(try preferences.validate(.copyFullPath))
        preferences.newFileEnabled = true
        XCTAssertFalse(preferences.isEnabled(.createTXT))
        XCTAssertTrue(preferences.isEnabled(.createJSON))
    }

    func testMenuRoundTripAndResetPreserveGrantRevisionAndExistingRequest() throws {
        let store = try SharedStore(root: temporary)
        let grant = DirectoryGrant(rootURL: temporary)
        try store.saveConfiguration(.init(revision: 7, grant: grant))
        let scopeBefore = try Data(contentsOf: temporary.appendingPathComponent("scope.json"))
        let request = ActionRequest(action: .createJSON, context: .init(kind: .container, targetedURL: temporary, selectedURLs: []),
                                    grant: grant, configurationRevision: 7)
        XCTAssertEqual(try store.menuConfiguration(), MenuConfiguration())
        XCTAssertEqual(try store.saveMenuPreferences(MenuPreferences()).revision, 0)
        var preferences = MenuPreferences()
        preferences.terminalEnabled = false
        XCTAssertEqual(try store.saveMenuPreferences(preferences).revision, 1)
        XCTAssertEqual(try store.saveMenuPreferences(preferences).revision, 1)
        XCTAssertEqual(try SharedStore(root: temporary).menuConfiguration().preferences, preferences)
        XCTAssertNoThrow(try request.validate(expectedID: request.id, configuration: store.configuration()))
        XCTAssertNoThrow(try store.menuConfiguration().preferences.validate(request.action))
        XCTAssertEqual(try store.saveMenuPreferences(MenuPreferences(), restoringDefaults: true).revision, 2)
        XCTAssertEqual(try Data(contentsOf: temporary.appendingPathComponent("scope.json")), scopeBefore)
    }

    func testCorruptIncompleteAndFutureMenuConfigurationsFailClosedAndCanReset() throws {
        let store = try SharedStore(root: temporary)
        for data in [Data("broken".utf8), Data("{\"schemaVersion\":1,\"revision\":2,\"preferences\":{}}".utf8),
                     Data("{\"schemaVersion\":99,\"revision\":2,\"preferences\":{}}".utf8)] {
            try AtomicFile.write(data, at: temporary.appendingPathComponent("menu.json"))
            XCTAssertThrowsError(try store.menuConfiguration()) { XCTAssertEqual(($0 as? AppFailure)?.code, .menuConfiguration) }
            XCTAssertThrowsError(try store.saveMenuPreferences(MenuPreferences()))
            XCTAssertEqual(try store.saveMenuPreferences(MenuPreferences(), restoringDefaults: true).preferences, MenuPreferences())
        }
    }

    func testFailedMenuSaveLeavesPreviousCompleteFileAndNoTemporaryArtifacts() throws {
        let store = try SharedStore(root: temporary)
        var preferences = MenuPreferences()
        preferences.txtEnabled = false
        try store.saveMenuPreferences(preferences)
        let before = try Data(contentsOf: temporary.appendingPathComponent("menu.json"))
        XCTAssertEqual(chmod(temporary.path, 0o555), 0)
        defer { chmod(temporary.path, 0o755) }
        guard !FileManager.default.isWritableFile(atPath: temporary.path) else { throw XCTSkip("Current user bypasses directory write permissions") }
        XCTAssertThrowsError(try store.saveMenuPreferences(MenuPreferences()))
        XCTAssertEqual(try Data(contentsOf: temporary.appendingPathComponent("menu.json")), before)
        XCTAssertFalse(try FileManager.default.contentsOfDirectory(atPath: temporary.path).contains { $0.hasSuffix(".tmp") })
    }

    func testMultipleReadersSeeCompleteMenuSnapshotsDuringAtomicUpdates() throws {
        let writer = try SharedStore(root: temporary)
        let reader = try SharedStore(root: temporary)
        let errors = S1Collected<String>()
        DispatchQueue.concurrentPerform(iterations: 4) { worker in
            do {
                for index in 1...100 {
                    if worker == 0 {
                        var preferences = MenuPreferences()
                        preferences.txtEnabled = index.isMultiple(of: 2)
                        preferences.jsonEnabled = preferences.txtEnabled
                        try writer.saveMenuPreferences(preferences)
                    } else {
                        let snapshot = try reader.menuConfiguration()
                        if snapshot.preferences.txtEnabled != snapshot.preferences.jsonEnabled { errors.append("Torn snapshot") }
                    }
                }
            } catch { errors.append(error.localizedDescription) }
        }
        XCTAssertTrue(errors.read().isEmpty, errors.read().joined(separator: ", "))
    }

    func testMenuDirectoryMonitorReceivesUpdateWithoutPolling() throws {
        let store = try SharedStore(root: temporary)
        let updated = expectation(description: "Directory event loads menu snapshot")
        updated.assertForOverFulfill = false
        let monitor = try DirectoryMonitor(url: temporary) {
            if (try? store.menuConfiguration().preferences.txtEnabled) == false { updated.fulfill() }
        }
        var preferences = MenuPreferences()
        preferences.txtEnabled = false
        try store.saveMenuPreferences(preferences)
        wait(for: [updated], timeout: 2)
        withExtendedLifetime(monitor) {}
    }

    func testRevealFailureKeepsSuccessAndDuplicateRequestNeverCreatesAgain() throws {
        let files = try directory("files")
        let store = try SharedStore(root: directory("queue"))
        for type in BuiltinFileType.allCases {
            let request = try claimedRequest(store, type: type, root: files)
            let result = try FileCreationWorkflow.run(type, in: files, root: files, requestID: request.id, recording: store) { _ in false }
            XCTAssertEqual(result.status, .succeeded)
            XCTAssertEqual(result.revealStatus, .failed)
            XCTAssertEqual(try Data(contentsOf: XCTUnwrap(result.outputURL)), type.content)
            let duplicate = try FileCreationWorkflow.run(type, in: files, root: files, requestID: request.id, recording: store) { _ in
                XCTFail("Duplicate receipt must not replay presentation"); return true
            }
            XCTAssertEqual(duplicate.outputURL, result.outputURL)
            XCTAssertFalse(try store.claim(request))
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: files.path).count, 3)
    }

    func testCreationSuccessIsDurableBeforeFinderSelection() throws {
        let files = try directory("files")
        let store = try SharedStore(root: directory("queue"))
        let request = try claimedRequest(store, type: .txt, root: files)
        let result = try FileCreationWorkflow.run(.txt, in: files, root: files, requestID: request.id, recording: store) { output in
            XCTAssertEqual(try? store.result(request.id)?.status, .succeeded)
            XCTAssertEqual(try? store.result(request.id)?.revealStatus, .pending)
            XCTAssertTrue(FileManager.default.fileExists(atPath: output.path))
            return true
        }
        XCTAssertEqual(result.revealStatus, .selected)
    }

    func testFirstReceiptFailurePreservesClaimAndOutputForCrashRecovery() throws {
        let files = try directory("files")
        let store = try SharedStore(root: directory("queue"))
        let request = try claimedRequest(store, type: .json, root: files)
        XCTAssertThrowsError(try FileCreationWorkflow.run(.json, in: files, root: files, requestID: request.id,
                                                         recording: FaultingJournal(store, failingFinish: 1)) { _ in
            XCTFail("Do not select before saving a success receipt"); return true
        }) { error in
            XCTAssertTrue(error is CreationReceiptFailure)
            XCTAssertTrue(FileManager.default.fileExists(atPath: (error as! CreationReceiptFailure).outputURL.path))
        }
        XCTAssertNil(try store.result(request.id))
        try store.recoverInterruptedRequests()
        XCTAssertEqual(try store.result(request.id)?.status, .unconfirmed)
        XCTAssertFalse(try store.claim(request))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: files.path).count, 1)
    }

    func testRevealReceiptUpdateFailurePreservesPendingSuccessAndDeduplication() throws {
        let files = try directory("files")
        let store = try SharedStore(root: directory("queue"))
        let request = try claimedRequest(store, type: .markdown, root: files)
        let result = try FileCreationWorkflow.run(.markdown, in: files, root: files, requestID: request.id,
                                                  recording: FaultingJournal(store, failingFinish: 2)) { _ in false }
        XCTAssertEqual(result.status, .succeeded)
        XCTAssertEqual(result.revealStatus, .pending)
        XCTAssertEqual(try store.result(request.id)?.revealStatus, .pending)
        XCTAssertFalse(try store.claim(request))
        try store.recoverInterruptedRequests()
        XCTAssertEqual(try store.result(request.id)?.status, .succeeded)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: files.path).count, 1)
    }

    func testLegacyResultsAndConnectionsDecodeWithoutNewOptionalFields() throws {
        let result = ActionResult(id: UUID(), action: .createMarkdown, status: .succeeded, message: "legacy")
        try AtomicFile.save(result, at: temporary.appendingPathComponent("result.json"))
        XCTAssertNil(try AtomicFile.decode(ActionResult.self, at: temporary.appendingPathComponent("result.json")).revealStatus)
        let connection = ExtensionConnection(instanceID: UUID(), configurationRevision: 1)
        try AtomicFile.save(connection, at: temporary.appendingPathComponent("connection.json"))
        XCTAssertNil(try AtomicFile.decode(ExtensionConnection.self, at: temporary.appendingPathComponent("connection.json")).menuRevision)
        XCTAssertEqual(ActionKind.createMarkdown.rawValue, "createMarkdown")
    }
}
