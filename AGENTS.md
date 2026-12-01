# Agent Notes — Apsara Agentic Desktop

## Architecture & Boundaries
- **Flutter MVVM Desktop Client:** All agent execution, tool governance, checkpoints, and provider routing belong in [`Apsara-Agentic-Cli`](https://github.com/RithyBondeth/Apsara-Agentic-Cli). Keep this repository strictly focused on presentation, local preferences, embedded `WKWebView` previewing, and JSON-RPC 2.0 stdio transport.
- **Wire Contract:** `docs/ENGINE_PROTOCOL.md` defines the bidirectional JSON-RPC 2.0 protocol between Desktop and `apsara serve --stdio`. Keep `docs/ENGINE_PROTOCOL.md`, `EngineRepository`, and `MockEngineTransport` synchronized whenever methods or event payloads change.
- **Layering:** `data/services` → `data/repositories` → `ui/features/*/view_models` (`ChangeNotifier` via `provider`) → `ui/features/*/views`. Views must not invoke low-level transports directly.

## UI & Motion Conventions
- Typography uses bundled OpenType variable fonts (`ClaudeSerif`, `ClaudeSans`, `ClaudeMono`, `NotoSansKhmer`) via `AppTheme.serifStyle`, `AppTheme.sansStyle`, and `AppTheme.monoStyle` (`wght` + `opsz` axes).
- Code and diff rendering goes through `SyntaxCodeBlock` + `SyntaxHighlighter` so user-selected `CodeThemeId` palettes, font sizes, line numbers, and word wrap apply consistently across Chat, Artifacts, Approvals, and Settings.
- Guard native `WKWebView` instantiation behind `BrowserViewModel.nativeEnabled` so widget tests under `flutter test` run deterministically without platform-view channel errors.

## Required Checks Before Committing
```bash
flutter analyze   # Must report 0 issues
flutter test      # All unit and widget tests must pass
```
