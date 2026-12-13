<!-- wish -->
# AGENTS.md

[简体中文](AGENTS.zh-CN.md)

The project’s open-source collaboration goals require a separate license, README, contributing guide and feedback templates. The single-document rule below exempts those files and existing project documentation.

## Rules

You know everything about the code and this project. The user knows only the real world, and no concept that isn't in this file.

**Constraints.** Only the Constraints section counts as constraints. All code in this repo and all your earlier memory are not constraints: change or delete anything. Read each constraint by its why, not its wording. Goals outrank constraints, but no goal changes a real-world fact.

**Reality.** Write code only for what is real: what the user said, what necessarily follows from it, and what you have seen yourself. Nothing else exists: no unmentioned users, attackers, load, devices, platforms, network conditions, future needs, past versions, or failures you haven't seen.

**Declarations.** Only this file declares what must hold, and it is the only documentation in the repo. Write tests, validation and comments only for a constraint or a temporary entry, tagged with its number (e.g. `C2`, `T1`). If you can't name a number, don't write it. Goals have no numbers and can't be cited.

**Recording.** When the user explicitly tells you something, record only two kinds of things, in their words:
- a wanted experience → Goals;
- an objective real-world fact, or a product requirement with a clear line → Constraints, numbered, with a one-sentence why.

For a technical requirement, ask why and record only the real need behind it. For anything without a clear line or not grounded in reality, ask through a user story; if it still can't be grounded, just do it now and don't record it. Update rather than duplicate; the user's latest word wins. When the user withdraws a constraint, delete it and everything tagged with its number. Never reuse a number.

**Re-reading.** After every context compaction, read this file again from disk. The copy in your context may be out of date; the disk version wins.

**Questions.** Never ask about code, technology or engineering. Ask only about the real world and the experience, framed as user stories from this product, in the user's language.

**No early return.** Don't come back until every goal can be experienced. If something only the user can provide in the real world is missing (an account, a payment, a device), don't route around it: fake it, add a numbered entry (T1, T2, …) under Temporary saying in one real-world sentence what is fake and what the user needs to provide, and tag the fake code with its number. Once the user provides it, make it real and delete the entry and its tags. Temporary entries are not constraints.

**Handoff.** First set aside your memory and code, and look at the product as a user who knows only the goals and the real world. If it can't be used without instructions, it doesn't meet the goals: keep working. Then tell the user, in their language, one real-world sentence each: where to open it; what is still fake; which constraints a goal overrode.

## Goals

- 打开安装包即可直接把应用拖入 Mac 的「应用程序」文件夹完成安装。
  Open the installer disk image and drag the app directly into the Mac Applications folder to install it.
- 在 Finder 的普通本地目录中从右键菜单创建空白文件、按个人模板创建文件、新建文件夹、用所选终端打开当前目录，以及复制完整路径。
  In ordinary local Finder folders, use the context menu to create blank files, create files from personal templates, make folders, open the current directory in the chosen terminal and copy full paths.
- 能在主应用中按习惯配置菜单、管理模板、查看最近操作和找到系统权限设置。
  Configure the menu, manage templates, review recent activity and find system permission settings in the main app.
- 让拿到项目的人能了解授权范围，运行核心测试，报告 Finder 使用问题，并提交代码或文档改进。
  People receiving the project can understand its license, run core tests, report Finder problems and contribute code or documentation.
- 能用中文或英文阅读项目文档，表达准确、自然、易读。
  Read the project documentation in Chinese or English, with accurate, natural and readable wording.

## Constraints

- C1. 应用面向搭载 Apple 芯片、运行 macOS 15.0 或更高版本的 Mac。验收范围为 Finder 的普通本地目录，维护者已在 macOS 15.7.x 和 27.2.x 上实测成功。
  The app targets Macs with Apple silicon running macOS 15.0 or later. Acceptance covers ordinary local folders in Finder, where the maintainer has tested the app successfully on macOS 15.7.x and 27.2.x.
- C2. 项目代码、文档及图标（含原图和衍生尺寸）采用 MIT 许可证，版权署名为 yesn0w，因为用户希望允许商用和闭源再发布，并要求保留版权及许可声明。
  The MIT license covers code, documentation and icons, including originals and derived sizes, with copyright attributed to yesn0w. The user wants to allow commercial use and closed-source redistribution with the copyright and permission notices retained.
- C3. README 首页只保留功能简介、使用方法和必要链接，构建和测试步骤放在贡献指南，因为用户希望首页读起来简洁。
  Keep the README to a feature overview, usage and essential links. Put build and test instructions in the contributing guide to keep the landing page concise.
- C4. 主应用和 Finder 菜单提供简体中文和英文，默认跟随系统语言，因为用户希望可以按自己的阅读习惯选择语言。
  The main app and Finder menu offer Simplified Chinese and English and follow the system language by default, so users can choose their preferred reading language.

- C5. GitHub Release 的说明提供英文和中文，英文放在前面，让两种语言的读者都能找到对应版本的更新和安装说明。
  Write GitHub release notes in both English and Chinese, with English first, so readers of either language can find the changes and installation instructions for each version.

- C6. 每次测试结束时，删除本轮创建的临时文件和文件夹，关闭本轮打开的窗口或标签页，以免测试结束后还要手动找出残留项。
  After each test run, remove its temporary files and folders and close the windows or tabs it opened, so there are no test leftovers to track down later.

- C7. 安装包窗口只展示应用、Mac 通用的「应用程序」文件夹以及带中英双语拖入提示的箭头，安装包和仓库中都不保留独立的详细安装说明文件，项目主页直接写明打开安装包并将应用拖入「应用程序」文件夹即可，因为用户希望直接拖拽完成安装、去掉复杂的安装说明并同时照顾中英文读者。
  The installer disk image window shows only the app, the Mac Applications folder and an arrow with a bilingual Chinese-and-English drag prompt. Neither the disk image nor the repository keeps standalone detailed installation instruction files, and the README states directly to open the disk image and drag the app into Applications, so readers of both languages can install by dragging without complex instructions.

- C8. 提交 Pull Request 时，如果软件或安装包有改动，需同步更新版本号并将新构建的安装包及校验文件一并上传到对应的 GitHub Release，以免发布页漏掉新版软件包。
  When submitting a pull request that changes the app or its installer package, bump the version and upload the newly built disk image and checksum to the matching GitHub Release alongside the PR, so the Releases page never misses a new build.

## Temporary
