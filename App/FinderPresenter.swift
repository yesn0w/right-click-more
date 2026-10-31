import AppKit

@MainActor enum FinderPresenter {
    static func select(_ url: URL) -> Bool {
        NSWorkspace.shared.selectFile(url.path, inFileViewerRootedAtPath: "")
    }

    static func openDirectory(_ url: URL, completion: @escaping @MainActor (Error?) -> Void) {
        NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            Task { @MainActor in completion(error) }
        }
    }
}
