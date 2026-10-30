import SwiftUI
import AppKit
import os
import RightClickMoreCore

@main struct RightClickMoreApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = AppModel()
    private let logger = Logger(subsystem: Product.bundleID, category: "Lifecycle")
    private var statusItem: NSStatusItem?
    private var window: NSWindow?
    private var receivedAction = false
    private var hasPresentedWindow = false
    private var isTerminating = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.showWindow = { [weak self] in self?.showStatus() }
        createStatusItem()
        // LSUIElement keeps non-default launches in the background from the start.
        guard (notification.userInfo?[NSApplication.launchIsDefaultUserInfoKey] as? NSNumber)?.boolValue == true else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.receivedAction, !self.hasPresentedWindow, !self.isTerminating else { return }
            self.showStatus()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard !isTerminating else { return }
        receivedAction = true
        model.showWindow = { [weak self] in self?.showStatus() }
        for url in urls { model.handle(url) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showStatus()
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard !isTerminating else { return }
        model.refresh()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        isTerminating = true
        return .terminateNow
    }

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow,
              closingWindow === window, !isTerminating else { return }
        // willClose arrives before the window is ordered out. Re-check after that
        // completes so a newer open request cannot accidentally lose its Dock icon.
        DispatchQueue.main.async { [weak self, weak closingWindow] in
            guard let self, let closingWindow, !self.isTerminating,
                  closingWindow === self.window,
                  !closingWindow.isVisible, !closingWindow.isMiniaturized else { return }
            self.setActivationPolicy(.accessory)
        }
    }

    private func createStatusItem() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.behavior = []
        item.button?.image = makeMenuBarMouseImage()
        item.button?.toolTip = Product.name
        item.button?.setAccessibilityLabel(Product.name)

        let menu = NSMenu()
        let open = NSMenuItem(title: "打开主窗口", action: #selector(openMainWindow(_:)), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "退出 Right Click More", action: #selector(quitApplication(_:)), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = [.command]
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
        statusItem = item
    }

    @objc private func openMainWindow(_ sender: Any?) { showStatus() }
    @objc private func quitApplication(_ sender: Any?) { NSApp.terminate(sender) }

    private func setActivationPolicy(_ policy: NSApplication.ActivationPolicy) {
        guard NSApp.activationPolicy() != policy else { return }
        if !NSApp.setActivationPolicy(policy) {
            logger.error("Failed to set activation policy to \(policy.rawValue)")
        }
    }

    private func showStatus() {
        guard !isTerminating else { return }
        hasPresentedWindow = true
        setActivationPolicy(.regular)
        if window == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 610),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                  backing: .buffered, defer: false)
            window.title = Product.name
            window.contentView = NSHostingView(rootView: StatusView(model: model))
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        model.refresh()
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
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
                Text("关闭窗口后 Dock 图标隐藏，应用继续运行。可从菜单栏鼠标图标打开主窗口或退出；退出后，下次 Finder 动作会尝试重新唤起。")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(24)
        }.frame(minWidth: 640, minHeight: 530)
    }
}
