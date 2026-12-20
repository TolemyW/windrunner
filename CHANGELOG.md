# Changelog

This project follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.3] - 2026-12-20

### Fixed

- An app that cannot get as small as the layout, such as one with a minimum width above half the display, now keeps to the display edge instead of running off it. A window too wide for the right half ends at the right edge
- In Accessibility mode, commands move the window you are using, not a small window that an app keeps above it
- Fully transparent windows, which some apps keep in front of their real windows, are no longer moved
- Drag to snap moves the window you drag, not another window of the same app that moves along with it

## [0.1.2] - 2026-12-19

### Added

- A `.dmg` download: open it and drag WindRunner to Applications. The `.zip` is still there

## [0.1.1] - 2026-12-17

### Changed

- New logo for the app and the menu bar

### Fixed

- The settings window could open behind other windows. It now always opens in front, on the display you are using

## [0.1.0] - 2026-12-17

First preview.

### Added

- Menu bar app with layouts for halves, quarters, thirds, two thirds, center and maximize
- Two control modes: Shortcuts, which needs no Accessibility access, and Accessibility
- Moving windows between displays while keeping their layout
- Repeating Left or Right to continue on the adjacent display
- Drag to snap, with a preview
- Custom commands, configurable shortcuts, margins, ignored apps and restore
- Command line options to run commands from scripts
- Guided setup, and on-screen messages that explain why a command failed
- Settings with a preview of each command; drag it or type percentages to adjust any layout
- A list of open apps that can be ignored with a click
- Check for updates, only when you ask
