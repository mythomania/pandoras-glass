# Coding agent sessions

`lua/agent_sessions/` reads and controls sessions with coding agents such as Claude Code, Codex and those that speak the Agent Client Protocol (ACP): what was said and done, sending messages to a running one, and
answering its permission requests. `session.lua` defines the interfaces. No view for them exists yet.

## Interfaces

| | What it is | What it allows |
|---|---|---|
| **Session** | one conversation | read it; if it's running, follow it, and through `talk` send text, interrupt the current work and end the session |
| **Permissions** | the permission requests of one running session | allow and refuse |
| **SavedSessions** | the sessions stored by one program | list and read them |
| **Agent** | the program, for one directory | start a session, list the running ones, resume a saved one, or fork from an earlier entry. What an agent can't do is `nil` |

- **Permission to approve is a separate capability.** `start_session` returns `{ session, permissions }`. A Session only reports that it's waiting and for what. Unanswered requests keep waiting; nothing is allowed or refused by default.
  A request has as many `ways_to_allow` as the agent offers, each with its words and whether it's only for this once. A person chooses; the code never picks one of several.
- A question from the agent ("left or right?") isn't a permission request. It's answered through the Session.
- `talk` is `nil` for saved sessions, and `session.only_reading(session)` removes it from a running one.
- Forking starts the program and can lead to permission requests, so it's a function of the Agent, not of the entry. The original session stays unchanged. Not every entry can be a fork point: Codex only supports the ends of turns, Claude Code the agent's messages. `can_go_on_from` says which.

## Entries

An entry is a text, a thought, an action, a notice (interrupted, service error, context compacted) or `unknown`. An action either runs a command, changes files, delegates to
another session (which can be read as a Session), or is a tool with a name and arguments. Its status is separate. File changes contain only the removed and added lines, because the
agents record the context differently.

The formats are mostly undocumented and change often, so an unrecognized entry or a corrupt line becomes an `unknown` entry with its raw text, and the entries around it are still read.

## Sessions survive a restart

```
agent_sessions.claude_code, codex, acp      what the messages mean
       │ persistent_processes.message_client, rpc_talking   one of several clients
persistent_processes.client ── Unix socket ── persistent_processes.server, in the keeper process
                                            │ persistent_processes.local_processes, log
                                            └─ the agent's process
```

- **A separate process holds each agent's process and a numbered log of the messages in both directions** (`linux.process_daemon`). It doesn't understand them, so it rarely has to change, and an older one still works after an update. It
  also frames messages as language servers do; nothing uses that yet. The part around it (socket, start, exit) is shared with the terminals' keeper (`linux.daemon`, `linux.daemon_launcher`).
- **The state of a session follows from the log alone.** A client that connects reads it from the beginning, so it knows what happened meanwhile and which requests are open. `Agent.list_running` finds the sessions.
- **Several clients can be connected.** A message is only written if its writer has heard all that the others wrote. So a request is answered once, and the second answer fails.
- **The protocol between the app and the keeper only gets additions** (`persistent_processes.protocol`). What can't be done that way needs a new folder name, and then both kinds of keeper run side by side.
- **Memory is bounded per program** (`most_kept_bytes`). The clients say what isn't needed any more: pieces of a text once it's whole, answered requests, usage that a later message repeats. If it's full all the same, the agent has to wait (its output isn't read).
  A connected client then lets the oldest finished history go, and `list_entries` reports that as a loss. Nothing is dropped by the keeper itself. With nobody connected, the agent waits until somebody is.
- The log is only in memory. If the keeper is killed or the computer restarts, the agents end; what they saved themselves can be resumed.
- A session that ended by itself stays listed until somebody calls `end_session`, so that its end can be read.

No part of the app starts this keeper yet, as there is no view.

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
| OpenCode | ACP | its SQLite database, read-only |
| Others with ACP: Hermes, Gemini CLI | `lua/agent_sessions/acp.lua`, protocol version 1 | through ACP, if the agent can list them |

- **Claude Code only loads the settings sources it's given** (`setting_sources`). Project settings can pre-approve commands and run programs, and in this mode the user isn't asked whether to trust the directory.
- **Codex starts in its read-only sandbox** and asks for everything else. The user's own Codex settings can still pre-approve commands.
- Files and databases that belong to another program are opened read-only.

### ACP

- `acp.open` starts the program once to ask what it can do. An agent that can't resume has no `go_on`, one that can't list has no saved sessions, and ACP 1 has no forking and no token counts.
- **The agent decides what it asks for.** The protocol can't demand that it asks. A notice says which mode the agent works in, if it says so.
- An action is only a command (`runs`) if the agent gave the command as data, with nothing beside it that isn't known. Gemini CLI only puts it in the title, so it's shown as `other`, with everything the agent said.
- Where an agent offers no way to refuse just once, refusing stops the turn, so that nothing is refused for good unasked. It doesn't hear the reason either.
- Forms (`elicitation`) become questions. Files, terminals and anything else the agent asks of its client are refused, with a notice.
- While the agent works, `send_text` is "not now": the agents differ in what a second text does, and in Gemini CLI it aborts the first.
- With `session/resume` the agent doesn't repeat the history. If this process doesn't have it either, that's a loss.
- **Only tried with a made-up agent**, not with the real programs.

## Not built

Cline, Roo, exported chats, images and files in messages, requests from MCP servers (refused, with a notice), full-text search (only title and directory),
changing the model, mode or permissions of a running session, and sessions that an ACP agent delegates to (their requests are asked, their entries aren't shown).
