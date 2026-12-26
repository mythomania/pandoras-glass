# Sessions with coding agents

A coding agent, such as Claude Code or Codex, is a program that works in a directory: it is told something, runs commands, changes files, asks, and says what it did.
This is about reading what was said and done, talking to one that runs, and answering what it asks.

## Four things that one can have without the others

| | What it is | Who has it can |
|---|---|---|
| **Session** (`lua/agent_sessions/session.lua`) | one conversation | read it; where it runs, follow it, and with `talk` say something, stop the work and end it |
| **Permissions** | what one running session asks to be allowed | allow and refuse |
| **SavedSessions** | those that are kept somewhere | read them |
| **Agent** | the program, for one directory | start a session, and go on from a saved one or from an earlier point |

- **Allowing is a right of its own.** Who starts a session gets `{ session, permissions }` and hands on what they want to. The Session says that it waits and for what, but nothing in it
  leads to an answer. An action that nobody answers waits: nothing is ever allowed, or refused, by itself.
- **A question of the agent** ("the left or the right one?") is no permission. The answer is something said to it, so it's in the Session, with `talk`.
- **`talk` is nil** for a saved session, and `session.only_reading(session)` takes it away from one that runs.
- **Going on from an earlier point** starts the program and can end in permissions, so it's a function of the Agent and not of the entry. The first session stays as it is.
  Not every entry can be such a point: Codex only knows the ends of its turns, Claude Code what the agent said. So an entry says whether it is one.

## What a session consists of

**Entries**, the newest first, in parts: a **text** (by the person, the agent or the program), a **thought**, an **action**, a **notice** (it was stopped, the service failed, what was said before
was summed up), and **unknown**.

An **action** has what it does in one of a few forms that all agents have, whatever they call the tool: it runs a command, changes files, delegates to another session, or something else with a
name. How far it is, is beside that: running, done, failed, refused, stopped. What was delegated is a Session, too, for reading.

**A change to files** is told as the lines that went and those that came, without those around them, since the agents write them in four different ways.

**What isn't understood is kept and said.** These formats have no description and change every week. An entry of a kind that isn't known, and a line that is broken, is an `unknown` with its text at its
place, and those around it are read as ever. What is known to be only bookkeeping is left out.

## Chat, Repository, Notifier

**Is a session a Chat?** What is said in it is, and what is done isn't: actions change while they run, text comes in pieces, and there is a state, a cost and something to allow.
Those who follow a Chat would have to be told of all that as messages. So Session is an interface of its own. A Chat could be made of one that runs, with what person and agent said; that
isn't built, as nothing needs it yet.

**Which session wrote a line** isn't the same question as who wrote it: a repository says who saved a version, and the session knows nothing of versions. The two meet in the text.
`writers.find(sessions, path, lines, told)` takes the lines as a Repository tells them, and finds the changes that put them into that file, not later than they were saved. Time alone would
be a guess. Several can have written the same, and then all are told; none is told for lines that are too short to say anything. What a command wrote isn't found.

**Being told when one waits**, on the phone, too, is an ordinary function over a Session and a Notifier (`waiting.notify`). Only who also has the Permissions can hand them in, and then the notification has "Allow" and
"Refuse", but "Allow" only where all that would be done can be read in it.

## How they are reached

| | Running | Saved |
|---|---|---|
| Claude Code | `claude -p` with JSON lines in both directions, as its SDK does | a file with lines of JSON for each session, which are a tree |
| Codex | `codex app-server`, JSON-RPC over lines, from its own description | the same, but a list |
| OpenCode | not built; it has a server and speaks ACP | SQLite |

- Claude Code's lines aren't described in any form that a program can read, so they are read by hand. Codex writes its own JSON Schema, and `lua/services/codex.lua` is made from that.
- **Claude Code starts with only the settings that it's handed** (`setting_sources`). The settings of a directory can allow things beforehand and run programs, and in this mode nobody is asked whether the
  directory is trusted. Codex starts in its own sandbox, for reading only, and asks for all else.
- What another program is writing is only opened for reading: a session in a file, and the database of OpenCode.

## Not built

OpenCode while it runs; Gemini CLI, Cline, Roo and exported chats; pictures and files in what is said to an agent; what an MCP server asks through the agent (it's refused, and a notice says so);
finding by what was said; choosing the model or the rights of a session while it runs; the patterns and corrections that normalize works out of many sessions.
