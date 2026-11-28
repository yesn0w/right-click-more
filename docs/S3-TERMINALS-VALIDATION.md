# S3 terminal implementation and validation

[简体中文](S3-TERMINALS-VALIDATION.zh-CN.md)

## November 17, 2026 · v0.3.0 release checks

Version 0.3.0 (build 9) was built from a main branch that included file templates. SwiftPM and Xcode Debug each passed 88 tests. The isolated S1 app check covered folder creation, saving the default name, name collisions, disabling the menu item and recovery after failure. S2 and S3 used production App Group entitlements with isolated test data to check templates, terminal requests and file access errors. These checks did not launch external terminals. See the November 14 record below for live Finder results with Terminal and iTerm2. Warp was tested in simulation only.

## November 14, 2026 · signed local 0.3.0 build 9

macOS 15.7.5, Apple Silicon, Xcode 16.4. The installed bundle contained both the app and the Finder extension. Signature inspection confirmed Hardened Runtime and the same App Group on both. The extension retained App Sandbox. The app used the current user’s file access.

The actual v1 root grant migrated to v2 with a new scope ID and revision 5 → 6. Menu configuration hashes matched before and after, and a second launch reused the same scope. Isolated tests covered fresh settings, old configurations with no grant, partial and root grants, and rejection of old requests.

Clicking the settings button opened Full Disk Access. Show App in Finder selected the installed app in Applications. Its system switch was already on and was left on throughout. Denial with the switch off and the macOS relaunch prompt when changing it were not reproduced.

The installed Finder menu created a blank TXT file and copied its exact path. A folder that denied writing for the current user reported a normal access error. The product menu was absent in the user Library test folder. Additional signed checks mapped system denial, insufficient ordinary permissions, read-only disk and a disappeared target.

During Terminal cold launch, the tab service had accepted a request while leaving zero windows and sessions. Both cold-start actions now submit one new-window service. Cold iTerm2 receives one directory-open event and running iTerm2 uses folder services.

| State at Finder click | New window | New tab |
|---|---|---|
| Terminal or iTerm2 stopped | One window, first shell in the Documents test folder | One window, first shell in the ordinary local test folder |
| Running with no windows | One window, one tab, one shell | One window, one tab, one shell |
| One or more windows | Independent window, original tab counts retained | One additional tab in most recently used window, others unchanged |

Each of the eight cold/zero-window clicks had one success receipt. Window and tab counts, TTY and shell cwd were checked independently. Paths contained Chinese, spaces, a single quote, &, #, + and %. Existing-window cases also checked prior shell PID, TTY and cwd. In test sessions in both apps, a running sleep job and unsubmitted text survived creating a separate window and adding a tab to it. Its job PID, shell TTY, input and cwd were intact. The pre-test iTerm2 preference was restored. Warp was simulated only.

All 85 SwiftPM tests passed, as did native Debug tests, Release build and S1/S2/S3 app checks. Evidence under `build/full-disk/` includes `installed-matrix.log` (eight installed cold/zero-window cases), `windows.log`, `installed-files.log`, `sessions.log` and `session-iterm.log`.

## Earlier builds

The November 1 record concerns 0.3.0 build 8, macOS 15.7.5 on Apple Silicon, Xcode 16.4 and the macOS 15.5 SDK. Only the terminal increment was implemented. The maintainer deferred remaining S2 and other S3 work. Implementation and installation do not imply full manual acceptance. [Terminal requirements 0.2](PRD-S3-TERMINALS.md)

## November 14 cold launch and zero-window checks

In a Documents directory containing Chinese, spaces, quotes and punctuation, both actions were triggered through the installed Finder menu. For cold launch the target process was absent. For zero windows the process stayed alive with the same PID, zero windows and zero terminal TTYs before the click. Each success produced one receipt, one window, one tab, one new TTY and a shell with the expected working directory.

| Initial state | New window | New tab |
|---|---|---|
| Terminal 2.14 fully quit | Passed | Passed |
| Terminal 2.14 running, no windows | Passed | Passed |
| iTerm2 3.4.23 running, no windows | Passed | Passed |

iTerm2’s quit-on-last-window setting was temporarily disabled to obtain the zero-window state and restored afterward. `build/cold-terminal/matrix.jsonl` records window IDs, processes, TTYs, directory comparisons and receipts.

In the separate iTerm2 cold-start failure, the root bookmark was valid but macOS denied Right Click More access to Documents for the same operation. Launch Services failed to deliver the directory and iTerm2 never started. The native service started a shell at the target but also opened an extra default session on this configuration. Retain one directory delivery and show the specific system setting when Documents access is denied. Terminal’s service independently passed its four cases.

After the maintainer granted Documents Folder access, both Finder actions were repeated at the same failing path with iTerm2 fully quit each time. Both produced exactly one successful receipt, window, tab and TTY and the expected shell cwd. Full Disk Access was untouched.

## November 13 fix verification

Direct adapter calls before the fix added two target TTYs for one Terminal new-window request, two for one running iTerm2 new-window request, and three for one cold iTerm2 tab request (two at the target, one elsewhere). Delivering a single representation of the folder reduced each warm new-window case to one target TTY.

The signed sandbox harness verified shell cwd in an isolated directory and read standard windows and tab counts through Accessibility for observation only. Terminal may change the current native window ID when changing tabs, so the checks compared total windows, tabs in the front window and the other windows.

| Scenario | Observation |
|---|---|
| Terminal with multiple windows | New independent window or one more tab in the front window as requested, one new target TTY each |
| iTerm2 with one or more windows | Requested count increased by one and existing TTYs remained |
| iTerm2 stopped, both actions | One window, tab and target TTY in an ordinary local folder, duplicate wake executed only once |
| Installed Finder tab action on a folder | One matching receipt, original iTerm2 window grew from one tab to two |
| Cold delivery denied | Reproduced a failed receipt under Documents, no system permission prompt observed on recheck |
| Warp | Isolated URI, timeout, error and call-count tests only |

SwiftPM and Xcode each passed 83 core tests. Debug, Release and signed sandbox checks passed. Result-list tests covered merge by ID, five-item limit, late notices after clear, deduplication after restart, legacy receipts and unresolved records. The local installer verified Release signatures and files.

At that date Terminal cold launch, the full single-window combination and both actions in a running app with no windows still needed independent tests. User command input was not inspected and running user jobs were not tested. A restricted directory can produce an app-visible cold-start failure with a path-copy recovery action.

## November 1 automated checks

| Check | Result and local evidence |
|---|---|
| SwiftPM | 81 passed, zero failures, including seven new S3 tests. `build/s3-core-tests.log` |
| Xcode native and Debug | Same 81 passed. `build/s3-native-tests.log` and `build/S3DerivedData/Logs/Test/` |
| Release | App and extension built as 0.3.0/8. `build/s3-release-build.log` |
| Production-entitlement sandbox fixture | Default selection, rollback, bookmark boundary, deduplication, service data, Warp callbacks, timeout and clipboard passed. `build/s3-sandbox-check.log` and `build/evidence/s3-app-check/latest-sandbox.json` |
| Local install | Fixed-path install, prior backup, signatures and all files checked. `build/s3-install.log` and `build/evidence/s3-install/installed-checks.json` |

Tests covered eight installation combinations and three defaults, direct second-level actions and separate mode parameters, master off, unavailable defaults, unsupported context, malformed and legacy requests, changed default vs unrelated settings, and round-tripping Warp query values with Chinese, spaces, quotes, dollar signs, backticks, &, #, +, % and newlines. Migration tests checked original schema 2 backup, schema 3 conversion, rejection of corrupt defaults, restart, retained templates after reset and exclusive claims.

The isolated fixture and bookmark location did not read user bookmarks. Checks observed one file URL, filenames array and raw path at native services, private pasteboard isolation, preflight rejection, unconfirmed service failure, Warp success/failure/timeout without retry and unchanged disk/UI settings on simulated save failure. A real AppModel request without its private bookmark was rejected, including redelivery with no adapter call. The app and verifier removed the Apple Events entitlement. Default app, template and S2 regression targets still built. Remaining S2 manual checks were outside this run.

## November 1 native terminal checks

Terminal 2.14 and iTerm2 3.4.23 were exercised with production sandbox entitlements in ordinary internal test folders. Names included Chinese, spaces, single and double quotes, dollar signs, backticks, &, #, + and %. Both modes in both apps returned service success. Each new shell’s cwd matched the test folder. At this date actual window/tab shape for all four cases still awaited confirmation.

`build/evidence/s3-real/matrix.json` and the four `terminal-*.json` and `iTerm2-*.json` records identify shells in the isolated folder by process ancestry. No terminal screen contents were read and no commands were sent to existing sessions. The four interfaces were rechecked after removing Apple Events access. The UI tool denied access to both apps with `Computer Use is not allowed to use the app ... for safety reasons`. Cwd and service acceptance cannot by themselves demonstrate window shape, most-recent-window choice or preserved input. Existing sessions were left open and the new test sessions and directories remained available for manual inspection.

### Warp

The installed Warp bundle build was 20240508.194423. A real URI request before the maintainer’s stop instruction yielded no usable shell cwd evidence. Subsequent live attempts stopped. The adapter remains, with isolated checks of encoding, success, failure and timeout. Both `check_s3_app.py` and the Swift harness prevent live Warp calls. Live usability is unverified. `build/evidence/s3-real/stop-warp.json` records the stop.

## November 1 installation and Finder

Installed Release at `~/Applications/Right Click More.app`. The installer recorded the old backup in `build/s3-install.log`. The pre-upgrade settings were copied to `build/evidence/s3-install/before-menu.json` and migration preserved `menu-v2.backup.json`. The `scope.json` SHA-256 matched before and after.

Real file and folder menus in `~/RightClickMore-S3-Test/Finder-End-To-End` showed Create File, new tab, new window and Copy Full Path directly beneath Right Click More. No third-level terminal list. The installed settings showed inventory for all three apps. Selecting iTerm2 in the actual picker survived restart. Terminal was restored afterward without resetting other preferences.

The new-tab action on a folder produced a successful Terminal submission and the new shell ran inside `target-folder`. After quitting the main app, the new-window action on a file woke it and submitted to the saved iTerm2 default using the parent directory. Evidence: `build/evidence/s3-install/finder-results.json` and `installed-checks.json`. This covers menu, persistence, authorization and wake.

## Manual acceptance still open in the November 1 record

The outstanding list at that point included Terminal/iTerm2 window/tab shape, most-recent window, cold/zero-window combinations, existing input/jobs/cwd, new session activation, packages, switching Finder windows before executing, actual default-app removal, failed services and directories with newlines. Later dated entries above record subsequent checks. No further live Warp attempts or broader S3 daily-use and stability work were required for this increment. Full S3 was not declared complete.
