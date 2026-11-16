import AppKit
import FinderSync
import RightClickMoreCore

private final class MenuCommand: NSObject {
    let action: ActionKind
    let creation: CreationSelection?
    let terminal: TerminalSelection?
    let context: FinderContextSnapshot
    let configuration: ScopeConfiguration
    init(action: ActionKind, context: FinderContextSnapshot, configuration: ScopeConfiguration, creation: CreationSelection?, terminal: TerminalSelection?) {
        self.action = action; self.context = context; self.configuration = configuration; self.creation = creation; self.terminal = terminal
    }
}

final class FinderSync: FIFinderSync {
    private var shared: SharedStore?
    private var configuration = ScopeConfiguration(revision: 0, grant: nil)
    private var menuConfiguration: MenuConfiguration?
    private var monitors: [DirectoryMonitor] = []
    private let instanceID = UUID()
    private var waiting = Set<UUID>()
    private var lastProblem: String?
    private var recordedConnection = false
    private var commands: [Int: MenuCommand] = [:]
    private var nextCommandTag = 1
    private var installedTerminals = Set<TerminalApplication>()
    private var inventoryTimer: Timer?

    private func refreshTerminals() {
        installedTerminals = Set(TerminalApplication.allCases.filter {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0.bundleIdentifier) != nil
        })
    }

    override init() {
        super.init()
        refreshTerminals()
        inventoryTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.refreshTerminals() }
        FIFinderSyncController.default().directoryURLs = []
        do {
            let store = try SharedStore.applicationGroup()
            shared = store
            reloadConfiguration()
            monitors.append(try DirectoryMonitor(url: store.root) { [weak self] in self?.reloadConfiguration() })
            monitors.append(try DirectoryMonitor(url: store.results) { [weak self] in self?.readResults() })
        } catch {
            lastProblem = "共享连接不可用，请打开 Right Click More 查看状态。"
        }
    }

    private func reloadConfiguration() {
        guard let shared else { return }
        refreshTerminals()
        do {
            let next = try shared.configuration()
            let root = try next.startupDiskRoot()
            let nextMenu = try shared.menuConfiguration()
            let changed = next != configuration || nextMenu != menuConfiguration
            if menuConfiguration == nil { lastProblem = nil }
            configuration = next
            menuConfiguration = nextMenu
            FIFinderSyncController.default().directoryURLs = [root]
            // Avoid watching a file that we continuously rewrite ourselves.
            if changed || !recordedConnection {
                try shared.recordConnection(ExtensionConnection(instanceID: instanceID, configurationRevision: next.revision,
                                                               menuRevision: nextMenu.revision))
                recordedConnection = true
            }
        } catch {
            configuration = ScopeConfiguration(revision: 0, grant: nil)
            menuConfiguration = nil
            recordedConnection = false
            FIFinderSyncController.default().directoryURLs = []
            lastProblem = (error as? AppFailure)?.message ?? "配置无法读取，请打开主应用查看状态。"
        }
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        commands = commands.filter { Date().timeIntervalSince($0.value.context.capturedAt) <= Product.requestLifetime }
        // Frontmost application is not the owner of a context menu: Finder can be in the background.
        // Finder Sync exposes menu kinds, but no reliable public host-window identifier.
        guard let grant = configuration.grant, let menuConfiguration else { return nil }
        let kind: MenuKind
        switch menuKind {
        case .contextualMenuForContainer: kind = .container
        case .contextualMenuForItems: kind = .items
        default: return nil
        }
        let controller = FIFinderSyncController.default()
        guard let snapshot = try? ContextResolver.capture(kind: kind, targetedURL: controller.targetedURL(),
                                                          selectedURLs: controller.selectedItemURLs() ?? []),
              let target = try? ContextResolver.selectedTarget(snapshot),
              ContextResolver.contains(target, in: grant.rootURL),
              !ScopePolicy.isExcludedPath(target) else { return nil }

        let node = try? FileMetadataReader().kind(of: target)
        // The host can have file access that this sandboxed extension lacks.
        let allowsTerminal = node != .symbolicLink && node != .alias
        guard let entry = MenuEntry.makeS3(configuration: menuConfiguration, installedTerminals: installedTerminals,
                                          allowsTerminal: allowsTerminal) else { return nil }
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(makeItem(entry, snapshot: snapshot))
        return menu
    }

    private func makeItem(_ entry: MenuEntry, snapshot: FinderContextSnapshot) -> NSMenuItem {
        if entry.role == .separator { return .separator() }
        let item = NSMenuItem(title: entry.title, action: nil, keyEquivalent: "")
        item.isEnabled = entry.isEnabled && entry.role != .heading
        if let action = entry.action {
            item.target = self
            item.action = #selector(performAction(_:))
            // Finder reconstructs menu items across the extension boundary. Keep objects here,
            // and pass only the stable integer tag instead of relying on representedObject.
            item.tag = nextCommandTag
            nextCommandTag += 1
            commands[item.tag] = MenuCommand(action: action, context: snapshot, configuration: configuration, creation: entry.creation, terminal: entry.terminal)
        }
        if !entry.children.isEmpty {
            let submenu = NSMenu(title: entry.title)
            submenu.autoenablesItems = false
            for child in entry.children { submenu.addItem(makeItem(child, snapshot: snapshot)) }
            if entry.title == Product.name, let lastProblem {
                submenu.addItem(.separator())
                let note = NSMenuItem(title: lastProblem, action: nil, keyEquivalent: "")
                note.isEnabled = false
                submenu.addItem(note)
            }
            item.submenu = submenu
        }
        return item
    }

    @objc private func performAction(_ sender: NSMenuItem) {
        guard let command = commands.removeValue(forKey: sender.tag),
              let grant = command.configuration.grant, let shared else { return }
        let request = ActionRequest(action: command.action, context: command.context,
                                    grant: grant, configurationRevision: command.configuration.revision, creation: command.creation, terminal: command.terminal)
        do {
            try shared.enqueue(request)
            waiting.insert(request.id)
            lastProblem = nil
            let applicationURL = ScopePolicy.actualHome.appendingPathComponent("Applications/Right Click More.app", isDirectory: true)
            // The installer verifies this fixed destination's identifier and signature.
            // An extension's Bundle lookup is not a reliable test of host launchability.
            let options = NSWorkspace.OpenConfiguration()
            options.activates = false
            options.addsToRecentItems = false
            NSWorkspace.shared.open([WakeURL.make(request.id)], withApplicationAt: applicationURL, configuration: options) {
                [weak self] _, error in
                guard error != nil else { return }
                DispatchQueue.main.async {
                    self?.report(request.id, action: request.action, failure: AppFailure(.launchFailed, "未能唤起主应用，请手动打开 Right Click More 查看状态。"))
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
                guard let self, self.waiting.contains(request.id) else { return }
                if (try? shared.result(request.id)) != nil { self.readResults(); return }
                self.report(request.id, action: request.action, failure: AppFailure(.interrupted, "结果未确认，请打开主应用检查；不要重复执行。"))
            }
        } catch {
            report(request.id, action: request.action, failure: error as? AppFailure ?? AppFailure(.io, "无法提交请求，请打开主应用检查连接。"))
        }
    }

    private func report(_ id: UUID, action: ActionKind, failure: AppFailure) {
        lastProblem = failure.message
        try? shared?.saveNotice(TransportNotice(id: id, failure: failure, action: action))
    }

    private func readResults() {
        guard let shared else { return }
        for id in Array(waiting) {
            guard let result = try? shared.result(id) else { continue }
            waiting.remove(id)
            lastProblem = result.status == .succeeded ? nil : result.message
        }
    }
}
