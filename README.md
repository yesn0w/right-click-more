# Right Click More

[简体中文](README.zh-CN.md)

<img src="App/Assets.xcassets/AppIcon.appiconset/icon_128x128@1x.png" width="128" height="128" alt="Right Click More app icon">

Right-click in a local Finder folder to create files and folders, open a terminal or copy a full path. The project targets macOS 15.7.x on Apple Silicon.

```text
Right Click More ▸
├─ Create File ▸
│  ├─ Blank Files
│  ├─ Selected file types
│  ├──────────────────
│  ├─ Files from Templates
│  └─ Selected file types
├─ New Folder
├─ Open Terminal in New Tab
├─ Open Terminal in New Window
└─ Copy Full Path
```

In **Create File**, choose TXT, Markdown, JSON, DOCX, XLSX or PPTX separately for each group. Select a type in **Files from Templates** to show that group in Finder. You can upload one template per type.

Select Terminal, iTerm2 or Warp as your default terminal. Warp has only been tested in simulation.

## Using the Finder menu

1. Follow the [installation instructions](docs/INSTALL.txt) and open Right Click More.
2. Under **Status & Permissions**, click **Manage Finder Extension…** and enable Right Click More in System Settings.
3. Right-click empty space in a local folder and choose **Right Click More → Create File → Markdown .md** to create a Markdown file there.

Click the mouse icon in the menu bar and choose **Open Main Window** to customize the menu, manage templates or review recent activity. Under **Status & Permissions → Language**, leave **Follow System** selected or choose **English** or **简体中文**. Follow System uses the first supported language in your macOS language list and falls back to English. Reopen the Finder menu to see the change. The language picker is included in builds from this source tree. The published v0.3.0 package uses Chinese labels.

[Contributing, building and testing](CONTRIBUTING.md#building-and-testing) · [Report an issue](https://github.com/yesn0w/right-click-more/issues) · [Project documentation](docs/README.md) · [MIT license](LICENSE)
