# Coding agent sessions

`lua/agent_sessions/` reads and controls sessions with coding agents such as Claude Code and Codex: what was said and done, sending messages to a running one, and
answering its permission requests. `session.lua` defines the interfaces. No view for them exists yet.

## Interfaces

| | What it is | What it allows |
|---|---|---|
| **Session** | one conversation | read it; if it's running, follow it, and through `talk` send text, interrupt the current work and end the session |
| **Permissions** | the permission requests of one running session | allow and refuse |
| **SavedSessions** | the sessions stored by one program | list and read them |
| **Agent** | the program, for one directory | start a session, resume a saved one, or fork from an earlier entry |

- **Permission to approve is a separate capability.** `start_session` returns `{ session, permissions }`. A Session only reports that it's waiting and for what. Unanswered requests keep waiting; nothing is allowed or refused by default.
- A question from the agent ("left or right?") isn't a permission request. It's answered through the Session.
- `talk` is `nil` for saved sessions, and `session.only_reading(session)` removes it from a running one.
- Forking starts the program and can lead to permission requests, so it's a function of the Agent, not of the entry. The original session stays unchanged. Not every entry can be a fork point: Codex only supports the ends of turns, Claude Code the agent's messages. `can_go_on_from` says which.

## Entries

An entry is a text, a thought, an action, a notice (interrupted, service error, context compacted) or `unknown`. An action either runs a command, changes files, delegates to
another session (which can be read as a Session), or is a tool with a name and arguments. Its status is separate. File changes contain only the removed and added lines, because the
agents record the context differently.

The formats are mostly undocumented and change often, so an unrecognized entry or a corrupt line becomes an `unknown` entry with its raw text, and the entries around it are still read.

## Built on top

- `writers.find` finds which session wrote a line, given the lines of a `Repository`. It compares the text of the changes, not only times. It can return several candidates, none for very short lines, and doesn't
  find lines written by a command such as a formatter.
- `waiting.notify` shows a notification when a session waits. With the Permissions it also offers "Allow" and "Refuse", but "Allow" only if the notification shows everything that would be done.

A Session isn't a `Chat`: actions change while they run, text arrives in pieces, and it has state, cost and permissions.

## Implementations

| | Running | Saved |
|---|---|---|
| Claude Code | `claude -p` with JSON lines in both directions, as in its SDK | JSONL files, each a tree |
| Codex | `codex app-server`, JSON-RPC, generated from its own JSON Schema (`lua/services/codex.lua`) | JSONL files, each a list |
| OpenCode | not built | its SQLite database, read-only |

- **Claude Code only loads the settings sources it's given** (`setting_sources`). Project settings can pre-approve commands and run programs, and in this mode the user isn't asked whether to trust the directory.
- **Codex starts in its read-only sandbox** and asks for everything else. The user's own Codex settings can still pre-approve commands.
- Files and databases that belong to another program are opened read-only.

## Not built

OpenCode while it runs, Gemini CLI, Cline, Roo, exported chats, images and files in messages, requests from MCP servers (refused, with a notice), full-text search (only title and directory),
and changing the model or permissions of a running session.
