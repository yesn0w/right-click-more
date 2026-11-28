# Right Click More S0 验证记录

[English](S0-VALIDATION.md)

记录日期：2026 年 10 月 30 日。规格版本：[S0 Tech Spec 0.2](TECH-SPEC-S0.zh-CN.md)。**结论：S0 原型已实现并安装，尚未整体验收通过。** “部分通过”表示至少还有一项该用例要求未获得证据，不可等同于通过。

## 环境与授权

| 项目 | 本次实际值 |
|---|---|
| OS | macOS 15.7.5，24G624 |
| 芯片与内存 | Apple Silicon / arm64，64 GiB |
| Xcode / SDK | 16.4 / 16F6；macOS 15.5 SDK |
| 签名 | Apple Development: 东旭 张 (XDHFKZ3NWR)，Team K6927C9BS8 |
| 固定安装 | `/Users/richard/Applications/Right Click More.app` |
| 测试目录 | `/Users/richard/RightClickMore-S0-Test` |
| 目录确认 | 用户明确选择新建该目录并用于测试，确认不在云盘/网盘同步中 |

本轮没有重启整台 Mac、关闭其他终端会话或修改其他 Finder 扩展。排除场景不纳入兼容性支持，不因未测试而自动视为支持。

## 0.1.0 图标与安装包验证

2026 年 10 月 30 日，按用户要求准备私有仓库首版 Release。主应用和扩展均为 **0.1.0（build 2）**；该版本号不代表 S1 完成或 S0 整体放行。

- 原图与 `Artwork/AppIcon.png` 的 SHA-256 一致，十个 macOS 图标资源尺寸正确。Xcode 编译生成 `AppIcon.icns` 和资源目录，并将图标名称合入 Info.plist。
- 原生测试 **37 tests，0 failures**，记录为 `build/v0.1.0-tests.xcresult` 和 `build/xcode-v0.1.0-test.log`。Release / arm64 构建通过，日志 `build/xcode-v0.1.0-release.log`。
- Release 已安装到固定目录，“关于”窗口实测显示指定图标和“版本0.1.0 (2)”；根目录授权已恢复，扩展仍启用。
- `RightClickMore-0.1.0-arm64.dmg` 校验通过；只读挂载后仅有应用与安装说明两个可见条目，应用内部包含 Finder 扩展。挂载包签名验证通过，所有文件哈希与 Release 构建及本机安装包一致。
- DMG 的 SHA-256 为 `311d0cc7ca3f077ce177379542d6a6229527337e45d29286243268c2aaba104e`；详细清单在 `build/evidence/v0.1.0-package.json`。验证完成后已卸载映像。

未在本轮重新执行 Terminal 或整机重启矩阵，既有未验证项继续保留。

## 根目录授权变更验证

2026 年 10 月 30 日，按用户确认改为默认授权内置启动磁盘根目录 `/`。用户已在新版系统目录选择器中完成授权；配置 revision 为 5，根 URL 为 `file:///`。原局部授权保留至用户确认后才替换，不自动扩大。

- 新构建 `xcodebuild test`：**37 tests，0 failures**。结果包 `build/S0-root-grant-tests.xcresult`，日志 `build/xcode-root-grant-test.log`。新增根目录可授权、排除项对所有动作生效、相似名称不误拦截、根范围下普通子目录创建、链接词法复制五项测试。
- 已安装到固定位置，签名验证通过。主应用、扩展与脚本匹配测试构建，SHA-256 记录为 `build/evidence/root-grant-installed-build.json`。
- 主应用显示“当前授权：/”，扩展已读取配置。Finder 三级菜单在测试目录中创建 `未命名 22.md`；内容为 9 字节 UTF-8 `# 标题\n`，原有 23 个 Markdown 文件保持不变，请求成功回执已核对。
- 主应用完全退出后，通过 Finder 复制上述文件路径，应用重新运行并恢复 `/` 授权；成功回执和粘贴到 Finder 路径框的完整文件路径均正确。
- 在 Finder 右键 `/System` 时隐藏 Right Click More，其他已有扩展仍显示。该结果只证明此已知位置被排除，不代表所有排除场景已完成隔离验证。
- 真实 Finder 证据与请求 UUID 记录在 `build/evidence/root-grant-finder.json`。整机重启及根授权下 Terminal 的完整链路仍待验证；本轮没有再操作 Terminal。

PRD 已更新为 0.3 草案，Tech Spec 为 0.2 草案；三个现有在线页面已同步并回读核对。原先确认的排除场景不变，自定义同步目录仍无法全面识别。

## 前次构建与自动化证据

- 原生 `xcodebuild test`：**32 tests，0 failures**。结果包：`build/S0-delivery-tests.xcresult`；日志：`build/xcode-delivery-test.log`。
- 主应用及嵌入扩展 `codesign --verify --deep --strict` 通过；固定安装包复核通过。
- 安装后的主应用二进制、扩展二进制和 Terminal 脚本与当时测试构建的 SHA-256 一致，记录在 `build/evidence/installed-build.json`；该构建退出后由 Finder 再次唤起并正确复制文件路径。
- 共享核心覆盖：空白/文件/文件夹/包、多选、无目标、右键未选中项、Finder 返回父目录的适配、链接和替身、范围边界、URL 解析、授权版本变化、请求过期、排他写入、连续和并发 20 次创建、符号链接冲突、目标删除、领取去重、崩溃恢复和诊断脱敏。
- 主应用和扩展都完成 App Group 实际写入/读回探针，主应用读取到扩展配置版本连接记录。实际 Finder 请求已通过该容器执行并返回结果。

测试日志和 xcresult 位于被忽略的 `build/` 中，不把本机测试缓存作为源码交付。

## S0 验收矩阵

| 用例 | 当前状态 | 已有证据与剩余工作 |
|---|---|---|
| S0-A1 空白处创建 Markdown | 通过 | Finder 三级菜单创建 `未命名.md`，文件 9 字节，内容为 UTF-8 `# 标题\n`，结果成功，Finder 选中输出 |
| S0-A2 文件/文件夹目标 | 部分通过 | 右键“文件夹测试”在内部创建；右键其中普通文件在同级创建；包语义单元测试通过，真实包和替身交互待验证 |
| S0-A3 连续 20 次及冲突 | 通过（限定本次范围） | 通过真实 Finder 菜单额外创建 20 个文件，根目录共 21 个 Markdown，全部完整，原文件不变；并发和重复请求去重由集成测试验证 |
| S0-A4 进程与恢复 | 部分通过 | 主应用正常退出后由文件路径复制动作唤起，书签恢复；更新过程扩展重载后动作恢复；真实进程中断/扩展单独崩溃待验证，核心恢复状态测试已通过 |
| S0-A5 授权与失效 | 部分通过 | 移除授权后菜单消失，重新授权同一目录成功；只读目录、真实失效书签、失效目标时剪贴板保留待验证 |
| S0-A6 Terminal | 部分通过 | 首次调用超时，用户反馈 `pwd` 为 `/Users/richard`，判定失败；修复启动顺序后用户反馈正确路径 `/Users/richard/RightClickMore-S0-Test`。冷启动、权限拒绝及完整特殊字符矩阵待复验 |
| S0-A7 扩展共存 | 通过（限定本机） | Right Click More 与已有 Easy New File 同时显示，Markdown 和复制动作正常；未禁用或更改其他扩展 |
| S0-A8 本机安装/重启 | 部分通过 | 固定目录签名安装、脱离 Xcode 调试运行、更新和主应用退出后唤起通过；整机重启后的三条流程待验证 |
| S0-A9 菜单层级/隐藏 | 部分通过 | 唯一品牌一级入口，Markdown 三级，其余二级；真实多选及无授权时无产品入口；无目标解析测试通过，虚拟上下文隔离待确认 |

连续创建的文件清单与字节核对保存在 `build/evidence/finder-20-creations.json`。另在 `文件夹测试/` 创建两个 Markdown 验证文件与文件夹语义。未选中项测试：先选择 `未命名.md`，再右键 `未命名 2.md`，复制结果为后者完整路径，没有复用旧选择。

Terminal 正确目录目前以用户人工反馈为证据；程序收到“命令已提交”也不能替代 `pwd`。整理记录时共享结果中仍保留首次超时记录，本次人工反馈与新请求回执的对应关系需在下一次完整回归中补齐，不能宣称所有 Terminal 链路已验证。

## 性能基线

本轮诊断只测主应用从接收请求到保存结果的耗时，不含 Finder 菜单构建、系统唤起、用户等待或定位完成，不能作为端到端性能指标。

| 动作 | 成功样本 | 中位数 | 最大值 |
|---|---|---|---|
| Markdown | 23 | 18.95 ms | 29.24 ms |
| 复制路径 | 3 | 9.11 ms | 10.44 ms |
| Terminal | 不足 | 待记录 | 待记录 |

样本来自修复过程中的本机测试，后续正式基线需在固定构建上重新采集。

## 本轮发现与修正

1. 前台应用检查导致后台 Finder 菜单不显示；已去除该不可靠条件，使用菜单类型和授权范围约束。
2. 自定义菜单对象不能作为跨进程回调的可靠依据；改成整数 tag 与扩展内不可变快照映射，实际请求链路已通过。
3. 扩展中的 Bundle 预检查误判主应用不可用；改为向固定安装路径发送系统唤起请求，安装器负责签名和标识核对，执行完成以结果文件确认。
4. macOS 15.7.5 项目菜单返回父目录的形式曾导致复制文件路径得到目录；补充本次菜单选择解析后，文件路径与右键未选中项实测通过。
5. 用户报告过“应用程序已不能再打开”。未发现该应用崩溃报告且签名正常；更新改为备份和同卷原子交换，并停止本产品旧扩展。随后主应用正常启动和退出后唤起通过；提示的原始触发原因未完全定位，仍需系统重启回归。
6. Terminal 首次启动超时且 `pwd` 为主目录；改为先异步等待 Launch Services 完成启动，再重新校验目录授权并提交静态脚本。用户后续确认路径正确，完整矩阵待补。
7. 七天清理不能删掉未确认恢复证据；已保留未确认结果并增加测试。

## 剩余验证及 S1 门槛

以下工作仍待验证，不用新增功能替代：

- 重启 Mac 后从固定安装目录恢复，逐一完成 Markdown、路径复制、Terminal。
- Terminal 冷启动、已有窗口、权限拒绝，以及中文/空格/单双引号/美元/反引号/换行路径；每次在新会话核对 `pwd` 并关联请求结果。
- 只读目录、失效书签、目标删除、真实进程中断，以及旧请求不改变剪贴板/不重复创建。
- 真实包、替身、符号链接和多个 Finder 窗口的上下文切换。
- 最近使用、搜索和其他应用文件面板的入口隔离。公开 Finder Sync API 缺少可靠的窗口场景标识，不把能取到本地 URL 当作支持或隔离成功的证据。

电脑操作工具明确禁止访问 `com.apple.Terminal`，因此没有通过其他自动化渠道绕过限制。Terminal 的人工反馈单独注明；未由工具观察到的权限提示、窗口数和特殊路径行为不记为通过。

S0 仍处于原型验证阶段。以上关键项完成并确认上下文/权限路线成立后，才进入 S1。

## 文档交付检查

前次交付将总体 PRD 和分阶段 PRD 更新为 0.2 草案，并新增 S0 Tech Spec 0.1 草案在线页面，日期均为 2026 年 10 月 30 日。三份在线正文已回读确认标题、菜单规则、规格链接及未放行状态。本地 Markdown 链接检查通过。在线页面已请求在 Codex 打开，但显示操作返回排队状态，因此未声称完成在线版视觉排版检查。

## 菜单栏常驻与图标优化验证

2026 年 10 月 30 日，按 [菜单栏与图标 Tech Spec 0.1](TECH-SPEC-MENUBAR.zh-CN.md) 完成源码、资源和文档变更。保留当前运行的本机安装版本，未替换安装、制作 DMG 或发布 Release。主应用与扩展版本号保持 0.1.0（build 2），本次结果不改变 S0 未整体放行的结论。

### 构建及资源

- `swift test`：37 tests、0 failures，日志 `build/menu-bar-swift-test.log`。
- Xcode 原生测试：37 tests、0 failures，日志 `build/menu-bar-xcode-test.log`，结果包 `build/menu-bar-tests.xcresult`。
- Debug / Release 的 arm64 签名构建通过，日志分别为 `build/menu-bar-debug.log`、`build/menu-bar-release.log`；两个应用均通过 `codesign --verify --deep --strict`。构建输出位于 `build/MenuBarDerivedData/Build/Products/`。
- 两个应用的编译后 Info.plist 均有 `LSUIElement = true`，包含 AppIcon.icns、资源目录和嵌入的 Finder 扩展。构建日志只有 Xcode 对未使用 AppIntents 的元数据提取提示，无 Swift 编译警告。
- 原图与 Git 中原版本的 SHA-256 相同；优化母版为 1024×1024 RGBA PNG，最外围边框 alpha 为 0。十个资源的尺寸、RGBA 模式、透明边角、资源引用均已核对。
- 图标生成脚本重复运行后，资源及 Contents.json 的 SHA-256 全部不变；工程生成脚本重复运行后 project.pbxproj 不变。
- 图标资源证据为 `build/evidence/menu-bar-assets.json`，构建、签名和验证摘要为 `build/evidence/menu-bar-verification.json`。

### 隔离的 AppKit 验证

验证程序直接使用本次生产 `AppDelegate` 源码及鼠标绘图函数，只有业务模型和状态视图替换为无副作用桩；不访问产品共享容器、授权书签、用户测试目录或 Terminal。源码保存在 `build/evidence/LifecycleHarness.swift`，程序为 `build/evidence/lifecycle-harness`，编译日志为 `build/menu-bar-harness-build.log`，运行日志为 `build/menu-bar-lifecycle.log`。

以下行为验证通过：

- 默认启动标记为 false 或缺失时保持后台；true 时显示主窗口并切换 regular；排队展示前收到 URL 时不打开窗口。
- 菜单栏创建幂等、状态项不可拖出移除；模板图像为 18 pt，tooltip、无障碍名称、菜单内容、显式 target 与退出快捷键正确。
- 连续 20 次关闭及通过菜单 action 重开，关闭后为 accessory，重开后为 regular；始终复用同一主窗口和状态项。
- 最小化保留 regular，菜单 action 可恢复最小化窗口。
- 快速关闭重开不会被过时关闭回调隐藏 Dock；其他窗口的关闭通知不会改变主窗口策略。
- 默认启动及重新打开后主窗口成为 key window，应用激活；重新打开事件返回 false，现有业务错误展示回调恢复窗口。
- 退出回调返回 terminateNow；进入退出阶段后回调不再展示窗口；启动后立即关闭不会被排队启动回调重新打开。

此程序检查了真实 AppKit 窗口与 activation policy，未通过 LaunchServices 冷启动完整 SwiftUI 应用，也未实际执行菜单退出或键盘组合键；不将以上结果直接标为 UI-01 至 UI-12 的完整人工通过。

### 视觉检查与待验收项

预览 `build/evidence/menu-bar-icon-preview.png` 已检查：浅色/深色背景下的 16、32、128 px app 图标，以及单色鼠标的 1×/2×绘制，无不透明白角，轮廓和留白可辨识。该预览为独立渲染，不代替实际菜单栏的系统着色及选中状态检查。

尚需在本次真实签名应用中人工验收完整矩阵：LaunchServices 正常冷启动及再次双击、红色按钮与 Command-W、菜单栏实际交互和退出/Command-Q、深浅色及 Retina 菜单栏、Dock/Finder/关于窗口的实际图标、关闭窗口及退出后 Finder 三类动作、真实错误恢复。Terminal 每次须在新会话核对 pwd 并关联结果回执。

当前旧安装版本仍在运行，因此以上安装后回归保持待验证；不能将前次安装版本的 Finder 或 Terminal 证据归属于本次构建。原有 S0 剩余验证项继续保留。

## build 3 本地替换与 Dock 修复验证

2026 年 10 月 31 日，用户明确要求替换本地旧安装，并授权按修复方案执行。本轮完成实际本地更新，不制作 DMG、不发布 Release。以下结果补充前一节，不回写前一节在 build 2 时的历史结论。

### 原因与安装修复

- 运行中的旧进程来自 `~/Applications/Right Click More.app`，二进制与旧构建相同，Info.plist 未设置 LSUIElement。菜单栏实现只在另一构建目录中，尚未安装。
- 安装脚本默认读取 build/DerivedData，其中 Release 产物也仍是旧版。新增 `--derived-data-path`，本次明确选择 build/MenuBarDerivedData；安装前拒绝与当前源码版本、build 或后台标记不符的产物。
- 主应用和扩展统一为 0.1.0（build 3），Release / arm64 构建通过，日志 `build/menu-bar-build3-release.log`。脚本核对签名、图标及版本，暂存和最终安装的全部 10 个文件哈希均与来源一致。
- 通过应用的 Command-Q 正常退出旧版，备份 build 2 后进行原子替换并启动固定目录中的 build 3。原安装备份为 `~/Library/Application Support/RightClickMore/BuildBackups/20261031-001140-897593.zip`，ZIP 内版本已核对为 build 2。
- 安装日志 `build/menu-bar-build3-install.log`；汇总证据 `build/evidence/menu-bar-build3-installed.json`。安装后验证 `codesign --verify --deep --strict` 通过；默认旧来源被拒绝，绝对 Derived Data 路径有效，运行中应用替换被拒绝，这些防护检查均未改变已安装文件。
- 根目录授权 `/` 和扩展启用状态由新版实际窗口读回确认保留。

### Dock 清理及人工确认

没有残留的 lifecycle-harness 或 icon-preview 进程；Dock 固定和最近项目中也没有对应持久项。多个 exec 项与此前未打包的图形测试程序进行激活策略循环相吻合，来源判断为高概率推断，本轮不重跑该程序制造残留。

重启前保存偏好快照 `build/evidence/dock-before-build3.plist`，仅向 Dock 发送一次 SIGTERM 由系统重建显示；记录 `build/evidence/dock-build3-restart.json`。固定应用的 17 个名称、目标和顺序保持一致；系统自行补齐了一项原先缺失的内部 GUID，不视为用户固定项目发生变更。

用户在本次安装后直接确认：“鼠标图标已出现，exec 已消失”。证据为 `build/evidence/menu-bar-build3-user-feedback.json`。Dock 和 SystemUIServer 的原生自动化读取超时，因此菜单栏图标及残留清除以本次用户确认作为视觉证据，未虚称由工具截图观察。

### 实际签名应用回归

- 从固定目录正常启动后，新版状态窗口显示，系统将进程识别为 Foreground。
- 实际点击关闭按钮及发送 Command-W 后，系统均将同一进程识别为 UIElement，进程继续运行。这是隐藏运行中 Dock 图标的系统策略证据。
- 操作最小化按钮后仍为 Foreground，重新打开应用能恢复主窗口。
- 原生 UI 自动化对实际签名应用执行 20 次重新打开和 Command-W；每次打开的无障碍树均只有一个主窗口，没有重复主窗口。并行只读监测期间主进程始终唯一，最终处于 UIElement。采样记录为 `build/evidence/build3-lifecycle-monitor.json`；采样并未捕获每次短暂的前台转换，不声称拥有 40 条完整转换记录。
- Command-Q 确实终止新版主进程，随后使用真实 Finder 动作重新唤起。
- 自动化工具读取已关闭应用的状态会重新打开应用，因此关闭后的判定使用 lsappinfo，避免将工具造成的重开误判为产品关闭失败。20 次重开验证的是系统重新打开入口，不替代菜单栏菜单项的人工点击验收。

### Finder 创建与复制

前次使用的 `~/RightClickMore-S0-Test` 在本轮开始时已不存在，按本轮回归目的重建该普通本地目录，原有用户文件没有被覆盖。基线记录 `build/evidence/build3-finder-baseline.json`。

在主应用已通过 Command-Q 退出时，从 Finder 的 Right Click More → 新建文件 → Markdown .md 创建 `未命名.md`，内容为 UTF-8 `# 标题\n`、9 字节；新版从固定安装位置冷启动并保持 UIElement，没有主动展示主窗口。证据 `build/evidence/build3-finder-create.json`；请求 UUID 为 `9AF0AD92-6352-499E-968A-6CE8A43FF3C7`，成功回执已读回。

应用保持后台时，对该文件执行产品菜单的“复制完整路径”，回执成功。首次事后读取剪贴板未匹配，因此未仅凭回执判通过；再次触发并短时采样，50 个样本匹配完整文件路径，随后剪贴板读回也精确匹配，应用仍为 UIElement。证据 `build/evidence/build3-clipboard-sampling.json`、`build/evidence/build3-finder-copy.json`；没有记录无关的剪贴板正文。首次不匹配的外部原因未归因，不将其描述成已修复的产品缺陷。

测试结束后仅关闭本轮新建的 Finder 测试窗口，保留其他 Finder 窗口；测试 Markdown 文件保留，主应用保持在菜单栏后台运行。

### 验收边界

本轮菜单栏鼠标图标与 exec 清除已有用户确认，关闭/重开/最小化的系统策略、唯一主进程、Command-Q、Finder 冷启动创建及后台复制已有本次实际安装的证据。菜单栏“打开主窗口”和“退出”的独立点击、深浅色切换、系统重启和 Terminal 完整矩阵仍未在本轮执行，保留待验证；不改变 S0 尚未整体放行的结论。

## 0.1.1 发布构建验证

2026 年 10 月 31 日，按用户要求准备新 Release。主应用、Finder 扩展和共享核心版本统一为 0.1.1，应用及扩展 build 为 4。实际本机安装仍为此前通过界面验收的 0.1.0（build 3）；本轮不重跑未打包图形测试程序，不再次替换该安装。

- Swift 核心测试 37 项、0 失败，日志 `build/v0.1.1-swift-test.log`。
- Xcode 原生测试 37 项、0 失败，结果包 `build/v0.1.1-tests.xcresult`，日志 `build/v0.1.1-xcode-test.log`；本轮 Debug 构建随测试通过。
- Release / arm64 签名构建通过，日志 `build/v0.1.1-release.log`。主应用含 LSUIElement、AppIcon 和内嵌 Finder 扩展。
- 安装和打包脚本均明确支持自定义 Derived Data；打包脚本选择默认目录中的旧版时，在生成包之前拒绝版本不一致，记录为 `build/v0.1.1-stale-package-check.log`。
- `RightClickMore-0.1.1-arm64.dmg` 已生成并通过 hdiutil verify；SHA-256 为 `709559989d972907568e01327112c04a89aca9856676d3409417475cb3cf0297`，对应 `.dmg.sha256` 内容一致。
- 只读、不在 Finder 浏览的挂载验证通过：只有应用与安装说明两个可见条目，主应用和扩展均为 0.1.1（4），签名验证通过，架构 arm64；全部 10 个应用文件的哈希与 Release 构建一致，安装说明与源码一致。映像已卸载。
- 构建与映像证据见 `build/evidence/v0.1.1-package.json`，打包日志 `build/v0.1.1-package.log`。安装包和构建缓存不提交 Git。

0.1.1 没有在本机重新执行完整界面矩阵，其生命周期代码与 build 3 的实测版本相同，新增发布版本和打包来源校验。菜单项独立点击、深浅色、重启及 Terminal 等剩余验收继续保留，不以发布版本号替代 S0 放行。
