# Right Click More

[English](README.md)

<img src="App/Assets.xcassets/AppIcon.appiconset/icon_128x128@1x.png" width="128" height="128" alt="Right Click More 应用图标">

在 Finder 的普通本地文件夹中，右键即可创建文件和文件夹、打开终端或复制完整路径。本项目面向搭载 Apple 芯片、运行 macOS 15.0 及更高版本的 Mac。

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

在主应用的「创建文件」页，可为空白文件和模板分别勾选 TXT、Markdown、JSON、DOCX、XLSX 和 PPTX。勾选模板格式后，菜单中才会出现「创建模板文件」分组。每种格式可上传一个模板。

默认终端可选 Terminal、iTerm2 或 Warp（Warp 仅做过模拟验证）。

## 在 Finder 中使用

1. 打开安装包，将 **Right Click More** 拖进「应用程序」文件夹，再从「应用程序」中打开它。
2. 在「状态与授权」点击「管理 Finder 扩展…」，在系统设置中启用 Right Click More。
3. 在本地文件夹的空白处右键，选择 **Right Click More → 创建文件 → Markdown .md**，即可在当前目录生成 Markdown 文件。

要调整菜单、管理模板或查看最近操作，点击菜单栏的鼠标图标，选择「打开主窗口」。在「状态与授权 → 语言」中，默认选项为「跟随系统」，也可以选「简体中文」或「English」。跟随系统时，应用按 macOS 首选语言的顺序选择中文或英文；两者都没有时使用英文。重新展开 Finder 菜单即可看到更改。这一页也显示当前安装的版本号和构建号。

[贡献指南（构建与测试）](CONTRIBUTING.zh-CN.md#构建和测试) · [反馈问题](https://github.com/yesn0w/right-click-more/issues) · [项目文档](docs/README.zh-CN.md) · [MIT 许可证](LICENSE)（[中文译文](LICENSE.zh-CN)）
