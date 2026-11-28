# S1-02 / S1-05 实现与验证记录

[English](S1-VALIDATION.md)

日期：2026 年 10 月 31 日。规格：[基础新建文件与功能设置](TECH-SPEC-S1-FILES-MENU.zh-CN.md)。首次实现为 **0.1.2（build 5）开发版**，后续布局调整为 **build 6**，具体证据按以下各次验证分别记录。

结论：两项功能及四页侧栏已实现，核心和原生测试、签名构建、隔离模型/界面检查通过。真实 Finder 新功能集成、系统重启和端到端性能仍待验证，不据此放行整个 S0 或 S1。实现阶段未替换本机安装；随后按用户要求完成 build 5 本机替换和 Dock 清理、build 6 布局调整及 v0.1.2 发布准备，见以下分次记录。

## 环境与构建

沿用 macOS 15.7.5 / Apple Silicon / Xcode 16.4 / macOS 15.5 SDK；编译最低系统 15.5 不代表扩大支持范围。

| 项目 | 结果 | 证据 |
|---|---|---|
| Swift 核心测试 | 57 项，0 失败；原有 37 项全部保留 | `build/s1-swift-test.log` |
| Xcode 原生测试 | 57 项，0 失败 | `build/s1-verified-tests.xcresult`、`build/s1-verified-xcode-test.log` |
| Debug 构建 | 随最终原生测试通过 | `build/S1DerivedData/Build/Products/Debug/` |
| Release 构建 | 通过 | `build/s1-release-build.log`、`build/S1DerivedData/Build/Products/Release/` |
| 代码签名 | Debug / Release 均通过 deep / strict 验证 | `build/evidence/s1/build-verification.json` |
| 版本及工程 | 应用/扩展均为 0.1.2（5），工程生成幂等 | 同上，含可执行文件 SHA-256 |

构建中仅有 Xcode 对未使用 AppIntents 的元数据提取提示，没有 Swift 编译错误。未把旧版的 Finder 实测当作新构建验收。

## 自动化覆盖

新增 20 项核心测试覆盖：

- 三种格式的精确字节、独立名称；三格式 × 空白/文件/文件夹的九种真实文件系统组合；包目标解析。
- 每种格式连续及并发各 20 次创建；已有内容、大小写、目录与符号链接冲突；提交失败清理暂存。
- 六个开关全部 64 种组合，顺序、三级深度、空分组和空根项；父开关关闭保留子项。
- 菜单配置默认值、持久化、无变化不写、损坏/缺字段/未来版本拒绝、失败保留旧配置、多实例原子读取和目录事件。
- 菜单修改及重置保留授权 revision，现有合法请求不因无关开关失效。
- 创建先保存成功回执，再调用 Finder；定位失败仍成功；初始回执或定位回执失败；重复 UUID 不再次创建；旧结果/连接记录缺少新增字段时可解码。

这些是核心逻辑和本地文件系统测试，不包含真实 Finder 菜单捕获或系统授权交互。

## 实际生产模型与界面的隔离验证

`scripts/check_s1_app.py` 将当前生产 `AppModel`、`SettingsView`、`FinderPresenter`、`AppDelegate` 等源码编译进独立签名应用，注入临时 `SharedStore`。不使用替代模型或替代视图，不读写产品共享数据、用户书签或测试目录；验证应用未嵌入 Finder 扩展，不能替代真实沙盒和扩展集成测试。

模型检查八项全部通过：即时保存、保存失败保留旧值、授权 revision 不变、五种已关闭动作执行前拒绝、剪贴板 changeCount 不变、未创建文件、无关开关不误拦截、失败选择状态页。关闭的 Terminal 动作在适配器启动前已拒绝，未调用 Terminal。

最终模型证据在 `build/s1-final-app-check.log` 指向的隔离 fixture 内，包含 `model-checks.json` 和 `core-baseline.json`。

界面操作和原生 AppKit 检查：

- 四页导航均已观察；状态页第一，分隔线清晰；侧栏实际 200 pt。
- 点击 TXT 复选框后，界面和配置读回均为关闭；关闭总开关后，三个子项变灰并保持原值；恢复默认后六项全开。
- 点击路径开关后持久化读回关闭。注入损坏配置后开关禁用、显示错误，点击恢复后可继续修改。
- 通过原生 NSOutlineView 下方向键事件，选择从状态页直接移动到新建文件，跳过分隔行；AX 中复选框有类型名称，分隔内容隐藏。
- 当时连续关闭、重新打开 20 次，只验证了主窗口唯一及 activation policy 值，没有观察 Dock 的实际条目。后续用户反馈和真实 Dock 检查发现该测试留下了 17 个残影，因此不能将此测试视为 Dock 验收通过；现已移除该压力循环。
- 浅色及深色显示、760 × 520 pt 最小内容大小已观察，设置内容和恢复按钮可访问。

汇总证据：`build/evidence/s1/ui-verification.json`。界面截图：`build/evidence/s1/new-file-light.jpg`、`build/evidence/s1/new-file-minimum-dark.jpg`。上述证据不等同于完整 VoiceOver 人工朗读验收。

## 性能边界

最终隔离检查采集各 200 个样本：FileService 创建 p95 为 **1.89 ms**，纯菜单模型构建 p95 为 **0.0115 ms**。该数据不包括 Finder 回调、系统唤起、权限恢复和跨进程往返，且不是完整预热基准，不能据此宣称已达到菜单 p95 < 50 ms 或点击至落盘 p95 < 500 ms 的端到端指标。

## 待验证与本机安装

| 待验证项 | 所需证据 |
|---|---|
| 新构建真实 Finder | 三格式九组合、空菜单隐藏、开关传播 ≤ 2 秒、旧菜单点击被拒绝 |
| 真正沙盒及授权 | 保留旧书签后的实际创建、撤销/失效恢复、定位文件和打开所在目录 |
| 生命周期集成 | 新构建主应用退出后的 Finder 唤起、扩展单独重启及系统重启 |
| 既有 S0 缺口 | Terminal 完整矩阵、只读/失效目标、虚拟上下文隔离，见 S0 验证记录 |
| 性能与无障碍 | 完整菜单回调、点击至落盘各至少 200 样本；完整 VoiceOver 人工验收 |

后续本机更新需使用本轮构建来源，按原安装器备份、成套替换和扩展重载；不能从构建目录直接运行来替代固定安装路径验收。

```sh
python3 scripts/install_local.py --derived-data-path build/S1DerivedData \
  --configuration Release --launch
```

## 复验命令

```sh
python3 scripts/generate_project.py
swift test
xcodebuild -project RightClickMore.xcodeproj -scheme RightClickMore \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/S1DerivedData test
python3 scripts/check_s1_app.py
```

`check_s1_app.py --interactive` 可保持隔离应用运行。它会打印 fixture 目录；向其中已存在的 `control` 文件写入 `light`、`dark`、`minimum`、`normal`、`keyboard`、`reopen`、`quit` 可验证界面及窗口复用。命令文件只用于该测试应用，不加入生产应用。验证程序始终保持 accessory，不测试正式应用的 Dock 显隐策略。

测试与构建缓存位于被忽略的 `build/`、`.build/`，不提交二进制或用户数据。

## 本机替换与 Dock 残影修复

2026 年 10 月 31 日，用户提供 Dock 截图并明确要求替换安装及解决重复图标。

### 定位与修复

- 修复前真实 Dock AX 列表有 **17 个** `Right Click More S1 Check` 条目，均指向同一验证应用；没有相应进程或 LaunchServices 运行项，Dock 固定项目与最近应用中也没有这些条目。确认是验证程序遗留的运行态残影，不能解释为启动了 17 个正式应用。
- 最可能的触发点是原验证程序 30 ms 间隔的 regular/accessory 循环。只校验进程、窗口和 policy 未覆盖 Dock 自身的缓存状态；此前验证不足。
- 验证用 AppDelegate 明确禁止参与 Dock，即使显示窗口也保持 accessory；删除高频显隐循环，新增 `verificationRemainsAccessory` 断言。正式应用仍沿用正常的前台/后台策略。旧的生成验证应用已删除，避免误运行。
- 保存 Dock 偏好快照后，仅向当前用户的 Dock 发送一次 SIGTERM 重建显示，没有重写偏好；17 个固定应用及 4 个固定文件夹的名称、目标、顺序逐项比对不变。重复条目从 17 降至 0。
- 修复后的验证程序运行通过，真实 Dock 条目再次检查为 0，无验证程序图标残留。命令及证据为 `build/dock-safe-verifier.log` 和 `build/evidence/dock-install/dock-regression.json`。

### 安装与正式应用回归

- 57 项 Xcode 原生测试通过，记录为 `build/s1-dock-tests.xcresult`、`build/s1-dock-xcode-test.log`；Release 签名构建通过，日志 `build/s1-dock-release.log`。
- 正常请求旧应用退出后，使用安装器从 `build/S1DerivedData` 的 Release 成套替换至 `~/Applications/Right Click More.app`，代码签名、文件哈希和版本核对通过。安装日志 `build/s1-installed-dock-fix.log`。
- 旧应用备份为 `~/Library/Application Support/RightClickMore/BuildBackups/20261031-031318-906695.zip`。
- 安装前后书签、授权配置及菜单配置存在性和哈希一致。实际新窗口显示根目录 `/` 授权记录保留、扩展已启用且收到最新配置连接记录。
- 正式安装应用连续三次 Command-W 关闭和系统重新打开：每次关闭 Dock 条目为 0，重开为 1，验证程序条目始终为 0；主进程始终为同一个，主窗口始终只有一个。最终保留新版主窗口打开。
- 证据位于 `build/evidence/dock-install/`：`installed-check.json`、`dock-preferences-check.json`、`dock-regression.json`。配置文件只记录校验结果，不公开书签内容。

本次验证关闭/重开及本地替换，不表示已重做完整 Finder 功能、Terminal 或系统重启矩阵；表中其他待验证项继续保留。

## build 6：开关右对齐与终端下拉选项

2026 年 10 月 31 日按用户截图调整三项功能页的总开关，统一为左侧文字、右侧原生开关；终端页将“支持的应用”独立成行，右侧使用原生 Picker，当前唯一选项为系统 Terminal。

- Release 签名构建通过，日志 `build/s1-settings-layout-build.log`。本次验证覆盖实际安装后的布局与下拉交互，未增加业务逻辑测试。
- 已备份并替换本机安装为 0.1.2（build 6），日志 `build/s1-settings-layout-install.log`，备份 `~/Library/Application Support/RightClickMore/BuildBackups/20261031-032138-131025.zip`。
- 实际签名应用三个页面的开关 AX 坐标均为 x=1478、宽 76 px（1640 px 截图），右侧对齐一致；终端选项在独立一行，成功展开并显示“系统 Terminal”。
- 安装前后授权书签、授权配置、菜单配置的哈希一致；签名验证通过。
- 截图及校验结果位于 `build/evidence/settings-layout/`：`new-file.jpg`、`terminal.jpg`、`copy-path.jpg`、`verification.json`。

## v0.1.2 发布验证

按用户要求准备私有仓库 Release，保留当前本机安装。最终源码、应用、扩展为 0.1.2（build 6）。

- Swift 与 Xcode 原生测试各 57 项、0 失败：`build/v0.1.2-swift-test.log`、`build/v0.1.2-xcode-test.log`、`build/v0.1.2-tests.xcresult`。
- 签名 Release 构建通过，日志 `build/v0.1.2-release.log`；隔离模型九项检查通过，含 `verificationRemainsAccessory`，日志 `build/v0.1.2-app-check.log`。
- `RightClickMore-0.1.2-arm64.dmg` 与 `.dmg.sha256` 已生成；hdiutil verify、只读挂载、应用及扩展签名和版本、所有文件哈希、安装说明一致性均通过。映像已卸载，证据 `build/evidence/v0.1.2-package.json`。
- SHA-256 为 `b93f2a59645e533171bc77d9ad79412aadf2d84a78635b5c6b2138c4fb529b4f`。发布说明见 [0.1.2](releases/0.1.2.zh-CN.md)。

发布不替代上文保留的真实 Finder、Terminal、重启及端到端性能验收。
