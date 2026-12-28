# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

```bash
# Regenerate Xcode project from project.yml (required after changing project.yml)
xcodegen generate --spec project.yml

# Build Debug
xcodebuild -project Moler.xcodeproj -scheme Moler -configuration Debug build

# Clean build
xcodebuild -project Moler.xcodeproj -scheme Moler -configuration Debug clean build

# Run the built app
open ~/Library/Developer/Xcode/DerivedData/Moler-*/Build/Products/Debug/Moler.app

# Run tests (261 unit tests; run after changing parsers, models, or process plumbing)
xcodebuild -project Moler.xcodeproj -scheme MolerTests -configuration Debug test
```

## Release

See `moler-release` skill (`.claude/skills/moler-release/SKILL.md`) for the full release checklist — build, tag, zip, and upload to GitHub.

CI (`.github/workflows/ci.yml`) builds a **universal** Release (arm64 + x86_64), ad-hoc signs the app, and ships three formats: `.pkg` (installs to `/Applications`; `packaging/pkg-scripts/postinstall` clears quarantine), `.dmg`, and `.zip`. Every release must include the stable asset names **`Moler.pkg`** — `docs/index.html` links directly to `https://github.com/niyongsheng/moler/releases/latest/download/Moler.pkg` for the always-latest download button — and **`Moler.zip`**, the fallback used by the in-app updater.

> **Note**: No Developer ID — the app is ad-hoc signed only, and the `.pkg` itself is unsigned. Gatekeeper still asks users to confirm/allow the download on first install.

## Architecture

Moler is a **macOS SwiftUI app** that wraps the `mo` CLI (from [tw93/Mole](https://github.com/tw93/Mole), install via `brew install mole`) in a NASA-Punk themed GUI for disk cleanup. Built with XcodeGen; the Xcode project is generated, not committed. Current version: **v0.3.0**. Version displayed in the sidebar and Settings is read dynamically from `Info.plist` via `UpdateChecker.currentVersion`.

For NASA-Punk design tokens (colors, fonts, spacing, layout) see [`docs/design-token.html`](docs/design-token.html).

### Mole CLI Compatibility Notes

- Since Mole **V1.62.0**, `mo uninstall <name>` requires a real terminal for its confirmation prompt. `MolePTYProcess` gives the child a PTY on stdin only (no controlling terminal) and answers the `Enter confirm` prompt; keep this path for uninstall commands.
- Long-running commands (`clean`, `purge`, `optimize`) run through `MoleCLI.stream` / `MoleStreamingProcess`, which owns the pipes, optional timeout kill, drain-on-exit, and exit delivery; `LineBuffer` handles chunk → line splitting and the raw output parsers read. `SystemMonitor` keeps its own long-lived `mo status --watch` process, and uninstall keeps the PTY path.
- Parse `mo clean` totals from its summary line (`CleanSummaryParser`). Mole **1.67+** prints `Removed: 6.74GB · 768 items` for real runs and `Potential space: 6.74GB · 768 items` for dry runs; older releases used `Tracked cleanup: … | Items cleaned: …`. The parser accepts both. Summing every size token in the log over-counts badly.
- Since Mole **1.74**, a clean summary can also read `Removed: Partially measured · N items` when every size check timed out, and a lower-bound total is suffixed with `+` (`6.74GB+`). `CleanSummaryParser.Summary.isPartial` carries that state; `CleanResultView` shows a lower-bound note instead of a false `0 B`.
- The Clean review is built from `mo clean --dry-run`, not a directory scan (`CleanDryRunParser`). Mole **1.74** added the trailing `Skipped in this preview · …` line and `Detailed file list: …`; the preview also marks review-only rows with `⊙` and skipped/protected rows with `◎`. Real runs stream `Cleaning <section> N/M · <item>` progress. `mo clean` has no path arguments, so the UI must not imply per-path selection affects execution.
- Since Mole **1.67**, `mo optimize` dry-run task rows use `○`; real runs use `✓` (older releases used `→` for in-progress). `OptimizeOutputParser` accepts all three, plus the `⊙` diagnosis note marker.
- Since Mole **1.73/1.74**, `mo optimize` keeps running when one task fails and prints advisory rows in the category body with `◎` ("Close these apps before database optimization", "skipped (admin access required)", disk warnings). The parser turns these into `OptimizeTask.isWarning` rows; dropping them hides the only explanation for unfinished work. The footer also prints `N unchanged | M skipped | K unavailable`, parsed into `OptimizeOutcomeCounts`.
- `mo uninstall --dry-run <name>` still prints its preview without a TTY (it exits after printing the plan), so previews use a normal pipe.
- Since Mole **1.68/1.71**, `mo uninstall` can exit 0 while silently skipping an app (vendor uninstaller required, protected container). `SoftwareViewModel` also checks the bundle is gone and surfaces the warning text as the failure reason.
- `MoleCLI.minimumVersion` is **1.62.0**; Settings shows the installed `mo` version and warns below that.
- Purge delegates to `mo purge --dry-run` + `mo purge --yes` (`PurgePlanParser`, `PurgeViewModel`) — the app must not delete artifacts itself. Mole **1.70–1.74** handle in-use protection, recent/cloud-synced skips, project discovery, and `*.build` compiler-output handling. The review is built from `--dry-run`; real runs print per-item `✓` lines only on a TTY, so the result screen parses the summary (`Estimated space freed: … | Items: …`). `--yes` skips cloud-synced artifacts in unattended mode — the review marks them via `PurgeEntry.isCloud`.
- Purge scan scope is Mole's shared `~/.config/mole/purge_paths` (`PurgePathConfig`). An empty/missing file means defaults (and Mole may auto-discover project roots on first run and rewrite it); never write an empty file, because that falls back to defaults rather than scanning nothing.
- `SystemMonitor` streams one long-lived `mo status --watch --interval 2s` process (10 s while the app is in the background) instead of re-spawning `mo status --json`. The **first** watch snapshot is a warm-up with empty hardware/pressure fields and `top_processes: null` — `SystemStats.isComplete` filters it out. The stream is stopped when the Overview is hidden and on app termination (`SystemMonitor.stopShared()`), so no `status-go` child outlives Moler.
- `mo status --json`/`--watch` gained `bluetooth`, `top_processes`, `trash_size`, `proxy`, and per-disk `purgeable`/`smart_status`/`external`/`fstype` fields by **1.74**; the Overview surfaces top processes, a proxy indicator, purgeable space, and SMART status.
- The Overview's RECENT ACTIVITY card reads `mo history --json --limit 20` (`MoleHistoryLoader`). It filters `*-dry-run` sessions and empty `0B` probes, so only real clean/purge/optimize/uninstall runs from both Moler and the CLI appear.

### Analytics

- **`Sources/Analytics.swift`**: Thin wrapper around the Aptabase Swift SDK (SPM dependency declared in `project.yml`). `AppDelegate` calls `Analytics.configure()` on launch; view models track feature-completion events. Event props must stay non-identifying — counts and byte sizes only, never paths or app names.

### Auto Update

- **`UpdateChecker.swift`**: GitHub Releases API + numeric version comparison. Picks the `Moler-<version>.zip` release asset (stable `Moler.zip` as fallback).
- **`UpdateManager.swift`**: `ObservableObject` state machine (`checking` → `available` → `downloading` → `installing`). Auto-checks at launch at most once a day (`moler.autoUpdateCheck`, `moler.lastUpdateCheck`); automatic checks are silent on failure, and installs always require an explicit click.
- **`UpdateInstaller.swift`**: downloads the zip, verifies bundle id/version/ad-hoc signature, then spawns a detached shell script that waits for the app to exit, swaps the bundle (admin prompt via `osascript` when the copy in `/Applications` is root-owned), clears quarantine and relaunches. In-app install is only offered when Moler runs from `/Applications` or `~/Applications`; other copies (DerivedData, DMG, App Translocation) fall back to the release page.

### Entry Point & Window Lifecycle

- **`App.swift`**: `@main enum MolerMain` — creates `NSApplication`, sets `AppDelegate`, starts run loop. Checks for `--mcp` flag (MCP server mode, not implemented).
- **`AppDelegate.swift`**: Manages single-window lifecycle. Window is 900×640, transparent titlebar, rounded corners, background from `Brand.bgNavy`. Shows in Dock when window is open, hides to menu bar accessory when window closes (`LSUIElement`).

### Theming

- **`Theme.swift`**: `ThemeManager` singleton owns `AppThemeMode` (`.dark` / `.light` / `.system`, persisted as `moler.theme`, default `.dark`). `apply()` sets `NSApp.appearance` (darkAqua / aqua / nil) and posts `.molerThemeChanged`; a DistributedNotificationCenter observer follows system flips in `.system` mode. Settings → General → Appearance exposes the picker (localized).
- **`Brand.swift`**: every color token is a dynamic `NSColor` resolving against the effective appearance — `BrandPalette.darkPalette` (original NASA-Punk values) vs `lightPalette` (warm paper, WCAG AA ≥ 4.5:1 for all text/accent on every light surface). Views must use `Brand.*` tokens, never hardcoded hex, or they will not re-theme.
- **SceneKit scenes** (`SolarSystemScene`, `JupiterScene`): additive-blended suns/haze vanish on light backgrounds, so they observe `.molerThemeChanged` and switch those materials to `.alpha` in light mode. `TopoBackground` takes an explicit `isDark` so its Canvas redraws on theme flips.
- `Tests/ThemeTests.swift` covers mode persistence, appearance application, per-appearance token resolution, and light-palette contrast ratios.

## Key Constraints

- **macOS 14.0+** deployment target
- **Swift 5.9**
- **No code signing** (development builds only — `CODE_SIGNING_ALLOWED: NO`)
- **No hardened runtime** (`ENABLE_HARDENED_RUNTIME: NO`)
- App sandbox disabled, network client+server allowed
- SceneKit.framework linked for Jupiter 3D scene
- The `mo` CLI must be installed separately (`brew install mole`). App checks availability and shows error with install instructions if missing.
- Unit tests live in `Tests/` and cover the parsers, models, formatters, and updater logic.

