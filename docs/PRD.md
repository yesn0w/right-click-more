# Right Click More product requirements

[简体中文](PRD.zh-CN.md)

Draft 0.4, October 31, 2026. For the maintainer and collaborators developing and testing the app. The goal is a native Finder utility installed on the maintainer’s own Mac. First establish Finder integration, permissions and installation, then deliver the core actions, templates, multiple terminals and stability in the supported locations. Schedules and metrics below are targets. [Editable draft](https://chatgpt.com/space/page_379f28d4b8ac8191bbc69683214bc392) · [Phased requirements](PHASED-PRD.md)

S0 acceptance remains incomplete. The maintainer allowed S2 planning, development and delivery to proceed independently of outstanding S0 and S1 checks. Those checks retain their recorded status. [S0 specification](TECH-SPEC-S0.md) · [S0 validation](S0-VALIDATION.md) · [S2 requirements](PRD-S2.md) · [S2 specification](TECH-SPEC-S2.md)

## Origins and scope

The original discussion specified a Mac app inspired by Easy New File, with file creation, terminal and path actions in Finder’s context menu. Its suggested technologies require verification. Easy New File also describes templates. The maintainer will judge setup, predictable paths, recovery and speed in daily use. [Original discussion](https://chatgpt.com/share/6ae35da0-1a98-83ea-b04a-fe7d5d0eeaf7) · [Easy New File](https://apps.apple.com/us/app/easy-new-file/id1162194131?mt=12)

S0–S4 target local builds, installation and manual updates on the maintainer’s Mac with Apple silicon. Record the patch level, chip, memory and Xcode version. The original delivery plan prioritized Simplified Chinese. Verify local signing, extension enablement and permissions in S0. The plan assumes neither a paid developer account nor a distribution certificate.

## Everyday tasks

| Situation | Task | Current friction | Stage |
|---|---|---|---|
| Code and project materials | Create Markdown or JSON, open a terminal, copy a path | Switching between Finder, editor and terminal | S1 |
| Notes and documents | Start a note or document in a particular folder | Open an app, use Save As and select the folder again | S1 basic formats, S2 templates |
| Office templates | Create a copy of a personal Word, Excel or PowerPoint template | Find, copy and rename the template each time | S2 |

Once I reach the destination in Finder, I want to act there and know where my file or terminal session ended up. On my Mac I should be able to install, enable, authorize, act, verify and recover, including outside Xcode and after a reboot.

## Supported locations and system boundaries

Finder Sync provides context menus in registered locations. It has constraints on when context and URLs can be read. Registration, actual file access and cross-process data sharing require separate checks. The local app uses existing system file permissions and can open Full Disk Access settings. The extension registers the startup disk. The app verifies every target, and the App Group carries shared configuration and resources. [Finder Sync guide](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/Finder.html) · [Sandbox file access](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox) · [Apple DTS on overlapping directories and iCloud Drive](https://developer.apple.com/forums/thread/737283)

- Support ordinary, authorized folders on the internal local disk. Desktop and Documents qualify only when no cloud service manages or syncs them.
- Exclude iCloud and other sync providers, including locally downloaded files. External disks remain excluded regardless of filesystem or access rights. SMB volumes remain excluded even when mounted locally.
- Recents, search results, Trash, protected system locations and context menus in other apps are outside scope. A resolvable URL does not change the context.
- These limits apply across S0–S4 to files, templates, paths, terminals and editors. No compatibility work, special acceptance tests or alternative entry points are planned for these cases. Adding support requires new scope and acceptance criteria.

## Priorities

Must items are required for the stage. Should items may proceed when core quality permits.

| ID | Requirement | Priority and stage | Acceptance |
|---|---|---|---|
| R01 | Install, enable, check status and file access | Must, S1 | First successful action using minimal instructions |
| R02 | Resolve empty space, files and folders | Must, S0 feasibility and S1 completion | Correct destination every time |
| R03 | Create blank files | Must, S1 three text types, S2 Office | Valid default contents for six types and no overwritten originals |
| R04 | Copy full path | Must, S1 | Clipboard matches the target |
| R05 | Open Terminal at the target | Must, S1 | Verify the working directory in the session |
| R06 | Menu groups, type switches and persistence | Must, S1 basic, S2 independent groups | Fixed order, correct separator and fresh settings when reopened |
| R07 | Create from and manage templates | Must, S2 | One per type, upload/remove/rename/protected preview, defaults when unbound |
| R08 | Filenames, file URLs and multiple selection | Should, S2 | Defined output, ordering and error handling |
| R09 | iTerm2, Warp and default terminal | Must, S3 | Verify each promised adapter separately |
| R10 | Open in VS Code or Cursor | Should, S3 | Correct file or folder without requiring a command-line launcher |
| R11 | Extension recovery, compatibility and diagnostics | Must, S1 basic, S3 full | Reproduce, diagnose and recover |
| R12 | Local build, install, update and uninstall | Must, S0 smoke test, S4 delivery | Runs outside Xcode, update retains configuration |

Accounts, cloud sync, AI, arbitrary scripts, a plugin marketplace, a replacement file manager, cross-platform versions and payments are outside the first release. Batch folder creation, advanced template variables and shortcuts are candidates for later work.

## Finder interactions

### Menu structure

Finder chooses the position of the single Right Click More root. The root opens a submenu. S2 renames New File to Create File. Beneath it, Blank Files and Files from Templates are non-clickable headings. Each lists its selected types in the order TXT, Markdown, JSON, DOCX, XLSX and PPTX. Only two populated groups need a separator. Hide empty headings, empty submenus and the entire root when no action is available. One type may appear in both groups, and no menu is deeper than three levels.

The original menu placed Open Terminal Here and Copy Full Path beside Create File. The terminal revision replaces the former with direct new-tab and new-window actions, with the application selected in settings. Template management belongs in the main app. The fixed-type design supersedes the free-form library, duplication, editor, drag ordering and eight-item limit. [Terminal requirements](PRD-S3-TERMINALS.md)

The S2 menu with all types selected:

```text
Right Click More
├─ Create File
│  ├─ Blank Files
│  ├─ Text Document .txt
│  ├─ Markdown .md
│  ├─ JSON .json
│  ├─ Word Document .docx
│  ├─ Excel Workbook .xlsx
│  ├─ PowerPoint Presentation .pptx
│  ├──────────────────
│  ├─ Files from Templates
│  ├─ Text Document .txt
│  ├─ Markdown .md
│  ├─ JSON .json
│  ├─ Word Document .docx
│  ├─ Excel Workbook .xlsx
│  └─ PowerPoint Presentation .pptx
├─ Open Terminal Here
└─ Copy Full Path
```

### Context

| Context | Create and open terminal in | Copy the path of |
|---|---|---|
| Empty space | Current folder | Current folder |
| One ordinary file | Enclosing folder | File |
| One ordinary folder | Selected folder | Selected folder |
| App or document package | Enclosing folder | Package |
| Multiple items | Neither action available | Unavailable in S1, dedicated optional action planned for S2 |
| No valid URL or excluded context | No action | No action |

Capture an immutable snapshot in the menu or action callback. Recheck existence and authorization before execution. An asynchronous task must keep the captured target. Test symbolic links and aliases independently in S0 before enabling write or terminal actions. Copy the selected link’s lexical path.

### File creation

Selecting a type creates it directly without a naming dialog. The default name is `未命名.ext`. TXT is empty, Markdown starts with `# 标题` and a newline, and JSON starts with `{}` and a newline. Text is UTF-8. Blank DOCX, XLSX and PPTX files contain valid document structures.

Template actions copy internal bytes under the uploaded or last saved name. Types with no binding, including deliberately removed templates, use the blank defaults. Missing or corrupt bound resources produce an error.

Resolve collisions with names such as `未命名 2.md` or `周报 2.docx`. Concurrent actions must preserve existing files. Use the request identifier to make redelivery safe. After creation, ask Finder to select the output. The user can press Return to rename it. On reveal failure, report that the file exists and offer its enclosing folder.

### Copy path

S1 copies one absolute POSIX path exactly, without quotes, shell escaping or a trailing newline. Revoked access or an invalid target must not copy an earlier target. S2 proposes filenames, file URLs and multiple selection in captured URL order, one item per line. Finder sort order is not guaranteed. For names containing line breaks disable ambiguous multi-path text and offer encoded file URLs.

### Terminal

The November 1 terminal revision selects Terminal, iTerm2 or Warp as the default and gives tabs and windows separate second-level menu items. Remaining S2 and other S3 work were deferred. Live Warp checks stopped at the maintainer’s request. [Terminal requirements](PRD-S3-TERMINALS.md)

Historically S1 supported Terminal only, using the folder itself or a file’s parent. If using Apple Events, ask for automation access on first use, explain denial and offer Copy Folder Path. Verify the working directory on cold launch and with existing windows. Spaces, Chinese characters, quotes, dollar signs, backticks and newlines must remain path data. On timeout show an unconfirmed result without repeating the request.

## Settings and recovery

The S2 sidebar placed Status & Permissions above Create File, Open Terminal and Copy Path. The file page has a master switch and six independent checkboxes in each group. A template row shows type, state, saved name, upload, remove, rename and view. When unbound, show that default contents will be used and disable the last three buttons. Switches affect visibility only. Managing a template must preserve the selections. [S1 specification](TECH-SPEC-S1-FILES-MENU.md) · [S2 requirements](PRD-S2.md)

Distinguish extension enablement, last contact, system permissions and action outcomes. Missing contact means the connection has not been confirmed. Full Disk Access is visible in System Settings. Instructions and screenshots must match the supported OS.

| Condition | Feedback and recovery |
|---|---|
| Extension off or unconfirmed | Explain how to check it and retry in the authorized test folder |
| System denies access | Show the operation error and link to Full Disk Access settings |
| Read-only disk, no space or deleted folder | Identify the cause, preserve existing files, select another folder or free space |
| Terminal automation denied | Explain permission recovery or copy the folder path |
| Bound template missing or corrupt | Report the affected type, allow reupload or removal, keep other actions usable |
| Protected preview or default app fails | Report the failure, check app association, space and protection before retrying |
| Extension conflict in a supported folder | Check directory registration and enablement, then retry |
| File created but result delivery fails | Keep the request and outcome for inspection, show the existing output |

Default operation requires no Accessibility, Screen Recording, Full Disk Access or administrator grant. The user may grant Full Disk Access in System Settings. Current terminal actions use native services or Launch Services.

## Templates

Each fixed type has at most one binding. Store the two sets of selections, resource references, output names and revisions. Copy uploads into internal storage. On replacement adopt the uploaded name. Preserve the existing template and name if saving fails. Limit each upload to 20 MiB (20,971,520 bytes).

Removal clears the binding and name and retains the selected type. Rename edits only the stem, with a fixed extension. Apply only after Save succeeds. Cancel discards the draft. All three operations preserve source files, existing outputs and other types.

Validate stored contents before opening a separate write-protected copy under its saved name in the current default app. Normal in-place saves cannot modify it. Save As is allowed, and applications can present read-only state differently. Report missing associations, invalid contents and preparation, protection or open errors without opening a writable copy or library original. Keep previews after launching. On startup remove copies older than seven days by creation time, retrying failed cleanup later. Renaming, replacing or removing a template leaves the open preview independent.

Reject empty stems, separators, NUL, carriage returns, newlines, traversal and duplicate extensions. Confirm hidden names. Accept valid, unencrypted, macro-free DOCX, XLSX and PPTX. Record the source of built-in Office documents and check they open without repair prompts. Pages, Numbers and Keynote packages are deferred.

Validate and store complete resources before atomically publishing configuration. Keep the previous complete state on failure. Updating a template invalidates its old menu action, without affecting other types. Upgrade the original master and three text switches into the blank group. New blank Office types and all six template types start off. Preserve unrelated settings.

## Architecture

Proposed components are Swift, SwiftUI, AppKit and Finder Sync. The app, extension and shared Swift module store everything locally. The first version needs no backend.

```mermaid
flowchart TD
    F[Finder context menu] --> E[Finder extension: capture context and build menus]
    E --> C[Shared core: targeting rules and action models]
    E --> A[Main app: check access and execute]
    A --> C
    A --> T[File creation and terminal adapters]
    G[App Group configuration and templates] --> E
    A --> G
```

| Component | Responsibility |
|---|---|
| FinderExtension | Capture context, build menus, submit requests and read results. Keep terminal launch, directory scans and downloads outside the menu callback. |
| FinderContextResolver | One tested set of file and folder targeting rules |
| FileService | Exclusive creation, name collisions, cleanup and reveal |
| TemplateStore | Versioned per-type bindings, validation, protection and preview cleanup |
| TerminalAdapter | Detect applications, request folder opens, handle permissions and results, test each adapter |
| PermissionCoordinator | Open system settings and explain access errors. The executing process needs permission. |
| SettingsStore | Atomic App Group updates and versioned snapshots cached by the extension |

The extension submits predefined actions through App Group request files. A URL carrying only a UUID wakes the app. The app validates targets and grants, serializes execution, deduplicates UUIDs, performs file, clipboard and terminal operations and publishes results. No XPC, persistent helper or Launch Agent is planned for S0. Verify signing, shared storage, ownership of file access, recovery, relaunch after quit, extension restart and multiple extension instances with the actual signed binaries. [Apple file access guidance](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox)

The proposed source tree contains `App/`, `FinderExtension/`, `Sources/RightClickMoreCore/`, `Tests/RightClickMoreCoreTests/`, `Config/`, `scripts/`, `RightClickMore.xcodeproj/` and `docs/`. The newfile project is a reference for menu and template organization. Check each file’s license before reuse and independently evaluate its permissions and local build. [newfile](https://github.com/mariusgm/newfile)

## Quality and acceptance targets

Use the maintainer’s Mac with Apple silicon and record patch, chip, RAM, internal filesystem and app version. Enable all twelve creation actions and upload six templates for menu timing. Measure cold launches separately. Targets apply to supported locations only.

| Metric | Target |
|---|---|
| Local setup | Successfully enable, authorize and create after initial install, reinstall and reboot |
| Warm menu callback, excluding Finder rendering | p95 below 50 ms across at least 200 samples |
| Warm click to completed text file, excluding first authorization | p95 below 500 ms across at least 200 samples |
| Stable-release core actions | At least 500 supported actions with at least 99.5% success |
| Data correctness | All mandatory cases pass, zero overwrites and wrong destinations |
| Settings propagation | Reopened menus use the new version within two seconds, zero partial reads |
| Resource use | Combined mean idle CPU below 1% over ten minutes, no continuous high-frequency polling |
| Endurance | Eight hours alternating scripted work and idle time, no crashes or sustained leak trend |

S3 calls for at least three consecutive working days in the maintainer’s actual folders, recording friction in file, clipboard and terminal tasks. Overwrites, wrong destinations and unrecoverable core failures must be fixed. No recruitment, retention or commercial metrics are planned. Local diagnostics retain action class, duration, error class and version for seven days. They can be cleared manually and exclude full paths and contents. There is no analytics upload or feedback service.

## Installation and stage decisions

S0 verifies local signing, permissions, extension loading and startup from a fixed location. S4 verifies stable installation, manual updates, backups and uninstall. Delivery is a runnable app and minimal instructions. Public DMG/PKG distribution, App Store review, Developer ID distribution, notarization, a download site, automatic updates, paid licensing and promotion are outside S0–S4.

| Stage | Deliverable | Decision |
|---|---|---|
| S0 | Local prototype | Are system integration, access and execution viable? |
| S1 | v0.1 personal core | Do all three core actions work on this Mac? |
| S2 | v0.2 files and templates | Do the two groups, four template operations and migration fit the workflow? |
| S3 | v0.3 personal verification | Are terminal adapters and supported contexts stable? |
| S4 | v1.0 local stable build | Are installation, update, recovery and daily use reliable? |

Reference estimates are one week for S0, two each for S1 and S2, one for S3 and two to three working days for S4. Total net work is about six to seven weeks, or seven to nine with contingency. Local use can start after S1. Estimates assume native macOS experience and working tools. Recalibrate after S0 signing and permission checks. Swift learning time is separate.

The recorded machine ran macOS 15.7.5 on Apple Silicon, Xcode 16.4 and the macOS 15.5 SDK. The project folder is `right-click-more`. The app and extension use the selected identity `Apple Development: 东旭 张`, team `K6927C9BS8`, with the installed app at `~/Applications/Right Click More.app`. Verify actual permissions and configuration locally. The October 31 work item was to implement S2 creation groups, template management and migration and record S2 evidence independently of earlier checks. [S2 specification](TECH-SPEC-S2.md) · [S2 requirements](PRD-S2.md)
