# Right Click More

<img src="App/Assets.xcassets/AppIcon.appiconset/icon_128x128@1x.png" width="128" height="128" alt="Right Click More app icon">

Right Click More 是一款 macOS Finder 右键工具，可以在当前目录创建文件和文件夹、打开终端或复制路径。项目采用 [MIT 许可证](LICENSE)。维护者在自己的 Mac 上开发和测试，目标系统为 macOS **15.7.x**，实测环境为 **15.7.5 / Apple Silicon / Xcode 16.4 / macOS 15.5 SDK**。

**创建空白文件**和**创建模板文件**两组菜单均支持 TXT、Markdown、JSON、DOCX、XLSX、PPTX，可分别勾选类型。每种类型可上传一个模板、重命名、移除，或用默认程序打开只读副本。

当前源码为 **0.3.0（build 9）**，支持自定义新建文件夹名称、完全磁盘访问设置入口、Terminal／iTerm2／Warp 默认终端选择和两个二级菜单动作：“打开终端于新标签页”“打开终端于新窗口”。范围见 [终端 PRD](docs/PRD-S3-TERMINALS.zh-CN.md)，实际验证与安装状态见 [终端验证记录](docs/S3-TERMINALS-VALIDATION.zh-CN.md)，变更见 [0.3.0 版本说明](docs/releases/0.3.0.zh-CN.md)。S2 历史证据保留在 [S2 验证记录](docs/S2-VALIDATION.zh-CN.md)。

```text
Right Click More ▸
├─ 创建文件 ▸
│  ├─ 创建空白文件（组标题）
│  ├─ 已选择的文件类型
│  ├──────────────────
│  ├─ 创建模板文件（组标题）
│  └─ 已选择的文件类型
├─ 新建文件夹
├─ 打开终端于新标签页
├─ 打开终端于新窗口
└─ 复制完整路径
```

两组类型平铺在同一子菜单内，最多三级。只有两组均有选择时显示中间分割线，空组隐藏。

首次打开后即可在已有访问权限的普通本地目录使用 Finder 菜单。需要访问受隐私保护的目录时，从“状态与授权”打开“完全磁盘访问权限”设置。云盘/第三方网盘、外接盘、SMB、最近使用、搜索结果、废纸篓及系统保护目录均不覆盖。维护者目前仅制作本机安装包，暂无通过 App Store 或其他渠道发布安装包的计划。

## 参与项目

遇到 Finder 菜单异常，或想建议新的右键操作，可以在 [Issues](https://github.com/yesn0w/right-click-more/issues) 描述当时的操作。准备修改代码或文档，请先阅读[贡献指南](CONTRIBUTING.md)。其中列出了无需签名即可运行的核心测试，以及验证主应用和 Finder 扩展所需的环境。

## 许可证

本项目的代码、文档和应用图标（含原图、优化母版及各尺寸资源）均按 MIT 许可证授权，版权署名为 `yesn0w`。你可以使用、修改、商用和再发布，包括闭源分发。分发本项目的副本或实质性部分时，请随附版权和许可声明。完整条款见 [LICENSE](LICENSE)。

## 文档和进度

- [总体 PRD 0.4](docs/PRD.zh-CN.md)
- [分阶段 PRD 0.4](docs/PHASED-PRD.zh-CN.md)
- [S2 PRD](docs/PRD-S2.zh-CN.md)
- [S2 Tech Spec](docs/TECH-SPEC-S2.zh-CN.md)
- [S2 实现与验证记录](docs/S2-VALIDATION.zh-CN.md)
- [S0 Tech Spec 0.2](docs/TECH-SPEC-S0.zh-CN.md)
- [实际验收记录与待验证项](docs/S0-VALIDATION.zh-CN.md)
- [S1 文件与菜单 Tech Spec](docs/TECH-SPEC-S1-FILES-MENU.zh-CN.md)
- [S1 实现验证与待验证项](docs/S1-VALIDATION.zh-CN.md)

0.3.0 发布回归中，SwiftPM 与 Xcode Debug 各通过 88 项测试，S1／S2／S3 隔离应用检查通过。文件夹用例覆盖配置迁移、默认名称、重名和重复请求；文件模板及终端的本机验证详见对应记录。Warp 仅完成模拟验证。

主窗口左侧先显示“状态与授权”，分隔线下为“创建文件”“新建文件夹”“打开终端”“复制路径”。创建页上下两组分别勾选类型；不勾选类型或关闭总开关仍可管理模板。上传后采用本次文件名，重命名点击保存才生效，取消保留原值；移除模板不取消类型勾选，后续恢复默认空白内容。查看使用独立受保护副本，外部程序另存不会更新模板。

在“新建文件夹”页可开关 Finder 菜单项，输入默认名称后按回车或点击“保存名称”。初始名称为“未命名文件夹”。同名文件或文件夹已存在时，会依次尝试“未命名文件夹 2”“未命名文件夹 3”。

升级保留原总开关和三种文本选择；新增 Office 空白类型及模板组默认不勾选。恢复默认菜单保留模板，同时恢复菜单选择、功能开关及默认文件夹名称。

打开终端页可选择默认终端并刷新安装状态。两个 Finder 动作各自决定打开方式，没有终端三级菜单或全局打开方式。默认终端变化后需重新打开菜单；未安装时保留原偏好并提示选择。默认终端没有会话窗口时，两项都创建一个窗口；已有窗口时，新标签页进入最近使用的窗口。“打开请求已提交”表示系统已接受请求。

“状态与授权”页按时间列出最近 5 次 Finder 操作。终端失败或结果未确认时，可从对应记录复制已解析的目录路径。清理已确认记录会移除这些行和路径，保留待核实项及请求去重凭据。系统限制访问时，该条记录提供权限设置入口。完全磁盘访问的开关状态请在系统设置中查看。

## 终端专项检查

```sh
xcodebuild -project RightClickMore.xcodeproj -scheme RightClickMore \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/S3DerivedData test
python3 scripts/check_s3_app.py --signed-group
```

检查使用隔离数据和主应用的 App Group 签名权限，默认不打开外部终端。`--open-terminal terminal` 或 `--open-terminal iTerm2` 配合 `--mode window|tab --directory 路径` 可做真实接口验证。实际 Warp 调用已禁止；Warp 只做模拟检查。

## 构建和测试

在项目目录运行。无第三方运行时依赖；Python 用于工程、图标资源生成以及安装和打包脚本。

```sh
python3 scripts/generate_project.py
swift test
xcodebuild -project RightClickMore.xcodeproj -scheme RightClickMore \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/S2DerivedData test
```

本轮构建使用 `build/S2DerivedData`。Debug 构建完成后运行 `python3 scripts/check_s2_app.py --signed-group`，验证使用隔离数据的生产模型、模板操作、目录范围与只读副本；增加 `--interactive` 可查看隔离界面，增加 `--open-office` 会实际用默认办公应用打开三种验证副本。

隔离验证程序始终使用 accessory 策略，不进入 Dock。已移除会留下 Dock 残影的 30 ms 显隐压力循环；验证程序不能代替正式安装应用的 Dock 验收。交互控制的 `reopen` 只检查同一窗口复用，不验证 Dock 策略切换。

工程已配置用户选定的开发签名 `Apple Development: 东旭 张 (XDHFKZ3NWR)`，Team ID 为 `K6927C9BS8`。签名证书和私钥不在仓库中。Xcode 项目含主应用、嵌入的 Finder 扩展、共享核心静态库和测试 Target。SDK/编译最低系统为 15.5，不代表支持范围扩大到 15.5。

图标原图保存在 [Artwork/AppIcon.png](Artwork/AppIcon.png)，保持用户提供的设计。优化母版为 [Artwork/AppIcon-macOS.png](Artwork/AppIcon-macOS.png)：1024×1024 透明 PNG，调整了留白、圆角和边缘；由内置 imagegen 编辑，提示词见 [生成记录](Artwork/AppIcon-macOS.prompt.txt)。运行 `python3 scripts/generate_app_icon.py` 可用 macOS 自带 `sips` 从该母版直接生成十个尺寸资源；资源已提交，普通构建无需重新生成。

应用启动后，菜单栏显示单色鼠标图标，点击可选择“打开主窗口”或“退出 Right Click More”。关闭主窗口（红色按钮或 Command-W）后，应用继续运行并隐藏 Dock 图标；重新打开主窗口会恢复 Dock 图标。最小化保留 Dock 图标。用户固定的 Dock 快捷方式及菜单栏的可见空间由 macOS 管理。技术规格及本次验收范围见 [菜单栏与图标 Tech Spec](docs/TECH-SPEC-MENUBAR.zh-CN.md)。

## Release 与 DMG

```sh
xcodebuild -project RightClickMore.xcodeproj -scheme RightClickMore \
  -configuration Release -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/S2DerivedData build
python3 scripts/package_dmg.py --derived-data-path build/S2DerivedData
```

输出在 `build/releases/`，不提交到 Git。DMG 只含签名的 `Right Click More.app`（内含 Finder 扩展）与 [安装说明](docs/INSTALL.zh-CN.txt)。打包脚本核对应用及扩展版本、代码签名，生成压缩映像并校验，另写 SHA-256 文件；不会覆盖已有 DMG。当前采用本人 Apple Development 签名，未公证，供本人在当前 Mac 本地安装使用。

使用自定义构建目录时，打包同样需要明确来源，例如 `python3 scripts/package_dmg.py --derived-data-path build/MenuBarDerivedData`。脚本对照源码中的版本、build 和后台应用标记拒绝旧构建，避免将旧产物发布为新版本。

从 DMG 安装时，先退出旧应用，再将完整的 `Right Click More.app` 复制至系统 `/Applications`（Macintosh HD → 应用程序）或个人 `~/Applications`，弹出映像后打开。当前源码中的扩展根据自身所在的应用包自动定位主应用，不再依赖固定安装路径；已发布的 0.3.0 安装包仍要求 `~/Applications`，需重新构建才能使用此修复。移动应用后，从新位置打开主应用；若 Finder 仍使用旧扩展，在系统设置中关闭再开启本扩展。不要直接从映像运行。终端版本说明见 [0.3.0](docs/releases/0.3.0.zh-CN.md)。

## 本机安装

先退出正在运行的 Right Click More，再运行：

```sh
python3 scripts/install_local.py --derived-data-path build/S2DerivedData --launch
```

安装 Release 构建时增加 `--configuration Release`。

构建使用了自定义 Derived Data 目录时，必须明确指定相同来源。本轮 S2 构建的安装命令为：

```sh
python3 scripts/install_local.py --derived-data-path build/S2DerivedData \
  --configuration Release --launch
```

`--derived-data-path` 默认值为 `build/DerivedData`；相对路径以仓库根目录为基准，也可传绝对路径。脚本先显示来源、目标及版本，核对主应用和扩展的 Bundle ID、版本、build 与当前源码配置，以及后台应用标记、图标和签名；旧构建会在替换之前被拒绝。

本机安装脚本仍安装至 `~/Applications/Right Click More.app`；也可将构建好的完整应用包手动安装至系统 `/Applications`。脚本备份旧版本，原子替换应用，只停止本产品扩展，保留共享配置；暂存及安装后均比对全部文件的 SHA-256，替换后验证失败会原子恢复旧版。备份在 `~/Library/Application Support/RightClickMore/BuildBackups/`。更新后先打开主应用完成系统注册，再验证 Finder 菜单；若扩展未恢复，可在系统设置中关闭再开启本扩展。

1. 在主应用点击“管理 Finder 扩展…”。本机 macOS 15.7.5 将它列在“通用 → 登录项与扩展 → 文件提供程序”中，开启 Right Click More。
2. 需要完全磁盘访问时，在“状态与授权”点击“打开完全磁盘访问权限设置”，进入“隐私与安全性 → 完全磁盘访问权限”。开启 Right Click More 并按系统提示重新打开应用。列表里找不到时，点击“在 Finder 中显示应用”，用系统设置里的“+”添加当前安装包。
3. 在“创建文件”页分别选择两组允许显示的类型，然后在普通本地目录的 Finder 文件区域右键，使用 Right Click More 子菜单。空白类型与未上传模板的类型创建 `未命名.ext`，有模板时使用其已保存名称和内容，重名递增编号。成功后请求 Finder 选中；定位失败仍保留创建成功，可从状态页定位或打开所在目录。此前真实 Finder 测试目录为 `/Users/richard/RightClickMore-S0-Test`；本轮隔离测试使用被忽略的 `.build/`、`build/evidence/s2-app-check/` 与独立 App Group 验证目录。
4. 在“打开终端”页选择默认软件，通过两个二级入口选择新窗口或新标签页；在新会话执行 `pwd` 核对实际工作目录。本版使用原生服务／URI，已移除旧 Apple Events 自动化权限；失败时可使用状态页的复制目录路径入口。

结果未确认时先检查实际文件或终端，不重复点击。关闭状态窗口不等于退出应用，可从菜单栏鼠标图标重新打开；从菜单退出后，下次 Finder 动作可重新唤起。更新测试出现过“应用程序已不能再打开”提示，目前签名与退出后唤起已验证恢复；系统重启后的回归仍待执行。

## 源码分工

`FinderExtension/` 只捕获菜单和提交请求；`App/` 执行创建文件、新建文件夹、打开终端和复制路径；`Sources/RightClickMoreCore/` 提供协议、解析、排他创建和原子存储。共享容器通过系统 App Group API 获取，不在代码中拼接容器路径。主应用在执行与恢复前检查真实目标和排除目录，并遵循当前文件权限。范围协议 v2 首次启动时替换 v1 的范围标识，升级前展开的旧菜单需要重新打开。

项目主分支为 `main`，可直接在 Xcode 中打开继续开发。S2 必做功能已实现并本机安装，按 [S2 验证记录](docs/S2-VALIDATION.zh-CN.md)区分自动检查、实际操作和待验证项；S0／S1 历史验收本轮暂时忽略。本次本机安装使用 `build/TerminalFixRelease` 中的 Release 构建。
