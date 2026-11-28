# S1-02 / S1-05 specification for basic files and menu settings

[简体中文](TECH-SPEC-S1-FILES-MENU.zh-CN.md)

Version 0.4, October 31, 2026. Builds on S0 for macOS 15.7.x. This revision incorporates the requested right alignment of switches and terminal picker layout. It specifies behavior for two S1 requirements. Overall S0 and S1 acceptance remains separate. [Phased plan](PHASED-PRD.md) · [S1 validation](S1-VALIDATION.md)

## 1. Window and navigation

Use a native two-column SwiftUI window, initially 820 × 600 pt, minimum 760 × 520 pt. The 200 pt sidebar is always visible. Scroll the detail vertically. Remove the sidebar toggle and retain one main window, the menu bar and the existing Dock lifecycle.

Status & Permissions comes first. Separate it from New File, Open Terminal and Copy Path with a system-colored hairline one physical pixel thick, inset 12 pt horizontally and 8 pt vertically. The divider is inert, unselectable and hidden from accessibility. Use consistent native icons, text, row heights and selection backgrounds.

Start on status and preserve the selection on reopen within the process. A background failure opens status, a successful action stays in the background. Navigation has no file, terminal or clipboard side effects. Disabling a feature keeps its settings page accessible. There is no extra status toolbar item or sheet.

## 2. Pages and menu rules

On the status page show extension enablement and last contact, root grant and removal, the five latest outcomes and available recovery actions. Contact does not prove continuous connectivity. Revalidate bookmarks on use. Keep refresh and clear controls. A full onboarding wizard and diagnostic export are outside this increment.

The New File master switch controls three native checkboxes. Show the type name and read-only description. Selecting types never creates files.

| Type | Menu label | Name | Contents |
|---|---|---|---|
| TXT | Text Document .txt | `未命名.txt` | Zero bytes |
| Markdown | Markdown .md | `未命名.md` | UTF-8 `# 标题\n`, no BOM |
| JSON | JSON .json | `未命名.json` | UTF-8 `{}\n`, no BOM |

Turning off the master dims the checkboxes and retains their values. With the master on and no types selected, prompt for a selection and hide the Finder group. Each feature page uses a full-width master-switch row with a left label and a right native switch, common trailing padding and an accessible name. Keep type checkboxes in place.

The terminal page has a visibility switch and a separate full-width Supported Apps row with a right-aligned native picker offering system Terminal only. Use a file’s parent or the folder itself, request automation access when needed and explain recovery. Copy Full Path has a visibility switch and explains empty space, a single item and unavailable multiple selection. Output an absolute POSIX path without extra quotes, escaping or newline.

Six settings start enabled and save immediately. Aim for the next menu to use committed settings within two seconds. On write failure retain the last published value and show the error on the current page. Restore Default Menu Settings on the three feature pages retains grants, bookmarks, history and user files. The root contains New File (third-level formats), Open Terminal Here and Copy Full Path. Hide empty groups and roots even when an error is available.

An already open menu is not rebuilt. Recheck current switches at execution and return `featureDisabled` before any side effect for a disabled action. Unrelated changes do not invalidate it. Already submitted actions are not rolled back.

## 3. Models, storage and compatibility

`SettingsSection` holds `statusAndPermissions`, `newFile`, `terminal` and `copyPath` in memory. Separate settings-save errors from action outcomes. `BuiltinFileType` defines `txt`, `markdown` and `json` with fixed names, extensions and contents. Keep the `createMarkdown` raw value and add `createTXT` and `createJSON`. The old Markdown method delegates to `FileService.create(_:in:root:requestID:beforeCommit:)`. Requests cannot supply arbitrary filenames, extensions or content.

Add independent App Group `menu.json` with `schemaVersion: 1`, integer `revision` and Boolean `preferences` fields `newFileEnabled`, `txtEnabled`, `markdownEnabled`, `jsonEnabled`, `terminalEnabled` and `copyFullPathEnabled`. The app is the sole serial writer. Write and sync a temporary sibling, then replace atomically. Increment menu revision only for a real change. Preserve grant revision, `scope.json` and private bookmarks. Missing settings mean revision zero and all enabled. Corrupt, incomplete or future data disables menus and requires explicit restore.

The extension refreshes its cache on directory events. `MenuEntry.makeS1(preferences:)` builds the menu from memory with consistent ordering and filtering. Optional `menuRevision` in the connection record changes only when needed to avoid event loops. Keep existing request fields and protocol version. The authorization revision checks only the grant. Use `isEnabled(action:)` for switches. Update both binaries together. Reject unknown actions and continue decoding older receipts and connection records without the new optional fields.

## 4. Exclusive creation, reveal and recovery

Capture immutable context. Check receipts, request and grant, claim exclusively and check current switches. Recheck after asynchronous waits. Empty space uses the current folder, files and packages their parent, folders themselves. S0 rules apply to multiple items, links, aliases and excluded locations.

Number collisions per format (`未命名 2.ext`), respecting filesystem case rules. Never replace a file, directory or link. Traverse by directory descriptors with `O_NOFOLLOW`, stage exclusively and commit with `RENAME_EXCL`. Only a name collision advances the number. Other failures stop and clean up staging. Record the candidate before publishing. A duplicate UUID returns the existing result. Interrupted requests are not replayed automatically.

`FileCreationWorkflow` persists success before asking Finder to select. Update optional `revealStatus` to pending, selected or failed. Use the Boolean result of `NSWorkspace.selectFile`. A failed reveal keeps creation successful and offers reveal and open-enclosing-folder actions after revalidating grant and target. Failed initial receipt retains the claim and shows the output. A failed reveal receipt update keeps the pending success receipt.

## 5. Acceptance

| Area | Checks |
|---|---|
| Navigation | Status first, divider skipped by keyboard, four pages, minimum window and both appearances |
| Configuration | 64 combinations, rollback, missing/corrupt/future data and restore without changing grant |
| Contents and destination | Three formats × three contexts, package parent, correct bytes and location |
| Overwrite prevention | 20 sequential and 20 concurrent creations per format, case, directory and link collisions, originals intact |
| Requests | Duplicates, interruption after commit, disabled old menu, unrelated switches, unknown action |
| Reveal | Failed selection or receipt update preserves output, recovery available without recreation |
| Integration | Quit app, restart extension, reboot, real Finder and results matching actual files |
| Performance | Propagation ≤ 2 s, warm menu p95 < 50 ms and click-to-disk p95 < 500 ms, at least 200 samples each |

Retain the previous 37 passing tests, add coverage, run native tests and signed Debug/Release builds. Record untested environment and end-to-end behavior as pending.
