<div align="center">
  <img src="docs/images/icon.png" width="128" alt="">
  <h1>WindRunner</h1>
  <p>A small, open-source window manager for macOS that does not have to control your whole Mac.</p>
  <p>
    <a href="https://github.com/TolemyW/windrunner/actions/workflows/ci.yml"><img src="https://github.com/TolemyW/windrunner/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue.svg" alt="Apache 2.0 license"></a>
    <img src="https://img.shields.io/badge/macOS-14%2B-lightgrey.svg" alt="macOS 14 or later">
  </p>
  <p>English · <a href="README.zh-CN.md">简体中文</a></p>
</div>

WindRunner arranges windows with keyboard shortcuts, from the menu bar, or by dragging them to a display edge.

Window managers normally need the Accessibility permission, which also lets an app read and control the windows of other apps. WindRunner makes that optional. You choose how it moves windows:

| | Shortcuts mode (default) | Accessibility mode |
|---|---|---|
| **How it works** | Runs a helper shortcut in Apple's Shortcuts app | Moves windows directly |
| **Permission** | Automation, for *Shortcuts Events* only | Accessibility |
| **Speed** | About half a second, sometimes over a second between displays | No helper process to wait for |
| **Choose it if** | You do not want to grant Accessibility access | You prefer speed |

Both modes have the same features, and you can switch at any time. In either mode, WindRunner never records the screen, never monitors typing and never connects to the network in the background. See [Permissions and privacy](docs/permissions.md).

> [!NOTE]
> WindRunner is a preview. Both modes have been tested on macOS 27.3 with two displays. If something does not work on your macOS version or setup, [please report it](https://github.com/TolemyW/windrunner/issues).

<p align="center"><img src="docs/images/commands.png" width="680" alt="The Commands settings, with a preview of the layout that can be dragged to change it"></p>

## Features

- **Layouts**: halves, quarters, thirds, two thirds, centered and maximized
- **Multiple displays**: move a window to another display and keep its layout; displays are detected as you connect them
- **Repeat to continue**: press Left or Right again to carry the window on to the adjacent display
- **Drag to snap**: drag a window to a display edge or corner, with a preview (off by default)
- **Adjustable layouts**: drag a layout on a picture of your display, or type percentages, and reset it at any time
- **Custom commands**: add layouts of your own and give them shortcuts
- **Restore**: return a window to the size and position it had before
- **Ignored apps**: leave chosen apps alone and pass your shortcuts through to them
- **Margins** around windows, with or without a gap along display edges
- **Command line**: run any command from a script

## Install

Requires macOS 14 or later, on Apple silicon or Intel.

1. Download the newest `WindRunner-….dmg` from [Releases](https://github.com/TolemyW/windrunner/releases), open it and drag WindRunner to Applications. A `.zip` with the same app is there too.
2. Open it. The app is not notarized by Apple, so macOS blocks it the first time. To allow it, open **System Settings › Privacy & Security** and click **Open Anyway**.

The settings window opens on first launch. To update, click **Check for Updates** in the General settings, then replace the app with the new download. Your settings are kept, but macOS may ask for permissions again.

### Build from source

This needs Xcode 16 or later.

```sh
git clone https://github.com/TolemyW/windrunner.git
cd windrunner
make install        # builds the app and copies it to /Applications
open /Applications/WindRunner.app
```

### Set up Shortcuts mode

The General settings guide you through two steps:

1. Click **Add…**. WindRunner creates the helper shortcut and opens it in the Shortcuts app. Click **Add Shortcut** there and keep the name `WindRunner`.
2. Return to WindRunner, which checks for the shortcut; or click **Check**. macOS asks once whether WindRunner may control *Shortcuts Events*. Click **Allow**.

<p align="center"><img src="docs/images/general.png" width="680" alt="The General settings, with the two control modes and the setup steps"></p>

Adding the shortcut needs an internet connection, because macOS only imports shortcuts signed by Apple.

### Set up Accessibility mode

1. In **Settings › General**, choose **Accessibility**.
2. Click **Request…** and follow the macOS prompts. If none appear, click **System Settings** and allow WindRunner there.

On macOS 27.3 and later, access can be limited to selected apps. WindRunner then works with those apps and asks when you use it with another one.

## Default shortcuts

| Shortcut | Command |
|---|---|
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>←</kbd> / <kbd>→</kbd> | Left or right half; repeat to continue on the adjacent display |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>↑</kbd> | Maximize |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>↓</kbd> | Center Part: centered, 83% of the display |
| <kbd>⌃</kbd><kbd>⌘</kbd><kbd>←</kbd> / <kbd>→</kbd> | Previous or next display, keeping the layout |

Change them, adjust the size of a layout, or add shortcuts for the other layouts in **Settings › Commands**.

### Drag to snap

Turn it on in **Settings › General**. Turn off macOS's own edge tiling in **System Settings › Desktop & Dock** so that the two do not compete.

| Drag to | Landscape display | Portrait display |
|---|---|---|
| Top edge | Maximize | Maximize |
| Corners | Quarters | Quarters |
| Left or right edge | Halves | Stacked thirds |
| Bottom edge | Thirds, or two thirds where two thirds meet | Left or right half |

## Command line

```sh
WR=/Applications/WindRunner.app/Contents/MacOS/WindRunner
$WR --list                              # command identifiers
$WR --run left                          # act on the front window
$WR --run maximize --mode accessibility
$WR --status
```

macOS checks the permissions of the app that runs the command, such as Terminal. `restore` only works in the menu bar app, which remembers earlier positions.

## Troubleshooting

<details>
<summary><b>Nothing happens when I press a shortcut</b></summary>

If a command fails, WindRunner shows the reason at the top of the screen; click it to open the settings. If you see no message, check that the app is not under **Ignored Apps**, and that no other window manager is running: two of them can react to the same shortcut.
</details>

<details>
<summary><b>macOS asks for permission again after I rebuild</b></summary>

By default the app is signed ad hoc, so macOS treats each build as a new app. Sign with a fixed identity to keep your permissions:

```sh
SIGN_IDENTITY="Apple Development: Your Name (TEAMID)" make install
```
</details>

<details>
<summary><b>A window is larger than the layout</b></summary>

Some apps have a minimum window size, and some windows cannot be resized. WindRunner moves them as far as the app allows.
</details>

<details>
<summary><b>The menu bar icon is hidden and I need the settings</b></summary>

Open WindRunner again from Finder or Spotlight.
</details>

## Not included

- **Green-button menu.** macOS already shows tiling options there.
- **iCloud sync.** It would need a paid developer account and a network entitlement.

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) to get started and [docs/architecture.md](docs/architecture.md) for how the code is organized. Please report security issues [privately](SECURITY.md).

## License

[Apache License 2.0](LICENSE). WindRunner is an independent project and is not affiliated with Apple or with any other window manager.
