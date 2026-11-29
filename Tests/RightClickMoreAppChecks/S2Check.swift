import AppKit
import SwiftUI
import RightClickMoreCore

@main @MainActor enum S2Check {
    static func require(_ value: Bool, _ message: String) { if !value { fatalError(message) } }
    static func waitFor(_ condition: () throws -> Bool) async throws {
        for _ in 0..<3000 {
            if try condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        fatalError("S2 asynchronous operation timed out")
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
        let files = fixture.appendingPathComponent("files", isDirectory: true)
        try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
        let model = AppModel(store: store)
        // C6: Verify the created item without opening its folder in Finder.
        model.revealCreatedItem = { FileManager.default.fileExists(atPath: $0.path) }
        let scope = try store.configuration()
        guard let grant = scope.grant else { fatalError("Startup scope missing") }
        let productionOpener = model.templateViewOpener
        let delegate = AppDelegate(model: model, showsInDock: false)
        app.delegate = delegate
        Task { @MainActor in
            do {
                model.selectedSection = .newFile
                require(model.menuConfiguration?.preferences.templateTypes.isEmpty == true, "Unexpected template defaults")
                for type in CreationFileType.allCases {
                    model.setCreationType(type, mode: .template, enabled: true)
                    model.setCreationType(type, mode: .blank, enabled: true)
                }
                require(model.menuConfiguration?.preferences.templateTypes.count == 6, "Independent type save failed")
                let original = files.appendingPathComponent("周报.md")
                try Data("# 本周工作\n\n原始模板内容\n".utf8).write(to: original)
                try model.commitTemplateUpload(TemplateStore.prepareUpload(original, type: .markdown), type: .markdown, expectedRevision: 0)
                let uploaded = try store.menuConfiguration()
                require(uploaded.preferences.templateTypes.count == 6, "Upload changed type choices")
                try FileManager.default.removeItem(at: original)
                require(model.renameTemplate(.markdown, to: "项目周报", confirmsHidden: false), "Rename did not save")
                require(model.menuConfiguration?.slot(for: .markdown).binding?.name == "项目周报", "Wrong saved name")
                let committed = model.menuConfiguration
                require(!model.renameTemplate(.markdown, to: "../bad", confirmsHidden: false), "Invalid rename accepted")
                require(model.menuConfiguration == committed, "Failed rename changed stored state")
                var viewed: URL?
                model.templateViewOpener = { url, completion in viewed = url; completion(nil) }
                model.viewTemplate(.markdown)
                try await waitFor { viewed != nil && model.busyTemplateTypes.isEmpty }
                let snapshot = viewed!
                require(snapshot.lastPathComponent == "项目周报.md", "View ignored saved name")
                require(try Data(contentsOf: snapshot) == Data("# 本周工作\n\n原始模板内容\n".utf8), "View lost source-independent content")
                var writeRejected = false
                do { try Data("overwrite".utf8).write(to: snapshot, options: .atomic) } catch { writeRejected = true }
                require(writeRejected, "View copy can be atomically replaced")
                let viewsRoot = store.root.appendingPathComponent("template-views")
                var unsafeOpenCalled = false
                model.templateViewOpener = { _, completion in unsafeOpenCalled = true; completion(nil) }
                require(chmod(viewsRoot.path, 0o500) == 0, "Cannot inject view directory write failure")
                model.viewTemplate(.markdown)
                try await waitFor { model.busyTemplateTypes.isEmpty }
                require(chmod(viewsRoot.path, 0o700) == 0, "Cannot restore view directory")
                require(!unsafeOpenCalled && model.templateMessage?.contains("无法创建或保护") == true,
                        "Failed copy protection did not stop the external opener")
                model.templateViewOpener = { _, completion in completion(AppFailure(.templateView, "模拟默认程序打开失败")) }
                model.viewTemplate(.markdown)
                try await waitFor { model.templateMessage?.contains("模拟默认程序") == true }
                model.removeTemplate(.markdown)
                require(model.menuConfiguration?.slot(for: .markdown).binding == nil, "Removal did not clear binding")
                require(model.menuConfiguration?.preferences.templateTypes.contains(.markdown) == true, "Removal unchecked type")
                require(try Data(contentsOf: snapshot) == Data("# 本周工作\n\n原始模板内容\n".utf8), "Removal changed open snapshot")
                let sourceAgain = files.appendingPathComponent("新的周报.md")
                try Data("# 新模板\n".utf8).write(to: sourceAgain)
                try model.commitTemplateUpload(TemplateStore.prepareUpload(sourceAgain, type: .markdown), type: .markdown,
                                               expectedRevision: store.menuConfiguration().slot(for: .markdown).revision)
                model.restoreDefaultMenuSettings()
                require(model.menuConfiguration?.slot(for: .markdown).binding?.name == "新的周报", "Defaults removed template")
                require(model.menuConfiguration?.preferences.templateTypes.isEmpty == true, "Defaults kept template selections")
                require(try store.configuration().revision == scope.revision, "Template management changed scope revision")
                let request = ActionRequest(action: .createFile, context: .init(kind: .container, targetedURL: files, selectedURLs: []),
                                            grant: grant, configurationRevision: scope.revision,
                                            creation: .init(mode: .blank, fileType: .markdown))
                try store.enqueue(request)
                model.handle(WakeURL.make(request.id))
                try await waitFor { try store.result(request.id) != nil }
                require(try store.result(request.id)?.status == .succeeded, "Blank creation should succeed without a bookmark")
                // Keep an uploaded and selected template in the visual fixture.
                model.setCreationType(.markdown, mode: .template, enabled: true)
                model.templateViewOpener = productionOpener
                var defaults: [String: String] = [:]
                for type in CreationFileType.allCases {
                    let url = try FileService.create(CreationPayload(fileName: type.defaultFileName,
                                                                    data: DefaultFileContents.data(for: type)),
                                                     in: files, root: files, requestID: UUID())
                    defaults[type.rawValue] = NSWorkspace.shared.urlForApplication(toOpen: url)?.lastPathComponent ?? "unavailable"
                }
                var officeViews: [String: String] = [:]
                if CommandLine.arguments.contains("--open-office") {
                    var completed = 0
                    var openError: Error?
                    var lastView: URL?
                    model.templateViewOpener = { url, completion in
                        productionOpener(url) { error in
                            Task { @MainActor in
                                completed += 1; openError = error; lastView = url; completion(error)
                            }
                        }
                    }
                    for type in CreationFileType.allCases where type.isOffice {
                        let source = files.appendingPathComponent("S2只读查看验证.\(type.fileExtension)")
                        try DefaultFileContents.data(for: type).write(to: source)
                        try model.commitTemplateUpload(TemplateStore.prepareUpload(source, type: type), type: type,
                                                       expectedRevision: store.menuConfiguration().slot(for: type).revision)
                        let before = completed
                        model.viewTemplate(type)
                        try await waitFor { completed > before }
                        require(openError == nil, "Default program failed to open \(type.rawValue): \(String(describing: openError))")
                        officeViews[type.rawValue] = lastView?.path
                    }
                    model.templateViewOpener = productionOpener
                }
                let results: [String: Any] = ["signedGroup": signedGroup, "fixture": fixture.path,
                    "independentTypeChoices": true, "uploadPreservesSelection": true, "sourceDeletionSafe": true,
                    "renameSaveAndInvalidRollback": true, "viewUsesProtectedIndependentCopy": true,
                    "atomicViewOverwriteRejected": writeRejected, "openFailureReported": true, "viewCreationFailureNeverOpens": true,
                    "removeKeepsSelectionAndOpenCopy": true, "resetPreservesTemplate": true,
                    "scopeRevisionPreserved": true, "genericRequestUsesStartupScope": true,
                    "defaultApplications": defaults, "externalProgramsOpened": !officeViews.isEmpty, "officeViewURLs": officeViews]
                try JSONSerialization.data(withJSONObject: results, options: [.prettyPrinted, .sortedKeys])
                    .write(to: fixture.appendingPathComponent("model-checks.json"))
                print(String(data: try JSONSerialization.data(withJSONObject: results, options: [.sortedKeys]), encoding: .utf8)!)
                model.selectedSection = .newFile
                _ = delegate.applicationShouldHandleReopen(app, hasVisibleWindows: false)
                try await Task.sleep(nanoseconds: 250_000_000)
                if let window = app.windows.first(where: { $0.title == Product.name }), let view = window.contentView {
                    for (name, appearance, size) in [("light", NSAppearance.Name.aqua, NSSize(width: 820, height: 600)),
                                                      ("dark-minimum-template", .darkAqua, NSSize(width: 760, height: 520))] {
                        window.appearance = NSAppearance(named: appearance)
                        window.setContentSize(size)
                        try await Task.sleep(nanoseconds: 150_000_000)
                        view.layoutSubtreeIfNeeded()
                        if name.contains("template") {
                            func scrollViews(_ view: NSView) -> [NSScrollView] {
                                (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap { scrollViews($0) }
                            }
                            if let scroll = scrollViews(view).first(where: { ($0.documentView?.bounds.height ?? 0) > 1000 }),
                               let document = scroll.documentView {
                                let y: CGFloat = document.isFlipped ? 500 : max(0, document.bounds.height - scroll.contentView.bounds.height - 500)
                                scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
                                scroll.reflectScrolledClipView(scroll.contentView)
                                try await Task.sleep(nanoseconds: 150_000_000)
                            }
                        }
                        if let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                            view.cacheDisplay(in: view.bounds, to: bitmap)
                            try bitmap.representation(using: .png, properties: [:])?.write(to: fixture.appendingPathComponent(name + ".png"))
                        }
                    }
                }
                guard CommandLine.arguments.contains("--interactive") else { app.terminate(nil); return }
            } catch { fatalError("S2 check failed: \(error)") }
        }
        withExtendedLifetime(delegate) { app.run() }
    }
}
