import Foundation

public enum ApplicationLocation {
    /// Locate the app that owns the running extension, including when multiple copies are installed.
    public static func containingApplication(forExtensionAt extensionURL: URL) throws -> URL {
        let bundle = extensionURL.standardizedFileURL
        let plugins = bundle.deletingLastPathComponent()
        let contents = plugins.deletingLastPathComponent()
        let application = contents.deletingLastPathComponent()
        guard extensionURL.isFileURL, bundle.pathExtension == "appex",
              plugins.lastPathComponent == "PlugIns", contents.lastPathComponent == "Contents",
              application.pathExtension == "app" else {
            throw AppFailure(.launchFailed, "无法定位主应用，请从安装位置重新打开 Right Click More，并重新启用 Finder 扩展。")
        }
        // Do not probe the host's Info.plist from the sandbox. NSWorkspace determines launchability.
        return application
    }
}
