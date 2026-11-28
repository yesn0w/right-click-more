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

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private let model: AppModel
    private let showsInDock: Bool
    private let logger = Logger(subsystem: Product.bundleID, category: "Lifecycle")
    private var statusItem: NSStatusItem?
    private var window: NSWindow?
    private var receivedAction = false
    private var hasPresentedWindow = false
    private var isTerminating = false

    override init() {
        model = AppModel()
        showsInDock = true
        super.init()
    }

    init(model: AppModel, showsInDock: Bool) {
        self.model = model
        self.showsInDock = showsInDock
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.showWindow = { [weak self] in self?.showRecoveryStatus() }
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
        model.showWindow = { [weak self] in self?.showRecoveryStatus() }
        for url in urls { model.handle(url) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showStatus()
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard !isTerminating else { return }
        model.refresh()
        model.refreshTerminals()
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
        menu.delegate = self
        let open = NSMenuItem(title: model.language.text("打开主窗口"), action: #selector(openMainWindow(_:)), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: model.language.text("退出 Right Click More"), action: #selector(quitApplication(_:)), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = [.command]
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.items.first?.title = model.language.text("打开主窗口")
        menu.items.last?.title = model.language.text("退出 Right Click More")
    }

    @objc private func openMainWindow(_ sender: Any?) { showStatus() }
    @objc private func quitApplication(_ sender: Any?) { NSApp.terminate(sender) }

    private func setActivationPolicy(_ policy: NSApplication.ActivationPolicy) {
        // Isolated verification windows must not register Dock tiles. Rapid policy
        // cycling can leave tiles behind on macOS even after the verifier exits.
        let targetPolicy: NSApplication.ActivationPolicy = showsInDock ? policy : .accessory
        guard NSApp.activationPolicy() != targetPolicy else { return }
        if !NSApp.setActivationPolicy(targetPolicy) {
            logger.error("Failed to set activation policy to \(targetPolicy.rawValue)")
        }
    }

    private func showStatus() {
        guard !isTerminating else { return }
        hasPresentedWindow = true
        setActivationPolicy(.regular)
        if window == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 820, height: 600),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                  backing: .buffered, defer: false)
            window.title = Product.name
            window.contentView = NSHostingView(rootView: SettingsView(model: model))
            window.contentMinSize = NSSize(width: 760, height: 520)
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

    private func showRecoveryStatus() {
        model.selectedSection = .statusAndPermissions
        showStatus()
    }
}
