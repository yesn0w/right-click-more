# S2 实现与验证记录

[English](S2-VALIDATION.md)

日期：2026 年 10 月 31 日。应用：0.2.0（build 7）。环境：macOS 15.7.5、Apple Silicon、Xcode 16.4、macOS 15.5 SDK。产品契约见 [S2 PRD 0.2](PRD-S2.zh-CN.md)，实现方案见 [S2 Tech Spec](TECH-SPEC-S2.zh-CN.md)。

本轮实现两组各六种类型、每类型唯一模板、上传／替换／移除、显式保存重命名、默认程序只读查看、平铺菜单和配置迁移。路径复制扩展 S2-08 延期。S1 及之前的验收项本轮暂时忽略，历史状态不变。

## 自动检查

| 检查 | 结果 | 证据 |
|---|---|---|
| SwiftPM 核心测试 | 74 项通过，零失败；包含原有 57 项与新增 S2 17 项 | `build/s2-core-tests.log` |
| Xcode 原生测试 | 同一组 74 项通过，零失败；覆盖原生测试包的 Office 资源读取 | `build/s2-native-tests.log` 与 `build/S2DerivedData/Logs/Test/` |
| Debug 与 Release | 主应用、扩展与核心均成功构建；Release 0.2.0／7 | `build/s2-debug-build.log`、`build/s2-release-build.log` |
| 生产沙盒隔离检查 | 模板操作、授权边界、只读副本、失败回退均通过 | `build/s2-sandbox-check.log`、`build/evidence/s2-app-check/latest-sandbox.json` |
| 本机更新 | 已安装固定目录，旧应用备份；原有偏好保留，scope.json 摘要不变 | `build/s2-install.log`、`build/evidence/s2-install/installed-checks.json` |

新增核心测试覆盖两组 4,096 种类型组合、六种默认内容和无模板回退、三种 Office 文件结构及各三份独立生成、源文件删除、上传 20 MiB／超一字节边界、类型不匹配、UTF-8 错误、ZIP 越界／截断、同名独立输出、通用创建回执去重、槽位失效、配置迁移及恢复。

资源管理测试确认上传失败清理未发布资源、原配置不变；已有模板缺失或摘要不匹配时不回退为空白；移除不影响已创建文件。恢复默认菜单保留可恢复配置中的模板绑定与名称。配置恢复后即使 revision 数值重用，也通过资源与名称指纹拒绝不同模板状态的旧菜单请求。

查看副本测试确认文件不可变、文件和目录无写权限，原位写入与原子替换均失败；移除模板不影响已经打开的副本；超过七天的副本可清理。创建目录失败时不留下可写副本，主应用不会调用外部打开程序；模拟默认程序失败能够显示明确错误。

隔离验证使用单独 fixture，不读取私有目录书签；通用创建请求在缺少私有书签时仍被拒绝。主应用与扩展的正式权限未扩大。

## 实际界面与默认程序

已检查 820 × 600 浅色界面和 760 × 520 深色界面的模板区域，四项操作无裁切。截图由隔离应用自身视图生成，保存在各 fixture 的 `light.png` 和 `dark-minimum-template.png`。

通过隔离界面的真实重命名对话框验证：输入新名称后点击取消，列表仍显示原名称；再次输入并保存，列表改为“已保存模板.md”。修改只作用于隔离 fixture，正式应用的模板和类型选择未被改动。交互记录为 `build/evidence/s2-app-check/ui-checks.json`。

| 类型 | 当前默认程序 | 实际查看结果 |
|---|---|---|
| DOCX | Microsoft Word | 独立副本正常打开，无文档修复提示；标题和消息栏显示只读，保存与多数编辑操作禁用 |
| XLSX | Microsoft Excel | 独立副本正常打开，无文档修复提示；标题显示只读，空白工作表有效 |
| PPTX | Microsoft PowerPoint | 独立副本正常打开，无文档修复提示；展示有效空白演示文稿，以文件系统保护作为只读判据 |
| Markdown | Typora | 默认程序打开 completion 成功；CUA 未能取得 Typora 窗口，界面确认保持待验证 |
| TXT | Visual Studio Code | 已确认默认程序关联，本轮未真实打开 |
| JSON | Xcode | 已确认默认程序关联，本轮未真实打开 |

Office 三种查看由带生产沙盒权限的隔离应用执行，打开 URL 均指向独立查看副本。查看后核对副本内容和库内模板摘要保持不变。验证文档窗口已关闭，未修改其他文档。

只读不要求所有默认程序统一显示只读文案；允许编辑后另存。默认程序的启动回调成功不单独作为文档正常显示或无修复提示的证据。

## 真实 Finder 与本机更新

Release 已安装到 `~/Applications/Right Click More.app`，旧应用 ZIP 备份保存在 `~/Library/Application Support/RightClickMore/BuildBackups/`。安装脚本验证主应用与扩展标识、版本、签名和全部文件摘要。更新前后的目录授权配置摘要一致；原菜单设置为未落盘的默认状态，更新后保持原三种文本类型开启、新增类型关闭。

正式应用显示扩展已启用并收到连接记录，根目录授权记录恢复。真实 Finder 的普通本地测试目录中观察到 `Right Click More → 创建文件 → 创建空白文件组标题／三种文本类型`；无模板选择时未留下多余分割线或模板组。

通过该菜单创建 Markdown 后，目标目录生成 `未命名.md`，内容为 UTF-8 `# 标题` 加换行；通用 `createFile` 回执为 succeeded，Finder 定位结果为 selected。证据为 `build/evidence/s2-install/finder-check.json`，输出保留在该记录所示独立测试目录。

## 验收边界与待验证项

功能实现和上述检查已完成，不将其等同于全部 S2 人工用例已放行。以下项目保留待验证：

- 真实 Finder 中两组同时显示六种类型、上传模板与无模板混合、旧菜单失效及完整上下文组合。纯菜单模型的 4,096 种选择组合已通过。
- 每种 Office 模板三份文件分别编辑、保存的完整人工矩阵；当前自动检查已生成独立副本，三个默认办公程序各完成一次实际只读查看。
- TXT／JSON 的默认程序查看和 Typora 窗口确认。
- 真实文件选择器取消、只读保护失败与无默认程序的全部人工恢复操作；对应自动失败检查已覆盖。
- 真实 Finder 点击至落盘的 200 次 p95、菜单回调 p95 及保存至新菜单使用版本的两秒目标；本轮未以单元测试耗时冒充端到端性能。

S2-08 明确延期；S0／S1 历史清单、系统重启及后续长时稳定性不作为本轮前置门槛。验收状态按实际证据更新，不补写通过。

## S2 独立 PR 回归

2026 年 11 月 1 日，从 `origin/main` 建立独立工作树，只提取 S2 文件与模板功能；应用保持 0.2.0／build 7、菜单配置 schema 2，保留原系统 Terminal 实现与权限，不包含后续多终端改动。原工作目录的文件内容、分支和未提交状态均保持原样。

该独立版本重新执行 SwiftPM 与 Xcode 原生测试，各 74 项、零失败；Debug 测试构建、Release 构建和生产权限沙盒隔离检查均通过。日志分别为 `build/s2-core-tests.log`、`build/s2-native-tests.log`、`build/s2-release-build.log` 和 `build/s2-sandbox-check.log`；沙盒结果见 `build/evidence/s2-app-check/latest-sandbox.json`。本次没有重新安装或替换本机应用，也没有补做上文尚未完成的人工与性能验收。
