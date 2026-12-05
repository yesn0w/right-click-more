# S3 terminal requirements

[简体中文](PRD-S3-TERMINALS.zh-CN.md)

Version 0.2, November 1, 2026. Target app 0.3.0 (build 8). This increment covers Terminal, iTerm2, Warp and default-terminal selection. Remaining S2 work is independent. Editors, diagnostic export, full compatibility, 500-operation stability, eight-hour endurance and three working days of use are deferred. Earlier records retain their status.

During implementation the maintainer requested two direct second-level actions in place of the third-level application list and global opening-mode preference. The Warp adapter remains, with isolated simulation only. The maintainer stopped live Warp validation.

## 1. Goals and scope

Open a new tab or window in the default terminal at the folder captured in Finder. Preserve existing sessions’ directories, input and running jobs. Target authorized ordinary local folders on the internal disk of the maintainer’s Mac with Apple silicon.

Use the current folder for empty space, a selected folder itself, or the parent of a file or package. Hide terminal actions for multiple items, symlinks and aliases. Exclude cloud folders, external disks, SMB, Recents, search results, Trash and protected system folders.

## 2. Behavior

| ID | Requirement |
|---|---|
| T01 | Detect all three applications by bundle ID. No PATH lookup, command-line launcher or automatic installation. |
| T02 | Allow installed apps only. Save the selection immediately. Upgrades default to Terminal. |
| T03 | Show Open Terminal in New Tab and Open Terminal in New Window directly under Right Click More. Both use the saved application. |
| T04 | Request and activate an independent window without writing commands to existing sessions. |
| T05 | Request and select a tab in the most recently used terminal window. Create a window if none is open. |
| T06 | If the default disappears, preserve it, disable both items and direct the user to settings. Do not substitute an app or mode or automatically retry. |
| T07 | Preserve the default across launches. Restoring menu defaults selects Terminal and retains templates, grants and user files. |

The menu order is Create File, new tab, new window and Copy Full Path. Each click requests one session. The Open Terminal settings page shows the master switch, default picker, installation status for three apps, a refresh button, targeting and failure guidance. Refresh on startup, activation and manual refresh. The extension refreshes its inventory on configuration changes and every five seconds. Turning off the master hides both actions.

## 3. Execution and compatibility

- The extension captures folder context, default app and mode in a typed request. The main app validates the actual target on the startup disk and executes. Recheck authorization, directory, installation and default immediately before submission. Changing the default invalidates a stale terminal item. Other feature changes leave it valid.
- `openTerminalApplication` requires `TerminalSelection`. Older hosts must not interpret it as a request for Terminal. The old `openTerminal` continues to mean a new Terminal window. Upgrade the app and extension together.
- Menu schema 3 reads schemas 1/2 and supplies Terminal as the default. Back up the original bytes before atomically upgrading. Preserve templates, names and other preferences. Failed writes retain the published value.
- Terminal uses native folder services with one file URL. On cold launch both actions request a new window. Running iTerm2 receives a one-element filenames array through its service. Cold iTerm2 receives one directory through Launch Services. Migrate old scope on first launch and give reopened menus the new scope ID. Preserve the general clipboard. No AppleScript, simulated shortcuts, commands in existing sessions or old Apple Events entitlement.
- Route `warp://action/new_window?path=…` or `warp://action/new_tab?path=…` to the specified Warp app with the full query value encoded. There is no fallback chain.
- An unconfirmed service return or a Launch Services callback outstanding after ten seconds gives an unconfirmed result without retry. Report successful submission only. Failed actions offer the folder path in the status page.

Service choices are based on the applications’ local service declarations and Apple’s documentation. The URI contract was checked through Context7. Older installed versions still require actual tests. [Apple Services](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/SysServices/Articles/using.html) · [Warp URI scheme](https://docs.warp.dev/terminal/more-features/uri-scheme)

## 4. Acceptance and delivery

Automate installation combinations, menu depth, master switch, unavailable default, migration and restore, save rollback, execution without a bookmark, stale scope rejection, duplicates, special-character encoding, service data, no retries and clipboard preservation. Run existing core regression tests and build Debug and Release.

Check Terminal and iTerm2 separately for both modes on cold launch, with existing windows and while running without windows. Verify target and special paths, preservation of existing sessions, recovery and Finder wake after installation. Inspect new test sessions only. Window/tab shape and actual working directory need separate evidence. At the maintainer’s request both check harnesses block real Warp calls and allow isolated URI, callback, failure and timeout simulations.

Deliver the local 0.3.0 app, these requirements, the validation record and release notes. Record implementation, automated checks and manual acceptance separately. Cases blocked by tools or not exercised remain pending. [Validation](S3-TERMINALS-VALIDATION.md) · [Release notes](releases/0.3.0.md)
