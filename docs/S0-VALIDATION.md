# Right Click More S0 validation record

[简体中文](S0-VALIDATION.zh-CN.md)

October 30, 2026. The prototype was implemented and installed. Overall S0 acceptance remains incomplete. “Partial” means at least one required observation is missing. [S0 specification 0.2](TECH-SPEC-S0.md)

## Environment and authorization

| Item | Observed value |
|---|---|
| OS and hardware | macOS 15.7.5, 24G624, Apple Silicon / arm64, 64 GiB |
| Tools | Xcode 16.4 / 16F6, macOS 15.5 SDK |
| Signing | Apple Development: 东旭 张 (XDHFKZ3NWR), team K6927C9BS8 |
| Installed app | `~/Applications/Right Click More.app` |
| Test folder | `~/RightClickMore-S0-Test`, explicitly chosen for testing and confirmed unsynced |

This run did not reboot the Mac, close unrelated terminal sessions or change other Finder extensions. Excluded contexts remain outside compatibility coverage.

## 0.1.0 icon and package

On October 30 the maintainer requested a first private release, 0.1.0 build 2 for both targets. The source image matched `Artwork/AppIcon.png` by SHA-256. Ten macOS asset sizes were correct. Xcode produced `AppIcon.icns` and the asset catalog and included the icon name in Info.plist.

The native suite passed 37 tests with zero failures (`build/v0.1.0-tests.xcresult`, `build/xcode-v0.1.0-test.log`). Release arm64 built (`build/xcode-v0.1.0-release.log`). The fixed-path installed About window displayed the selected icon and 0.1.0 (2), root authorization returned and the extension stayed enabled.

`RightClickMore-0.1.0-arm64.dmg` verified. On a read-only mount the app and instructions were the only visible items. The app contained the extension. Signatures passed and every file hash matched the Release and installed copies. SHA-256: `311d0cc7ca3f077ce177379542d6a6229527337e45d29286243268c2aaba104e`. Manifest: `build/evidence/v0.1.0-package.json`. The image was unmounted. Terminal and reboot matrices were not rerun.

## Root-grant change

On October 30 the user authorized `/` through the updated picker. Configuration revision was 5, root URL `file:///`. The old partial grant remained until confirmation. Native tests passed 37/37, including five new cases for root authorization, exclusions across actions, similar names, ordinary subdirectory creation and lexical symlink copying. Evidence: `build/S0-root-grant-tests.xcresult` and `build/xcode-root-grant-test.log`.

The installed signatures passed, and hashes of app, extension and script matched the tested build (`build/evidence/root-grant-installed-build.json`). The window showed the root grant and the extension read it. Finder created `未命名 22.md` with nine UTF-8 bytes of `# 标题\n`, preserving 23 existing Markdown files. Its receipt matched. After quitting, copying that file’s path in Finder woke the app and restored the root grant. Both receipt and path pasted into Finder matched. The product menu was hidden on `/System` while other extensions remained visible. This demonstrates that specific exclusion. Finder observations and UUIDs are in `build/evidence/root-grant-finder.json`. Reboot and the complete root-grant Terminal path remained open. No further terminal actions were taken.

PRDs were revised to draft 0.3 and the specification to draft 0.2. Three existing online pages were synchronized and read back for that revision. Exclusions and incomplete detection of arbitrary sync folders remained.

## Earlier build and automation

Native tests passed 32/32 (`build/S0-delivery-tests.xcresult`, `build/xcode-delivery-test.log`). `codesign --verify --deep --strict` passed for app, extension and fixed installation. Installed app and extension executables and terminal script matched the tested build’s hashes (`build/evidence/installed-build.json`). After quit, Finder relaunched it and copied a correct path.

Core coverage included empty space/files/folders/packages, multiple and empty selection, unselected right-click targets, Finder returning the parent, links and aliases, scope, URL parsing, changed grant, expiration, exclusive writes, 20 sequential and concurrent creations, symlink collisions, deletion, exclusive claims, crash recovery and redacted diagnostics. Both processes wrote/read App Group probes. The app observed the extension revision and actual Finder requests completed through that container. Logs and xcresult bundles under ignored `build/` are local evidence.

## Acceptance matrix

| Case | Status | Evidence and remaining work |
|---|---|---|
| S0-A1 | Passed | Third-level Finder action created and selected `未命名.md` with the correct nine bytes and success result. |
| S0-A2 | Partial | Right-clicking `文件夹测试` created inside it, clicking its file created beside it. Package unit tests passed. Real packages and aliases remained. |
| S0-A3 | Passed within this run | 20 additional Finder creates yielded 21 intact Markdown files in the test root and preserved the original. Integration tests covered concurrent and duplicate requests. |
| S0-A4 | Partial | Copy after app quit relaunched and restored the bookmark. Actions resumed after extension reload during update. Actual process interruption and independent extension crash remained, core recovery passed. |
| S0-A5 | Partial | Revocation hid the menu and reauthorizing the folder worked. Read-only, actually stale bookmark and preserving clipboard on invalid target remained. |
| S0-A6 | Partial | Initial timeout and user-reported `pwd` of `~` failed. After the startup-order fix the user reported `~/RightClickMore-S0-Test`. Cold, denied and special-character matrix remained. |
| S0-A7 | Passed on this machine | Easy New File and Right Click More coexisted. Markdown and copy worked without changing other extensions. |
| S0-A8 | Partial | Fixed-path signed install, standalone execution, update and wake after quit passed. All three post-reboot actions remained. |
| S0-A9 | Partial | One root, third-level Markdown, two direct actions, hidden for real multi-select and no grant. Missing-target unit test passed. Virtual contexts unconfirmed. |

File list and byte checks: `build/evidence/finder-20-creations.json`. Two more Markdown files inside `文件夹测试/` verified file vs folder behavior. With `未命名.md` selected, right-clicking `未命名 2.md` copied the latter’s path. The correct terminal cwd is user-reported. The shared results still contained the first timeout. Correlating a fresh receipt and observed `pwd` remained for a later regression.

## Timing baseline

Timing spans app request receipt through result persistence. It excludes Finder menu construction, wake, user waiting and reveal completion.

| Action | Success samples | Median | Maximum |
|---|---|---|---|
| Markdown | 23 | 18.95 ms | 29.24 ms |
| Copy path | 3 | 9.11 ms | 10.44 ms |
| Terminal | Insufficient | Pending | Pending |

Samples were collected during fixes. A formal baseline requires a fixed build.

## Findings and fixes

1. A frontmost-app check hid menus in background Finder windows. Menu kind and scope replaced it.
2. Custom menu objects were unreliable across process serialization. Integer tags now index immutable extension snapshots. Actual requests passed.
3. An extension-side Bundle precheck incorrectly rejected the host. Send the wake to the fixed location, check identity and signature in the installer, and confirm execution through the result.
4. The item menu returning a parent on 15.7.5 caused copying a file to yield a folder path. Resolving the same callback’s selection fixed both ordinary files and previously unselected targets in actual Finder.
5. The user reported the app could no longer be opened. Signatures were valid and there was no matching crash report. Updates now back up, use same-volume atomic exchange and stop the old product extension. Launch and wake subsequently passed. The original cause was not fully established. Reboot regression remained.
6. Terminal cold startup timed out and opened at home. Await Launch Services startup, revalidate authorization and then submit the static script. The user confirmed the target path. The full matrix remained.
7. Seven-day cleanup must retain unconfirmed evidence. The fix has test coverage.

## Outstanding checks and original S1 gate

Reboot and run Markdown, copy and Terminal from the fixed install. Check cold and running Terminal, denial, Chinese, spaces, both quote characters, dollar, backtick and newline with a fresh `pwd` and receipt for each. Test read-only, stale bookmark, target deletion, actual interruption and replay without clipboard changes or duplicate output. Test real packages, aliases, links and Finder window switches. Check menus in Recents, search and other apps’ file panels. Public Finder Sync APIs lack a reliable window-context identifier. A local URL alone cannot establish isolation.

The computer-use tool denied access to `com.apple.Terminal`. No alternative automation was used to bypass it. Permission dialogs, window counts and special paths not observed by that tool were not marked passed. The original S0 gate required these key checks and a viable permission/context approach before S1.

## Documentation delivery

The previous delivery updated the overall and phased PRDs to draft 0.2 and added the S0 technical specification draft 0.1, all dated October 30. All three online bodies were read back for titles, menu rules, specification links and open acceptance status. Local Markdown links passed. Opening online pages in Codex returned a queued state. Visual layout was not verified.

## Menu bar and icon revision

On October 30 the source, assets and docs were updated under specification 0.1. The old app remained installed and running. No DMG or release was produced. Both binaries remained 0.1.0 (2). [Menu bar specification](TECH-SPEC-MENUBAR.md)

### Builds and resources

Swift and Xcode each passed 37 tests with zero failures. Local logs: `build/menu-bar-swift-test.log`, `build/menu-bar-xcode-test.log`, `build/menu-bar-tests.xcresult`. Signed arm64 Debug and Release builds under `build/MenuBarDerivedData/Build/Products/` passed deep strict verification. Logs: `build/menu-bar-debug.log` and `build/menu-bar-release.log`. Both app builds had `LSUIElement = true`, AppIcon.icns, asset catalog and embedded extension. Only the unused AppIntents metadata message appeared.

The original PNG hash matched Git. The revised 1024 × 1024 RGBA master had a transparent outer border. All ten sizes, RGBA modes, corners and references checked out. Regenerating icons and Contents.json preserved every hash. Regenerating the project left project.pbxproj unchanged. Evidence: `build/evidence/menu-bar-assets.json` and `build/evidence/menu-bar-verification.json`.

### Isolated AppKit checks

The harness used the production AppDelegate and mouse drawing code with side-effect-free model and status view stubs. It did not access the product container, bookmarks, user test directory or Terminal. Source and executable: `build/evidence/LifecycleHarness.swift` and `build/evidence/lifecycle-harness`. Logs: `build/menu-bar-harness-build.log` and `build/menu-bar-lifecycle.log`.

- False or absent default-launch flag kept the app in background. True showed the window and regular policy. Receiving a URL before queued presentation left the window closed.
- Status item creation was idempotent. The item could not be dragged out. Template image was 18 pt. Tooltip, accessibility name, entries, targets and quit shortcut matched.
- Twenty closes and menu-action reopens reused the same window and status item, switching accessory/regular. Minimizing retained regular and menu action restored the window.
- Stale close callbacks after rapid reopen did not hide the Dock. Another window’s close did not change policy. Default launch/reopen activated the app and made the main window key. Reopen returned false and the existing recovery callback restored the window.
- Termination returned terminateNow and blocked later presentation. Closing immediately after launch did not reopen through the queued callback.

These were real AppKit windows and policies, without Launch Services cold start of the full SwiftUI app, actual menu Quit or keystrokes. UI-01 through UI-12 had not all passed manually.

### Visual observations and pending acceptance

The independently rendered `build/evidence/menu-bar-icon-preview.png` showed 16, 32 and 128 px app icons on light/dark backgrounds and 1×/2× mouse icons. Margins and outline were legible with no opaque white corners. Actual system tint and selection still needed observation. The real signed app still needed cold launch, double-click reopen, close/Command-W, menu clicks, Quit/Command-Q, light/dark Retina menu bar, Dock/Finder/About icons, three actions after close and quit, and failure recovery. For Terminal, correlate new-session pwd with a receipt. Earlier installed-version results belong to the earlier build.

## Build 3 replacement and Dock fix

On October 31 the user requested and authorized replacement of the local installation. This update made no DMG or Release. It adds evidence to build 2’s historical results.

### Diagnosis and installation

The running app at `~/Applications/Right Click More.app` matched the old executable and lacked LSUIElement. The menu bar code existed only in another build directory. Default `build/DerivedData` also held an old Release. Add `--derived-data-path`, select `build/MenuBarDerivedData` and reject stale version/build/background flags before installation.

Both binaries became 0.1.0 build 3. Release arm64 succeeded (`build/menu-bar-build3-release.log`). The installer checked signatures, icons, versions and all ten staged/installed hashes. Command-Q quit build 2 normally. ZIP backup `~/Library/Application Support/RightClickMore/BuildBackups/20261031-001140-897593.zip` was checked as build 2. Atomic replacement launched build 3 from the fixed path. Installation evidence: `build/menu-bar-build3-install.log` and `build/evidence/menu-bar-build3-installed.json`. Deep strict verification passed. Stale default source was refused, absolute Derived Data paths worked, and replacing a running app was refused. These guard checks did not change installed files. The window showed retained `/` authorization and enabled extension.

### Dock cleanup and user confirmation

No lifecycle-harness or icon-preview process or matching pinned/recent item remained. Multiple exec entries were consistent with earlier activation-policy loops in unbundled GUI probes. This was a likely explanation, and the probe was not rerun. Save `build/evidence/dock-before-build3.plist` before one Dock SIGTERM. `build/evidence/dock-build3-restart.json` records recovery. All 17 pinned app names, targets and order matched. macOS populated a previously missing internal GUID.

The user reported that the mouse icon appeared and exec entries disappeared (`build/evidence/menu-bar-build3-user-feedback.json`). Dock and SystemUIServer queries timed out. This visual evidence came from the user.

### Signed application regression

Normal fixed-path launch showed status and Foreground. Clicking close and sending Command-W changed the same running process to UIElement. Minimize retained Foreground, and reopening restored its window. Native UI automation repeated reopen/Command-W 20 times. Each open had one accessible main window. Concurrent read-only monitoring found one process throughout and UIElement at the end. Sampling did not capture all 40 transient policy changes. Evidence: `build/evidence/build3-lifecycle-monitor.json`. Command-Q terminated the process, later woken by Finder. Reading a closed app through the UI tool would reopen it, so post-close checks used lsappinfo. These reopens tested the system reopen path, not independent menu bar clicks.

### Finder creation and clipboard

The prior `~/RightClickMore-S0-Test` no longer existed. A fresh ordinary folder was made without replacing existing user files. Baseline: `build/evidence/build3-finder-baseline.json`. With the main app quit, Right Click More → New File → Markdown .md created `未命名.md` containing nine bytes of UTF-8 `# 标题\n`. The fixed app cold-launched in UIElement mode with no window. Receipt UUID `9AF0AD92-6352-499E-968A-6CE8A43FF3C7` and evidence in `build/evidence/build3-finder-create.json`.

A background Copy Full Path succeeded by receipt, but the first later clipboard read differed. Another click and short sampling produced 50 exact path matches, followed by a matching final read, with the app still UIElement. `build/evidence/build3-clipboard-sampling.json` and `build/evidence/build3-finder-copy.json` omit unrelated clipboard text. The first mismatch was not attributed to a cause or claimed fixed. Only the new Finder test window was closed. Output remained and the app continued in the menu bar.

### Limits

User confirmation covers the mouse icon and disappearance of exec entries. This installation provided evidence for close/reopen/minimize policy, unique process, Command-Q, background cold creation and path copy. Independent Open Main Window and Quit clicks, appearance changes, reboot and the complete Terminal matrix remained untested in this run.

## 0.1.1 release build checks

On October 31 the maintainer requested a new release. App, extension and core became 0.1.1, both binaries build 4. The local installation stayed at the UI-checked 0.1.0 build 3. No unbundled graphical probe was rerun.

Swift and native Xcode each passed all 37 tests with zero failures. Logs: `build/v0.1.1-swift-test.log`, `build/v0.1.1-tests.xcresult` and `build/v0.1.1-xcode-test.log`. Debug passed with native tests. Signed arm64 Release passed (`build/v0.1.1-release.log`), including LSUIElement, icon and embedded extension. Installation and packaging both accepted custom Derived Data. Selecting stale default products aborted before packaging (`build/v0.1.1-stale-package-check.log`).

`RightClickMore-0.1.1-arm64.dmg` passed hdiutil verify, matching its `.dmg.sha256` value `709559989d972907568e01327112c04a89aca9856676d3409417475cb3cf0297`. A read-only mount without Finder browsing showed only the app and instructions. The app and extension were signed arm64 0.1.1 (4), all ten hashes matched Release and the instructions matched source. The image was unmounted. Evidence: `build/evidence/v0.1.1-package.json` and `build/v0.1.1-package.log`. Build caches and packages stayed outside Git.

The complete UI matrix was not repeated for 0.1.1. Its lifecycle code matched build 3. Changes concerned version and package-source checks. Outstanding menu clicks, appearance, reboot and Terminal checks remained open.
