# Menu bar, Dock and icon specification

[简体中文](TECH-SPEC-MENUBAR.zh-CN.md)

Version 0.2, October 31, 2026. Based on S0 for macOS 15.7.x, Apple Silicon and Xcode 16.4. This revision includes the authorized local replacement and acceptance checks on the real app. [S0 validation record](S0-VALIDATION.md)

## 1. Visible behavior

Retain the original app icon design, normalize margins, corners and sizes, add a persistent mouse icon to the menu bar and keep serving Finder requests with the window closed.

| Action | Main window | Running Dock icon | Menu bar |
|---|---|---|---|
| Normal launch | Visible | Visible | Visible |
| Close button or Command-W | Closed | Hidden | Present |
| Minimize | Minimized | Present | Present |
| Open from menu bar or double-click app again | Show or restore | Visible | Present |
| Successful background Finder launch | Stays closed | Hidden without a window | Present |
| Failure requiring recovery | Visible | Visible | Visible |
| Quit from menu or active-app Command-Q | Closed | Running indicator removed | Removed |

No login item, helper, Launch Agent or stored preference. Preserve Finder menus, authorization, protocol, deduplication and interruption recovery. A user-pinned Dock shortcut stays pinned. macOS controls menu bar space and auto-hide.

## 2. Icon resources

### App icon

Retain the blue background, monitor, pointer and white context menu in their relative positions. The revised master is a 1024 × 1024 RGBA PNG. Center the blue plate at about 82% of the canvas with approximately 96 px margins and a 184 px corner radius. These are project visual targets. Apply a slight inner highlight and soft shadow, checking for heavy outlines, opaque corners, fringes and clipped shadows. Compare visual weight with nearby Dock icons.

Preserve `Artwork/AppIcon.png`. Use `Artwork/AppIcon-macOS.png` as the revised master. The image-generation prompt and normalization notes are in `Artwork/AppIcon-macOS.prompt.txt`. `scripts/generate_app_icon.py` uses system sips to scale directly from the master for 16, 32, 128, 256 and 512 pt at 1× and 2×. Keep the existing ten slots and names. Normal builds use checked-in assets. Verify clarity, alpha, references and reproducibility.

### Menu bar icon

Draw an independent mouse outline on an 18 × 18 pt canvas, approximately 11 × 16 pt body, 1.4 pt stroke, button divider, short wheel and rounded ends. `makeMenuBarMouseImage()` draws with AppKit `NSBezierPath` and `NSImage(size:flipped:drawingHandler:)`, using local drawing objects at the backing scale. Set `isTemplate = true` for system appearance and selection. Use `NSStatusItem.squareLength` without text or a colored background. Tooltip and accessibility name are Right Click More.

## 3. Menu bar and lifecycle

The `@MainActor AppDelegate` conforms to `NSWindowDelegate` and owns one main window and one strongly retained status item. Creating it is idempotent. `behavior = []` keeps it from being dragged out. Losing focus, closing a window or finishing a request must not release it. Its native menu has Open Main Window, a separator and Quit Right Click More with Command-Q. Give both actions explicit targets. Clicking the icon opens only the menu. [Apple status item API](https://developer.apple.com/documentation/appkit/nsstatusbar/statusitem(withlength:))

### Startup

1. Set `LSUIElement = true` to start in accessory mode without a transient Dock icon on a background cold launch.
2. In `applicationDidFinishLaunching` bind `model.showWindow`, create the status item and inspect `NSApplication.launchIsDefaultUserInfoKey`.
3. When true, queue window presentation on the next main-queue turn. Otherwise stay in the background. Remove the 0.35-second delay.
4. Before presenting, verify that no URL has arrived, no window has been shown and termination has not begun. An immediate user close must stick.
5. The URL callback marks that an action arrived and calls `AppModel.handle(_:)`. Recovery uses the existing `showWindow` callback. [Apple launch notification keys](https://developer.apple.com/documentation/appkit/nsapplicationdidfinishlaunching-user-info-keys)

### Window, Dock and quit

`showStatus()` is the single presentation path. Stop during termination, mark the window as presented, switch to regular, create it if needed with a delegate and `isReleasedWhenClosed = false`, refresh, unminimize, show and activate. `applicationShouldHandleReopen` calls this path and returns false to indicate the app handled it. [Apple reopen callback](https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldhandlereopen(_:hasvisiblewindows:))

`windowWillClose` filters the main window and queues a switch to accessory. At execution check that it is still the same window, invisible, not minimized and the app is not quitting. Ignore stale callbacks after rapid reopen. Only a close notification triggers hiding. Occlusion, focus loss and visibility alone cannot identify a close. Minimizing retains regular policy.

Return false from `applicationShouldTerminateAfterLastWindowClosed`. Closing leaves the window, queue, listeners and grant management available. `applicationShouldTerminate` marks termination and returns `terminateNow`. Quit calls `NSApp.terminate`. No extra queue wait or restart. Check activation-policy return values, log failures under Lifecycle and preserve UI and menu access.

## 4. Integration

No new public API, shared model or persistent settings. Retain `AppModel.showWindow: (() -> Void)?` and the extension’s `options.activates = false`. Window, menu and activation changes run on the main actor. Include the mouse drawing source in the app through the project generator and keep the generated project reproducible. Checked-in resources need no image-generation tools, Python or third-party libraries at runtime.

Document icon provenance, menu actions and window-close behavior. Append evidence without replacing historical results. Put build and test output in ignored `build/`.

## 5. Verification and delivery

Run Swift and native Xcode tests, signed Debug and Release builds. Verify the embedded extension, AppIcon, `LSUIElement = true`, dimensions and alpha for ten assets and identical output on regeneration.

| ID | Acceptance check |
|---|---|
| UI-01 | Normal cold launch shows window, Dock and menu bar. |
| UI-02 | Close button and Command-W close the window and hide the running Dock icon. Process and menu bar remain. |
| UI-03 | Menu bar restores the original window and Dock with no duplicate. |
| UI-04 | Minimize keeps the Dock icon. Opening from menu restores the window. |
| UI-05 | Double-click again restores the same process and window. |
| UI-06 | Twenty close/reopen cycles produce no duplicate item, window or unexpected activation. |
| UI-07 | Run three Finder actions in the background and after quitting. Verify outcomes and menu bar without opening the main window on success. |
| UI-08 | Existing failure recovery restores the window and Dock and displays the error. |
| UI-09 | Menu Quit and Command-Q terminate the process and remove the status item. |
| UI-10 | Mouse icon remains legible in light/dark, Retina and selected states. |
| UI-11 | Margins, corners and edges agree in Dock, Finder and About. |
| UI-12 | Immediate close on launch and rapid reopen cause no delayed window or wrongly hidden Dock icon. |

For UI-07 verify `pwd` in a new terminal session. Core tests and an isolated AppKit harness have limited scope. Deliver code, master artwork, ten assets, instructions, specification and validation record. On October 31 the user authorized replacing the local installation with 0.1.0 build 3 for both binaries, without a DMG or release.

The installer accepts `--derived-data-path`, default `build/DerivedData`, resolving relative paths against the repository root. Verify source version, build, background flag, icon and signatures against both targets before replacement. Back up the old installation, atomically exchange on the same volume, compare every staged and installed hash and atomically restore on failure.

Use the signed installation for regression checks. Record process path, uniqueness, Foreground/UIElement transitions and window count. Avoid unbundled GUI probes. Save Dock preferences before a single Dock restart to remove temporary exec entries, preserving pinned order and targets. Direct user confirmation may document visual results when automation cannot read them. Distinguish it from tool evidence.

October 31 addendum: the bundled S1 verifier also left 17 stale Dock icons after rapid activation changes. Keep the verifier in accessory mode and remove the millisecond loop. Check actual Dock entries when testing the production app. Process, window and policy values alone cannot establish Dock behavior. [S1 validation](S1-VALIDATION.md)
