# S2 implementation and validation

[简体中文](S2-VALIDATION.zh-CN.md)

October 31, 2026. Local app 0.2.0, build 7, on macOS 15.7.5, Apple Silicon, Xcode 16.4 and the macOS 15.5 SDK. This record covers file creation and templates under the [S2 specification](TECH-SPEC-S2.md) and [requirements](PRD-S2.md). Additional path formats (S2-08) were deferred. Earlier stages retain their outstanding checks.

## Automated checks

| Check | Result and local evidence |
|---|---|
| SwiftPM | 74 passed, zero failures, including 57 earlier and 17 new S2 tests. `build/s2-core-tests.log` |
| Xcode | Same 74 passed, including Office resources read from the native test bundle. `build/s2-native-tests.log` and `build/S2DerivedData/Logs/Test/` |
| Debug and Release | App, extension and core built successfully. Release 0.2.0/7. `build/s2-debug-build.log` and `build/s2-release-build.log` |
| Isolated production sandbox | Template management, grant boundaries, protected copies and rollback passed. `build/s2-sandbox-check.log` and `build/evidence/s2-app-check/latest-sandbox.json` |
| Local update | Installed at the fixed path with previous app backed up. Preferences retained and scope.json digest unchanged. `build/s2-install.log` and `build/evidence/s2-install/installed-checks.json` |

New tests covered all 4,096 combinations, six valid defaults and unbound fallback, three independent copies per Office type, deleted source, exactly 20 MiB and one byte over, wrong type, invalid UTF-8, out-of-bounds and truncated ZIPs, independent outputs on collision, duplicate generic creation receipts, stale slots, migration and recovery.

Failed uploads removed unpublished resources and preserved settings. Missing resources and digest mismatches did not fall back to blank. Removing a binding preserved outputs. Restoring defaults from recoverable settings kept bindings and names. A fingerprint rejected old actions when recovery reused a revision with different resources or names.

Preview tests verified immutable flags and nonwritable file and directory modes, failed in-place writes and atomic replacements, independence after removal, and deletion after seven days. A directory creation failure left no writable preview and did not call the external opener. A simulated default-app failure displayed an error. The fixture avoided private bookmarks. Without a private bookmark the generic request was rejected. Production entitlements were not expanded in this build.

## UI and default applications

The template region was checked at 820 × 600 in light appearance and 760 × 520 in dark appearance. All four controls fit. Views rendered by the isolated app were saved as `light.png` and `dark-minimum-template.png` in each fixture. In its real rename sheet Cancel retained the original and Save changed the row to `已保存模板.md`. Only the fixture changed. Evidence: `build/evidence/s2-app-check/ui-checks.json`.

| Format | Default app | Observation |
|---|---|---|
| DOCX | Microsoft Word | Opened a protected copy without repair. Title and message bar indicated read-only. Save and most editing were disabled. |
| XLSX | Microsoft Excel | Opened without repair, read-only title, valid empty worksheet. |
| PPTX | Microsoft PowerPoint | Opened a valid blank presentation without repair. Filesystem protection established read-only status. |
| Markdown | Typora | Open completion succeeded. The UI tool could not inspect the window. Visual confirmation pending. |
| TXT | Visual Studio Code | Association confirmed. No live open in this run. |
| JSON | Xcode | Association confirmed. No live open in this run. |

All three Office opens used independent preview URLs from the isolated production-sandbox harness. Preview bytes and library digests matched afterward. Only test documents were closed. Save As is allowed. A successful launch callback alone cannot verify a displayed document or the absence of a repair prompt.

## Finder and installation

Installed Release at `~/Applications/Right Click More.app`. The prior ZIP is under `~/Library/Application Support/RightClickMore/BuildBackups/`. The installer verified identifiers, versions, signatures and all file hashes. Authorization hashes matched before and after. Previously implicit menu defaults retained all three text types and left new types off.

The installed app reported the extension enabled and a connection record, with the root grant restored. Right Click More → Create File in an ordinary local Finder folder showed the blank group and three text types. With no template selections there was no extra heading or separator. Clicking Markdown created `未命名.md` containing UTF-8 `# 标题` and a newline. The generic `createFile` receipt was `succeeded` with reveal `selected`. The output remains in the fixture identified by `build/evidence/s2-install/finder-check.json`.

## Outstanding acceptance

- Live Finder with all six types in both groups, mixed uploaded and unbound types, stale menu handling and the full context matrix. The 4,096 combinations passed in the pure model.
- Three editable, saved copies for each Office template. Automated checks made independent copies. Each desktop Office app was used for one protected preview.
- Actual TXT and JSON viewing and visual confirmation in Typora.
- Full manual recovery for file picker cancellation, protection failure and missing default association. Automated failure paths were covered.
- At least 200 live click-to-disk samples, callback p95 and settings propagation within two seconds. Unit timings do not establish these results.

S2-08 was deferred. Earlier S0/S1 cases, reboot and long-term endurance were outside this increment.

## Regression checks for the standalone S2 pull request

On November 1, 2026, a separate worktree based on `origin/main` brought together the S2 file and template changes for review. It kept version 0.2.0 (build 7), menu schema 2 and the original system Terminal integration and permissions. The original worktree retained its branch, files and pending changes.

SwiftPM and Xcode each passed 74 tests. The Debug test build, Release build and isolated checks with production sandbox entitlements also passed. The logs are `build/s2-core-tests.log`, `build/s2-native-tests.log`, `build/s2-release-build.log` and `build/s2-sandbox-check.log`. Sandbox results are in `build/evidence/s2-app-check/latest-sandbox.json`. This run used the existing installation and left the manual and performance checks above outstanding.
