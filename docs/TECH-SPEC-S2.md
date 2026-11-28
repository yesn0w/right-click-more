# S2 technical specification for blank files and templates

[简体中文](TECH-SPEC-S2.zh-CN.md)

Version 0.1, October 31, 2026. Target app version 0.2.0. This specification preceded implementation. Subsequent automated and real-environment results are recorded separately. S0 and S1 retain their historical acceptance status. [S2 requirements](PRD-S2.md)

## 1. Scope and architecture

Implement two independently selectable groups of six types, valid blank Office documents, one template per type, upload/replace/remove, explicit rename, read-only preview in the default app, a flat third-level menu, migration and recovery. Additional path formats are optional. Complete mandatory work first.

Retain the SwiftUI app, Finder Sync extension and shared core. In this design the app owns directory bookmarks and executes actions. The extension captures context, constructs menus from memory and submits requests. Template changes leave the authorization revision intact. No helper, script execution, automation entitlement or backend is added. The core owns creation modes, types, template configuration, validation and preview preparation. AppModel serializes commits. File reading, Office validation and preview preparation run in background tasks.

## 2. Models and requests

Keep `BuiltinFileType` and existing action raw values for legacy callers and receipts.

| Model | Fields and behavior |
|---|---|
| `CreationFileType` | TXT, Markdown, JSON, DOCX, XLSX, PPTX in fixed order, with extension, menu title and default filename |
| `CreationMode` | `blank` or `template` |
| `CreationSelection` | Mode, type, slot revision and metadata fingerprint. Blank actions are independent of template state. |
| `TemplateBinding` | Internal resource UUID, name stem, SHA-256, fixed type supplies extension |
| `TemplateSlot` | Type, increasing revision and optional binding. Keep the revision after removal to invalidate old requests. |
| `CreationPayload` | Filename and contents resolved by the executor for the type. External requests supply no arbitrary contents or resource paths. |

Add a generic creation action to `ActionKind` and optional `creation` field to `ActionRequest`. Old actions omit it. New requests need valid mode and type. Template requests must match the current slot revision and fingerprint, derived from type, revision, UUID, saved name and digest. This also detects revision reuse after configuration recovery. Old template requests without a fingerprint require reopening the menu. Keep the existing protocol envelope and old action decoding. Old apps reject unknown actions. Update both binaries together.

Old TXT, Markdown and JSON actions retain their default-content path. New actions check master switch, type selection and binding state at execution. Unrelated changes are harmless. A changed template, disabled selection or missing bound resource must be reported.

Add a `FileService` entry point taking validated filename and Data, used by the old entry point as well. Put collision numbers before the last extension. Preserve directory-descriptor traversal, symlink rejection, exclusive staging, sync and exclusive rename. Add a payload entry point to `FileCreationWorkflow`, reusing receipts, deduplication and reveal recovery.

## 3. Configuration and resources

`menu.json` schema 2 retains six switches and adds blank Office types, six template selections and six slots. Preserve the three original blank selections. Office and template additions start off.

```text
App Group / S0 /
├─ menu.json                 Complete current settings, without document bytes
├─ menu.previous.json        Previous complete settings
├─ menu-v1.backup.json       Original before first migration
├─ templates/<resource UUID>.<ext>
├─ template-views/<view UUID>/<name.ext>
└─ requests/, claims/, results/
```

Accept only generated UUID references and fixed extensions. Each slot has at most one binding. Renaming changes the name and revision, replacement assigns a new UUID, and removal clears the binding and increments the revision.

The extension maps schema 1 on read without writing. The app backs up the original, validates and atomically publishes schema 2 on first migration. Subsequent launches retain it. Reject unknown versions, missing required legacy fields, duplicate slots, invalid names and out-of-bounds references.

The app serializes writes. Store and verify a complete resource, back up current settings, then atomically publish new settings. Clean up unpublished resources on failure. When preparation runs concurrently with other settings changes, reread the latest configuration and merge only that type. Refuse a stale slot commit.

Recover corrupt settings from the last verified complete backup. With no valid backup, retain the original and offer explicit restoration. The extension never repairs settings. Restoring menu defaults resets switches only, preserving bindings, names, resources, bookmarks, grants and authorization revision. Keep resources that configuration, backups or valid requests might still need. At startup prune only unreferenced resources older than seven days. Acquire independent Data or copies before using resources so replacement and removal cannot disrupt an action already underway.

## 4. Upload validation and Office resources

An `NSOpenPanel` selects one regular file. Read it in the user-selected security scope without persisting a source bookmark. Check type and size before and after reading. Cap uploads at 20 MiB. Empty UTF-8 text is valid. Preserve original bytes without newline insertion or transcoding.

A bounded ZIP/OOXML reader checks stored and deflated entries with Apple Compression. It does not extract to the filesystem or execute contents and has no third-party runtime dependency. Verify central directory, ranges, CRC, duplicate names, encryption flags and required entries. XMLParser verifies content types, root relationships and the main document root with external entities disabled.

Accept ordinary unencrypted, macro-free DOCX/XLSX/PPTX. Reject ZIP64-dependent or multivolume archives, unknown compression, invalid ranges, truncation, traversal names, macros, format mismatches and malformed structure. Limit archives to 10,000 entries, 64 MiB expanded per entry and 200 MiB total. Report recoverable format or size errors.

Generate the checked-in blank resources reproducibly, bundle them in the app and expose them to SwiftPM tests. Include a valid empty document, a workbook with a blank sheet and a blank presentation. Record resource and tool provenance. Document structural checks and actual default-app opening separately. Use generated resources rather than user uploads or unknown online templates.

## 5. Read-only previews

Validate the internal template and copy it under its saved name into `template-views/<UUID>/`. Do not use an unsaved rename draft. Sync the copy, set mode `0444` and the user immutable flag, and remove directory write permission to block ordinary in-place writes and atomic replacement. Read back lstat/attributes to confirm a regular nonwritable, immutable file. Setters can ignore individual changes. Stop on any protection or verification failure. [FileManager attributes](https://developer.apple.com/documentation/foundation/filemanager/setattributes(_:ofitematpath:))

Use NSWorkspace to open the protected copy with the current default app and check the completion handler. Save As is allowed. A viewer’s editing controls do not establish filesystem protection. Report missing associations, invalid templates, preparation, protection and open failures. Neither the library original nor a writable fallback is passed to another app. [NSWorkspace open](https://developer.apple.com/documentation/appkit/nsworkspace/open(_:configuration:completionhandler:))

On startup clean up previews older than seven days by creation time. Only traverse product-managed UUID directories, reject symlinks, clear the immutable flag set by the app and restore the permissions required for deletion. Retry failed cleanup later. Replacing, removing or renaming a template leaves open copies intact.

## 6. Settings and menus

Keep the four-page sidebar and rename New File to Create File. Under its master switch show both groups of six checkboxes. Template rows show state, full saved name, Upload, Remove, Rename and View. For unbound types disable the last three. The master and type switches do not disable template management.

Use a separate stem draft and explicit Save/Cancel. Only successful Save publishes. Successful upload resets the name to the uploaded name. Removing a binding keeps the checkbox. Show progress and prevent duplicate operations on the same type. Display errors in that settings area.

Add heading and separator roles and optional creation selection to `MenuEntry`. Keep the S1 builder for regression checks. The S2 pure builder flattens types beneath Create File and hides empty groups and headings. Insert a separator only between two populated groups. Hide an empty root.

The extension’s `MenuCommand` holds the selection and immutable context and authorization snapshot by integer tag. Submit only fixed mode/type and revision metadata. Preserve cold-launch and result handling.

## 7. Build and verification

Set shared, app and extension versions to 0.2.0 and increment the build. Include new sources and blank documents in the generator and SwiftPM resources. Check six defaults, Office structure, all type combinations, upload boundaries, disguised formats, source deletion, independent replacement/removal, explicit rename, stale revisions, failed commits, migration recovery, concurrent collisions, duplicate requests, preview protection and cleanup.

Run core and isolated AppModel/UI checks, build Debug and Release, verify signatures and resources. Record real Finder, default-app opens and Office repair prompts separately. Unexecuted cases stay pending. The design used Foundation and AppKit documentation checked through Context7. Record implementation changes while retaining the specified user behavior and data protection.
