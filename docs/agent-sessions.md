# Coding agent sessions

`lua/agent_sessions/` reads and controls sessions with coding agents: Claude Code, Codex, and those that speak the Agent Client Protocol (ACP).
`session.lua` defines the interfaces. Nothing in the app uses it yet (backlog.md).

## Design

- **Permission to approve is a separate capability.** Starting a session returns the `Session` and its `Permissions`. A `Session` only says that
  it's waiting and for what. Nothing is allowed or refused by default. The person chooses one of the agent's ways to allow; code never picks.
- A question from the agent ("left or right?") isn't a permission request, and is answered through the `Session`.
- Forking starts the program and can lead to permission requests, so it is a function of the `Agent` and not of the entry. Not every entry can be
  forked from: Codex only supports the ends of turns, Claude Code the agent's messages.
- The agents' formats are mostly undocumented and change often. An unrecognized entry or a corrupt line becomes an `unknown` entry with its raw
  text, and the rest is still read.
- File changes hold only the removed and added lines, because the agents record context differently.
- A `Session` isn't a `Chat`: actions change while they run, text arrives in pieces, and it has state, cost and permissions.
- Files and databases of another program are opened read-only.

## Sessions survive a restart

```
claude_code, codex, acp                          what the messages mean
persistent_processes.message_client              one of several clients
persistent_processes.client -- Unix socket --    persistent_processes.server, in linux.process_daemon
                                                   local_processes, message_log -- the agent's process
```

- The daemon holds each agent's process and a numbered log of the messages in both directions. It doesn't understand them, so it rarely has to
  change, and an older one still works after an update. For the same reason its protocol only gets additions (`persistent_processes/protocol.lua`).
- The state of a session follows from the log alone: a client reads it from the start.
- A message is only written if its writer has heard all that others wrote, so a request is answered once.
- Memory is bounded for each program. The clients say what is no longer needed; the daemon drops nothing by itself, and when the log is full the
  agent waits.
- The log is only in memory. If the daemon or the computer stops, the agents end; what they saved themselves can be resumed.

## The agents

| | Running | Saved |
|---|---|---|
| Claude Code | `claude -p` with JSON lines both ways, as its SDK does | JSONL files, each a tree |
| Codex | `codex app-server` (JSON-RPC) | JSONL files, each a list |
| OpenCode | ACP | its SQLite database |
| Hermes, Gemini CLI and others | ACP, protocol version 1 | through ACP, if the agent can list them |

- Claude Code loads only the settings sources it's given. Project settings can pre-approve commands and run programs, and the user isn't asked
  whether to trust the directory.
- Codex starts in its read-only sandbox and asks for everything else. The user's Codex settings can still pre-approve commands.
- **ACP support hasn't been tried with a real agent.**
- An ACP agent decides itself what it asks for; the protocol can't demand that it asks.
- ACP 1 has no forking and no token counts.
- An ACP action counts as a command only if the agent gives the command as data. Gemini CLI only puts it in the title.
- Where an ACP agent offers no way to refuse just once, refusing stops the turn, so that nothing is refused permanently unasked.
- While an ACP agent works, `send_text` is `not now`: agents differ in what a second text does, and in Gemini CLI it aborts the first.

Not built: Cline, Roo, exported chats, images and files in messages, requests from MCP servers (refused, with a notice), full-text search (only
title and directory), changing the model, mode or permissions of a running session, and reading the entries of sessions that an ACP agent
delegates to.
