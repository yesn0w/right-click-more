# S1-02 / S1-05 implementation and validation

[简体中文](S1-VALIDATION.zh-CN.md)

October 31, 2026. Initial implementation was 0.1.2 development build 5, followed by layout changes in build 6. The two features and four-page sidebar were implemented. Core/native tests, signed builds and isolated model/UI checks passed. Live Finder integration for the new features, reboot and end-to-end timing still needed verification. Initial development kept the installed version in place. The maintainer later requested local replacement, Dock cleanup, layout refinements and release preparation. [Specification](TECH-SPEC-S1-FILES-MENU.md)

## Environment and builds

macOS 15.7.5 on Apple Silicon, Xcode 16.4, macOS 15.5 SDK. The 15.5 deployment target does not expand the supported range.

| Check | Result and evidence |
|---|---|
| Swift core | 57 passed, zero failures, including all prior 37. `build/s1-swift-test.log` |
| Native Xcode | 57 passed, zero failures. `build/s1-verified-tests.xcresult` and `build/s1-verified-xcode-test.log` |
| Debug | Passed with final native tests. `build/S1DerivedData/Build/Products/Debug/` |
| Release | Passed. `build/s1-release-build.log` and `build/S1DerivedData/Build/Products/Release/` |
| Signing and versions | Both builds passed deep/strict checks. App and extension 0.1.2 (5). Project generation idempotent. Executable hashes in `build/evidence/s1/build-verification.json`. |

Only the Xcode message about unused AppIntents metadata appeared. Prior Finder evidence was not attributed to this build.

## Automated coverage

Twenty new core tests covered exact bytes and independent names for three types, nine filesystem combinations of format × empty space/file/folder and targeting the parent of a package. Each format had runs of 20 sequential and concurrent creates, existing contents, case clashes, directories and symlinks, plus cleanup on commit failure.

They exercised all 64 switch combinations for order, three levels, empty groups and root and retained child selections, settings defaults and persistence, no write for unchanged settings, corrupt/missing-field/future data, rollback, atomic reads from multiple instances and directory events. Changes and reset preserved grant revisions, and unrelated switches did not invalidate requests. Creation persisted before reveal. Failed selection, initial or later receipt failure and duplicate UUID did not recreate a file. Older results and connections decoded without new fields. These checks use core logic and local filesystems, outside the real Finder and authorization UI.

## Isolated production model and UI

`scripts/check_s1_app.py` compiled the production AppModel, SettingsView, FinderPresenter and AppDelegate into a separately signed app with a temporary SharedStore. It used the real model and views and did not read product data, private bookmarks or user test folders. The verifier had no embedded Finder extension.

Eight model checks passed: immediate save, rollback on failure, stable grant revision, all five disabled actions rejected before execution, unchanged clipboard changeCount, no created file, unrelated switches did not reject a request and failure selected status. A disabled Terminal action never reached the adapter. `build/s1-final-app-check.log` points to the fixture’s `model-checks.json` and `core-baseline.json`.

All four pages, status first, the divider and 200 pt sidebar were observed. Clearing TXT changed the UI and stored value. Turning off the master dimmed three retained values. Reset enabled all six switches. The path switch persisted. Injecting corrupt settings disabled switches and showed an error, then explicit restore allowed edits. A native NSOutlineView down-arrow moved directly from status to New File. Accessibility exposed named checkboxes and hid the divider. Light and dark appearances and minimum 760 × 520 pt content allowed reaching settings and recovery.

The original 20 close/reopen cycles checked only window uniqueness and activation policy. Subsequent observation found 17 stale Dock entries, invalidating that run as Dock acceptance. The stress loop was removed. UI evidence: `build/evidence/s1/ui-verification.json`, `new-file-light.jpg` and `new-file-minimum-dark.jpg` under the same directory. Full manual VoiceOver reading remained open.

## Timing boundaries

Across 200 samples each, isolated FileService creation p95 was 1.89 ms and pure menu model construction p95 was 0.0115 ms. These omit Finder callback, wake, permission recovery and IPC, and are not a full warm baseline. The end-to-end 50 ms menu and 500 ms click-to-disk targets were not established.

## Pending checks and installation

- Live Finder: nine format/context combinations, hiding empty menus, propagation ≤ 2 seconds and rejecting stale disabled clicks.
- Actual sandbox: create with the old bookmark, revoke or invalidate and recover, reveal the file and open its enclosing folder.
- Lifecycle: wake after app quit, independent extension restart and system reboot.
- Earlier S0 items: full Terminal matrix, read-only/invalid target and virtual-context isolation.
- At least 200 full callback and click-to-disk samples respectively, plus manual VoiceOver verification.

Install from the matching build with backup, paired replacement and extension reload. Running in a build directory does not verify fixed-path installation.

```sh
python3 scripts/install_local.py --derived-data-path build/S1DerivedData \
  --configuration Release --launch
```

## Reproduction

```sh
python3 scripts/generate_project.py
swift test
xcodebuild -project RightClickMore.xcodeproj -scheme RightClickMore \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/S1DerivedData test
python3 scripts/check_s1_app.py
```

`check_s1_app.py --interactive` prints the fixture and keeps its window available. Write `light`, `dark`, `minimum`, `normal`, `keyboard`, `reopen` or `quit` into the existing `control` file to exercise appearance and window reuse. Only the verifier reads this file. It always uses accessory policy and cannot verify the production Dock policy. Generated products and user data under `build/` and `.build/` are ignored.

## Local replacement and stale Dock icons

On October 31 the maintainer supplied a screenshot and requested replacement and cleanup. The real Dock AX list had 17 `Right Click More S1 Check` entries pointing at the same verifier, without a matching running process, LaunchServices entry, pinned item or recent app. These were stale running indicators. The likely trigger was the verifier’s 30 ms regular/accessory loop. Checking process, window and policy missed the Dock cache.

Keep the verifier accessory even when visible, remove the rapid loop, add `verificationRemainsAccessory` and delete the old generated verifier. The production behavior stays the same. After saving a preference snapshot, one SIGTERM to the current user’s Dock rebuilt the display. Names, targets and order of 17 pinned apps and four folders matched, and duplicate entries dropped from 17 to zero. A rerun of the fixed verifier left zero entries. `build/dock-safe-verifier.log` and `build/evidence/dock-install/dock-regression.json`.

The 57 native tests passed (`build/s1-dock-tests.xcresult`, `build/s1-dock-xcode-test.log`), as did signed Release (`build/s1-dock-release.log`). After normally quitting the old app, the installer replaced it with Release from `build/S1DerivedData` at `~/Applications/Right Click More.app`. Versions, signatures and hashes matched. Log: `build/s1-installed-dock-fix.log`. Backup: `~/Library/Application Support/RightClickMore/BuildBackups/20261031-031318-906695.zip`.

Bookmark, scope and menu settings presence and hashes matched across installation. The new window showed the `/` grant, enabled extension and latest communication record. Three actual Command-W/reopen cycles gave zero/one Dock entries respectively, zero verifier entries, the same single process and a single main window. The new window was left open. `build/evidence/dock-install/` contains `installed-check.json`, `dock-preferences-check.json` and `dock-regression.json`. Only verification results are recorded for bookmarks. This pass covered replacement and window behavior, not the entire Finder, Terminal or reboot matrix.

## Build 6 layout checks

At the maintainer’s request, all three feature pages placed text at left and a native switch at right. Supported Apps moved to its own row with a native picker offering system Terminal. Signed Release built (`build/s1-settings-layout-build.log`). This run checked installed layout and picker interaction without adding business logic tests.

Installed 0.1.2 build 6 (`build/s1-settings-layout-install.log`) and backed up to `~/Library/Application Support/RightClickMore/BuildBackups/20261031-032138-131025.zip`. All three AX switches were at x=1478 and 76 px wide on a 1640 px screenshot. The separate picker expanded to show system Terminal. Bookmark, scope and menu hashes matched, and signatures passed. Evidence under `build/evidence/settings-layout/` includes `new-file.jpg`, `terminal.jpg`, `copy-path.jpg` and `verification.json`.

## v0.1.2 release verification

The private release kept the current local installation. Final app and extension were 0.1.2 build 6. Swift and Xcode each passed 57 tests with no failures (`build/v0.1.2-swift-test.log`, `build/v0.1.2-xcode-test.log`, `build/v0.1.2-tests.xcresult`). Signed Release passed (`build/v0.1.2-release.log`) and all nine isolated model checks including `verificationRemainsAccessory` passed (`build/v0.1.2-app-check.log`).

`RightClickMore-0.1.2-arm64.dmg` and `.dmg.sha256` were generated. hdiutil verification, read-only mount, versions, signatures, all hashes and installation text matched. The image was unmounted. Evidence: `build/evidence/v0.1.2-package.json`. SHA-256: `b93f2a59645e533171bc77d9ad79412aadf2d84a78635b5c6b2138c4fb529b4f`. The release retains the live Finder, Terminal, reboot and performance limitations above. [0.1.2 release notes](releases/0.1.2.md)
