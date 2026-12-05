# Right Click More phased product requirements

[简体中文](PHASED-PRD.zh-CN.md)

Draft 0.4, October 31, 2026. Five stages describe entry criteria, user stories, scope, evidence, deliverables and release decisions for personal local installation. Shared targeting, naming and permission rules are in the overall plan. [Editable phased draft](https://chatgpt.com/space/page_ac4e375723d081918c121975b1405f57) · [Overall requirements](PRD.md) · [Editable overall draft](https://chatgpt.com/space/page_379f28d4b8ac8191bbc69683214bc392)

The original sequence was S0 through S4. The maintainer later allowed S2 to proceed independently of remaining S0/S1 acceptance. Historical statuses stand. Local use can start after S1. Record results on the maintainer’s Mac with Apple silicon and include the exact macOS version. All metrics are targets until measured. The original grant covers the startup disk root (`/`), with actions restricted to ordinary local folders. Cloud and sync folders, external disks, SMB, Recents, search results, Trash and protected system folders are excluded throughout, with no compatibility work or alternative entry points. App Store release, public distribution, notarization, billing, recruiting testers and commercial validation are outside the plan.

## Schedule and responsibilities

| Stage | Net estimate | Deliverable and release criterion |
|---|---|---|
| S0 feasibility | 1 week | A prototype in the local test folder. Observe menus, permissions, targeting and standalone launch. |
| S1 personal core | 2 weeks | File creation, path copy and Terminal end to end. Verify installation and post-reboot operation. |
| S2 templates and configuration | About 2 weeks, recalibrate after specification | Two groups of six types, independent templates with upload/remove/rename/protected preview, recoverable settings. |
| S3 terminals and daily use | 1 week | Multiple terminals and local regression. At least three working days without unresolved core failures. |
| S4 stable local installation | 2–3 working days | Install, manually update, recover and uninstall. Verify operation outside Xcode. |

For one full-time developer familiar with native macOS, allow six to seven net weeks or seven to nine with contingency. S3 personal use may overlap stabilization. Revisit estimates after establishing local tools, signing and permissions in S0. Swift learning time is separate. The maintainer selects workflows and accepts them on the actual Mac. A developer or development tool implements, tests, builds and fixes. The same person may do both. No second Mac or external tester is required. S0 remains incompletely accepted. [S0 specification](TECH-SPEC-S0.md) · [S0 validation](S0-VALIDATION.md)

## S0 feasibility

Prepare a Mac with Apple silicon, a compatible version of Xcode and a nonsynced ordinary test folder on the internal disk. Verify local signing, extension loading and shared configuration without assuming a paid account or distribution certificate. If a capability is unavailable, record the blocker and revise the approach. My Markdown file should appear in the authorized folder I clicked and my terminal should start there even with the settings window closed.

| ID | Required work and evidence |
|---|---|
| S0-01 | App, extension and core skeleton. Enable and load the installed extension. |
| S0-02 | One root, third-level Markdown and path copy. Check depth and captured context. |
| S0-03 | User grants `/`, writes in ordinary test directory and writes again after restart. Preserve exclusions. |
| S0-04 | Minimal Terminal adapter, correct working directory and actionable denial. |
| S0-05 | Trigger with the app closed. Verify wake, request and result delivery. |
| S0-06 | Record standalone build, fixed-location install, extension and local disk behavior. |

Include basic failure feedback. Full settings, Office templates, multiple terminals, accounts and payments are excluded.

**Five-day sequence.** Day 1 fixes user story, patch, Xcode, ordinary test folder, stable identifiers and actual workflow. Enable the extension, show the three menu levels and verify both processes can read and write shared storage. Day 2 captures empty space, files, folders, packages and multi-selection, resolves paths, copies them and tests right-clicking an unselected item. Day 3 adds persistent access and Markdown, conflicts, restart, revocation, app execution, bookmarks and request/result transport. Day 4 adds Terminal directory launch, denial, unusual characters and dispatch while the app is stopped. Day 5 installs outside Xcode, checks restart and extension overlap, records the compatibility matrix and architecture decisions and decides whether to proceed. If the authorization path is unresolved on day 3, prioritize evidence and redesign on day 5.

| Case | Acceptance |
|---|---|
| S0-A1 | Create Markdown from empty space. Match path, bytes and success receipt. |
| S0-A2 | Right-click file to create beside it, folder to create inside. |
| S0-A3 | Twenty quick creates produce twenty independent files and preserve originals. |
| S0-A4 | Trigger after app quit and extension restart. Complete or explain recoverable failure. |
| S0-A5 | Revoke or select a read-only folder. No writes, explain failure and recover after reauthorization. |
| S0-A6 | Verify `pwd` in a session opened at a path with Chinese, spaces and quotes. |
| S0-A7 | Record coexisting extensions, menus, targets, actions and conflict diagnosis in supported locations. |
| S0-A8 | Start the fixed installation outside Xcode and reboot. Enable extension and complete core actions. |
| S0-A9 | One product root, third-level Markdown and two second-level actions. No empty entries for multi-selection or missing target. |

Deliver prototype, A1–A9 records, directory/OS matrix, permission and IPC decisions and known limits. Proceed when creation and copy are repeatable, terminal targeting is viable and local installation and IPC have no unexplained blockers. If the permission approach fails, revise and retest before expanding features.

## S1 personal core

Ship v0.1 using S0’s verified access and IPC. Freeze target rules and installation workflow on the maintainer’s Mac. I should complete my first TXT, Markdown, JSON, path or Terminal operation without understanding the sandbox. If it fails, show how to recover.

| ID | Requirement |
|---|---|
| S1-01 | Guide extension enablement, root grant and first local trial. Cancel preserves any previous grant and creates nothing. |
| S1-02 | Three file formats with correct defaults, collision numbering and reveal. |
| S1-03 | Copy the current folder on empty space or the single selected item. Multiple selection cannot silently copy its first item. |
| S1-04 | Open Terminal at folder or file’s parent. Request access on demand and explain recovery. |
| S1-05 | Independently toggle three actions and three built-in types. All off hides the empty menu. |
| S1-06 | Distinguish not started, processing, succeeded, failed and unconfirmed. Offer recovery. |
| S1-07 | Show/remove/renew root grant. Expanding a legacy partial grant requires user confirmation. |
| S1-08 | Local diagnostics record action, duration, error class and version, excluding paths and contents by default. |

The four-page sidebar places status first, then a divider and three features. Closing settings leaves the extension usable. Restore defaults affects product settings only. Implement testable context, files and terminal behavior first, then Finder and error reporting, then onboarding and settings. Check the complete signed chain. [S1 files and menus](TECH-SPEC-S1-FILES-MENU.md) · [S1 validation](S1-VALIDATION.md)

| Case | Acceptance |
|---|---|
| S1-A1 | Install, enable, grant, create, verify reinstall recovery and repeat core actions after reboot. |
| S1-A2 | Three formats × empty space/file/folder give nine correct locations and contents. |
| S1-A3 | Existing names, case variants, sequential and concurrent actions preserve contents and hashes. |
| S1-A4 | Exact lexical path with Chinese, spaces and special characters, no extra quote or newline. |
| S1-A5 | Terminal cold/running/denied. Verify cwd or show recovery and path copy. |
| S1-A6 | Change Finder windows after opening menu. Keep original target or fail if invalid. |
| S1-A7 | Duplicate request yields at most one file and queryable result. |
| S1-A8 | Read-only, no space, deleted folder and stale bookmark give recoverable errors, no misplaced writes, staging cleaned. |
| S1-A9 | Creation followed by reveal failure reports success with reveal recovery, no recreation. |
| S1-A10 | Switches persist after app and system restart. No empty groups or root, new menus reflect committed version. |

Record baselines and meet the overall warm menu and text-creation targets. Identify and fix delays before daily use. Cover app running/stopped, extension restart and offline use. Deliver runnable v0.1, install/recovery records, core results, minimal instructions and open issues. Require zero overwrites and wrong targets, mandatory cases, installation, reinstall and reboot checks before completion. Fix enablement or authorization blockers before adding types.

## S2 templates and configuration

Ship v0.2 on top of the three basic formats. I can choose blank files and personal templates independently. Both produce the same defaults when no template exists. I can upload, remove, rename and inspect a protected copy. Output remains independent. Earlier acceptance does not gate this increment. [Detailed S2 requirements](PRD-S2.md) · [S2 specification](TECH-SPEC-S2.md)

S2-01 covers two sets of six choices. S2-02 defines defaults and output naming. S2-03 covers per-type upload, replacement, removal and explicit rename. S2-04 opens independent protected copies. S2-05 flattens populated groups at depth three with headings and a separator only between them. S2-06 reports missing or damaged bound resources. S2-07 atomically saves settings, migrates and recovers the last complete state. These seven are mandatory. S2-08 adds filenames, URLs and multi-item path copy as optional work.

Keep TXT empty, Markdown `# 标题` plus newline, JSON `{}` plus newline and valid Office structures. Uploaded files use their saved names and bytes. No binding or deliberate removal restores the default `未命名` name and contents. Number collisions without overwriting. Accept at most 20 MiB. Cancel or failure keeps old contents and name. Removal retains selection. Rename edits only the stem. Missing bound resources prompt reupload or removal. No free-form library, duplication, body editor, drag order, eight-item cap, macros or script execution.

View through the current default app using a protected independent copy. Save As is allowed. On protection or open failure stop and report the cause. Prune previews older than seven days by creation time at startup and retry failed cleanup later. Commit resources before settings. Preserve existing master and text switches in the blank group. Leave Office blanks and templates off, preserve other preferences and grants. Changes invalidate only old actions for the affected template.

| Case | Requirement | Check |
|---|---|---|
| S2-A1 | 01 | Select identical and different types in both groups. All four template operations preserve selections. |
| S2-A2 | 02 | With six unbound types, both groups produce identical defaults, names and Markdown/JSON starter content. |
| S2-A3 | 02/03 | Create three copies of each Office format from defaults and three from uploads. Open, edit and save without repair, preserving template digests. |
| S2-A4 | 03 | Cancel, wrong type, invalid UTF-8, disguised Office, size limit and save failure preserve prior state. Test exactly 20 MiB and one byte over. |
| S2-A5 | 01/05 | Both, one or neither group populated and master off. At most twelve actions in fixed order, three levels, no empty groups or stray separators. |
| S2-A6 | 07 | Multiple extensions reading during save see complete configurations. Reopened menus update within two seconds. |
| S2-A7 | 07 | Upgrade real settings. Preserve master, three types, terminal, path and grant, new selections off, no reset on subsequent launch. |
| S2-A8 | 03 | Upload adopts latest name. Successful rename applies it, cancel/failure preserves it. Remove restores defaults without affecting selections, source or output. |
| S2-A9 | 08 | Preserve multi-item order, handle line breaks without ambiguity, allow file URLs and retain clipboard on failure. |
| S2-A10 | 06 | Missing or damaged bound resource blocks that template action and preview only. Reupload repairs it and removal restores defaults. |
| S2-A11 | 05/07 | Mutate the corresponding template with an old menu open. Its item requests reopening and produces no output. Unrelated changes are harmless. |
| S2-A12 | 02 | Collisions across groups, case clashes, concurrency and duplicate requests preserve all originals, locations and at-most-once output. |
| S2-A13 | 07 | Failure or interruption during copying, publishing or migration recovers the last complete configuration, names and templates. |
| S2-A14 | 07 | Restart both processes and restore defaults. Preserve bindings, names, resources, grants and files, applying only the specified switches. |
| S2-A15 | 02 | Fail reveal or receipt after creation. Show the real outcome and allow recovery without recreating. |
| S2-A16 | 04 | View all six types in their default apps. Verify names, bytes, in-place protection and library digests. Changing association changes the viewer. |
| S2-A17 | 04 | Unbound preview disabled. Missing app, damaged resource, preview preparation/protection or open failure never exposes original or writable copy. |
| S2-A18 | 03/04 | Save As and template changes during preview keep copies independent. Startup removes only previews older than seven days and retries failures. |

With all types enabled and six templates uploaded, measure at least 200 warm samples each for menu p95 below 50 ms and text creation p95 below 500 ms. Reopened menus reflect saves within two seconds. Deliver v0.2, settings, valid blank resources, four template operations, migration/recovery evidence, S2 acceptance and instructions. Narrow the declared scope if a format cannot be validated or viewed. [S2 acceptance cases](PRD-S2.md#9-acceptance-criteria)

## S3 terminals and daily validation

**November 1 revision.** The current increment implements only the terminal requirements. Choose a default among Terminal, iTerm2 and Warp. Open a new tab or window with a direct second-level action. The maintainer deferred remaining S2 work, editors, diagnostics export, broad compatibility and long runs, and stopped live Warp tests. The original plan below gives historical context. [Terminal requirements](PRD-S3-TERMINALS.md) · [Validation](S3-TERMINALS-VALIDATION.md)

The full v0.3 plan assumes v0.2 file and permission problems have been resolved. Record macOS patch, terminal versions and folder type on the actual Mac. I want my terminal to open at the authorized folder, to diagnose failures in supported contexts and to understand exclusions.

| ID | Original requirement |
|---|---|
| S3-01 | Detect iTerm2 and Warp independently and handle opening and errors. |
| S3-02 | Choose a default and originally list installed supported apps in a third-level menu. Explain an invalid selection without silent substitution. |
| S3-03 | Optional VS Code and Cursor opening the selected file or folder. |
| S3-05 | Test extension overlap, Finder views, grant recovery and enablement after a macOS patch update. |
| S3-06 | Local, redacted, exportable troubleshooting summary and unsupported-context guidance. No telemetry. |
| S3-07 | Usable Chinese copy, keyboard interaction, VoiceOver labels and light/dark appearance. |

Check each application’s documented interface for the relevant version. Handle URL encoding, Apple Events and shell quoting independently. Do not install missing apps or execute user scripts.

Record exact OS patch, chip, internal filesystem, extension and grant state, other extensions, menu visibility, target, creation outcome, terminal cwd and recovery in each matrix row. Test on the actual Mac only. Cover ordinary internal APFS folders (case-sensitive and insensitive, Chinese and special-character names), unsynced Desktop and Documents, icon/list/column views, packages, links, selection, app quit, extension restart, reboot and patch upgrades. Retest after a patch update. One patch cannot establish coverage of all patches. Other machines, systems and excluded contexts are outside delivery.

For each adapter test cold start, running, invalid default, missing app, denied permission and special characters. Verify target cwd and no path execution. Require at least 500 baseline operations and ≥99.5% success. A single overwrite or wrong destination blocks daily use. Count fault injection separately and require all expected recovery behaviors. Run eight hours with resource sampling. Use daily file, path and terminal actions for at least three working days and record obstacles. Fix data loss, wrong writes and unrecoverable failures. Deliver local build, adapter results, compatibility and use records and open issues. Disable and record unstable adapters. No external user or commercial metrics.

## S4 stable local installation

Package the personally validated build as local v1.0 once planned functionality and regression checks pass and no data loss, wrong destination or unusable core action remains. I can build and install on my Mac, use it with Xcode closed, update manually while retaining templates/settings and restore or uninstall if needed.

| ID | Requirement |
|---|---|
| S4-01 | Reproducible local build, verified matching signatures, traceable versions and build steps |
| S4-02 | Fixed install location with standalone startup, extension enablement and actions |
| S4-03 | Minimal instructions covering exact OS, directory limits, extension, authorization and recovery |
| S4-04 | Back up before manual update, retain templates/preferences, restore the previous working version on failure |
| S4-05 | Disable extension before uninstall, optionally clear settings and preserve generated files |
| S4-06 | Record version, build date, location, known issues and matching source |
| S4-07 | Record reproducible problems, necessary local logs and rollback steps |

Keep identifiers and verified local signing stable. Back up the usable app and configuration before replacing it. No update service, download site, paid license or payment features.

| Case | Acceptance |
|---|---|
| S4-A1 | Launch final install from fixed folder with Xcode closed. Both app and extension operate without debugger. |
| S4-A2 | Enable, grant and run three core actions before and after reboot. |
| S4-A3 | Manual upgrade from previous local version retains templates and menu preferences. |
| S4-A4 | Interrupted migration or unreadable configuration recovers previous complete app/settings without replacing templates. |
| S4-A5 | Disable and uninstall. Menu disappears, app removable, generated files remain. |
| S4-A6 | Disconnect network. Core actions work without login. |
| S4-A7 | Final local-scope regression passes and minimal instructions match observed results. |

Deliver a runnable v1.0, reproducible build, minimal local instructions, version record and backup/recovery procedures. Verify install, manual update, restore and uninstall on the maintainer’s Mac. Require zero severe core defects. If one occurs, disable the build and restore a matching older app/configuration pair. Do not feed a newer incompatible configuration directly to an old version. App Store, Developer ID distribution, notarization, download pages, public support and billing remain outside acceptance.

## Traceability and original starting point

| Overall | Stage work | Main evidence |
|---|---|---|
| R01 enablement and access | S0-03, S1-01/07 | S0-A4/A5, S1-A1/A8 |
| R02 targets | S0-02, S1-02/03/04 | S0-A2, S1-A2/A6 |
| R03 blank creation | S0-03, S1-02, S2-01/02 | S0-A3, S1-A3/A7/A9, S2-A1/A2/A3/A12/A15 |
| R04 full path | S1-03 | S1-A4 |
| R05 Terminal | S0-04, S1-04 | S0-A6, S1-A5 |
| R06 menus and settings | S0-02, S1-05, S2-01/05/07 | S0-A9, S1-A10, S2-A1/A5/A6/A7/A11/A13/A14 |
| R07 templates and preview | S2-02/03/04/06 | S2-A2/A3/A4/A8/A10/A16/A17/A18 |
| R08 additional paths | S2-08 | S2-A9 and output format tests |
| R09 terminals | S3-01/02 | Six groups per adapter |
| R10 editors | S3-03 | Actual file and folder opening |
| R11 recovery and compatibility | S1-06/08, S3-05/06 | Supported failure cases and compatibility matrix |
| R12 local maintenance | S0-06, S4-01 through S4-07 | S0-A8, S4-A1 through S4-A7 |

The October 31 work item followed the S2 specification independently of earlier acceptance. The original first task was a Swift app, Finder Sync extension and shared core with one signing identity, verified shared storage and fixed app identifiers. Show Right Click More → New File → Markdown .md in a dedicated folder with path copy and Terminal alongside New File. Implement context capture, persistent access, typed requests, wake, results, deduplication, signed installation and recovery under the S0 specification. The first milestone requires a valid Markdown created by an explicit action, an untouched original, an exact copied path and recorded behavior with the app closed. A compiled project or visible menu alone does not meet it. Record actual acceptance evidence before the original S1 gate.
