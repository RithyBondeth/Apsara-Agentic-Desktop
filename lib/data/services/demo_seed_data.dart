import '../../domain/models/agent_event.dart';
import '../../domain/models/approval_request.dart';
import '../../domain/models/chat_message.dart';
import '../../ui/features/chat/view_models/chat_view_model.dart';

class MobileActivityEntry {
  const MobileActivityEntry({
    required this.device,
    required this.summary,
    required this.detail,
    required this.timeAgo,
    required this.approved,
  });

  final String device;
  final String summary;
  final String detail;
  final String timeAgo;
  final bool approved;
}

/// Comprehensive mockup showcase dataset exercising every single UI state:
/// - 4 realistic mounted projects with custom APSARA.md instructions
/// - Starred & Recent multi-turn threads per project
/// - Extended Thinking traces, multi-tool traces (running, passed, failed), and error boxes
/// - Multi-language code blocks (Python, Dart, Rust, TypeScript, SQL, Diff, Markdown)
///   for testing all 6 Code Syntax Themes + the Artifacts `Preview | Code` split-pane
/// - A live pending ApprovalCard ready to click Allow / Deny immediately
/// - Mobile Companion activity timeline
abstract final class DemoSeedData {
  static const cliWorkspace = '/Users/bondeth/Projects/Apsara-Agentic-Cli';
  static const desktopWorkspace = '/Users/bondeth/Projects/Apsara-Agentic-Desktop';
  static const webWorkspace = '/Users/bondeth/Projects/Apsara-Agentic-Web';
  static const relayWorkspace = '/Users/bondeth/Projects/apsara-mobile-relay';

  static const demoWorkspaces = <String>[
    cliWorkspace,
    desktopWorkspace,
    relayWorkspace,
    webWorkspace,
  ];

  static const projectInstructions = <String, String>{
    cliWorkspace:
        'Python >=3.10 runtime. Keep executor and tool boundaries typed (`ToolResult`). Always run `pytest -q` and preserve reversible turn checkpoints in `.apsara/turns`.',
    desktopWorkspace:
        'Flutter 3.44 desktop client (MVVM with ChangeNotifier + Provider). Keep all agent execution in Python CLI over JSON-RPC stdio. Zero analyzer warnings required.',
    relayWorkspace:
        'End-to-end encrypted X25519 + ChaCha20-Poly1305 mobile companion relay. Never log plaintext prompts or provider keys.',
    webWorkspace:
        'Next.js 16 + Tailwind v4 documentation & install portal supporting English and Khmer (`ភាសាខ្មែរ`).',
  };

  static const defaultPersonalPreferences =
      'Prefer clean modular architecture, strong static typing, and concise unified diffs. '
      'Explain trade-offs briefly before mutating core runtime files, and verify with tests.';

  static const mobileActivityLog = <MobileActivityEntry>[
    MobileActivityEntry(
      device: 'Bondeth’s iPhone 16 Pro',
      summary: 'Approved write_file on executor.py',
      detail: 'Signed via Face ID · Turn #turn-18 · +28 / -4 lines',
      timeAgo: '4m ago',
      approved: true,
    ),
    MobileActivityEntry(
      device: 'Bondeth’s iPhone 16 Pro',
      summary: 'Sent remote coding prompt',
      detail: '“Add stdio JSON-RPC framing and cancellation handler to apsara serve”',
      timeAgo: '19m ago',
      approved: true,
    ),
    MobileActivityEntry(
      device: 'Bondeth’s iPhone 16 Pro',
      summary: 'Declined destructive git reset',
      detail: 'Blocked `git checkout -- .` from iOS lock-screen notification',
      timeAgo: '1h ago',
      approved: false,
    ),
    MobileActivityEntry(
      device: 'Bondeth’s iPad Pro',
      summary: 'Inspected Split-Pane Diff Artifact',
      detail: 'Viewed `src/apsara_cli/shared/ui.py` unified patch over local Wi-Fi',
      timeAgo: '3h ago',
      approved: true,
    ),
  ];

  static ApprovalRequest demoPendingApproval() => const ApprovalRequest(
        turnId: 'demo-turn-approval',
        action: 'write_file',
        title: 'src/apsara_cli/shared/approval_gate.py — Extract async approval broker',
        allowAlways: true,
        detail: '''@@ -1,6 +1,22 @@
+from typing import Protocol, Literal
+
+Decision = Literal["approve", "approve_always", "deny"]
+
+class ApprovalGate(Protocol):
+    async def confirm(self, action: str, title: str, detail: str) -> Decision:
+        ...
+
 class ConsoleApprovalGate:
-    def confirm_sync(self, action: str) -> bool:
-        return input(f"Allow {action}? [y/N] ").lower() == "y"
+    async def confirm(self, action: str, title: str, detail: str) -> Decision:
+        # Terminal TUI prompt fallback when not running under `apsara serve`
+        choice = await self._prompt_tui(title, detail)
+        return "approve" if choice else "deny"''',
      );

  static Map<String, List<ConversationThread>> buildWorkspaceThreads() {
    final now = DateTime.now();
    return {
      cliWorkspace: [
        // 1. Starred flagship thread: Python code + Markdown spec + Unified diff (3 artifacts!)
        ConversationThread(
          id: 'demo-cli-stdio',
          title: 'Implement apsara serve --stdio JSON-RPC bridge',
          starred: true,
          updatedAt: now.subtract(const Duration(minutes: 12)),
          messages: [
            const ChatMessage(
              id: 'c1-u1',
              role: MessageRole.user,
              text:
                  'Design and implement `apsara serve --stdio` so Apsara Desktop can stream turn events and answer approval gates over JSON-RPC 2.0.',
            ),
            ChatMessage(
              id: 'c1-a1',
              role: MessageRole.assistant,
              thinking:
                  'Reviewing `src/apsara_cli/engine/executor.py` and `docs/AGENT_RUNTIME.md`. '
                  '`run_agent_stream()` already yields structured turn events and writes `.apsara/runs/<id>/events.jsonl`. '
                  'We should keep stdout strictly reserved for newline-delimited JSON-RPC 2.0 frames and route logs to stderr.',
              thinkingSeconds: 4,
              tools: const [
                ToolActivity(
                  callId: 't1',
                  name: 'read_file',
                  summary: 'src/apsara_cli/engine/executor.py',
                  status: ToolStatus.succeeded,
                  result: 'Read lines 165–240 (run_agent_stream)',
                ),
                ToolActivity(
                  callId: 't2',
                  name: 'read_file',
                  summary: 'src/apsara_cli/cli/parser.py',
                  status: ToolStatus.succeeded,
                  result: 'Inspected CLI subcommands',
                ),
                ToolActivity(
                  callId: 't3',
                  name: 'write_file',
                  summary: 'src/apsara_cli/cli/serve.py',
                  status: ToolStatus.succeeded,
                  result: 'Created stdio JSON-RPC server (+96 lines)',
                ),
                ToolActivity(
                  callId: 't4',
                  name: 'pytest',
                  summary: 'tests/test_serve_stdio.py',
                  status: ToolStatus.succeeded,
                  result: '14 passed in 0.48s',
                ),
              ],
              outcome: TurnOutcome.completedVerified,
              text: '''I've implemented the bidirectional JSON-RPC 2.0 server in `src/apsara_cli/cli/serve.py` and verified all 14 protocol tests.

### Key Architectural Decisions

1. **Strict Framing:** Every JSON-RPC frame is emitted as a single UTF-8 line on `stdout`, while `Rich` / `LiteLLM` diagnostics are redirected to `stderr`.
2. **Bidirectional Approval Suspension:** When a mutating tool (`write_file`, `run_command`) triggers the gate, the coroutine awaits an `approval/request` call to Apsara Desktop (or your paired iPhone via Remote Companion).

```python
# src/apsara_cli/cli/serve.py
import asyncio
import json
import sys
from typing import Any

class StdioJsonRpcServer:
    """Newline-delimited JSON-RPC 2.0 bridge for Apsara Desktop."""

    def __init__(self, workspace: str) -> None:
        self.workspace = workspace
        self._pending: dict[int, asyncio.Future[dict[str, Any]]] = {}
        self._next_id = 1

    async def request_approval(self, turn_id: str, action: str, detail: str) -> str:
        req_id = self._next_id
        self._next_id += 1
        fut: asyncio.Future[dict[str, Any]] = asyncio.get_running_loop().create_future()
        self._pending[req_id] = fut
        self._send({
            "jsonrpc": "2.0",
            "id": req_id,
            "method": "approval/request",
            "params": {
                "turnId": turn_id,
                "action": action,
                "title": f"Allow {action} in {self.workspace}",
                "detail": detail,
                "allowAlways": True,
            },
        })
        result = await fut
        return str(result.get("decision", "deny"))

    def _send(self, payload: dict[str, Any]) -> None:
        sys.stdout.write(json.dumps(payload) + "\\n")
        sys.stdout.flush()
```

Here is the wire specification document (click the **Document · Markdown** artifact card below to test the **Preview | Code** toggle in the right split-pane):

```markdown
# Stdio Wire Specification (v1)

Apsara Desktop spawns one engine per workspace:

- **Handshake:** `initialize` exchanges protocol version, active model, and workspace capabilities.
- **Turn Lifecycle:** `turn/start` streams `thinking_delta`, `tool_call`, `tool_result`, and `text_delta` notifications until `done`.
- **Checkpoints:** Every approved mutation snapshots the prior file state under `.apsara/turns/<turnId>/` for instant rollback.
```

And the parser registration diff:

```diff
@@ -142,6 +142,12 @@ def build_parser() -> argparse.ArgumentParser:
     mcp_parser = subparsers.add_parser("mcp", help="Verify configured MCP servers")
+    serve_parser = subparsers.add_parser("serve", help="Run JSON-RPC 2.0 server over stdio")
+    serve_parser.add_argument("--stdio", action="store_true", required=True)
+    serve_parser.add_argument("--workspace", default=".", help="Target repository root")
     return parser
```''',
            ),
          ],
        ),

        // 2. Thread with LIVE PENDING APPROVAL CARD ready to test Allow / Deny!
        ConversationThread(
          id: 'demo-cli-approval',
          title: 'Refactor ConsoleUI.confirm_action for mobile push',
          starred: false,
          updatedAt: now.subtract(const Duration(minutes: 4)),
          messages: [
            const ChatMessage(
              id: 'c2-u1',
              role: MessageRole.user,
              text:
                  'Extract an async `ApprovalGate` protocol from `ConsoleUI.confirm_action` so approvals can route to both Desktop and Remote Phone.',
            ),
            ChatMessage(
              id: 'c2-a1',
              role: MessageRole.assistant,
              thinking:
                  'Inspecting `ConsoleUI.confirm_action()` at line 1274 of `ui.py`. '
                  'Extracting an async `ApprovalGate` protocol lets `ConsoleApprovalGate`, `JsonRpcApprovalGate`, and `MobilePushGate` share identical blanket-allow semantics.',
              thinkingSeconds: 3,
              phase: RunPhase.executing,
              tools: const [
                ToolActivity(
                  callId: 'ap-1',
                  name: 'read_file',
                  summary: 'src/apsara_cli/shared/ui.py#L1270-L1345',
                  status: ToolStatus.succeeded,
                  result: 'Located confirm_action & blanket allowlist',
                ),
                ToolActivity(
                  callId: 'ap-2',
                  name: 'write_file',
                  summary: 'src/apsara_cli/shared/approval_gate.py',
                  status: ToolStatus.running,
                ),
              ],
              text:
                  'I have prepared the `ApprovalGate` protocol extraction. Please review and approve the diff below (or test **Deny** to see how blocked turns behave):',
            ),
          ],
        ),

        // 3. Thread showcasing Failed Tool -> Recovery + SQL/JSON inspection
        ConversationThread(
          id: 'demo-cli-budget',
          title: 'Fix token budget accounting on stream cancel',
          starred: false,
          updatedAt: now.subtract(const Duration(hours: 2)),
          messages: [
            const ChatMessage(
              id: 'c3-u1',
              role: MessageRole.user,
              text: 'Why does `run.budget` sometimes miss the final step count when Ctrl+C interrupts a turn?',
            ),
            ChatMessage(
              id: 'c3-a1',
              role: MessageRole.assistant,
              thinking:
                  'Checking `TurnBudget` in `budget.py` and the `CancelledError` handler in `executor.py`. '
                  'Reproducing with a unit test first.',
              thinkingSeconds: 2,
              tools: const [
                ToolActivity(
                  callId: 'b1',
                  name: 'pytest',
                  summary: 'tests/test_cancellation_budget.py',
                  status: ToolStatus.failed,
                  result: '1 failed: AssertionError: budget["steps_used"] == 0',
                ),
                ToolActivity(
                  callId: 'b2',
                  name: 'write_file',
                  summary: 'src/apsara_cli/engine/executor.py',
                  status: ToolStatus.succeeded,
                  result: 'Flushed _ACTIVE TurnBudget snapshot before journal transition',
                ),
                ToolActivity(
                  callId: 'b3',
                  name: 'pytest',
                  summary: 'tests/test_cancellation_budget.py',
                  status: ToolStatus.succeeded,
                  result: '18 passed in 0.31s',
                ),
              ],
              outcome: TurnOutcome.completedVerified,
              text: '''Found the root cause: when `asyncio.CancelledError` fired mid-stream, `journal.transition()` serialized `run.state.json` *before* copying `_ACTIVE.get().as_dict()` onto `run.budget`.

Swapping the order fixed the regression—expand **Used 3 tools** above to see the initial failing test and the green re-run.''',
            ),
          ],
        ),
      ],

      desktopWorkspace: [
        ConversationThread(
          id: 'demo-desk-themes',
          title: 'Code Syntax Theme Studio & Variable Fonts',
          starred: true,
          updatedAt: now.subtract(const Duration(minutes: 25)),
          messages: [
            const ChatMessage(
              id: 'd1-u1',
              role: MessageRole.user,
              text: 'Show me how our Dart 3 syntax highlighter and Khmer variable typography look side by side.',
            ),
            ChatMessage(
              id: 'd1-a1',
              role: MessageRole.assistant,
              thinking: 'Preparing a Dart 3 sealed class + pattern matching snippet alongside Khmer script.',
              thinkingSeconds: 2,
              tools: const [
                ToolActivity(
                  callId: 'dt1',
                  name: 'flutter_analyze',
                  summary: 'Analyzing Apsara-Agentic-Desktop',
                  status: ToolStatus.succeeded,
                  result: 'No issues found (1.1s)',
                ),
              ],
              outcome: TurnOutcome.completedVerified,
              text: '''You can switch between **Claude Editorial**, **Catppuccin Mocha**, **Tokyo Night**, **GitHub Clean**, **Rosé Pine**, and **One Dark Pro** in **Settings → Appearance & Code** (`⌘,`) or directly from the palette icon inside the Artifacts header!

```dart
// lib/domain/session_state.dart
sealed class SessionState {
  const SessionState();
}

final class Connected extends SessionState {
  const Connected({required this.workspace, required this.latencyMs});
  final String workspace;
  final int latencyMs;
}

String describeState(SessionState state) => switch (state) {
  Connected(:final workspace, :final latencyMs) => 'Mounted \$workspace (\${latencyMs}ms)',
};
```

**ការគាំទ្រអក្សរខ្មែរ (Khmer Variable Typography):**
ប្រព័ន្ធ Apsara Desktop គាំទ្រអក្សរខ្មែរយ៉ាងរលូន ដោយប្រើប្រាស់ពុម្ពអក្សរអថេរ `Noto Sans Khmer Variable` រួមជាមួយនឹងការរចនាបែប Editorial ដ៏ស្រស់ស្អាត។''',
            ),
          ],
        ),
      ],

      relayWorkspace: [
        ConversationThread(
          id: 'demo-relay-e2ee',
          title: 'Design E2EE X25519 handshake for Remote Phone',
          starred: true,
          updatedAt: now.subtract(const Duration(hours: 1)),
          messages: [
            const ChatMessage(
              id: 'r1-u1',
              role: MessageRole.user,
              text: 'Write the Rust X25519 ephemeral pairing handshake used when scanning the Desktop QR code from iPhone.',
            ),
            ChatMessage(
              id: 'r1-a1',
              role: MessageRole.assistant,
              thinking:
                  'Designing a zero-knowledge QR payload containing an ephemeral X25519 public key and a 6-digit SAS verification code.',
              thinkingSeconds: 3,
              tools: const [
                ToolActivity(
                  callId: 'rs1',
                  name: 'cargo_check',
                  summary: 'crates/relay-crypto',
                  status: ToolStatus.succeeded,
                  result: 'Finished dev [unoptimized + debuginfo] in 0.62s',
                ),
              ],
              outcome: TurnOutcome.completedVerified,
              text: '''Here is the ephemeral key exchange module ensuring the relay server never sees plaintext prompts, diffs, or provider keys:

```rust
// crates/relay-crypto/src/pairing.rs
use x25519_dalek::{EphemeralSecret, PublicKey, SharedSecret};

pub struct PairingSession {
    secret: EphemeralSecret,
    pub desktop_public: PublicKey,
    pub pairing_code: String,
}

impl PairingSession {
    pub fn establish(self, phone_public_bytes: [u8; 32]) -> SharedSecret {
        let phone_pub = PublicKey::from(phone_public_bytes);
        self.secret.diffie_hellman(&phone_pub)
    }
}
```''',
            ),
          ],
        ),
      ],

      webWorkspace: [
        ConversationThread(
          id: 'demo-web-install',
          title: 'Update /install route for Desktop DMG + CLI wheel',
          starred: false,
          updatedAt: now.subtract(const Duration(hours: 5)),
          messages: [
            const ChatMessage(
              id: 'w1-u1',
              role: MessageRole.user,
              text: 'Draft a clean TypeScript download card component for Apsara Desktop macOS Universal `.dmg`.',
            ),
            ChatMessage(
              id: 'w1-a1',
              role: MessageRole.assistant,
              thinkingSeconds: 1,
              thinking: 'Structuring a minimal Next.js component offering both macOS `.dmg` and `pipx` CLI install.',
              outcome: TurnOutcome.completed,
              text: '''Here is the install card component for `app/install/page.tsx`:

```tsx
// components/DesktopDownloadCard.tsx
export function DesktopDownloadCard({ version = "0.1.0-alpha" }: { version?: string }) {
  return (
    <section className="rounded-2xl border p-6">
      <h3 className="text-lg font-medium">Apsara Desktop for macOS</h3>
      <p className="mt-1 text-sm opacity-75">Apple Silicon & Intel · Local BYOK · Includes Remote Companion</p>
      <a href={`/releases/Apsara-\${version}-universal.dmg`} className="mt-4 inline-flex px-4 py-2">
        Download Universal .dmg
      </a>
    </section>
  );
}
```

And a self-contained HTML preview card you can open directly in the **Built-in Browser** (`Run in Browser`):

```html
<!-- download-card-preview.html -->
<!DOCTYPE html>
<html>
<body style="font-family: -apple-system, sans-serif; background: #FAF9F5; padding: 32px;">
  <div style="max-width: 440px; background: #FFF; border: 1px solid #E6E3D8; border-radius: 16px; padding: 24px;">
    <h2 style="font-family: Georgia, serif; margin: 0 0 8px;">Apsara Desktop v0.1.0</h2>
    <p style="color: #6B6A63; font-size: 14px;">Universal macOS build · Local BYOK · Built-in WKWebView Browser</p>
    <button style="margin-top: 14px; background: #C96442; color: #FFF; border: none; padding: 10px 16px; border-radius: 10px; cursor: pointer;" onclick="console.log('Download clicked!')">
      Download for macOS
    </button>
  </div>
</body>
</html>
```''',
            ),
          ],
        ),
      ],
    };
  }
}
