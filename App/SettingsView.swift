import SwiftUI
import AppKit
import RightClickMoreCore

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @Environment(\.displayScale) private var displayScale
    @State private var folderNameDraft: String?
    @State private var renamingType: CreationFileType?

    private var selection: Binding<SettingsSection?> {
        Binding(get: { model.selectedSection }, set: { if let value = $0 { model.selectedSection = value } })
    }

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(selection: selection) {
                navigationRow(.statusAndPermissions)
                Rectangle()
                    .fill(Color(nsColor: .separatorColor))
                    .frame(height: 1 / displayScale)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .listRowInsets(EdgeInsets())
                    .selectionDisabled(true)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                ForEach([SettingsSection.newFile, .newFolder, .terminal, .copyPath]) { section in
                    navigationRow(section)
                }
            }
            .listStyle(.sidebar)
            .frame(minWidth: 200, idealWidth: 200, maxWidth: 200)
            .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 200)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    switch model.selectedSection {
                    case .statusAndPermissions: StatusPage(model: model)
                    case .newFile: newFilePage
                    case .newFolder: newFolderPage
                    case .terminal: terminalPage
                    case .copyPath: copyPathPage
                    }
                    if model.selectedSection != .statusAndPermissions { settingsFooter }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(28)
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .onChange(of: model.selectedSection) { folderNameDraft = nil }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 760, minHeight: 520)
    }

    private func navigationRow(_ section: SettingsSection) -> some View {
        Label(section.title, systemImage: section.symbol)
            .frame(minHeight: 28, alignment: .leading)
            .tag(section)
            .accessibilityIdentifier("navigation.\(section.rawValue)")
    }

    private func preference(_ keyPath: WritableKeyPath<MenuPreferences, Bool>) -> Binding<Bool> {
        Binding(get: { model.menuConfiguration?.preferences[keyPath: keyPath] ?? false },
                set: { model.setMenuPreference(keyPath, to: $0) })
    }

    private var settingsUnavailable: Bool { !model.sharedReady || model.menuConfiguration == nil }

    private func switchRow(_ title: String, keyPath: WritableKeyPath<MenuPreferences, Bool>,
                           identifier: String) -> some View {
        HStack(spacing: 16) {
            Text(title)
            Spacer(minLength: 16)
            Toggle(title, isOn: preference(keyPath))
                .toggleStyle(.switch)
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel(title)
                .accessibilityIdentifier(identifier)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .disabled(settingsUnavailable)
    }

    private var newFilePage: some View {
        VStack(alignment: .leading, spacing: 20) {
            pageHeader("创建文件", description: "分别选择空白文件与模板文件的类型。未上传模板时使用相同的默认空白内容。")
            GroupBox {
                switchRow("启用创建文件", keyPath: \.newFileEnabled, identifier: "menu.newFileEnabled")
            }
            GroupBox("创建空白文件") {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(CreationFileType.allCases, id: \.self) { type in
                        VStack(alignment: .leading, spacing: 4) {
                            creationTypeToggle(type, mode: .blank)
                            Text(blankDescription(type)).font(.caption).foregroundStyle(.secondary).padding(.leading, 20)
                        }
                    }
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
            }
            GroupBox("创建模板文件") {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(CreationFileType.allCases, id: \.self) { type in
                        templateRow(type)
                        if type != CreationFileType.allCases.last { Divider() }
                    }
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
            }
            if let message = model.templateMessage {
                Text(message).font(.callout).textSelection(.enabled).accessibilityIdentifier("template.message")
            }
            Text("每种类型最多上传一个模板。查看模板会用默认程序打开只读副本；在外部程序另存不会更新模板。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .sheet(isPresented: Binding(get: { renamingType != nil }, set: { if !$0 { renamingType = nil } })) {
            if let type = renamingType { TemplateRenameSheet(model: model, type: type) }
        }
    }

    private func creationTypeToggle(_ type: CreationFileType, mode: CreationMode) -> some View {
        Toggle(isOn: Binding(get: {
            guard let preferences = model.menuConfiguration?.preferences else { return false }
            // Preserve the stored choices visually even when the global switch is off.
            var shown = preferences
            shown.newFileEnabled = true
            return shown.isEnabled(mode: mode, type: type)
        }, set: { model.setCreationType(type, mode: mode, enabled: $0) })) {
            HStack {
                Text(type.displayName)
                Spacer()
                Text(".\(type.fileExtension)").foregroundStyle(.secondary).monospaced()
            }
        }
        .toggleStyle(.checkbox)
        .disabled(settingsUnavailable)
        .accessibilityLabel("\(mode == .blank ? "创建空白文件" : "创建模板文件") \(type.menuTitle)")
        .accessibilityIdentifier("creation.\(mode.rawValue).\(type.rawValue)")
    }

    private func blankDescription(_ type: CreationFileType) -> String {
        switch type {
        case .txt: return "未命名.txt · 空白文本"
        case .markdown: return "未命名.md · 初始内容：# 标题"
        case .json: return "未命名.json · 初始内容：{}"
        default: return "\(type.defaultFileName) · 有效的空白办公文档"
        }
    }

    private func templateRow(_ type: CreationFileType) -> some View {
        let hasTemplate = model.menuConfiguration?.slot(for: type).binding != nil
        let busy = model.busyTemplateTypes.contains(type)
        return VStack(alignment: .leading, spacing: 8) {
            creationTypeToggle(type, mode: .template)
            Text(model.templateStatus(type)).font(.caption).foregroundStyle(.secondary)
                .textSelection(.enabled).accessibilityIdentifier("template.status.\(type.rawValue)")
            HStack(spacing: 12) {
                Button("上传模板…") { model.uploadTemplate(type) }
                    .accessibilityIdentifier("template.upload.\(type.rawValue)")
                Button("移除模板") { model.removeTemplate(type) }
                    .disabled(!hasTemplate).accessibilityIdentifier("template.remove.\(type.rawValue)")
                Button("重命名") { renamingType = type }
                    .disabled(!hasTemplate).accessibilityIdentifier("template.rename.\(type.rawValue)")
                Button("查看模板") { model.viewTemplate(type) }
                    .disabled(!hasTemplate).accessibilityIdentifier("template.view.\(type.rawValue)")
                if busy { ProgressView().controlSize(.small) }
            }
            .controlSize(.small)
            .disabled(settingsUnavailable || busy)
        }
    }

    private var newFolderPage: some View {
        let savedName = model.menuConfiguration?.preferences.defaultFolderName ?? FolderName.defaultName
        let name = Binding(get: { folderNameDraft ?? savedName }, set: { folderNameDraft = $0 })
        return VStack(alignment: .leading, spacing: 20) {
            pageHeader("新建文件夹", description: "右键空白处时在当前目录创建，右键文件夹时在其中创建，右键文件时在其所在目录创建。")
            GroupBox {
                switchRow("在 Finder 菜单中显示新建文件夹", keyPath: \.newFolderEnabled, identifier: "menu.newFolderEnabled")
            }
            GroupBox("默认文件夹名称") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("默认文件夹名称", text: name)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("folder.name")
                            .onSubmit { saveFolderName() }
                        Button("保存名称", action: saveFolderName)
                            .disabled(name.wrappedValue == savedName)
                            .accessibilityIdentifier("folder.save")
                    }
                    Text("遇到重名时，会在名称末尾添加空格和编号，从 2 开始。")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(10).disabled(settingsUnavailable)
            }
        }
    }

    private func saveFolderName() {
        if let folderNameDraft, model.setDefaultFolderName(folderNameDraft) {
            self.folderNameDraft = nil
        }
    }

    private var terminalPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            pageHeader("打开终端", description: "直接从 Finder 进入目标目录的终端会话。")
            GroupBox {
                switchRow("在 Finder 菜单中显示打开终端", keyPath: \.terminalEnabled, identifier: "menu.terminalEnabled")
            }
            GroupBox {
                HStack(spacing: 16) {
                    Text("默认终端")
                    Spacer(minLength: 16)
                    Picker("默认终端", selection: Binding(
                        get: { model.menuConfiguration?.preferences.defaultTerminal ?? .terminal },
                        set: { model.setDefaultTerminal($0) })) {
                        ForEach(TerminalApplication.allCases) { application in
                            Text(application.displayName + (model.installedTerminals.contains(application) ? "" : "（未安装）"))
                                .tag(application).disabled(!model.installedTerminals.contains(application))
                        }
                    }
                    .pickerStyle(.menu).labelsHidden().frame(width: 190)
                    .disabled(settingsUnavailable)
                    .accessibilityLabel("默认终端").accessibilityIdentifier("terminal.application")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }
            GroupBox("软件安装状态") {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(TerminalApplication.allCases) { application in
                        HStack {
                            Text(application.displayName)
                            Spacer()
                            Text(model.installedTerminals.contains(application) ? "已安装" : "未安装").foregroundStyle(.secondary)
                        }
                    }
                    Button("刷新安装状态", action: model.refreshTerminals)
                        .accessibilityIdentifier("terminal.refresh")
                }.padding(10)
            }
            if let application = model.menuConfiguration?.preferences.defaultTerminal,
               !model.installedTerminals.contains(application) {
                Text("默认终端 \(application.displayName) 不可用，请重新选择；不会自动改用其他软件。")
                    .foregroundStyle(.red)
            }
            Text("Finder 菜单提供“打开终端于新标签页”和“打开终端于新窗口”两个二级入口，均使用默认终端。已有窗口时，新标签页在最近使用的窗口打开；没有窗口时，创建一个窗口。")
                .foregroundStyle(.secondary)
            Text("文件使用其父目录，文件夹使用自身；不会改变已有终端会话。")
                .foregroundStyle(.secondary)
            Text("权限被拒绝或结果未确认时，可在“状态与授权”中查看说明并复制目录路径。")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    private var copyPathPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            pageHeader("复制完整路径", description: "将所选文件或文件夹的完整路径复制到剪贴板。")
            GroupBox {
                switchRow("在 Finder 菜单中显示复制完整路径", keyPath: \.copyFullPathEnabled,
                          identifier: "menu.copyFullPathEnabled")
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("空白处复制当前目录；单个文件或文件夹复制其自身路径。多选时不提供此动作。")
                Text("复制内容是绝对 POSIX 路径，不附加引号、转义或换行。")
            }.foregroundStyle(.secondary)
        }
    }

    private var settingsFooter: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let error = model.menuSettingsError {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                    .accessibilityIdentifier("menu.saveError")
            }
            if let preferences = model.menuConfiguration?.preferences,
               MenuEntry.makeS2(configuration: model.menuConfiguration ?? MenuConfiguration(preferences: preferences)) == nil {
                Text("全部功能已关闭，Finder 中将隐藏 Right Click More。")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Text(model.selectedSection == .newFolder ? "更改名称后，按回车或点击“保存名称”。" : "设置自动保存，下次打开 Finder 菜单生效。")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("恢复全部菜单默认设置") {
                    model.restoreDefaultMenuSettings()
                    if model.menuSettingsError == nil { folderNameDraft = nil }
                }
                    .disabled(!model.sharedReady).accessibilityIdentifier("menu.restoreDefaults")
            }.padding(.top, 12)
        }
    }
}

private struct TemplateRenameSheet: View {
    @ObservedObject var model: AppModel
    let type: CreationFileType
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var saveFailed = false

    init(model: AppModel, type: CreationFileType) {
        self.model = model; self.type = type
        _name = State(initialValue: model.menuConfiguration?.slot(for: type).binding?.name ?? "")
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("重命名模板").font(.title2.bold())
            Text("保存后，新建文件使用此名称；模板内容和已有文件不变。")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                TextField("模板名称", text: $name).textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("template.rename.name")
                Text(".\(type.fileExtension)").foregroundStyle(.secondary)
            }
            if saveFailed, let message = model.templateMessage {
                Text(message).font(.callout).foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("template.rename.cancel")
                Button("保存") {
                    if model.renameTemplate(type, to: name) { dismiss() } else { saveFailed = true }
                }
                .keyboardShortcut(.defaultAction).accessibilityIdentifier("template.rename.save")
            }
        }.padding(24).frame(width: 420)
    }
}

private func pageHeader(_ title: String, description: String) -> some View {
    VStack(alignment: .leading, spacing: 8) {
        Text(title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
        Text(description).foregroundStyle(.secondary)
    }.frame(maxWidth: .infinity, alignment: .leading)
}

private struct StatusPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        pageHeader("状态与授权", description: "管理 Finder 扩展与目录访问，查看最近的操作结果。")
        GroupBox("Finder 扩展") {
            VStack(alignment: .leading, spacing: 10) {
                Label(model.extensionEnabled ? "扩展已启用" : "扩展尚未启用",
                      systemImage: model.extensionEnabled ? "checkmark.circle" : "circle")
                Text(model.connectionMessage).font(.caption).foregroundStyle(.secondary)
                if let date = model.connectionCheckedAt {
                    Text("最近通信记录：\(date.formatted(date: .abbreviated, time: .standard))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button("管理 Finder 扩展…", action: model.showExtensionSettings)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
        }
        GroupBox("完全磁盘访问权限") {
            VStack(alignment: .leading, spacing: 10) {
                Text("普通本地目录可直接使用。需要访问受隐私保护的目录时，请在系统设置中查看或更改开关。")
                Text("1. 打开“系统设置 → 隐私与安全性 → 完全磁盘访问权限”。")
                Text("2. 开启 Right Click More。列表中找不到时，点击“+”添加当前应用。")
                Text("3. 如果 macOS 提示重新打开应用，请按提示操作。")
                HStack {
                    Button("打开完全磁盘访问权限设置", action: model.openFullDiskAccessSettings)
                    Button("在 Finder 中显示应用", action: model.showApplicationInFinder)
                }
                if let feedback = model.permissionFeedback { Text(feedback).font(.callout) }
                if let error = model.configurationError { Text(error).foregroundStyle(.red) }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
        }
        if let error = model.menuSettingsError {
            VStack(alignment: .leading, spacing: 8) {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                Button("恢复全部菜单默认设置", action: model.restoreDefaultMenuSettings).disabled(!model.sharedReady)
            }
        }
        GroupBox("最近操作") {
            VStack(alignment: .leading, spacing: 12) {
                if let error = model.historyReadError { Text(error).foregroundStyle(.red) }
                if model.recent.isEmpty && model.historyReadError == nil {
                    Text("暂无操作记录").foregroundStyle(.secondary)
                }
                ForEach(model.recent) { operation in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(operation.title).fontWeight(.medium)
                            Spacer()
                            Text(operation.date.formatted(date: .abbreviated, time: .standard))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Text(operation.message).font(.callout).textSelection(.enabled)
                        if case .receipt(let result) = operation {
                            if result.failure?.code == .diskPrivacy {
                                Button("打开完全磁盘访问权限设置", action: model.openFullDiskAccessSettings).controlSize(.small)
                            }
                            if let directory = result.terminalDirectory, result.status == .failed || result.status == .unconfirmed {
                                Button("复制终端目录路径") { model.copyRecoveryDirectory(directory) }.controlSize(.small)
                            }
                            if let url = result.outputURL {
                                if result.status == .unconfirmed {
                                    Text(url.path).font(.caption).textSelection(.enabled)
                                    Button("打开检查目录") { model.openRecoveryDirectory(url) }.controlSize(.small)
                                } else { recoveryButtons(url, action: result.action) }
                            }
                        }
                    }
                    Divider()
                }
                if let feedback = model.historyFeedback { Text(feedback).font(.callout) }
                HStack {
                    Button("刷新状态", action: model.refresh)
                    Button("清理已确认记录", action: model.clearConfirmedRecords)
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
        }
        Text("关闭窗口后应用继续运行，可从菜单栏打开主窗口或退出；退出后，下次 Finder 动作会尝试重新唤起。")
            .font(.caption).foregroundStyle(.secondary)
    }

    private func recoveryButtons(_ url: URL, action: ActionKind) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(url.path).font(.caption).textSelection(.enabled)
            HStack {
                Button(action == .createFolder ? "定位文件夹" : "定位文件") { model.reveal(url) }
                Button("打开所在目录") { model.openContainingDirectory(of: url) }
            }.controlSize(.small)
        }
    }
}
