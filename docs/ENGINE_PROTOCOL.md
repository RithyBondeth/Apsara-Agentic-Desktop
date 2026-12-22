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
| `initialize` | `{protocolVersion: 0, client: {name, version}}` | `{protocolVersion, engine: {name, version}, workspace, model, modes}` |
| `providers/list` | `{}` | `{providers: [Provider]}` |
| `providers/setKey` | `{provider, key}` | `{provider: Provider, warning}` |
| `providers/removeKey` | `{provider}` | `{provider: Provider}` |
| `models/list` | `{}` | `{models: [Model]}`, strongest level first |
| `models/select` | `{id}` | `{model}` |
| `turn/start` | `{sessionId, text, history?, mode?}` | `{turnId}` (events follow as notifications) |
| `turn/cancel` | `{turnId}` | `{cancelled: bool}` |
| `checkpoints/list` | `{}` | `{checkpoints: [{turnId, title, createdAt, files: [path], reverted}]}`, newest first |
| `turn/undo` | `{turnId}` (from `turn/start` or `checkpoints/list`) | `{restored: [path], removed: [path], conflicts: [path]}` |
| `shutdown` | `{}` | `{}` |

`mode` is `chat` (default), `plan`, or `agent`. In `plan` the engine refuses every
tool that changes files or runs commands or project code, and the model is told to
reply with a plan. `chat` and `agent` currently behave the same: both ask before
changing anything. An unknown mode is refused with `-32602`. An engine that doesn't
list `plan` in `modes` ignores `mode`, so the desktop must not send plan turns to it.

`Provider` is `{id, name, envVar, local, ready, source, defaultModel}` and never
contains the key. `source` is `stored`, `environment` (the shell or the project's
`.env`), or empty. The engine stores keys in `~/.apsara/credentials.json`, readable
only by the user. An environment key takes priority, so `providers/setKey` is refused
with `-32004` while one is set. `warning` is non-empty when the saved key doesn't
match the provider's usual format; keys are not checked with the provider.

`Model` is `{id, label, provider, free, level, price, contextWindow, description,
keyReady, available, note}`. `level` is `frontier`, `balanced`, `economy`, `local`,
or `legacy`; retired models are left out. `keyReady` is false when the provider's
API key is missing. `available` is false when a model can't be selected yet, and
`note` says why (for a local model: Ollama isn't running, or the `ollama pull`
command to run). The engine looks for local models on every call, so ask again to
refresh. `models/select` refuses a model that can't be used with `-32602`.

Engine sessions last as long as the process. `history` is a list of
`{role: "user" | "assistant", content}` that **replaces** what the engine
remembers of the session before the new prompt is added. The desktop sends it
after a reconnect, and when a chat was edited, retried, or branched; an empty
list clears the session. Stopped and failed turns stay in the session.

`turn/undo` leaves files alone when they changed after the turn and returns them
in `conflicts`. It is refused with `-32002` while a turn is running.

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
For file changes `detail` is the complete unified diff; anything shortened says so
in the text. Mirrors `ConsoleUI.confirm_action()`; `approve_always` is only honored when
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
