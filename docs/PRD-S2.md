# S2 product requirements for templates and configuration

[简体中文](PRD-S2.zh-CN.md)

Draft 0.2, October 31, 2026. Target v0.2. Create File offers Blank Files and Files from Templates, each with independently selected TXT, Markdown, JSON, DOCX, XLSX and PPTX actions. Each type can have one uploaded template with upload, remove, rename and preview operations.

The maintainer allowed S2 to proceed independently of earlier acceptance items. Their status is preserved. New work must protect existing files and templates and support configuration recovery. This design supersedes the free-form template library. [Overall requirements](PRD.md) · [Phased requirements](PHASED-PRD.md#s2-templates-and-configuration)

## 1. Goals and scope

I want to create a blank document or a copy of my own template directly from Finder and choose the types shown in each group. Without a template, including after removal, I can still create the default document. I can save a new template name or cancel to keep the original. I can inspect a protected copy in my default app. Updates retain my preferences, templates and directory grant.

Target ordinary, authorized folders on the internal disk of the maintainer’s Mac with Apple silicon. Record the actual patch level. Exclude cloud and synced folders, external disks, SMB, Recents, search results, Trash and protected system folders.

The fixed six types yield at most twelve actions. This stage excludes custom types, multiple templates per type, duplication, a document editor, drag ordering, an eight-item cap, other terminals and editors, scripts, macros, a marketplace, cloud sync, variables, date substitutions, project scaffolding and Pages, Numbers or Keynote packages. Additional path formats are optional.

## 2. Requirements

| ID | Priority | Required behavior |
|---|---|---|
| S2-01 | Must | Six independent checkboxes per group. Template management preserves their values. |
| S2-02 | Must | Valid default content and names. A bound template supplies its own contents and name. |
| S2-03 | Must | One internal copy per type. Upload, replace, remove and rename. Save applies a rename and Cancel discards it. |
| S2-04 | Must | Open an independent protected copy in the current default app. Preserve the library template. |
| S2-05 | Must | List the two groups inside Create File with headings and a separator, at most three levels deep. |
| S2-06 | Must | A missing or corrupt bound resource reports an error with reupload and removal available. |
| S2-07 | Must | Migrate existing preferences. Publish configuration and resources consistently and retain the last complete state on failure. |
| S2-08 | Should | Add filenames, file URLs and multiple selection with defined ordering and newline handling. |

## 3. Settings and type selection

Rename New File to Create File. The S2 sidebar starts with Status & Permissions, then a divider, Create File, Open Terminal and Copy Path. The Create File page has a master switch above the blank and template groups. Both list the same six types in fixed order. A type can appear in either or both.

Each template row shows its type, selection, status, saved name and four controls. Distinguish no upload, uploaded, missing resource and validation failure. For an unbound type, explain that default contents will be used and disable Remove, Rename and View. For a bound type show its full name. Keep the record and explain how to reupload or remove it if validation fails.

Switches save immediately and affect only visibility. Turning off the master retains selections and allows template management. A failed save restores the previous published settings and displays an error.

## 4. Default contents and names

| Type | Blank contents | Default name |
|---|---|---|
| TXT | Zero bytes | `未命名.txt` |
| Markdown | UTF-8 `# 标题\n` without BOM | `未命名.md` |
| JSON | UTF-8 `{}\n` without BOM | `未命名.json` |
| DOCX | Valid blank Word document | `未命名.docx` |
| XLSX | Valid blank Excel workbook | `未命名.xlsx` |
| PPTX | Valid blank PowerPoint presentation | `未命名.pptx` |

Blank actions always use these defaults. An unbound template action uses the same contents. A bound action copies the internal bytes without substitution, transcoding or extra contents. The last successful upload supplies the name until a rename is saved. Uploading `周报.docx` produces `周报.docx`, and saving the stem `项目周报` produces `项目周报.docx`.

Both groups check the actual destination and use `未命名 2.md` or `项目周报 2.docx` on collision. Concurrent actions must preserve files, folders and links. Each click makes one independent file. Redelivering the same request ID makes no second copy.

Stems must be nonempty and cannot be `.`, `..` or contain `/`, NUL, carriage returns or newlines. Display the fixed extension separately. Reject overly long names without truncating them. Confirm hidden names and explain Finder’s default behavior. Record Office resource provenance and license. Check that the documents open, edit and save without repair prompts.

## 5. Template management

### Upload and replace

Select one readable regular file matching the row. Cancel leaves the row unchanged. The limit is 20 MiB (20,971,520 bytes). Text must decode as UTF-8 and may be empty. Office structure must match the extension. Reject macros, password protection, empty or truncated Office files and disguised formats.

Copy and validate the entire resource before publishing the binding, uploaded name and revision together. Cancellation, size, validation or write failures preserve the original name, contents and selections. Creation and preview use the internal copy even if the source moves, changes or is deleted. Reupload to update contents. Upload and replacement never enable a type automatically.

### Remove

Clear only the binding and custom name. Keep its checkbox, source, existing outputs and other templates. Future template actions use default contents and `未命名.ext`. If removal fails, retain the binding and resource. Keep resources needed by in-progress creation, previews or recovery backups. Open previews remain independent.

### Rename

Prefill the saved stem and show a fixed extension. Validate and commit only on Save. Cancel keeps the old name. A failed save shows an error and lets the user continue editing. Leaving an unsaved edit should allow continuing or discarding without committing. Renaming affects settings and future outputs only. A later successful upload adopts the new source filename.

### View

Use the current system association for that format. Validate the stored template and copy its saved name and exact contents to an independent location. Check write protection before opening it. Normal in-place saves must fail, although the default app may allow editing and Save As. A uniform read-only indicator across apps is unnecessary. Viewing, closing or saving elsewhere cannot update the library. Reupload to update it. Replacing, removing or renaming during preview cannot change the open copy. Report association, validation, protection, creation or open failures without switching apps or exposing the original or a writable copy. Keep previews after dispatch. On startup, remove only previews older than seven days by creation time and retry failed cleanup later. [Apple default-app opening API](https://developer.apple.com/documentation/appkit/nsworkspace/open(_:configuration:completionhandler:))

## 6. Finder menu and execution

Under Right Click More → Create File, each populated group has a non-clickable heading and its selected types, in fixed order from Text Document .txt to PowerPoint Presentation .pptx. Show one separator only between populated groups. Type labels identify actions. Template names appear in settings and output filenames. Do not add management commands or another submenu level. Hide Create File if the master is off or both groups are empty. Hide the product root if there are no actions. The S2 menu also includes Open Terminal Here and Copy Full Path.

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

Empty space targets the current folder, ordinary files and packages their enclosing folder, and ordinary folders themselves. Multiple selection offers no creation action. Capture context, mode, type and template revision when opening the menu. Revalidate authorization, destination and current selection before execution. Uploading, replacing, removing or renaming a template invalidates its old menu item. Ask the user to reopen the menu. Disabling an item prevents execution. Changes to another type do not invalidate the request.

After writing, ask Finder to select the new file. If reveal or receipt persistence fails, report what actually happened and offer reveal or open-folder recovery without creating a second file.

## 7. Failures, configuration and migration

An unbound slot uses defaults. A bound slot with a missing or damaged resource reports an error for creation and preview, retaining the binding and selection until the user reuploads or removes it. Blank creation, other types, path and terminal actions remain available.

Store both selection sets and one binding, name and revision per type. The app is the sole writer. Extensions read complete versioned snapshots and keep expensive I/O and document validation outside menu construction. Store and verify resources before publishing references. Readers see the previous or new complete state, including after interruption. Preview creation and cleanup leave template settings, authorization, terminal and path preferences alone.

Before migration, retain old configuration and required recovery resources. Map the old master and TXT, Markdown and JSON switches to blank creation. New Office blank switches and all template switches start off with empty bindings. Preserve Terminal, Copy Full Path, the directory grant and private bookmark. Repeat launch must not overwrite saved S2 settings. Publish a complete snapshot only after successful migration. On failure, offer recovery.

Prefer the previous verified configuration on corruption or incompatibility. If there is no usable backup, preserve the original and offer explicit restoration. Upgrade app and extension together. Full package rollback belongs to S4. Restore Default Menu Settings resets switches, restoring the three original blank types, terminal and path defaults. It retains uploaded templates, saved names, internal resources, grants and files.

## 8. Additional path formats

S2-08 is optional and may be deferred independently. The proposed Copy Path page retains the existing full-path switch and starts new formats disabled. With full path alone, retain a direct action. With other outputs enabled, group the formats one level deeper. Hide the group when all are off.

| Format | One item | Multiple items |
|---|---|---|
| Full path | Absolute POSIX path, no quotes, escaping or trailing newline | One per line, no trailing newline |
| Filename | Last component including extension, current folder name on empty space, `/` for root | One name per line |
| File URL | Fully encoded `file://` URL | One encoded URL per line |

Preserve captured array order without sorting or deduplication. Support at most 1,024 items. Any invalid, unauthorized or unsupported target fails the whole operation, preserving the clipboard. With CR or LF in a name, disable ambiguous multi-path and filename text, and offer encoded file URLs. A single path remains literal.

## 9. Acceptance criteria

Record automated checks separately from actual Finder and default-app interactions. Earlier stages are outside this checklist. S2-A9 follows optional S2-08. All other cases are mandatory.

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

With all twelve choices selected and six templates uploaded, record at least 200 warm menu callbacks (p95 below 50 ms) and 200 warm text creations (click to disk p95 below 500 ms, fixed recorded size, first authorization excluded). New menus must use committed settings within two seconds with zero partial reads. Record Office creation and preview times, including near-limit files, checking complete contents without blocking menu construction. Measure on the actual Mac and record cold starts separately. Five hundred operations, eight-hour endurance and consecutive working days belong to later stages.

## 10. Implementation order and delivery

1. Supply six valid default resources and migrate old settings into the two groups.
2. Connect the independent settings and flat menu to creation in both modes.
3. Implement per-type upload, replacement, removal and explicit rename.
4. Open protected copies with the default app, report failures and clean up old previews.
5. Exercise corrupt resources, atomic commits, migration recovery and mandatory local acceptance.
6. Deliver additional path formats separately if time permits, or mark them deferred.

The original estimate was roughly two net weeks. Recalibrate after the technical breakdown, Office resources and preview design. Exclude earlier-stage acceptance work. Deliver v0.2, both groups of settings, sourced Office resources, the four management operations, migration and recovery evidence, S2 results and user instructions. Full S2 requires S2-01 through S2-07 and their mandatory cases. If a format cannot be validated and viewed, explicitly narrow delivery for that format.
