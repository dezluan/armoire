# Changelog

All notable changes to Armoire are listed here. Versions follow
[Semantic Versioning](https://semver.org).

## [1.1.0] – Unreleased

### Added
- ARMOIRE_APPS_DIR, ARMOIRE_DATA_DIR and ARMOIRE_CLAUDE_INSTALLED environment variables, to
  run Armoire against example folders (used for the screenshots).
- Inline open and close buttons on every app row, and a green dot on open apps. Closing from
  the row keeps the menu open, so you can close several apps in a row.
- **Not Installed**: lists the artifacts in your claude.ai gallery that have no app yet, with
  a live search field (Return opens the only match) and an Open button that takes you to the
  artifact in the Claude app, where you choose Install as App…. Needs a claude.ai sign-in in
  Armoire's own window; includes Refresh, Open Gallery in Claude and Sign Out of claude.ai.

### Changed
- New README screenshots of the menu, Groups and Not Installed, using example apps.
- The Close section and ⌥-click are replaced by the inline close buttons. Close All is now
  **Close All Apps**.

## [1.0.0] – 2026-11-30

First public release.

### Added
- A menu bar menu that lists every installed Claude artifact app, with its icon.
- Open an app or bring it to the front; number keys 1–9 as shortcuts.
- Checkmarks on open apps, a Close section, Close All, and ⌥-click to close.
- Groups: create, rename, reorder and delete them, and tick apps in or out. An app can be in
  several groups. Each group has Open All and Close All.
- Open at Login.
- A universal build for Apple silicon and Intel, on macOS 13 or later.

[1.1.0]: https://github.com/dezluan/armoire/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/dezluan/armoire/releases/tag/v1.0.0
