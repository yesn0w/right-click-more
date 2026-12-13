# Right Click More project documentation

[简体中文](README.zh-CN.md)

[Version 0.4.2](releases/0.4.2.md) introduces the drag-to-install disk image; [Version 0.4.1](releases/0.4.1.md) lists the macOS 15.0 requirement for Macs with Apple silicon.

For installation and current menu labels, see the [user guide](../README.md#using-the-finder-menu). The specifications and test records below describe individual releases. A requirement or a test plan records what was intended. The validation record for that build shows what was actually checked.

## Terminal support in 0.3.0

Version 0.3.0 (build 9), released on November 17, 2026, added terminal actions, updated file permissions and made the default name for new folders configurable.

On November 1, 2026, the maintainer prioritized the default terminal and separate Finder actions for new tabs and windows. Remaining S2 work and other S3 features were deferred. Warp was checked in simulation only, at the maintainer’s request.

- [S3 terminal requirements](PRD-S3-TERMINALS.md) cover supported apps, menu actions, upgrades and failure behavior.
- [S3 validation](S3-TERMINALS-VALIDATION.md) records automated checks, local terminal behavior and outstanding tests.
- [0.3.0 release notes](releases/0.3.0.md)

## Plans, specifications and earlier releases

The overall and phased requirements are draft 0.4, updated October 31, 2026. The S2 requirements are draft 0.2. S0 was implemented and installed, with acceptance still incomplete. S1-02 and S1-05 were implemented at the maintainer’s request. Some integration checks remain open. S2 proceeded under its own requirements without changing earlier acceptance results.

- [Product requirements](PRD.md) and [phased plan](PHASED-PRD.md) describe priorities, context rules, permissions, architecture, quality targets and the S0–S4 acceptance criteria.
- [S2 requirements](PRD-S2.md) and [technical specification](TECH-SPEC-S2.md) cover two independently selectable groups of six formats, one template per format, upload, removal, explicit rename, protected preview, configuration migration and bounded Office validation. Additional path formats were optional.
- [S2 validation](S2-VALIDATION.md) records the 74-test core and native suites, isolated sandbox checks, Office previews, rename interactions and file creation in Finder. See the [0.2.0 release notes](releases/0.2.0.md) for defaults and upgrade behavior.
- [S0 specification](TECH-SPEC-S0.md) describes the project, menu, authorization, request protocol, actions and acceptance mapping. The [menu bar and icon specification](TECH-SPEC-MENUBAR.md) covers the persistent menu bar icon and Dock behavior. [S0 validation](S0-VALIDATION.md) includes 37 automated tests, actual Finder results and outstanding checks.
- [S1 files and menus](TECH-SPEC-S1-FILES-MENU.md) covers the four-page sidebar, six switches, three formats and reveal recovery. [S1 validation](S1-VALIDATION.md) includes core tests, builds, isolated UI checks and outstanding integration work for the 0.1.2 development build.
- [Build and install](../CONTRIBUTING.md#building-and-testing) · [Enable the Finder extension](../README.md#using-the-finder-menu)
- [0.1.0](releases/0.1.0.md) covers the private installation package, icon and limitations. [0.1.1](releases/0.1.1.md) covers the menu bar, Dock, icon and build-source checks. [0.1.2](releases/0.1.2.md) covers three file formats, live settings, sidebar navigation, reveal recovery and the verifier’s Dock fix.

The plans target personal installation and manual updates on the maintainer’s Mac with Apple silicon. The recorded environment was macOS 15.7.5 on Apple Silicon, Xcode 16.4 and the macOS 15.5 SDK. The plans exclude App Store release, public distribution, notarization, a download site, billing, an update service and external user tests. They retain local signing, permissions, extension enablement, configuration backup and removal. S3 covers personal daily use and S4 covers stable local installation.

The original scope used a user-authorized startup disk root (`/`). Actions support ordinary folders on that disk. Cloud and third-party sync folders (including downloaded files and synced Desktop or Documents), external disks, SMB volumes, Recents, search results, Trash and protected system folders are excluded throughout S0–S4. No compatibility work, acceptance tests or alternative entry points were planned for them.

The original editable online drafts are separate copies and were not synchronized with the local revisions. [Overall requirements](https://chatgpt.com/space/page_379f28d4b8ac8191bbc69683214bc392) · [Phased requirements](https://chatgpt.com/space/page_ac4e375723d081918c121975b1405f57) · [S0 specification](https://chatgpt.com/space/page_53f758a6f0d48191971cc96cbf83293a)
