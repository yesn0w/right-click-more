# 参与 Right Click More

[English](CONTRIBUTING.md)

## 反馈 Finder 问题

先在 [Issues](https://github.com/yesn0w/right-click-more/issues) 查找相同现象。若已有报告，可以补充你的复现条件。新报告请写明 macOS 和应用版本、点击的菜单项、点击时选中了什么，以及预期和实际结果。例如，在一个普通本地文件夹的空白处右键，与选中两个文件后右键，会给扩展提供不同的上下文。

用「本地文件夹」「同步目录」等描述目录类型。粘贴路径、日志或截图前，请隐去用户名、私人文件名和模板内容。建议新功能时，请描述你目前怎样完成这项工作，以及希望省去哪一步。

## 构建和测试

### 运行核心测试

共享核心在 `Sources/RightClickMoreCore/`，对应测试在 `Tests/RightClickMoreCoreTests/`。在装有 Swift 工具链的 Mac 上，从仓库根目录运行以下命令即可测试菜单配置、路径处理、文件创建和模板逻辑。此步骤无需开发者签名或安装应用。

```sh
swift test
```

主应用在 `App/`，右键菜单入口在 `FinderExtension/`。涉及这两处的改动，请说明是否在 Finder 中实际操作过。可在普通本地磁盘建一个空文件夹，用它检查菜单、生成的文件和重名行为。

### 测试结束后清理

核心测试和 S1、S2、S3 应用验证脚本会清理本轮创建的临时文件夹。应用验证的日志、报告和截图保存在对应的 `build/evidence/s*-app-check/` 中。S1 和 S2 会检查文件是否已创建；要验证 Finder 是否选中了它，请用实际右键菜单操作。

手动验收时，在普通本地磁盘新建一个本轮专用的空文件夹。无论通过、失败还是提前停止，先关闭本轮打开的 Finder 窗口、Office 测试文档和终端标签页或窗口，再删除专用文件夹及其中的测试文件。若终端标签页开在已有窗口中，只关闭新标签页。

使用 `--interactive` 时，从验证应用自己的菜单栏图标选择退出，脚本随后清理目录。S1 也可以向脚本打印的目录中的 `control` 文件写入 `quit`。S2 的 `--open-office` 和 S3 使用临时目录的 `--open-terminal` 会保持验证应用运行，方便先检查并关闭测试文档或终端。S3 使用 `--directory` 时，传入的目录由你管理。

### 从源码安装

应用面向搭载 Apple 芯片、运行 macOS 15.0 及更高版本的 Mac，已在 macOS 15.7.x 和 27.2.x 上实测。工程使用维护者的开发签名和 App Group，在其他 Mac 上构建前请为主应用和 Finder 扩展配置自己的签名与共享容器。

更新前先从菜单栏退出旧版。在仓库根目录运行以下命令，安装脚本会备份已有副本，将新版本安装到 `~/Applications` 并启动应用。

```sh
xcodebuild -project RightClickMore.xcodeproj -scheme RightClickMore \
  -configuration Release -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/DerivedData build
python3 scripts/install_local.py --configuration Release --launch
```

安装后按 [Finder 使用步骤](README.zh-CN.md#在-finder-中使用)启用扩展。

## 提交 Pull Request

每个 PR 尽量解决一个使用场景。说明用户会看到什么变化，附上关联的 Issue（如有），并列出实际运行的检查。只改文档时，检查链接和示例即可。涉及界面或菜单时，一张去除私人信息的前后对比图可以帮助复核。

工程结构由 `scripts/generate_project.py` 生成。若改动影响生成结果，请在根目录运行 `python3 scripts/generate_project.py`，一并提交生成器和对应工程变更。构建产物、个人签名材料和本机测试数据留在本地。

提交贡献前，请确认你有权按本项目的 [MIT 许可证](LICENSE)（[中文译文](LICENSE.zh-CN)） 提供改动。如包含第三方代码或素材，请在 PR 中说明来源、附上适用许可，并保留原有署名。

## 发布新版本

每当 PR 改动了软件或安装包时，请同步更新版本号，并在提交 PR 时一并将新生成的 DMG 和 `.sha256` 文件发布到对应的 GitHub Release。

在 `Config/App-Info.plist` 和 `Config/Finder-Info.plist` 中同步更新版本号和构建号，并更新 `Sources/RightClickMoreCore/Models.swift` 里的 `Product.version`。按上文命令构建签名的 Release 版本后，运行 `python3 scripts/package_dmg.py --derived-data-path build/DerivedData` 生成安装包。

给实际构建的提交打上对应的版本标签（例如 `v0.4.2`），在该版本的 GitHub Release 中上传 DMG 和配套的 `.sha256` 文件。发布说明先写完整英文，再写完整简体中文。发布后，从页面下载两个附件并校验安装包。
