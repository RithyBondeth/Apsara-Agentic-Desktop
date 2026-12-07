# Apsara Desktop ⇄ Engine protocol (v0, draft)

Apsara Desktop never talks to a model provider directly. It launches the
Python engine as a child process and speaks **JSON-RPC 2.0** over its
stdin/stdout, one JSON object per line (newline-delimited). Engine logs go to
stderr and are never parsed as protocol traffic.

```text
apsara serve --stdio --workspace /abs/path/to/project
```

Both sides may send requests. The desktop sends work to the engine; the engine
sends **approval requests** back to the desktop and blocks the tool call until
the user answers.

## Desktop → engine requests

| Method | Params | Result |
| --- | --- | --- |
| `initialize` | `{protocolVersion: 0, client: {name, version}}` | `{protocolVersion, engine: {name, version}, workspace, model}` |
| `models/list` | `{}` | `{models: [{id, label, provider, free}]}` |
| `models/select` | `{id}` | `{model}` |
| `turn/start` | `{sessionId, text}` | `{turnId}` (events follow as notifications) |
| `turn/cancel` | `{turnId}` | `{cancelled: bool}` |
| `turn/undo` | `{turnId}` | `{restored: [path], conflicts: [path]}` |
| `shutdown` | `{}` | `{}` |

## Engine → desktop notifications

`turn/event` — `{turnId, event}` where `event.type` is one of:

| `type` | Fields | Meaning |
| --- | --- | --- |
| `state` | `state` (`planning` · `executing` · `verifying`) | Run lifecycle change |
| `thinking_delta` | `text, durationSeconds` | Model narration sent alongside tool calls; `durationSeconds` is time since the turn started |
| `text_delta` | `text` | Streamed assistant text |
| `tool_call` | `callId, name, summary` | Tool started |
| `tool_result` | `callId, ok, summary` | Tool finished; `callId` matches its `tool_call` (the model's tool-call id when the provider supplies one) |
| `error` | `message, hint?` | Recoverable or fatal error |
| `done` | `outcome` (`completed_verified` · `completed_unverified` · `completed` · `blocked` · `failed` · `cancelled`) | Turn finished |

## Engine → desktop requests

`approval/request` — `{turnId, action, title, detail, allowAlways}`

Desktop responds with `{decision: "approve" | "approve_always" | "deny"}`.
Mirrors `ConsoleUI.confirm_action()`; `approve_always` is only honored when
`allowAlways` is true (reversible workspace actions).

An unanswered request is denied after 300 seconds. `turn/cancel` for the
active turn (and `shutdown`) denies every outstanding approval request
immediately, and the cancelled turn sends no further approval requests; a
late answer to a denied request is ignored.

## Errors

Standard JSON-RPC error codes, plus:

| Code | Meaning |
| --- | --- |
| `-32001` | Missing provider key, returned by `turn/start` before a turn begins (`data: {provider, model, envVars}`) |
| `-32002` | Turn already running |
| `-32003` | Unknown turn |
