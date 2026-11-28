# Right Click More S0 technical specification

[简体中文](TECH-SPEC-S0.zh-CN.md)

Draft 0.2, October 30, 2026. Technical prototype for draft 0.3 of the overall and phased requirements. This historical specification sets acceptance criteria. The validation record identifies observed results and remaining work. [Overall requirements](PRD.md) · [Phased plan](PHASED-PRD.md) · [Validation](S0-VALIDATION.md) · [Editable specification](https://chatgpt.com/space/page_53f758a6f0d48191971cc96cbf83293a)

## 1. Goals and baseline

Use an installable native prototype to verify three-level Finder menus, Markdown creation, full path copying, opening Terminal at a directory, persistent authorization, communication, relaunch after quit and local installation. S0 excludes settings, templates and multiple terminal apps.

| Item | Value |
|---|---|
| Display name, repository and project | Right Click More, `right-click-more`, `RightClickMore.xcodeproj` |
| Targets | `RightClickMoreApp`, `RightClickMoreFinder`, `RightClickMoreCore`, `RightClickMoreCoreTests` |
| Development and testing | macOS 15.7.x, actual 15.7.5 / 24G624, Apple Silicon, 64 GiB |
| Tools and deployment | Xcode 16.4 / 16F6, macOS 15.5 SDK. Deployment target 15.5 aligns with the SDK and gives no acceptance commitment for 15.5/15.6. |
| Signing | Apple Development: 东旭 张 (XDHFKZ3NWR), team `K6927C9BS8` |
| Bundle IDs | `com.yesn0w.rightclickmore` and `com.yesn0w.rightclickmore.finder` |
| App Group and URL scheme | `K6927C9BS8.com.yesn0w.rightclickmore` and `rightclickmore` |
| Fixed location and use | `~/Applications/Right Click More.app`, personally compiled, installed and manually updated |
| S0 grant | User confirms the internal startup disk root `/` in the system picker. Act only in supported ordinary folders. |

The confirmed unsynced test folder is `~/RightClickMore-S0-Test`. Record the grant and test location separately. The whole disk need not be unsynced. Across S0–S4 exclude cloud and third-party sync providers including downloaded files, external disks, SMB, Recents, search results, Trash and protected system folders. App Store, public distribution, notarization, billing and an update service are outside this phase.

## 2. Menu contract

```text
Finder context menu
└─ Right Click More ▸
   ├─ New File ▸
   │  └─ Markdown .md
   ├─ Open Terminal Here
   └─ Copy Full Path
```

`FIFinderSync.menu(for:)` returns an `NSMenu` with one non-executing product root. Use `NSMenuItem.submenu` for depth. Finder controls placement. Return nil for invalid targets, missing grants or unsupported multiple selection. No future actions, empty groups, toolbar, sidebar or keyboard shortcuts. S1 adds TXT and JSON, S2 proposes templates at level three, and the original S3 plan placed terminal apps at level three. Keep at most three levels. `MenuEntry.s0` defines the tested static structure.

Capture immutable context at menu construction. Assign a unique integer `tag` to each action, keep `tag → MenuCommand` in extension memory and consume it on callback. Prune expired entries on subsequent builds. Finder serializes menu items across processes, so custom `representedObject` cannot carry the snapshot reliably. Never reread the currently active Finder window for asynchronous execution.

## 3. Components

Use Swift, SwiftUI, AppKit and Finder Sync without third-party runtime dependencies.

| Location | Responsibility |
|---|---|
| `App/` | Authorization, private bookmark, serial execution of three actions, status and recovery |
| `FinderExtension/FinderSync.swift` | Register directories, menus, capture, request delivery, wake and results |
| `Sources/RightClickMoreCore/` | Models, targeting, atomic storage, exclusive file creation, deduplication, failures and diagnostics |
| `Tests/RightClickMoreCoreTests/` | Resolution, protocol, naming and deduplication unit tests, temporary-folder integration tests |
| `scripts/` and `Config/` | Dependency-free project generation, entitlements, signed builds and local installation |

The main app performs all three actions. The extension neither writes output files nor controls Terminal or the clipboard. S0 adds no helper, Launch Agent, backend or persistent service.

## 4. Permissions and configuration

In S0 both binaries use App Sandbox, the same development identity and App Group. Only the app receives user-selected read/write, security-scoped bookmarks and the Apple Events rights including the temporary exception for Terminal. The app plist explains automation. Request it only when the user invokes a terminal action.

The app’s Authorize Root / action uses an `NSOpenPanel` initially at `/` and accepts only that root. Cancel or an incorrect selection preserves the old grant. Never silently expand a partial grant. Remove the blanket unsynced-disk checkbox and retain product exclusions. Store the bookmark in the app container’s Application Support, outside the App Group. For each action resolve it, check staleness, grant ID, revision and root, call `startAccessingSecurityScopedResource()` and release with `defer`. Prompt to reauthorize stale grants. The extension registers `/` after receiving configuration. Registration gives no write access and root authorization cannot override filesystem permissions, privacy protections or System Integrity Protection.

Shared `scope.json` contains only protocol version, revision, grant ID and registered URL. The extension cannot reuse the app’s private bookmark. To revoke, first publish a new empty grant revision, then remove the bookmark. Old requests become invalid. Resolve the shared container with `containerURL(forSecurityApplicationGroupIdentifier:)` and actually write, read and remove an atomic probe. The extension writes its observed revision for the app. This provides evidence of contact at a time, not a continuous heartbeat.

Reload on `DispatchSource` filesystem events. Write a connection record only on first launch or configuration change to avoid loops among extension instances.

## 5. Requests and states

A Finder click atomically writes request JSON. NSWorkspace delivers a UUID URL to the fixed installed app. The app reads the existing request, validates protocol, time, grant and target, claims exclusively and executes. It saves a result atomically before removing consumed request and claim. Both processes may read the result.

Example: `rightclickmore://execute/00000000-0000-0000-0000-000000000000`. Only a UUID is permitted. Reject query, fragment, user info, port, path arguments, contents or commands. A URL alone grants no access and cannot trigger execution without a valid shared request.

| Model | Required fields |
|---|---|
| `FinderContextSnapshot` | `kind`, `targetedURL`, `selectedURLs`, `capturedAt` |
| `ActionRequest` | `schemaVersion`, `id`, `action`, `context`, `grantID`, `configurationRevision`, `createdAt` |
| `ActionKind` | `createMarkdown`, `copyFullPath`, `openTerminal` |
| `ScopeConfiguration` | `schemaVersion`, `revision`, `grant` |
| `ActionResult` | `id`, `action`, `status`, `outputURL?`, `failure?`, `message`, `completedAt` |
| `ExecutionClaim` | `id`, `action`, `startedAt`, `proposedOutputURL?` |

S0 protocol version 1, request lifetime 300 seconds. Reject inconsistent UUID, versions, grant, abnormal time or excessive selections. Request file means pending, exclusive claim means executing, terminal states are `succeeded`, `failed` and `unconfirmed`. Serialize URLs on the main executor with a queue and draining guard against reentrant callbacks. Claims use exclusive publication. Existing receipts return their original outcome. Leftover claims after restart become unconfirmed and cannot automatically replay. Record the proposed Markdown output before committing to support recovery.

Write JSON to a temporary sibling, sync and rename atomically. Exclusive writes cannot replace existing files. Wake success is separate from action success. After ten seconds without a result, show unconfirmed and do not retry. A later result may supersede it. Store `S0/scope.json`, `extension.json`, `requests/`, `claims/`, `results/`, `notices/` and `diagnostics/`. Once results persist, remove requests and claims. Clearing confirmed success/failure records removes paths but retains deduplication receipts. Ordinary expired requests, results and diagnostics age out after seven days. Unconfirmed recovery evidence is retained and requests still have a 300-second validity window.

## 6. Targeting and scope

| Context | Markdown or Terminal | Copy path |
|---|---|---|
| Empty folder space | Current folder | Current folder |
| One regular file | Parent | File |
| One regular folder | Folder | Folder |
| App or document package | Parent | Package |
| Multiple items or unknown target | No action | No action |

Accept item and file-area background menus only. Read target and selection during the same callback. A valid right-click target takes priority over unrelated selections. Reject a target in a multiple selection. Test how Finder updates selection when right-clicking an unselected item. On macOS 15.7.5 an item menu can return its parent as `targetedURL`. If all current selections are direct children, accept a unique selection or reject multiple children. Never replace an explicit target with unrelated selections. Verify with resolver tests and real Finder.

Before executing, recheck existence, type, grant, internal/local volume and exclusions. Both layers filter system directories, mounts, Trash, each user’s Library and known sync directories. The app also verifies volume properties and iCloud flags. For copying, check both item and parent. Use path components for containment. Writes and terminal opens must not traverse symlinks or aliases. Copy their literal absolute path without following the destination.

Finder Sync provides no reliable public host-window type. Checking the frontmost app hides valid menus in background Finder windows. Path filters cannot identify arbitrary custom sync roots. Removing the blanket confirmation does not provide automatic detection. Recents, search results and other apps’ file panels require actual observation. A local URL alone establishes neither support nor successful isolation.

## 7. Actions

### Create Markdown

Initial `未命名.md` contains nine bytes of UTF-8 `# 标题\n`. Try `未命名 2.md`, `未命名 3.md` and so on for collisions. Traverse the authorized path using directory descriptors and `O_NOFOLLOW`. Exclusively create a temporary file there, write complete contents, sync and publish with `renameatx_np(..., RENAME_EXCL)`. On collision try only another name, preserving even a preexisting symlink. Clean up the temporary file on failure. Inspect hidden staging left after a crash before acting again. Request Finder reveal only after commit. A reveal request does not prove human observation and unconfirmed reveal does not make creation a failure.

### Copy full path

Write the exact absolute POSIX path to `NSPasteboard.general`, without outer quotes, shell escaping or newline. Complete access, target and scope checks before changing the clipboard. Revocation or a stale target must preserve prior contents.

### Open system Terminal

In this S0 design `OpenTerminal.applescript` exposes `openAtPath(directoryPath)`. The app passes path data through an Apple Event descriptor. The handler uses `quoted form of` with the fixed `cd -- <quoted-directory>` and targets `com.apple.Terminal`. Await `NSWorkspace.openApplication` startup, revalidate configuration, request and authorization, then submit the script. The app can respond to status and revocation while requests remain ordered. Separating startup from the ten-second event avoids treating a default home-directory window as success.

Use `do script` without naming an existing window to create a separate session. Denied automation offers recovery and a copy-folder-path action after revalidation. Timeout is unconfirmed and has no retry. Successful submission still requires checking `pwd` in the new session.

## 8. Status and diagnostics

One status window provides extension status and management, grant/remove root, current path and scope, latest outcomes, recovery, output inspection and clearing records. Normal actions run in the background, recovery shows the window. Closing it leaves processing available. After quitting, the next Finder action attempts to wake the app. Relaunch shows restored authorization.

Diagnostics retain request ID, action, status, duration, error class, version and time for seven days. Exclude paths and contents. Manage short-lived requests and recovery outcomes containing paths separately. No runtime uploads.

## 9. Project, installation and updates

A Python standard-library script regenerates the project. SwiftPM runs core tests, and the Xcode scheme includes app, embedded extension and native tests. [Build and test instructions](../CONTRIBUTING.md#building-and-testing)

Check bundle IDs and nested signatures. Quit the app before updating. Back it up to ZIP, stop only this product’s old extension and atomically exchange on one volume so the fixed path remains valid. Preserve grants and settings without quitting Finder or modifying other extensions. Launch the installed copy normally to verify. The user reported that the application could no longer be opened. Record signature, actual startup, process/version replacement and cold-launch evidence separately. Absence of crash reports does not prove a fix.

## 10. Planned five-day sequence

| Day | Work and target |
|---|---|
| 1 | Project, signing, App Group and menu. Load the fixed install and verify actual shared read/write. |
| 2 | Capture and resolve context, requests and clipboard. Check empty space, files, folders and selection mismatches. |
| 3 | Persistent access, Markdown, collision handling and deduplication. Twenty complete files and grant restoration. |
| 4 | Terminal, denial and wake after quit. Confirm cold and warm cwd, recover from denial or timeout. |
| 5 | Independent install, reboot, failure regression and evidence for S0-A1–A9. |

This is a plan, not five days of completed testing.

## 11. Acceptance mapping

| Case | Check and evidence |
|---|---|
| S0-A1 | Create from empty space, verify Finder action, bytes, output location and receipt. |
| S0-A2 | File sibling, inside folder, package parent. Resolver and Finder checks. |
| S0-A3 | Twenty whole files, no overwrite and no duplicate effect for a repeated UUID. Temporary-folder integration and real request path. |
| S0-A4 | App running/quit, extension restart and interruption. Wake, deduplication and unconfirmed evidence. |
| S0-A5 | Grant and restore root, revoke, stale bookmark, read-only, missing target and continued exclusions. No wrong writes, preserved clipboard, recovery upon granting. |
| S0-A6 | Cold/warm Terminal, denial, Chinese, spaces, both quotes, dollar, backtick and newline. New-session `pwd` and denial recovery. |
| S0-A7 | Coexist with installed Finder extensions, recording menus and results within scope. |
| S0-A8 | Fixed install, Xcode closed, system reboot. Verify signature, installation and all three actual actions. |
| S0-A9 | One root, levels two and three, no empty groups, hidden for invalid context/multiple selection. Model and Finder checks. |

Use unit tests for naming, resolution and state, temporary local folders for integration, real apps for Finder, authorization and Terminal. Record baseline performance only in S0. Full timing and endurance come later. The original S1 gate requires evidence for the menu, grants, actions, deduplication, wake, installation and relevant boundaries. Revisit blocked shared storage, context or access before adding features. Mark unexecuted items pending.

## 12. Primary references

- Directory registration, menus and timing of context reads. [Apple Finder Sync guide](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/Finder.html)
- Shared container identifiers and entitlements. [App Groups](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.application-groups)
- User-selected files and scoped access. [Sandbox file access](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox)
- Permissions for scripting a specified app. [Apple Events temporary exceptions](https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/AppSandboxTemporaryExceptionEntitlements.html)
- Integer menu command identifiers. [NSMenuItem.tag](https://developer.apple.com/documentation/appkit/nsmenuitem/tag)

The local macOS 15.5 SDK’s `FinderSync.h` and AppKit headers were also checked. Documentation does not replace observations on 15.7.5.

## 13. Status at the time of writing

The signed prototype was installed locally. All 37 automated tests passed. Evidence covered 20 consecutive Finder creations, file/folder targets, copying a file path, right-clicking an unselected item, hiding for multiple selection, revocation/restoration and wake after quit. The first Terminal call timed out and the user confirmed a wrong directory. After changing launch order the user reported `pwd` as `~/RightClickMore-S0-Test`. Correlation with a new receipt remained open.

After switching to root authorization all 37 tests passed. The user granted `/` through the system picker. Actual Finder Markdown creation, path copy, grant restoration after app quit and hiding the menu on `/System` passed. System reboot, the complete root-grant Terminal chain including denial, cold start and special paths, stale bookmarks and virtual-context isolation remained pending. S0 had not completed acceptance. [S0 validation](S0-VALIDATION.md)
