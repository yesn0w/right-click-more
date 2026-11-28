# Right Click More S0 Tech Spec

[English](TECH-SPEC-S0.md)

版本：0.2 草案。日期：2026 年 10 月 30 日。对应 [总体 PRD 0.3](PRD.zh-CN.md) 与 [分阶段 PRD 0.3](PHASED-PRD.zh-CN.md) 的 S0 技术原型。规格中的验收标准不是通过声明；实际证据及未完成项见 [S0 验证记录](S0-VALIDATION.zh-CN.md)。

在线版本：[S0 Tech Spec](https://chatgpt.com/space/page_53f758a6f0d48191971cc96cbf83293a)。

## 1. 目标与固定基线

用可安装的原生原型验证 Finder 三级菜单、新建 Markdown、复制完整路径、打开系统 Terminal，以及目录持久授权、扩展与主应用通信、退出后唤起和本机安装。S0 不增加设置、模板或多终端功能。

| 项目 | 固定值 |
|---|---|
| 产品显示名 | Right Click More |
| 项目目录与工程 | `right-click-more`；`RightClickMore.xcodeproj` |
| 代码与 Target | `RightClickMoreApp`、`RightClickMoreFinder`、`RightClickMoreCore`、`RightClickMoreCoreTests` |
| 开发与测试范围 | macOS 15.7.x；本轮实际为 15.7.5 / 24G624，Apple Silicon，64 GiB |
| 工具链 | Xcode 16.4 / 16F6，macOS 15.5 SDK |
| 编译最低系统 | 15.5，只为与所用 SDK 对齐，不表示承诺支持或验收 15.5/15.6 |
| 开发签名 | Apple Development: 东旭 张 (XDHFKZ3NWR)；Team ID `K6927C9BS8` |
| 主应用 Bundle ID | `com.yesn0w.rightclickmore` |
| Finder 扩展 Bundle ID | `com.yesn0w.rightclickmore.finder` |
| App Group | `K6927C9BS8.com.yesn0w.rightclickmore` |
| URL Scheme | `rightclickmore` |
| 固定安装位置 | `~/Applications/Right Click More.app` |
| 使用方式 | 本人本机编译、安装、手动更新 |
| S0 授权 | 内置启动磁盘根目录 `/`，由用户通过系统目录选择器确认；仅在符合支持范围的普通目录执行动作 |

默认授权范围为内置启动磁盘根目录 `/`。本轮已确认未同步的 `/Users/richard/RightClickMore-S0-Test` 继续作为测试数据目录；授权范围与测试数据位置分别记录，不要求整个磁盘都未被同步。

云盘、第三方网盘、外接盘、SMB、最近使用、搜索结果、废纸篓、系统保护目录均不进入总体需求和 S0 至 S4 的兼容性范围。已下载的同步文件仍属于云盘场景。App Store、公开分发、公证、收费、自动更新服务也不在本阶段。

## 2. 菜单契约

```text
Finder 右键菜单
└─ Right Click More ▸          一级：唯一产品入口，无执行动作
   ├─ 新建文件 ▸              二级：功能分组
   │  └─ Markdown .md         三级：具体格式
   ├─ 在此打开终端            二级：直接操作
   └─ 复制完整路径            二级：直接操作
```

`FIFinderSync.menu(for:)` 返回只含一个根项的 `NSMenu`，层级由 `NSMenuItem.submenu` 构造。Finder 决定插入位置；不得承诺固定排序。无有效目标、无授权或不支持的多选上下文返回 `nil`。不显示未实现功能或空分组，不添加工具栏、侧边栏或快捷键入口。

S1 增加 TXT、JSON；S2 模板放在“新建文件”的三级菜单；S3 把“在此打开终端”展开为终端三级菜单。最多三级。静态菜单结构由 `MenuEntry.s0` 定义并测试。

菜单构建时捕获不可变上下文，为每个动作分配唯一整数 `tag`，在扩展内存中保存 `tag → MenuCommand`。Finder 动作回调按 tag 取回并消费快照，过期项在下次建菜单时清理。**不依赖自定义 `representedObject` 穿过 Finder 的菜单序列化边界，也不在异步执行时读取当前 Finder 窗口。**

## 3. 组件和责任

采用 Swift、SwiftUI、AppKit、Finder Sync；无第三方运行时依赖。

| 组件 | 实现位置 | 责任 |
|---|---|---|
| 主应用 | `App/` | 授权目录、私有书签、串行执行三类动作、显示状态及恢复入口 |
| Finder 扩展 | `FinderExtension/FinderSync.swift` | 目录注册、菜单、上下文捕获、提交请求、唤起主应用、读取结果 |
| 共享核心 | `Sources/RightClickMoreCore/` | 模型、目标解析、原子存储、排他文件创建、去重、错误及诊断 |
| 测试 | `Tests/RightClickMoreCoreTests/` | 解析/协议/命名/去重单元测试和临时目录文件集成测试 |
| 工程与安装 | `scripts/`、`Config/` | 无外部依赖的工程生成、entitlements、签名构建、本地安装 |

三类动作均由主应用执行。扩展不创建文件、不控制 Terminal、不修改剪贴板。S0 无 Helper、Launch Agent、业务后端或常驻服务。

## 4. 权限与配置

主应用和扩展都启用 App Sandbox，使用同一开发签名与 App Group。主应用额外具有 user-selected read-write、安全作用域书签和 Apple Events 所需权限；Terminal 的临时 Apple Events 例外只放在主应用。主应用 Info.plist 提供自动化用途说明，只有用户触发 Terminal 动作时才请求该权限。

主应用提供“授权根目录 /…”入口，`NSOpenPanel` 默认定位启动磁盘根目录 `/`，只接受该目录；取消或误选保留旧授权，不自动升级原有局部授权。取消“整个目录未同步”的勾选要求，明确产品排除项仍有效。安全作用域书签保存在主应用容器的 Application Support 中，不放入 App Group。每次动作解析书签、检查 stale/授权 ID/版本/根目录，调用 `startAccessingSecurityScopedResource()`；结束时通过 `defer` 释放。书签失效时要求重新授权。扩展收到配置后把 `/` 注册为目录范围；注册不等于获得写入权限，根目录授权不绕过 macOS 文件权限、隐私保护或系统完整性保护。

App Group 中的 `scope.json` 只包含协议版本、配置版本、授权 ID 和注册目录 URL。扩展不读取或复用主应用的安全作用域书签。移除授权先提交新版本的空配置，再删除私有书签；旧请求因授权或配置版本不符而失效。

通过系统 `containerURL(forSecurityApplicationGroupIdentifier:)` 获取共享容器，随后实际原子写入、读回并清理探针。仅得到 URL 不算验证通过。扩展再写入带配置版本的连接记录供主应用读取；该记录是通信证据，不是持续在线心跳。

配置更新通过 `DispatchSource` 文件系统事件重新加载，无持续轮询。扩展只在首次启动或配置变化时写连接记录，避免多实例相互触发无休止写入。

## 5. 请求协议与状态机

```text
Finder 菜单点击
→ 扩展原子保存请求 JSON
→ NSWorkspace 向固定安装的主应用发送 UUID URL
→ 主应用读取已有请求，检查协议、有效期、授权和目标
→ 独占领取并执行
→ 原子保存结果，清除已消费请求与领取记录
→ 主应用和扩展读取结果
```

唤起 URL 示例：`rightclickmore://execute/00000000-0000-0000-0000-000000000000`。只允许 UUID，不允许 query、fragment、用户信息、端口、路径参数、文件内容或命令。接收 URL 本身不授予访问权；共享容器中没有合法请求时不执行。

| 模型 | 必要字段 |
|---|---|
| `FinderContextSnapshot` | `kind`、`targetedURL`、`selectedURLs`、`capturedAt` |
| `ActionRequest` | `schemaVersion`、`id`、`action`、`context`、`grantID`、`configurationRevision`、`createdAt` |
| `ActionKind` | `createMarkdown`、`copyFullPath`、`openTerminal` |
| `ScopeConfiguration` | `schemaVersion`、`revision`、`grant` |
| `ActionResult` | `id`、`action`、`status`、`outputURL?`、`failure?`、`message`、`completedAt` |
| `ExecutionClaim` | `id`、`action`、`startedAt`、`proposedOutputURL?` |

协议版本为 1。请求有效期为 300 秒；拒绝不一致的 UUID、协议/授权/配置版本、异常时间或过量选择数据。`pending` 对应请求文件，`executing` 对应独占领取文件，终态为 `succeeded`、`failed`、`unconfirmed`。

主应用在主执行队列串行处理 URL，并用排队及 draining 状态防止系统事件回调重入。磁盘领取使用排他提交；已有结果直接返回原状态，重复 UUID 不重复创建或打开 Terminal。进程重启时，遗留领取记录转成 `unconfirmed`，不能自动重放。Markdown 提交前记录拟创建的输出位置，供中断恢复检查。

所有 JSON 在同目录写临时文件、同步，再原子改名；排他写入不得替换已存在文件。唤起回调成功不等于动作完成。10 秒没有结果时显示“结果未确认”，不自动重试；后续结果可覆盖等待提示。

共享目录布局：`S0/scope.json`、`extension.json`、`requests/`、`claims/`、`results/`、`notices/`、`diagnostics/`。完成结果保存后删除请求和领取数据。确认清理时移除成功/失败结果中的路径，保留去重凭据；未确认恢复记录不按七天规则自动删除。过期普通请求/结果及诊断按七天清理，旧请求自身还受 300 秒有效期限制。

## 6. 上下文与范围检查

| 上下文 | Markdown / Terminal 目标 | 复制路径 |
|---|---|---|
| 文件夹空白处 | 当前文件夹 | 当前文件夹 |
| 单个普通文件 | 父目录 | 文件自身 |
| 单个普通文件夹 | 文件夹内部 | 文件夹自身 |
| 应用或文档包 | 包的父目录 | 包自身 |
| 多选 | 无动作 | 无动作 |
| 无有效目标或无法确认 | 不执行 | 不执行 |

只接收项目菜单和文件区域空白菜单，侧边栏与工具栏菜单返回空。项目目标与选择在同一次菜单构建回调中读取；有效右键目标优先，不能用其他窗口或上次请求的选择替代。右键目标属于多选时拒绝；右键未选中项须实测 Finder 是否更新本次菜单选择。

macOS 15.7.5 实测项目菜单可能返回父目录作为原始 `targetedURL`。适配层只在本次选择项都直接位于该目录内时，允许唯一选择成为实际目标；多个选择拒绝。明确的项目目标不被无关选择覆盖。该差异纳入解析测试和真实 Finder 回归。

主应用执行前再次验证目录存在、目标类型、授权范围、卷是否内部/本地以及已知排除位置。扩展先按路径隐藏系统目录、挂载入口、废纸篓、各用户 Library 及已知同步目录；执行端重复检查，并校验内部本地卷与 iCloud 文件标记。复制时同时检查项目和其父目录，避免复制被排除目录本身。按路径组件判断包含关系，不能使用字符串前缀。写入和 Terminal 不经过符号链接或替身；复制链接/替身本身的词法绝对路径，不跟随目的地。

**系统限制与待验证边界：** Finder Sync 公开菜单接口不提供可靠的宿主窗口种类。不能用“当前前台应用”代替宿主判断，该条件会错误隐藏后台 Finder 窗口的菜单。已知路径筛查不能完整识别任意第三方自定义同步目录；这类目录仍不支持，不应在其中使用。移除全盘未同步确认，不等于承诺自动识别所有同步位置。最近使用、搜索结果和其他应用文件面板的隔离不能仅凭 URL 宣称已实现；实际结果必须记录，未解决的识别问题不得变成支持承诺或被标为通过。

## 7. 动作实现

### 新建 Markdown

初始名 `未命名.md`，内容为 UTF-8 `# 标题\n`，共 9 字节。冲突依次使用 `未命名 2.md`、`未命名 3.md`，以此类推。

通过目录文件描述符及 `O_NOFOLLOW` 逐层打开已授权路径。在目标目录中排他创建临时文件，写完整内容并同步，再以 `renameatx_np(..., RENAME_EXCL)` 发布到候选名称；遇到存在冲突只换名称，绝不覆盖既有文件或符号链接。不采用“先判断不存在，再普通覆盖写入”。异常时清理本次临时文件；进程崩溃留下的隐藏暂存文件必须先核实，不盲目重做动作。

落盘成功后再请求 Finder 显示结果。文件创建与定位分开判断：定位请求发出不代表已经人工看到，也不能把定位未确认显示成创建失败。

### 复制完整路径

通过 `NSPasteboard.general` 写绝对 POSIX 路径，不包外层引号、不做 shell 转义、不附加换行。授权、目标有效性和范围检查全部先完成；撤销授权或目标失效时不得清空原剪贴板。

### 打开系统 Terminal

静态资源 `OpenTerminal.applescript` 提供 `openAtPath(directoryPath)` 处理器。主应用用 Apple Event 描述符传入路径，路径不插入 AppleScript 源码。处理器对参数使用 `quoted form of`，执行固定 `cd -- <quoted-directory>`，目标固定为 `com.apple.Terminal`。

先通过 `NSWorkspace.openApplication` 异步等待 Terminal 启动完成，再重新读取配置、验证请求与目录授权，最后提交脚本。启动期间主应用仍可响应状态和撤销授权；串行请求队列保持顺序。这样把首次启动与十秒 Apple Events 操作分开，避免默认主目录窗口出现后被误判为完成。

`do script` 不指定已有窗口，从而为本次动作建立会话，不向用户已有工作会话注入命令。脚本超时为 10 秒。Apple Events 授权拒绝返回可恢复提示，并提供复制目录路径按钮；复制前重新验证当前授权。超时返回未确认，不重试。Apple Events 成功仅表示命令已提交，验收必须在新会话执行 `pwd` 核对目录。

## 8. 最小界面与诊断

主应用只有状态窗口：扩展状态/管理入口、根目录授权与移除、当前授权路径及范围说明、最近结果、失败恢复提示、查看输出、清理记录。正常动作后台执行；需要恢复时显示窗口。窗口关闭后应用可继续处理，真正退出后由下一次菜单动作尝试唤起。重新启动时应显示已恢复授权，避免仍提示首次选择。

诊断只记录请求标识、动作类别、状态、耗时、错误类别、版本和时间，不记录路径或文件内容，保留七天。含路径的短期请求和恢复结果单独管理。运行时不上传数据。

## 9. 工程、安装和更新

工程文件可由 Python 标准库脚本重新生成；SwiftPM 用于快速运行共享核心测试，Xcode Scheme 同时提供主应用、嵌入扩展与原生测试目标。构建与核心测试命令见[贡献指南](../CONTRIBUTING.zh-CN.md#构建和测试)。

本机安装脚本先核对 Bundle ID 和嵌套代码签名。更新要求先退出主应用，备份原应用 ZIP，只停止本产品的扩展进程，再对新旧应用执行同卷原子交换，保证固定路径一直存在有效应用。保留授权和配置数据；不退出 Finder、不修改其他扩展。安装后通过系统正常打开固定路径，不能把复制成功算作启动通过。

用户报告过“应用程序已不能再打开”提示。需分别记录签名、实际启动、旧进程/版本替换和冷启动的证据，不能仅以未发现崩溃报告判定已修复。

## 10. 五天实施顺序

| 顺序 | 工作 | 当日完成标准 |
|---|---|---|
| 第一天 | 工程、签名、App Group、三级菜单 | 固定安装目录可加载扩展；两进程实际读写成功 |
| 第二天 | 上下文捕获/解析、请求链路、路径复制 | 空白、文件、文件夹和选择不一致时结果正确 |
| 第三天 | 持久授权、Markdown、冲突与去重 | 连续 20 次完整文件；重启后授权可恢复 |
| 第四天 | Terminal、权限拒绝、退出后唤起 | 冷启动/已有窗口进入正确目录；拒绝与超时可恢复 |
| 第五天 | 独立安装、重启、异常回归、证据 | S0-A1 至 A9 实测完成，关键结论有记录 |

这是实施顺序及计划目标，不代表已经经过五天测试。

## 11. 验收映射与放行

| 验收 | 检查 | 证据形式 |
|---|---|---|
| S0-A1 | 空白处建 Markdown，内容与实际位置正确 | Finder 操作、文件字节与结果记录 |
| S0-A2 | 文件同级、文件夹内部、包的父目录 | 解析测试及真实 Finder |
| S0-A3 | 20 次完整文件、冲突不覆盖、重复 UUID 无重复动作 | 临时目录集成测试及真实请求链路 |
| S0-A4 | 主应用运行/退出、扩展重启、执行中断 | 主应用唤起/去重/未确认状态证据 |
| S0-A5 | 根目录授权及重启恢复、撤销、书签失效、只读、目标删除；排除项仍拒绝 | 无误写、原剪贴板保留、重新授权恢复 |
| S0-A6 | Terminal 冷启动/已有窗口/拒绝；中文、空格、单双引号、美元、反引号、换行 | 新会话的 `pwd`，权限拒绝恢复 |
| S0-A7 | 已有 Finder 扩展共存 | 菜单与动作结果，不扩展支持范围 |
| S0-A8 | 固定目录、关闭 Xcode、系统重启后运行 | 签名、安装、三条实际操作证据 |
| S0-A9 | 唯一产品根、二三级、无空分组、多选/无效上下文隐藏 | 菜单结构测试和 Finder 实测 |

核心解析、命名和请求状态用单元测试；文件行为在本地临时目录集成测试；Finder、系统授权和 Terminal 通过真实应用验收。S0 仅记录性能基线，后续阶段再验收完整性能和长期稳定性。

进入 S1 前，菜单、授权、三类动作、去重、唤起、独立安装及必要边界应有通过证据。共享容器、上下文或权限仍有阻塞时先修订技术方案，不能通过增加设置或模板功能绕过问题。未经执行的验收一律标为“待验证”。

## 12. 官方依据

- [Apple Finder Sync 指南](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/Finder.html)：目录注册、菜单及上下文读取时机。
- [App Groups entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.application-groups)：共享容器标识与权限。
- [访问沙盒外文件](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox)：用户选择与安全作用域访问。
- [Apple Events 临时例外](https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/AppSandboxTemporaryExceptionEntitlements.html)：沙盒进程控制指定脚本应用的权限。
- [NSMenuItem.tag](https://developer.apple.com/documentation/appkit/nsmenuitem/tag)：菜单项整数标识。

同时核对本机 macOS 15.5 SDK 的 `FinderSync.h` 与相关 AppKit 头文件；API 文档不替代 macOS 15.7.5 的实际行为验证。

## 13. 当前实现与验收状态

原型已本机签名安装，37 项自动化测试通过，真实 Finder 连续 20 次创建、文件/文件夹目标、复制文件路径、右键未选中项、多选隐藏、授权撤销/恢复、主应用退出后唤起均已有证据。Terminal 首次调用超时且用户确认目录错误；修正启动顺序后，用户反馈 `pwd` 为 `/Users/richard/RightClickMore-S0-Test`。该反馈与请求回执的完整关联仍待复验。

根目录授权变更后，37 项自动化测试通过；用户已通过系统目录选择器授权 `/`，真实 Finder 创建 Markdown、复制路径及主应用退出后的授权恢复通过，`/System` 项目菜单隐藏产品入口。系统重启和根授权下的 Terminal 完整链路仍待验证。

系统重启、Terminal 冷启动/权限拒绝/特殊字符路径、失效书签和虚拟上下文隔离仍待验证，S0 尚未整体放行。详细记录见 [S0 验证记录](S0-VALIDATION.zh-CN.md)。
