# Right Click More：图标与菜单栏常驻 Tech Spec

[English](TECH-SPEC-MENUBAR.md)

版本：0.2。日期：2026 年 10 月 31 日。基线为现有 S0 原型，开发与验收范围为 macOS 15.7.x / Apple Silicon / Xcode 16.4。0.2 增加已获用户授权的本地替换和真实应用验收。本文定义目标行为；实际证据和待验证项见 [S0 验证记录](S0-VALIDATION.zh-CN.md)。

## 1. 行为契约

保留现有 app 图标设计，规范留白、圆角和尺寸；增加常驻鼠标菜单栏入口；主窗口关闭后隐藏 Dock 图标，应用继续处理 Finder 请求。

| 场景 | 主窗口 | Dock | 菜单栏 |
|---|---|---|---|
| 正常启动 | 显示 | 显示 | 显示 |
| 红色按钮或 Command-W | 关闭 | 隐藏 | 保留 |
| 最小化 | 最小化 | 保留 | 保留 |
| 菜单栏打开或再次双击应用 | 显示或恢复 | 显示 | 保留 |
| Finder 后台唤起，动作成功 | 不主动打开 | 无窗口时隐藏 | 显示 |
| 动作失败，现有逻辑要求展示恢复入口 | 显示 | 显示 | 显示 |
| 菜单退出或应用激活时 Command-Q | 关闭 | 移除运行状态 | 移除 |

不增加开机自启、Helper、Launch Agent 或持久化偏好。不改变 Finder 菜单、授权范围、请求协议及动作去重/中断恢复规则。Dock 隐藏不删除用户固定的快捷方式；菜单栏实际可见空间与自动隐藏由 macOS 管理。

## 2. 图标规格与资源流程

### App 图标

- 保留蓝色背景、显示器、点击指针和白色右键菜单的视觉身份与相对布局。
- 优化母版为 1024×1024 RGBA PNG，蓝色底板约占画布 82%，居中，四边约 96 px 留白，圆角约 184 px。数值是本项目视觉基准，不是系统强制标准。
- 边缘使用轻微内侧高光和柔和阴影，避免粗描边、不透明白角、白边及阴影截断；在 Dock 中与相邻应用比较视觉重量。
- 原始 `Artwork/AppIcon.png` 保留不变；优化母版为 `Artwork/AppIcon-macOS.png`。内置 imagegen 编辑提示词及尺寸归一化方式保存在 `Artwork/AppIcon-macOS.prompt.txt`。
- `scripts/generate_app_icon.py` 使用系统 sips，从优化母版分别生成 16、32、128、256、512 pt 的 1×/2×资源，共十个槽位。每个槽位直接从母版缩放，保留现有 AppIcon 资源名称和槽位。普通构建无需生成。
- 检查各尺寸清晰度、透明通道、资源引用及脚本重复执行的一致性。

### 菜单栏图标

- 使用独立的鼠标轮廓，18×18 pt 画布，外壳约 11×16 pt，基准线宽 1.4 pt，分隔按键并绘制短滚轮，圆润线端。
- `makeMenuBarMouseImage()` 通过 AppKit `NSBezierPath` 和 `NSImage(size:flipped:drawingHandler:)` 绘制；闭包只使用局部绘图对象，可按目标 backing scale 重绘。
- `isTemplate = true`，由系统处理深浅色及选中状态；菜单栏占位使用 `NSStatusItem.squareLength`，无文字、无彩色底板。tooltip 与无障碍名称均为 Right Click More。

## 3. 菜单栏与生命周期

沿用 `@MainActor AppDelegate`，实现 `NSWindowDelegate`，持有唯一主窗口和强引用状态项。菜单栏创建幂等，`behavior = []`，不允许拖出移除，也不因失去焦点、窗口关闭或请求完成而释放状态项。[Apple 状态项文档](https://developer.apple.com/documentation/appkit/nsstatusbar/statusitem(withlength:))

原生 NSMenu 固定为“打开主窗口”、分隔线、“退出 Right Click More”。两项显式设置 target；退出快捷键为 Command-Q。点击状态项只展开菜单，不同时打开主窗口。

### 启动

1. 主应用 Info.plist 设置 `LSUIElement = true`，初始为 accessory，避免后台冷启动出现 Dock 图标。
2. `applicationDidFinishLaunching` 绑定 `model.showWindow`，创建状态项，再读取 `NSApplication.launchIsDefaultUserInfoKey`。
3. 标记为 true 时，将默认窗口展示排入下一次主队列；false 或缺失时保持后台。替换现有 0.35 秒等待。
4. 排队展示执行前再次检查：尚未收到 URL、尚未展示过窗口、尚未进入退出流程。用户已经打开又立即关闭窗口时，不被排队回调再次打开。
5. URL 回调只标记收到动作并调用现有 `AppModel.handle(_:)`；错误仍通过原有 `showWindow` 回调展示恢复入口。

启动标记说明见 [Apple 启动通知字段](https://developer.apple.com/documentation/appkit/nsapplicationdidfinishlaunching-user-info-keys)。

### 窗口打开、关闭及退出

- `showStatus()` 为唯一展示入口：退出时直接返回，标记已经展示过窗口，切换 regular，按需创建窗口、设置 delegate 和 `isReleasedWhenClosed = false`，刷新状态，恢复最小化窗口，显示并激活。
- `applicationShouldHandleReopen` 调用该入口，返回 false，表示应用已自行处理重新打开事件，防止默认窗口创建。[Apple 重新打开事件](https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldhandlereopen(_:hasvisiblewindows:))
- `windowWillClose` 先核对通知对象确为主窗口，再排队切换 accessory。执行前检查窗口仍为原窗口、已经不可见、未最小化、应用未退出；快速重开后不执行过时的隐藏操作。
- 仅关闭通知触发隐藏流程；不以窗口被遮挡、失去焦点或单独的 `isVisible == false` 判定关闭。最小化保留 regular。
- `applicationShouldTerminateAfterLastWindowClosed` 返回 false。关闭不释放主窗口、不停止队列、目录监听或授权管理。
- `applicationShouldTerminate` 设置退出标记并返回 terminateNow；菜单退出调用 `NSApp.terminate`。不新增等待队列或自动重启流程；退出标记阻止后续回调展示窗口。
- activation policy 操作均检查返回值，失败写入统一日志的 Lifecycle 类别，保留界面及菜单栏操作入口，不通过重启补救。

## 4. 接口与集成边界

无需新增公共 API、共享数据类型或持久化配置。保留 `AppModel.showWindow: (() -> Void)?`，Finder 扩展的 `options.activates = false` 保持不变。所有窗口、菜单和激活策略操作均在主执行器上进行。

新增鼠标图像绘制文件通过现有工程生成脚本纳入主应用 Target；脚本生成的工程与提交工程一致。图标资源已提交，运行时不依赖 imagegen、Python 或第三方库。

README 更新图标生成来源、菜单栏操作及关闭窗口行为；验收记录追加本次证据，保留历史结果。构建与测试输出放在被忽略的 build 目录中。

## 5. 验证与交付

构建要求：swift test、Xcode 原生测试通过；Debug 和 Release 签名构建成功；应用包含 Finder 扩展、有效 AppIcon 和 `LSUIElement = true`；十个资源尺寸及透明通道正确，生成脚本重复执行无额外差异。

| 编号 | 验收场景 | 通过标准 |
|---|---|---|
| UI-01 | 正常冷启动 | 主窗口、Dock、菜单栏均出现 |
| UI-02 | 红色关闭按钮、Command-W | 窗口关闭、Dock 隐藏、进程和菜单栏保留 |
| UI-03 | 菜单栏打开 | 原窗口及 Dock 恢复，无重复窗口 |
| UI-04 | 最小化并从菜单栏打开 | 最小化期间 Dock 保留，打开后恢复窗口 |
| UI-05 | 再次双击应用 | 同一进程恢复窗口 |
| UI-06 | 连续关闭重开 20 次 | 无重复状态项、窗口或异常激活 |
| UI-07 | 后台及退出后触发 Finder 三类动作 | 菜单栏保留，成功动作不主动打开主窗口，业务结果正确 |
| UI-08 | 现有错误恢复入口 | 状态窗口及 Dock 恢复，错误信息可见 |
| UI-09 | 菜单退出、Command-Q | 主进程结束，菜单栏状态项移除 |
| UI-10 | 深浅色及 Retina | 鼠标轮廓清晰、大小适当、选中状态正常 |
| UI-11 | Dock、Finder、“关于”窗口 | app 图标留白、圆角、边缘一致 |
| UI-12 | 冷启动立即关闭、快速关闭重开 | 无延迟弹窗或错误隐藏 Dock |

UI-07 的 Terminal 动作须在新会话核对 pwd，不能以命令提交回执代替。隔离的 AppKit 验证程序与核心测试只能提供限定范围的证据，不能代替真实签名应用的人工验收。

交付包含代码、图标母版及十个资源、使用说明、技术规格和验收记录。2026 年 10 月 31 日用户追加授权替换本机旧安装；主应用及 Finder 扩展统一为 0.1.0（build 3），不制作 DMG 或发布 Release。

安装脚本新增 `--derived-data-path`，默认 build/DerivedData，相对路径基于仓库根目录。安装前校验来源与当前主应用/扩展配置、后台应用标记、图标及代码签名，拒绝旧构建；备份原安装后进行同卷原子替换，核对暂存和最终安装的全部文件哈希，失败时原子换回旧版。

本地问题回归使用实际签名安装，记录进程路径、唯一性、Foreground/UIElement 转换及窗口数量；不运行未打包的图形测试程序。Dock 的临时 exec 残留仅通过一次 Dock 重启清除，事前保存偏好快照，保留固定项目顺序和目标。菜单栏及 Dock 视觉结果不能自动读取时，可记录用户在本次构建上的直接确认，明确区分工具证据和人工反馈。

2026 年 10 月 31 日补充：打包的 S1 验证应用同样在高频 activation policy 循环后留下了 17 个 Dock 残影，仅打包不足以避免此问题。验证程序现必须始终保持 accessory，不进入 Dock；移除毫秒级显隐循环。正式应用的显隐验收需同时检查真实 Dock 条目数量，不能仅根据唯一进程、唯一窗口或 policy 值判定通过。详细记录见 [S1 验证记录](S1-VALIDATION.zh-CN.md)。
