# Apsara Agentic Desktop

The desktop workstation for **Apsara Agentic** — a local, bring-your-own-key coding agent.

Apsara Desktop provides a warm, editorial multi-pane interface on top of the local Apsara engine, combining conversational coding (`Chat`, `Plan`, `Agent`), **Extended Thinking**, a **Split-Pane Artifacts & Diff Inspector**, a native **Built-in Browser (`WKWebView`)**, **MCP Plugins & Agent Skills**, **Scheduled Automations**, and **Remote Phone Companion** pairing — using your own model provider keys, with no Apsara cloud relay in the middle.

> **Alpha (`0.1.0`).** Runs today against an interactive in-process showcase engine (`mock` mode) and speaks newline-delimited **JSON-RPC 2.0 over stdio** (`process` mode) to [`Apsara-Agentic-Cli`](https://github.com/RithyBondeth/Apsara-Agentic-Cli).

## Ecosystem

| Repository | Role |
| --- | --- |
| [`Apsara-Agentic-Cli`](https://github.com/RithyBondeth/Apsara-Agentic-Cli) | Python agent runtime, workspace tools, turn checkpoints, verification, and MCP client |
| **`Apsara-Agentic-Desktop`** | Native desktop app (macOS, Windows, Linux) built with Flutter and Dart |
| [`Apsara-Agentic-Web`](https://github.com/RithyBondeth/Apsara-Agentic-Web) | Public website and English / Khmer (`ភាសាខ្មែរ`) documentation ([agentic.apsara.social](https://agentic.apsara.social)) |

## Architecture

```mermaid
flowchart LR
  UI["Apsara Desktop (Flutter)"] <-->|"JSON-RPC 2.0 / stdio"| SRV["apsara serve --stdio"]
  UI -->|"Embedded WKWebView"| WEB["Built-in Browser & JS Console Bridge"]
  SRV --> ENG["Apsara CLI Engine (Tools, MCP, Checkpoints)"]
  ENG --> LLM["LiteLLM Router (Your Provider Key / Ollama)"]
```

The desktop app contains **no LLM orchestration logic** of its own: it renders conversation state, diffs, artifacts, and approvals, while delegating workspace execution and recovery to the CLI runtime. See [`docs/ENGINE_PROTOCOL.md`](docs/ENGINE_PROTOCOL.md) for the bidirectional wire specification.

## Highlights

- **Editorial Variable Typography:** Bundled OpenType variable fonts (`Source Serif 4`, `Inter`, `JetBrains Mono`, and `Noto Sans Khmer`) with continuous `wght` and optical-size `opsz` axes.
- **3-Zone Spatial Shell & Native macOS Chrome:** Collapsible sidebar (`268px` ↔ `52px` icon rail), central `Chat | Plan | Agent` stage, drag-resizable right split-pane (`0.30` – `0.66`), native macOS `PlatformMenuBar`, and custom terracotta starburst `AppIcon`.
- **`@file` Fuzzy Picker & Finder Drag-and-Drop:** Type `@` in the composer to fuzzy-search workspace files (`↑`/`↓`, `Enter`/`Tab`) or drag files and screenshots straight from macOS Finder (`NSDraggingDestination`) onto the window.
- **Workspace Git Diff & Turn Checkpoints (`⌘⇧D`):** Inspect working-tree `git status` / `git diff` file changes alongside reversible per-turn agent checkpoints (`Undo turn` / `Restore turn`) in the split-pane.
- **Split-Pane Artifacts & 6 Code Syntax Themes:** Inspect multi-file code, Markdown previews, and unified diffs with live syntax highlighting across *Claude Editorial*, *Catppuccin Mocha*, *Tokyo Night*, *GitHub Clean*, *Rosé Pine*, and *One Dark Pro*.
- **Built-in Browser (`WKWebView`):** Preview `http://localhost:3000` dev servers, render live HTML/SVG artifacts, switch Desktop / Tablet / Mobile viewports, capture `console.error` events via an injected JS bridge, and send page context directly to Chat.
- **Plugins, Skills & Custom MCP:** Discover and toggle MCP integrations, `/slash` skills, and custom local `stdio` MCP servers.
- **Remote Phone Companion:** Pair iOS/Android devices via a rotating QR matrix and X25519 session code to review diffs and approve gated tool calls away from your desk.
- **Profile & BYOK Settings (`⌘,`):** Personalize display name, avatar swatches, response preferences, chat font (Serif vs. Sans), code size/wrapping, and local provider keys (`OpenCode`, `Anthropic`, `Google Gemini`, `OpenAI`, `Ollama`).

## Requirements

- Flutter `3.44+` (Dart `3.12+`)
- Xcode (for macOS builds; minimum deployment target `macOS 12.0`)
- Optional: [`apsara-agentic`](https://github.com/RithyBondeth/Apsara-Agentic-Cli) on your `PATH` when running in `process` mode

## Quickstart

```bash
git clone https://github.com/RithyBondeth/Apsara-Agentic-Desktop.git
cd Apsara-Agentic-Desktop
flutter pub get

# Launch on macOS with pre-seeded showcase data (default mock bus)
flutter run -d macos

# Launch without demo seed data
flutter run -d macos --dart-define=APSARA_DEMO=false

# Connect to the live Python CLI over JSON-RPC stdio
flutter run -d macos --dart-define=APSARA_ENGINE=process
```

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘ N` | Start a new chat |
| `⌘ K` | Search chats & quick commands |
| `⌘ B` / `⌘ .` | Collapse / expand sidebar |
| `⌘ ⇧ D` | Toggle Workspace Git Diff & Turn Checkpoints split-pane |
| `⌘ ⇧ B` | Toggle Split-Pane Built-in Browser beside Chat |
| `⌘ ,` | Open Settings, Profile & Code Theme Studio |
| `⌘ 1` – `⌘ 6` | Switch between Chat, Browser, Projects, Plugins, Automations, and Remote |
| `⌘ ↵` / `Esc` | Approve / deny a gated tool action |

## Validation

```bash
flutter analyze
flutter test
flutter build macos --debug
```

## Project Structure

```text
lib/
├── main.dart, app.dart, main_config.dart   # Bootstrap, Provider DI, environment flags
├── data/
│   ├── repositories/                       # EngineRepository, SettingsRepository
│   └── services/                           # JsonRpcPeer, Process/Mock transports, DemoSeedData
├── domain/models/                          # AgentEvent, ChatMessage, ArtifactItem, ApprovalRequest, Platform models
└── ui/
    ├── core/                               # AppTheme, CodeTheme palettes, SyntaxHighlighter, motion primitives
    └── features/                           # shell, chat, browser, projects, plugins, automations, remote, settings, workspace
```

## Platform Notes

- **macOS App Sandbox is disabled** in `macos/Runner/*.entitlements` so Apsara can spawn the local `apsara` engine subprocess and read/edit user-selected repositories. Distribute macOS builds outside the Mac App Store using Developer ID signing and notarization.
- **Local Dev Server Networking:** `NSAllowsLocalNetworking` and `NSAllowsArbitraryLoads` are enabled in `macos/Runner/Info.plist` so the built-in `WKWebView` browser can preview `http://localhost` servers.
- **Fonts:** Bundled variable fonts under `assets/fonts/` are distributed under the SIL Open Font License (`*-OFL.txt`).

## License

[MIT](LICENSE) © 2026 Bondeth.
