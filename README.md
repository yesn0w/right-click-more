# Right Click More

<img src="App/Assets.xcassets/AppIcon.appiconset/icon_128x128@1x.png" width="128" height="128" alt="Right Click More app icon">

仅供本人本地安装使用的 macOS Finder 右键工具。当前开发版实现 S2：**创建空白文件、创建模板文件**两组各支持 TXT、Markdown、JSON、DOCX、XLSX、PPTX，独立选择菜单类型；每类型一个模板，提供上传、移除、显式保存重命名，以及用默认程序打开只读查看副本。保留完整路径复制、系统 Terminal、四页侧栏和目录授权。只开发和测试 macOS **15.7.x**；本轮使用 **15.7.5 / Apple Silicon / Xcode 16.4 / macOS 15.5 SDK**。

当前源码为 **0.2.0（build 7）**。范围见 [S2 PRD](docs/PRD-S2.zh-CN.md)，实现方案见 [S2 Tech Spec](docs/TECH-SPEC-S2.zh-CN.md)，实际验证与待验证项见 [S2 验证记录](docs/S2-VALIDATION.zh-CN.md)，变更见 [0.2.0 版本说明](docs/releases/0.2.0.zh-CN.md)。

```text
Right Click More ▸
├─ 创建文件 ▸
│  ├─ 创建空白文件（组标题）
│  ├─ 已选择的文件类型
│  ├──────────────────
│  ├─ 创建模板文件（组标题）
│  └─ 已选择的文件类型
├─ 在此打开终端
└─ 复制完整路径
```

两组类型平铺在同一子菜单内，最多三级。只有两组均有选择时显示中间分割线，空组隐藏。

默认请求授权内置启动磁盘根目录 `/`。用户确认后，在其下未同步的普通本地目录使用；根目录授权不绕过系统权限或产品排除项。云盘/第三方网盘、外接盘、SMB、最近使用、搜索结果、废纸篓及系统保护目录均不覆盖。当前没有 App Store 或公开分发计划。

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

本轮共享核心测试共 74 项，SwiftPM 与 Xcode 原生测试均通过。新增测试覆盖两组 4,096 种选择组合、Office 结构与格式伪装、上传大小边界、迁移恢复、只读副本及清理等；带生产沙盒权限的隔离应用检查与真实 Finder 创建流程已通过。S1 及之前的验收项本轮暂时忽略，历史状态保持不变；S2-08 路径复制扩展延期，完整人工验收和性能采样仍有待验证项。

主窗口左侧先显示“状态与授权”，分隔线下为“创建文件”“打开终端”“复制路径”。创建页上下两组分别勾选类型；不勾选类型或关闭总开关仍可管理模板。上传后采用本次文件名，重命名点击保存才生效，取消保留原值；移除模板不取消类型勾选，后续恢复默认空白内容。查看使用独立受保护副本，外部程序另存不会更新模板。

升级保留原总开关和三种文本选择；新增 Office 空白类型及模板组默认不勾选。恢复默认菜单保留模板与授权，只恢复菜单选择和功能开关。

打开终端页保留系统 Terminal 和菜单开关；文件使用父目录，文件夹使用自身。首次实际操作时系统可能请求自动化授权；结果未确认时可在状态页复制目录路径。

## 构建和测试

在项目目录运行。无第三方运行时依赖；Python 用于工程、图标资源生成以及安装和打包脚本。

```sh
python3 scripts/generate_project.py
swift test
xcodebuild -project RightClickMore.xcodeproj -scheme RightClickMore \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/S2DerivedData test
```

本轮构建使用 `build/S2DerivedData`。Debug 构建完成后运行 `python3 scripts/check_s2_app.py --sandbox`，验证使用隔离数据的生产模型、模板操作、授权边界与只读副本；增加 `--interactive` 可查看隔离界面，增加 `--open-office` 会实际用默认办公应用打开三种验证副本。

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

从 DMG 安装时，先退出旧应用，再复制至 `~/Applications/Right Click More.app`，弹出映像后打开。不要直接从映像或系统 `/Applications` 运行，扩展会按用户主目录下的固定位置唤起主应用。版本说明见 [0.2.0](docs/releases/0.2.0.zh-CN.md)。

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

安装位置固定为 `~/Applications/Right Click More.app`。脚本备份旧版本，原子替换应用，只停止本产品扩展，保留配置与书签；暂存及安装后均比对全部文件的 SHA-256，替换后验证失败会原子恢复旧版。备份在 `~/Library/Application Support/RightClickMore/BuildBackups/`。更新后先打开主应用完成系统注册，再验证 Finder 菜单；若扩展未恢复，可在系统设置中关闭再开启本扩展。

1. 在主应用点击“管理 Finder 扩展…”。本机 macOS 15.7.5 将它列在“通用 → 登录项与扩展 → 文件提供程序”中，开启 Right Click More。
2. 点击“授权根目录 /…”，在系统选择器确认启动磁盘根目录 `/`（通常显示为 Macintosh HD）。取消或选错目录保留旧授权；旧局部授权不会自动扩大。
3. 在“创建文件”页分别选择两组允许显示的类型，然后在普通本地目录的 Finder 文件区域右键，使用 Right Click More 子菜单。空白类型与未上传模板的类型创建 `未命名.ext`，有模板时使用其已保存名称和内容，重名递增编号。成功后请求 Finder 选中；定位失败仍保留创建成功，可从状态页定位或打开所在目录。此前真实 Finder 测试目录为 `/Users/richard/RightClickMore-S0-Test`；本轮隔离测试使用被忽略的 `.build/`、`build/evidence/s2-app-check/` 与独立 App Group 验证目录。
4. 在 Finder 选择“在此打开终端”，在新会话执行 `pwd` 核对目录。首次可能出现自动化授权；权限被拒绝或结果未确认时，可在“状态与授权”查看说明并复制目录路径。

结果未确认时先检查实际文件或终端，不重复点击。关闭状态窗口不等于退出应用，可从菜单栏鼠标图标重新打开；从菜单退出后，下次 Finder 动作可重新唤起。更新测试出现过“应用程序已不能再打开”提示，目前签名与退出后唤起已验证恢复；系统重启后的回归仍待执行。

## 源码分工

`FinderExtension/` 只捕获菜单和提交请求；`App/` 统一执行三类动作并持有私有书签；`Sources/RightClickMoreCore/` 提供协议、解析、排他创建和原子存储。共享容器通过系统 App Group API 获取，不在代码中拼接容器路径。所有动作都在执行前重新校验授权。

项目主分支为 `main`，可直接在 Xcode 中打开继续开发。S2 必做功能已实现并本机安装，按 [S2 验证记录](docs/S2-VALIDATION.zh-CN.md)区分自动检查、实际操作和待验证项；S0／S1 历史验收本轮暂时忽略。本轮构建目录为 `build/S2DerivedData`，安装时显式指定该来源。
