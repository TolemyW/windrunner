# Permissions and privacy

WindRunner asks only for the permission its current mode needs.

## What each mode can do

**Shortcuts mode** needs *Automation* access to *Shortcuts Events*, Apple's interface for running shortcuts in the background. This lets WindRunner run any shortcut in your library, although it only ever runs the helper shortcut. The windows are moved by Apple's own shortcut runner, so WindRunner itself gets no access to other apps.

**Accessibility mode** needs *Accessibility* access. macOS has no narrower permission for moving windows: the same permission also lets an app read window contents and control other apps. WindRunner uses it only to find a window and to read and set its position, size and full-screen state. The code is in [`AccessibilityBackend.swift`](../Sources/WindRunner/AccessibilityBackend.swift).

On macOS 27.3 and later, Accessibility access can be granted for selected apps or for all apps. The choice, and how often macOS asks again, is up to the system.

## What WindRunner does not need

| Permission | If macOS asks |
|---|---|
| Screen & System Audio Recording | Deny. WindRunner reads window positions, which needs no permission, and never window titles or contents. |
| Input Monitoring | Deny. Shortcuts are registered with macOS, which reports only those combinations. |
| Full Disk Access | Deny. WindRunner does not read your files. |

## Keyboard and mouse

- Global shortcuts use `RegisterEventHotKey`. WindRunner does not see other typing.
- While you record a shortcut in the settings, WindRunner reads keys typed into its own window.
- Drag to snap, when turned on, watches mouse presses and drags to notice which window is being moved.

## Network and data

WindRunner has no analytics and never connects to the network in the background. These things, which you start by hand, do use the network:

- **Checking for updates.** When you click **Check for Updates**, WindRunner asks GitHub for the list of releases. GitHub sees your IP address and the app and macOS version, as with any download.
- **Add…** runs Apple's `shortcuts sign` tool, which signs the helper shortcut through an Apple service. The file contains four window actions and no information about you.
- **Help** opens the project page in your browser.

Settings are stored on your Mac, in the `io.github.tolemyw.windrunner` preferences. To delete them:

```sh
defaults delete io.github.tolemyw.windrunner
```
