# Architecture

WindRunner is a Swift package without third-party dependencies.

```
Sources/
  WindRunnerCore/   Pure logic: geometry, commands, settings. Needs no permission; unit tested.
  WindRunner/       The menu bar app: windows, shortcuts, menus, settings, permissions.
Tests/
  WindRunnerCoreTests/
Resources/          Info.plist, and the logo as SVG
scripts/            Packaging and icon generation
```

## From key press to moved window

1. `HotkeyCenter`, `StatusMenu` or `DragSnapper` triggers a `WindowCommand`.
2. `AppModel` picks the window: in Accessibility mode the one with keyboard focus, otherwise the frontmost app's topmost window from `WindowInspector`. It then checks the ignore list.
3. `LayoutEngine` computes the target frame from the window, the connected displays and the settings.
4. The `WindowBackend` for the current mode applies the frame.
5. `RestoreHistory` remembers the original frame.

Steps 1 to 3 and 5 are the same in both modes. A backend has a single job, `apply(_:to:)`.

## Backends

**`AccessibilityBackend`** finds the window by its frame and sets its size, position, then size again. The first resize makes room for the move; the second corrects a size limited by the previous display. The option keys for per-app access on macOS 27.3 are looked up at run time with `dlsym`, so the project builds with older SDKs.

**`ShortcutsBackend`** sends the frame as JSON to the helper shortcut defined in `HelperShortcut`. Two details matter:

- It uses *Shortcuts Events* rather than the `shortcuts run` command. The command runs as a child process, so macOS attributes any permission request it makes to WindRunner.
- Moving between displays can leave the old size behind, and resizing can fail just after a move. The backend checks the result and runs the shortcut up to three times.

## Coordinates

All frames are global with the origin at the top left of the primary display, as the window server and the Accessibility API use. AppKit's origin is at the bottom left; `Displays` converts at the boundary. Layouts are stored as fractions of a display (`UnitRect`), so they do not depend on resolution.

Edges within 40 points of the display edge count as touching it. On displays that hide the menu bar, macOS can report the full height as usable but still keep windows below the menu bar.

## Settings

`Settings` is stored as JSON in user defaults. Every key is optional when reading, and `normalize()` refreshes the built-in commands while keeping the user's layouts and shortcuts, so older settings keep loading. Give new properties a default value and decode them with `decodeIfPresent`.
