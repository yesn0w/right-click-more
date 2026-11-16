import XCTest
import Foundation
@testable import RightClickMoreCore

private struct FakeMetadata: MetadataReading {
    var node: NodeKind
    func kind(of url: URL) throws -> NodeKind { node }
}

private final class Collected<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [T] = []
    func append(_ value: T) { lock.lock(); defer { lock.unlock() }; values.append(value) }
    func all() -> [T] { lock.lock(); defer { lock.unlock() }; return values }
}

final class CoreTests: XCTestCase {
    private var temporary: URL!
    private let root = URL(fileURLWithPath: "/Users/example/Projects/Test", isDirectory: true)

    override func setUpWithError() throws {
        let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        temporary = project.appendingPathComponent(".build/TestFixtures/RCM-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let temporary { try FileManager.default.removeItem(at: temporary) }
    }

    private func snapshot(_ target: URL?, kind: MenuKind = .items, selected: [URL] = []) -> FinderContextSnapshot {
        FinderContextSnapshot(kind: kind, targetedURL: target, selectedURLs: selected)
    }

    private func request(id: UUID = UUID(), action: ActionKind = .createMarkdown) -> ActionRequest {
        ActionRequest(id: id, action: action, context: snapshot(root, kind: .container),
                      grant: DirectoryGrant(rootURL: root), configurationRevision: 1)
    }

    func testBlankAreaIgnoresStaleSelection() throws {
        let selection = root.appendingPathComponent("old.txt")
        let target = try ContextResolver.resolve(snapshot(root, kind: .container, selected: [selection]),
                    action: .createMarkdown, root: root, metadata: FakeMetadata(node: .directory))
        XCTAssertEqual(target, root)
    }

    func testOrdinaryFileCreatesInParentButCopiesItself() throws {
        let file = root.appendingPathComponent("a.txt")
        for action in [ActionKind.createMarkdown, .openTerminal] {
            XCTAssertEqual(try ContextResolver.resolve(snapshot(file), action: action, root: root,
                           metadata: FakeMetadata(node: .file)), root)
        }
        XCTAssertEqual(try ContextResolver.resolve(snapshot(file), action: .copyFullPath, root: root,
                       metadata: FakeMetadata(node: .file)), file)
    }

    func testFolderUsesItsInterior() throws {
        let folder = root.appendingPathComponent("nested")
        XCTAssertEqual(try ContextResolver.resolve(snapshot(folder), action: .createMarkdown, root: root,
                       metadata: FakeMetadata(node: .directory)), folder)
    }

    func testPackageNeverReceivesFilesInsideIt() throws {
        let package = root.appendingPathComponent("Sample.app")
        XCTAssertEqual(try ContextResolver.resolve(snapshot(package), action: .createMarkdown, root: root,
                       metadata: FakeMetadata(node: .package)), root)
        XCTAssertEqual(try ContextResolver.resolve(snapshot(package), action: .copyFullPath, root: root,
                       metadata: FakeMetadata(node: .package)), package)
    }

    func testMultiSelectionIsRejectedForEveryAction() {
        let first = root.appendingPathComponent("a")
        let second = root.appendingPathComponent("b")
        for action in ActionKind.allCases {
            XCTAssertThrowsError(try ContextResolver.resolve(snapshot(first, selected: [first, second]),
                                 action: action, root: root, metadata: FakeMetadata(node: .file)))
        }
    }

    func testRightClickedUnselectedItemWins() throws {
        let clicked = root.appendingPathComponent("clicked")
        let stale = [root.appendingPathComponent("a"), root.appendingPathComponent("b")]
        XCTAssertEqual(try ContextResolver.selectedTarget(snapshot(clicked, selected: stale)), clicked)
    }

    func testFinderItemMenuContainerTargetUsesItsSingleMenuSelection() throws {
        let file = root.appendingPathComponent("clicked.md")
        let captured = try ContextResolver.capture(kind: .items, targetedURL: root, selectedURLs: [file])
        XCTAssertEqual(try ContextResolver.resolve(captured, action: .copyFullPath, root: root,
                       metadata: FakeMetadata(node: .file)), file)
    }

    func testFinderContainerTargetWithMultipleMenuItemsIsRejected() {
        XCTAssertThrowsError(try ContextResolver.capture(kind: .items, targetedURL: root,
                             selectedURLs: [root.appendingPathComponent("a"), root.appendingPathComponent("b")]))
    }

    func testCaptureDoesNotReplaceExplicitRightClickedTargetWithUnrelatedSelection() throws {
        let clicked = root.appendingPathComponent("clicked")
        let captured = try ContextResolver.capture(kind: .items, targetedURL: clicked,
                          selectedURLs: [root.appendingPathComponent("old")])
        XCTAssertEqual(captured.targetedURL, clicked)
    }

    func testMissingTargetDoesNotUseSelectionAsFallback() {
        XCTAssertThrowsError(try ContextResolver.selectedTarget(snapshot(nil, selected: [root])))
    }

    func testScopeComparisonDoesNotAcceptSiblingPrefix() {
        XCTAssertFalse(ContextResolver.contains(URL(fileURLWithPath: root.path + "-outside/a"), in: root))
        XCTAssertFalse(ContextResolver.contains(URL(fileURLWithPath: root.path + "/../outside"), in: root))
        XCTAssertTrue(ContextResolver.contains(root.appendingPathComponent("a"), in: root))
    }

    func testFilesystemRootIsAnAllowedGrant() throws {
        let diskRoot = URL(fileURLWithPath: "/", isDirectory: true)
        XCTAssertNoThrow(try ScopePolicy.validateRoot(diskRoot))
        XCTAssertTrue(ContextResolver.contains(root.appendingPathComponent("note.md"), in: diskRoot))
        XCTAssertFalse(ScopePolicy.isExcludedPath(root))
    }

    func testRootGrantDoesNotPermitExcludedLocationsForAnyAction() {
        for path in ["/System", "/System/Volumes/Data/Users/example/note.md", "/Library", "/private/tmp",
                     "/Volumes/External/note.md", "/Volumes/SMB", "/Users/example/Library",
                     "/Users/example/Library/CloudStorage/drive/note.md", "/Users/example/.Trash/note.md",
                     "/Users/another/Library/Mobile Documents", "/Users/example/Dropbox/note.md",
                     "/Users/example/OneDrive - Example/note.md"] {
            let url = URL(fileURLWithPath: path)
            XCTAssertTrue(ScopePolicy.isExcludedPath(url), path)
            for action in ActionKind.allCases {
                XCTAssertThrowsError(try ScopePolicy.validateActionTarget(url, action: action), path)
            }
        }
    }

    func testOrdinaryDirectoriesAreNotExcludedBySimilarNames() {
        for path in ["/", "/Users/example", "/Users/example/Documents", "/Users/example/DropboxNotes",
                     "/Users/example/Projects/Library", "/Applications", "/Users/Shared"] {
            XCTAssertFalse(ScopePolicy.isExcludedPath(URL(fileURLWithPath: path)), path)
        }
    }

    func testRootGrantCanCreateInOrdinaryNestedDirectory() throws {
        let diskRoot = URL(fileURLWithPath: "/", isDirectory: true)
        let nested = temporary.appendingPathComponent("ordinary/nested", isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        try ScopePolicy.validateActionTarget(nested, action: .createMarkdown)
        let output = try FileService.createMarkdown(in: nested, root: diskRoot, requestID: UUID())
        XCTAssertEqual(output.deletingLastPathComponent(), nested)
        XCTAssertEqual(try Data(contentsOf: output), FileService.markdown)
    }

    func testRootGrantCopyStillPreservesLexicalSymlinkPath() throws {
        let link = temporary.appendingPathComponent("outside-link")
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "/System")
        XCTAssertNoThrow(try ScopePolicy.validateActionTarget(link, action: .copyFullPath))
        XCTAssertThrowsError(try ScopePolicy.validateActionTarget(link, action: .openTerminal))
    }

    func testLinkAndAliasCanOnlyCopyTheirOwnPath() throws {
        for node in [NodeKind.symbolicLink, .alias] {
            let link = root.appendingPathComponent("shortcut")
            XCTAssertEqual(try ContextResolver.resolve(snapshot(link), action: .copyFullPath, root: root,
                           metadata: FakeMetadata(node: node)), link)
            XCTAssertThrowsError(try ContextResolver.resolve(snapshot(link), action: .createMarkdown, root: root,
                                 metadata: FakeMetadata(node: node)))
            XCTAssertThrowsError(try ContextResolver.resolve(snapshot(link), action: .openTerminal, root: root,
                                 metadata: FakeMetadata(node: node)))
        }
    }

    func testNonFileAndForeignHostURLsAreRejected() {
        XCTAssertThrowsError(try ContextResolver.selectedTarget(snapshot(URL(string: "https://example.com/a"))))
        XCTAssertThrowsError(try ContextResolver.selectedTarget(snapshot(URL(string: "file://server/a"))))
    }

    func testInvalidContainerAndOutsideScopeAreRejected() {
        XCTAssertThrowsError(try ContextResolver.resolve(snapshot(root, kind: .container), action: .copyFullPath,
                             root: root, metadata: FakeMetadata(node: .package)))
        XCTAssertThrowsError(try ContextResolver.resolve(snapshot(URL(fileURLWithPath: "/outside/a")),
                             action: .copyFullPath, root: root, metadata: FakeMetadata(node: .file)))
    }

    func testWakeURLAllowsOnlyUUIDWithoutArguments() {
        let id = UUID()
        XCTAssertEqual(WakeURL.parse(WakeURL.make(id)), id)
        for raw in [
            "rightclickmore://execute/\(id)?path=/etc/passwd",
            "rightclickmore://execute/\(id)#create",
            "rightclickmore://execute/\(id)/",
            "rightclickmore://execute/../../file",
            "rightclickmore://user@execute/\(id)",
            "rightclickmore://execute:1/\(id)",
            "https://execute/\(id)"
        ] {
            XCTAssertNil(WakeURL.parse(URL(string: raw)!))
        }
    }

    func testGrantRemovalOrRevisionChangeInvalidatesRequest() throws {
        let grant = DirectoryGrant(rootURL: root)
        let value = ActionRequest(action: .createMarkdown, context: snapshot(root, kind: .container),
                                  grant: grant, configurationRevision: 4)
        XCTAssertNoThrow(try value.validate(expectedID: value.id, configuration: .init(revision: 4, grant: grant)))
        XCTAssertThrowsError(try value.validate(expectedID: value.id, configuration: .init(revision: 5, grant: grant)))
        XCTAssertThrowsError(try value.validate(expectedID: value.id, configuration: .init(revision: 5, grant: nil)))
        XCTAssertThrowsError(try value.validate(expectedID: UUID(), configuration: .init(revision: 4, grant: grant)))
    }

    func testOldRequestExpiresInsteadOfExecutingOnLaterLaunch() {
        let grant = DirectoryGrant(rootURL: root)
        let past = Date().addingTimeInterval(-600)
        let value = ActionRequest(action: .createMarkdown,
                    context: FinderContextSnapshot(kind: .container, targetedURL: root, selectedURLs: [], capturedAt: past),
                    grant: grant, configurationRevision: 1, createdAt: past)
        XCTAssertThrowsError(try value.validate(expectedID: value.id, configuration: .init(revision: 1, grant: grant)))
    }

    func testMenuHasOneBrandRootAndNoFourthLevel() {
        let menu = MenuEntry.s0
        XCTAssertEqual(menu.title, "Right Click More")
        XCTAssertNil(menu.action)
        XCTAssertEqual(menu.children.map(\.title), ["新建文件", "在此打开终端", "复制完整路径"])
        XCTAssertEqual(menu.children[0].children.map(\.action), [.createMarkdown])
        XCTAssertEqual(menu.children[1].action, .openTerminal)
        XCTAssertEqual(menu.children[2].action, .copyFullPath)
        XCTAssertTrue(menu.children.flatMap(\.children).allSatisfy { $0.children.isEmpty })
    }

    func testTwentyCreationsPreserveExistingFileAndProduceValidMarkdown() throws {
        let existing = temporary.appendingPathComponent("未命名.md")
        let original = Data("keep me".utf8)
        try original.write(to: existing)
        var outputs = Set<URL>()
        for _ in 0..<20 {
            let output = try FileService.createMarkdown(in: temporary, root: temporary, requestID: UUID())
            XCTAssertEqual(try Data(contentsOf: output), Data("# 标题\n".utf8))
            outputs.insert(output)
        }
        XCTAssertEqual(outputs.count, 20)
        XCTAssertEqual(try Data(contentsOf: existing), original)
        let names = try FileManager.default.contentsOfDirectory(atPath: temporary.path)
        XCTAssertEqual(names.count, 21)
        XCTAssertFalse(names.contains { $0.hasSuffix(".tmp") })
    }

    func testConcurrentCreationsNeverOverwriteEachOther() throws {
        let outputs = Collected<URL>()
        let errors = Collected<String>()
        DispatchQueue.concurrentPerform(iterations: 20) { _ in
            do { outputs.append(try FileService.createMarkdown(in: temporary, root: temporary, requestID: UUID())) }
            catch { errors.append(error.localizedDescription) }
        }
        XCTAssertTrue(errors.all().isEmpty, errors.all().joined(separator: ", "))
        XCTAssertEqual(Set(outputs.all()).count, 20)
        for output in outputs.all() { XCTAssertEqual(try Data(contentsOf: output), FileService.markdown) }
    }

    func testExistingDestinationSymlinkIsNotFollowedOrReplaced() throws {
        let original = temporary.appendingPathComponent("original.txt")
        try Data("original".utf8).write(to: original)
        let link = temporary.appendingPathComponent("未命名.md")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: original)
        let output = try FileService.createMarkdown(in: temporary, root: temporary, requestID: UUID())
        XCTAssertEqual(output.lastPathComponent, "未命名 2.md")
        XCTAssertEqual(try Data(contentsOf: original), Data("original".utf8))
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link.path), original.path)
    }

    func testDirectorySymlinkCannotEscapeGrant() throws {
        let inside = temporary.appendingPathComponent("inside")
        let outside = temporary.appendingPathComponent("outside")
        try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let link = inside.appendingPathComponent("escape")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        XCTAssertThrowsError(try FileService.createMarkdown(in: link, root: inside, requestID: UUID()))
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: outside.path).isEmpty)
    }

    func testFailedPrecommitLeavesNoOutputOrTemporaryFile() throws {
        XCTAssertThrowsError(try FileService.createMarkdown(in: temporary, root: temporary, requestID: UUID()) { _ in
            throw AppFailure(.io, "injected")
        })
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: temporary.path).isEmpty)
    }

    func testDeletedDirectoryFailsWithoutWritingElsewhere() throws {
        let gone = temporary.appendingPathComponent("gone")
        try FileManager.default.createDirectory(at: gone, withIntermediateDirectories: true)
        try FileManager.default.removeItem(at: gone)
        XCTAssertThrowsError(try FileService.createMarkdown(in: gone, root: temporary, requestID: UUID()))
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: temporary.path).isEmpty)
    }

    func testRequestReceiptSurvivesReopenAndPreventsRepeatClaim() throws {
        let store = try SharedStore(root: temporary)
        let value = request()
        try store.enqueue(value)
        XCTAssertTrue(try store.claim(value))
        XCTAssertFalse(try store.claim(value))
        let result = ActionResult(id: value.id, action: value.action, status: .succeeded, message: "done")
        try store.finish(result)
        let reopened = try SharedStore(root: temporary)
        XCTAssertEqual(try reopened.result(value.id)?.status, .succeeded)
        XCTAssertFalse(try reopened.claim(value))
        XCTAssertThrowsError(try reopened.request(value.id))
    }

    func testMultipleStoreInstancesCanClaimOnlyOnce() throws {
        let first = try SharedStore(root: temporary)
        let second = try SharedStore(root: temporary)
        let value = request()
        try first.enqueue(value)
        let answers = Collected<Bool>()
        let errors = Collected<String>()
        DispatchQueue.concurrentPerform(iterations: 20) { index in
            do { answers.append(try (index % 2 == 0 ? first : second).claim(value)) }
            catch { errors.append(error.localizedDescription) }
        }
        XCTAssertTrue(errors.all().isEmpty)
        XCTAssertEqual(answers.all().filter { $0 }.count, 1)
    }

    func testCrashAfterCommitDoesNotCreateAnotherFile() throws {
        let queue = temporary.appendingPathComponent("queue")
        let files = temporary.appendingPathComponent("files")
        try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
        let store = try SharedStore(root: queue)
        let value = request()
        try store.enqueue(value)
        XCTAssertTrue(try store.claim(value))
        let output = try FileService.createMarkdown(in: files, root: files, requestID: value.id) {
            try store.recordProposedOutput($0, for: value.id)
        }
        let restarted = try SharedStore(root: queue)
        try restarted.recoverInterruptedRequests()
        XCTAssertEqual(try restarted.result(value.id)?.status, .unconfirmed)
        XCTAssertFalse(try restarted.claim(value))
        XCTAssertEqual(try Data(contentsOf: output), FileService.markdown)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: files.path).count, 1)
    }

    func testStartupScopeMigrationAndRequestInvalidation() throws {
        let legacy = DirectoryGrant(rootURL: root)
        let scopes: [DirectoryGrant?] = [nil, DirectoryGrant(rootURL: ScopePolicy.startupDisk), legacy]
        for index in 0...3 {
            let store = try SharedStore(root: temporary.appendingPathComponent("scope-\(index)"))
            if index < scopes.count {
                var json: [String: Any] = ["schemaVersion": 1, "revision": 8]
                if let grant = scopes[index] {
                    json["grant"] = ["id": grant.id.uuidString, "rootURL": grant.rootURL.absoluteString]
                }
                try JSONSerialization.data(withJSONObject: json).write(to: store.root.appendingPathComponent("scope.json"))
                XCTAssertThrowsError(try store.configuration())
            }
            try store.prepareStartupDiskScope()
            let current = try store.configuration()
            XCTAssertEqual(try current.startupDiskRoot(), ScopePolicy.startupDisk)
            XCTAssertEqual(current.revision, index < scopes.count ? 9 : 1)
            try store.prepareStartupDiskScope()
            XCTAssertEqual(try store.configuration(), current)
            let original = ActionRequest(action: .copyFullPath, context: snapshot(root), grant: legacy, configurationRevision: 8)
            var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(original)) as! [String: Any]
            json["schemaVersion"] = 1
            let old = try JSONDecoder().decode(ActionRequest.self, from: JSONSerialization.data(withJSONObject: json))
            XCTAssertThrowsError(try old.validate(expectedID: old.id, configuration: current))
        }
    }

    func testConfigurationAtomicReplacementIsReadable() throws {
        let store = try SharedStore(root: temporary)
        XCTAssertNil(try store.configuration().grant)
        let grant = DirectoryGrant(rootURL: root)
        try store.saveConfiguration(.init(revision: 1, grant: grant))
        XCTAssertEqual(try SharedStore(root: temporary).configuration().grant, grant)
        try store.saveConfiguration(.init(revision: 2, grant: nil))
        XCTAssertEqual(try store.configuration().revision, 2)
        XCTAssertNil(try store.configuration().grant)
    }

    func testRedactionPreservesDeduplicationReceipt() throws {
        let store = try SharedStore(root: temporary)
        let value = request()
        try store.finish(.init(id: value.id, action: .createMarkdown, status: .succeeded,
                               outputURL: root.appendingPathComponent("note.md"), message: "created"))
        try store.redactConfirmedResults()
        XCTAssertNil(try store.result(value.id)?.outputURL)
        XCTAssertFalse(try store.claim(value))
    }

    func testUnconfirmedRecoveryEvidenceIsNotPrunedAfterSevenDays() throws {
        let store = try SharedStore(root: temporary)
        let value = request()
        try store.finish(.init(id: value.id, action: .createMarkdown, status: .unconfirmed,
                              outputURL: root, message: "check before retry"))
        try store.pruneOldRecords(now: Date().addingTimeInterval(8 * 24 * 3600))
        XCTAssertEqual(try store.result(value.id)?.status, .unconfirmed)
        XCTAssertEqual(try store.result(value.id)?.outputURL, root)
        XCTAssertFalse(try store.claim(value))
    }

    func testDiagnosticRecordContainsNoPathOrFileContent() throws {
        let diagnostics = try Diagnostics(directory: temporary)
        let value = request()
        let result = ActionResult(id: value.id, action: .createMarkdown, status: .succeeded,
                                  outputURL: root.appendingPathComponent("secret.md"), message: "created")
        try diagnostics.record(result: result, startedAt: Date())
        let data = try Data(contentsOf: temporary.appendingPathComponent(value.id.uuidString + ".json"))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(object.keys), Set(["id", "action", "status", "elapsedMilliseconds", "version", "recordedAt"]))
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains(root.path))
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("# 标题"))
    }

    func testAtomicExclusiveWritePreservesExistingValue() throws {
        let file = temporary.appendingPathComponent("entry.json")
        try AtomicFile.write(Data("first".utf8), at: file, replacing: false)
        XCTAssertThrowsError(try AtomicFile.write(Data("second".utf8), at: file, replacing: false))
        XCTAssertEqual(try Data(contentsOf: file), Data("first".utf8))
    }
}
