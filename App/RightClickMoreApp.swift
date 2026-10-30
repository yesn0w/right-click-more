import SwiftUI
import AppKit
import RightClickMoreCore

@main struct RightClickMoreApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private var window: NSWindow?
    private var receivedAction = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.showWindow = { [weak self] in self?.showStatus() }
        // URL launches can arrive around didFinishLaunching. Avoid opening settings for normal actions.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, !self.receivedAction else { return }
            self.showStatus()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        receivedAction = true
        model.showWindow = { [weak self] in self?.showStatus() }
        for url in urls { model.handle(url) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showStatus()
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) { model.refresh() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func showStatus() {
        if window == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 610),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                  backing: .buffered, defer: false)
            window.title = Product.name
            window.contentView = NSHostingView(rootView: StatusView(model: model))
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct StatusView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Right Click More").font(.largeTitle.bold())
                Text("S0 本地技术原型 · macOS 15.7.x").foregroundStyle(.secondary)
                GroupBox("1 · 启用 Finder 扩展") {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(model.extensionEnabled ? "扩展已启用" : "扩展尚未启用",
                              systemImage: model.extensionEnabled ? "checkmark.circle" : "circle")
                        Text(model.connectionMessage).font(.caption).foregroundStyle(.secondary)
                        Button("管理 Finder 扩展…", action: model.showExtensionSettings)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(6)
                }
                GroupBox("2 · 授权内置磁盘") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(model.directory.map { "当前授权：\($0.path)" } ?? "尚未授权。默认授权范围为根目录 /。").textSelection(.enabled)
                        HStack {
                            Button("授权根目录 /…", action: model.authorizeRootDirectory)
                                .disabled(!model.sharedReady)
                            Button("移除授权", action: model.revokeDirectory).disabled(model.directory == nil)
                            if let directory = model.directory {
                                Button("在 Finder 中查看") { model.reveal(directory) }
                            }
                        }
                        Text("授权一次后，默认覆盖内置磁盘中的普通本地目录及子目录。macOS 的文件权限和隐私限制仍然有效。")
                            .font(.caption).foregroundStyle(.secondary)
                        Text("仅支持内置本地普通目录。云盘、外接盘、SMB、最近使用、搜索结果、废纸篓及系统保护目录不在范围内。")
                            .font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(6)
                }
                GroupBox("3 · 操作结果") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(model.message).textSelection(.enabled)
                        if model.recoveryDirectory != nil {
                            Button("复制终端目录路径", action: model.copyRecoveryDirectory)
                        }
                        ForEach(model.recent.prefix(5)) { result in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(result.message).font(.callout)
                                if let url = result.outputURL {
                                    Text(url.path).font(.caption).textSelection(.enabled)
                                    Button("在 Finder 中查看") { model.reveal(url) }.controlSize(.small)
                                }
                            }
                        }
                        HStack {
                            Button("刷新状态", action: model.refresh)
                            Button("清理已确认记录", action: model.clearConfirmedRecords)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(6)
                }
                Text("关闭窗口后仍可从 Finder 执行动作；退出应用后，下次动作会尝试重新唤起。系统重启等人工验收项目见 S0 验证记录。")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(24)
        }.frame(minWidth: 640, minHeight: 530)
    }
}
