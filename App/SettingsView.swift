import SwiftUI
import AppKit
import RightClickMoreCore

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @Environment(\.displayScale) private var displayScale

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
                ForEach([SettingsSection.newFile, .terminal, .copyPath]) { section in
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
            pageHeader("新建文件", description: "在 Finder 右键菜单中快速创建文件。")
            GroupBox {
                switchRow("启用新建文件", keyPath: \.newFileEnabled, identifier: "menu.newFileEnabled")
            }
            GroupBox("可新建的文件类型") {
                VStack(alignment: .leading, spacing: 18) {
                    fileTypeRow(.txt, keyPath: \.txtEnabled)
                    fileTypeRow(.markdown, keyPath: \.markdownEnabled)
                    fileTypeRow(.json, keyPath: \.jsonEnabled)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .disabled(settingsUnavailable || model.menuConfiguration?.preferences.newFileEnabled != true)
            }
            if let preferences = model.menuConfiguration?.preferences,
               preferences.newFileEnabled && !BuiltinFileType.allCases.contains(where: { preferences.isEnabled($0.action) }) {
                Text("请选择文件类型；未选择时不会显示新建文件菜单。")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private func fileTypeRow(_ type: BuiltinFileType,
                             keyPath: WritableKeyPath<MenuPreferences, Bool>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: preference(keyPath)) {
                HStack {
                    Text(type.displayName)
                    Spacer()
                    Text(".\(type.fileExtension)").foregroundStyle(.secondary).monospaced()
                }
            }
            .toggleStyle(.checkbox)
            .accessibilityLabel(type.menuTitle)
            .accessibilityIdentifier("menu.type.\(type.rawValue)")
            Text("\(type.defaultFileName) · \(type.contentDescription)")
                .font(.caption).foregroundStyle(.secondary).padding(.leading, 20)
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
                    Text("支持的应用")
                    Spacer(minLength: 16)
                    Picker("支持的应用", selection: .constant("com.apple.Terminal")) {
                        Text("系统 Terminal").tag("com.apple.Terminal")
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 180)
                    .accessibilityLabel("支持的应用")
                    .accessibilityIdentifier("terminal.application")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }
            Text("文件使用其父目录，文件夹使用自身。首次实际打开终端时，系统可能请求自动化授权。")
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
               MenuEntry.makeS1(preferences: preferences) == nil {
                Text("全部功能已关闭，Finder 中将隐藏 Right Click More。")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Text("设置自动保存，下次打开 Finder 菜单生效。")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("恢复全部菜单默认设置", action: model.restoreDefaultMenuSettings)
                    .disabled(!model.sharedReady).accessibilityIdentifier("menu.restoreDefaults")
            }.padding(.top, 12)
        }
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
        GroupBox("目录授权") {
            VStack(alignment: .leading, spacing: 12) {
                Text(model.directory.map { "已保存授权目录：\($0.path)" } ?? "尚未授权。默认授权范围为根目录 /。")
                    .textSelection(.enabled)
                HStack {
                    Button("授权根目录 /…", action: model.authorizeRootDirectory).disabled(!model.sharedReady)
                    Button("移除授权", action: model.revokeDirectory).disabled(model.directory == nil)
                }
                Text("授权记录会在实际操作时再次验证。仅支持内置磁盘普通本地目录；云盘、外接盘、SMB、最近使用、搜索结果、废纸篓及系统保护目录不在范围内。")
                    .font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
        }
        if let error = model.menuSettingsError {
            VStack(alignment: .leading, spacing: 8) {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                Button("恢复全部菜单默认设置", action: model.restoreDefaultMenuSettings).disabled(!model.sharedReady)
            }
        }
        GroupBox("操作结果") {
            VStack(alignment: .leading, spacing: 12) {
                Text(model.message).textSelection(.enabled)
                if model.recoveryDirectory != nil {
                    Button("复制终端目录路径", action: model.copyRecoveryDirectory)
                }
                if let output = model.unrecordedOutput { recoveryButtons(output) }
                ForEach(model.recent.prefix(5)) { result in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(result.message).font(.callout)
                        if let url = result.outputURL {
                            if result.status == .unconfirmed {
                                Text(url.path).font(.caption).textSelection(.enabled)
                                Button("打开检查目录") { model.openRecoveryDirectory(url) }.controlSize(.small)
                            } else { recoveryButtons(url) }
                        }
                    }
                }
                HStack {
                    Button("刷新状态", action: model.refresh)
                    Button("清理已确认记录", action: model.clearConfirmedRecords)
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
        }
        Text("关闭窗口后应用继续运行，可从菜单栏打开主窗口或退出；退出后，下次 Finder 动作会尝试重新唤起。")
            .font(.caption).foregroundStyle(.secondary)
    }

    private func recoveryButtons(_ url: URL) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(url.path).font(.caption).textSelection(.enabled)
            HStack {
                Button("定位文件") { model.reveal(url) }
                Button("打开所在目录") { model.openContainingDirectory(of: url) }
            }.controlSize(.small)
        }
    }
}
