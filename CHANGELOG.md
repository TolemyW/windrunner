# Changelog

This project follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.1] - 2026-12-17

### Changed

- New logo for the app and the menu bar

### Fixed

- The settings window could open behind other windows. It now always opens in front, on the display you are using

## [0.1.0] - 2026-12-17

First preview. Accessibility mode, drag to snap, recording shortcuts and opening at login have had little or no testing on real setups; [reports are welcome](https://github.com/TolemyW/windrunner/issues).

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
