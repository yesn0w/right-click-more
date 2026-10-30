# Right Click More

<img src="App/Assets.xcassets/AppIcon.appiconset/icon_128x128@1x.png" width="128" height="128" alt="Right Click More app icon">

仅供本人本地安装使用的 macOS Finder 右键工具。当前为 **S0 技术原型**：Markdown 创建、完整路径复制、系统 Terminal，以及目录授权和请求通信。只开发和测试 macOS **15.7.x**；本轮使用 **15.7.5 / Apple Silicon / Xcode 16.4 / macOS 15.5 SDK**。

当前打包版本为 **0.1.0（build 2）**。私有仓库 [yesn0w/right-click-more](https://github.com/yesn0w/right-click-more) 的 [v0.1.0 Release](https://github.com/yesn0w/right-click-more/releases/tag/v0.1.0) 提供 DMG 与 SHA-256。这个版本号不表示 S1 功能或完整 S0 验收已经完成。

```text
Right Click More ▸
├─ 新建文件 ▸
│  └─ Markdown .md
├─ 在此打开终端
└─ 复制完整路径
```

默认请求授权内置启动磁盘根目录 `/`。用户确认后，在其下未同步的普通本地目录使用；根目录授权不绕过系统权限或产品排除项。云盘/第三方网盘、外接盘、SMB、最近使用、搜索结果、废纸篓及系统保护目录均不覆盖。当前没有 App Store 或公开分发计划。

## 文档和进度

- [总体 PRD 0.3](docs/PRD.zh-CN.md)
- [分阶段 PRD 0.3](docs/PHASED-PRD.zh-CN.md)
- [S0 Tech Spec 0.2](docs/TECH-SPEC-S0.zh-CN.md)
- [实际验收记录与待验证项](docs/S0-VALIDATION.zh-CN.md)

原生签名构建和 37 项自动化测试通过；Finder 连续 20 次创建、文件/文件夹语义、文件路径复制、多选隐藏、退出后唤起和撤销/恢复授权已验证。Terminal 正确目录已获得用户反馈，冷启动、权限拒绝及特殊字符矩阵仍待完整复验。**S0 尚未整体放行，不能据此进入 S1。**

## 构建和测试

在项目目录运行。无第三方运行时依赖；Python 用于工程、图标资源生成以及安装和打包脚本。

```sh
python3 scripts/generate_project.py
swift test
xcodebuild -project RightClickMore.xcodeproj -scheme RightClickMore \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/DerivedData test
```

工程已配置用户选定的开发签名 `Apple Development: 东旭 张 (XDHFKZ3NWR)`，Team ID 为 `K6927C9BS8`。签名证书和私钥不在仓库中。Xcode 项目含主应用、嵌入的 Finder 扩展、共享核心静态库和测试 Target。SDK/编译最低系统为 15.5，不代表支持范围扩大到 15.5。

图标原图保存在 [Artwork/AppIcon.png](Artwork/AppIcon.png)，使用用户提供的设计。运行 `python3 scripts/generate_app_icon.py` 可用 macOS 自带 `sips` 重新生成十个尺寸资源；资源已提交，普通构建无需重新生成。

## Release 与 DMG

```sh
xcodebuild -project RightClickMore.xcodeproj -scheme RightClickMore \
  -configuration Release -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/DerivedData build
python3 scripts/package_dmg.py
```

输出在 `build/releases/`，不提交到 Git。DMG 只含签名的 `Right Click More.app`（内含 Finder 扩展）与 [安装说明](docs/INSTALL.zh-CN.txt)。打包脚本核对应用及扩展版本、代码签名，生成压缩映像并校验，另写 SHA-256 文件；不会覆盖已有 DMG。当前采用本人 Apple Development 签名，未公证，供本人在当前 Mac 本地安装使用。

从 DMG 安装时，先退出旧应用，再复制至 `~/Applications/Right Click More.app`，弹出映像后打开。不要直接从映像或系统 `/Applications` 运行，扩展会按用户主目录下的固定位置唤起主应用。版本说明见 [0.1.0](docs/releases/0.1.0.zh-CN.md)。

## 本机安装

先退出正在运行的 Right Click More，再运行：

```sh
python3 scripts/install_local.py --launch
```

安装 Release 构建时增加 `--configuration Release`。

安装位置固定为 `~/Applications/Right Click More.app`。脚本验证 Bundle ID 和签名，备份旧版本，原子替换应用，只停止本产品扩展，保留配置与书签。备份在 `~/Library/Application Support/RightClickMore/BuildBackups/`。更新后先打开主应用完成系统注册，再验证 Finder 菜单；若扩展未恢复，可在系统设置中关闭再开启本扩展。

1. 在主应用点击“管理 Finder 扩展…”。本机 macOS 15.7.5 将它列在“通用 → 登录项与扩展 → 文件提供程序”中，开启 Right Click More。
2. 点击“授权根目录 /…”，在系统选择器确认启动磁盘根目录 `/`（通常显示为 Macintosh HD）。取消或选错目录保留旧授权；旧局部授权不会自动扩大。
3. 在普通本地目录的 Finder 文件区域右键，使用 Right Click More 子菜单。本轮仍使用已确认未同步的 `/Users/richard/RightClickMore-S0-Test` 保存测试文件。新建 Markdown 会以 `未命名.md`、`未命名 2.md` 等名称落盘并请求 Finder 显示。
4. Terminal 首次操作可能出现系统自动化授权；允许后，在本次新终端会话执行 `pwd` 核对。拒绝时可使用主应用中的复制目录路径恢复入口。

结果未确认时先检查实际文件或终端，不重复点击。关闭状态窗口不等于退出应用；从菜单退出后，下次 Finder 动作可重新唤起。更新测试出现过“应用程序已不能再打开”提示，目前签名与退出后唤起已验证恢复；系统重启后的回归仍待执行。

## 源码分工

`FinderExtension/` 只捕获菜单和提交请求；`App/` 统一执行三类动作并持有私有书签；`Sources/RightClickMoreCore/` 提供协议、解析、排他创建和原子存储。共享容器通过系统 App Group API 获取，不在代码中拼接容器路径。所有动作都在执行前重新校验授权。

项目主分支为 `main`，可直接在 Xcode 中打开继续开发。先完成 [S0 待验证清单](docs/S0-VALIDATION.zh-CN.md)，再开展 TXT、JSON 等 S1 功能。
