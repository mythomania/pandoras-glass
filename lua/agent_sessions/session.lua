-- Sessions with coding agents, such as Claude Code and Codex: programs that are told what to do in a directory, and run commands and change files there
-- (docs/agent-sessions.md).
--
--   Session: one conversation
--     key: which one of its program it is, also after a new start
--     about: as it was when the Session was told. title: nil if it has none yet. directory: where the agent works. changed_at: when something was last said or done
--     list_entries(told): what was said and done, the newest first. What somebody went back from isn't in it
--     find_usage(told): what it took of the service until now, with all that it delegated. input_tokens: with the cached ones. estimated_us_dollars: what the program says about that, and no bill; nil if it says
--       nothing. find_usage is nil where the program doesn't say how much it took
--     follow(follower): what happens from now on. nil where nobody can say
--     talk: nil for one that doesn't run here, or that is only for reading
--   Happening.discriminator: "added": entry. "changed": entry, as it is now: such as an action that is done. "writing": a piece of a text or thought that will be added once it's whole.
--     "state": only where it runs. Once at the beginning, too
--   State.discriminator: "idle": it waits to be told something. "working". "waiting": for somebody, and what for. "ended": it hears nothing any more
--   Talk: send_text(text, told): the Entry, once the agent has it. If it's working, it hears that in between, or where hears_while_working is false, it's "not now". stop_working(told): what it's doing now ends; done once it's idle. What
--       was done until then stays done. end_session(told): the program ends, and what it was doing. Where it's saved, one can go on with it. Without it, the program
--       goes on when this one ends, and Agent.list_running has it again
--   Entry: at_unix_seconds: nil if nobody says it. can_go_on_from: whether an Agent can go on from right after it. is_same_as(other): perhaps before or after it changed
--     is "text": by: "program": what the program added for the agent, which nobody said
--     is "thought"
--     is "action": does: what, as far as it's known by then. how: "running" (or waiting to be allowed), "done", "failed", "refused", "stopped", "unknown": it isn't said any more.
--       result: what the agent was told about it
--     is "notice": something that happened to the session itself. is_trouble: whether something went wrong
--     is "unknown": what this program doesn't understand: what it's called there, and all of it as it's written there
--   Doing.discriminator: "runs": a command. "changes": files, as far as it succeeds. "delegates": to a session of its own, nil if there is none to read. "other": name and given as the
--     agent wrote them
--   FileChange: path: as the agent said it, often from "/" on. is "written": the whole content, whether something was there or not. "edited": what went and what came instead, the
--     first in the file first; either can be "". "removed". "moved"
--   Wait.discriminator: "permission": what it wants to do. "question": answer(answers, told): for each question, in their order, what was chosen of it or said instead; nil if this is only for reading.
--       decline_to_answer(told): nobody will answer it, and the agent goes on without; nil where that can't be said
--
--   Permissions: follow_requests(follower): each that is open, those from before, too, and which aren't any more
--   Request: who_asks: nil: the session itself; else the one that it delegated to. why: what the agent or the program says about it, which can be wrong
--     refuse(why, told): the agent can go on, and is told why if hears_reason. ways_to_allow: all that there are, each as one that a person has to choose: allows_what: in words, what is
--       allowed and for how long, "" for just this once. is_only_once: nothing is allowed for later. allow_it(told). All fail if it isn't open any more, as when somebody else answered
--
--   SavedSessions: list_sessions(told): the last changed first. One that can't be read is a loss. find_one(key, told): the Session with this key, or nil if there is none
--   Agent: start_session(told). list_running(told): those that run now, or have ended by themselves and nobody has ended yet, also if they were started before this program was. One that
--       can't be talked with is a loss
--     go_on(session, told): nil where the agent can't do that. The same one if it runs already. It can fail for a session that is of another program, and that somebody else is talking to
--       with another program isn't always known: both would be told what the other says then
--     go_on_from(entry, told): a new session that knows all until then; the first stays as it is. nil where the agent can't do that
--
-- What is made of these:
--   session.only_reading(session) -> the same without `talk` and answers
--   session.describe(doing) -> a text for people, with all of what it does
--   session.source(tools, saved) -> a search.index_source Source of the same, for search.indexed_source
--   session.properties_of(session), session.findable(saved) -> for finding (docs/finding.md). It finds by title and directory, not by what was said
local finding = require("search.searchable")
local property = require("search.property")
local results = require("results")
local sources = require("search.index_source")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Written = { discriminator = "written", path = String, content = results.Content(String) }
--: Part = { old_text = results.Content(String), new_text = results.Content(String) }
--: FileEdited = { discriminator = "edited", path = String, parts = List(Part) }
--: FileRemoved = { discriminator = "removed", path = String }
--: FileMoved = { discriminator = "moved", path = String, to_path = String }
--: FileChange = OneOf(Written, FileEdited, FileRemoved, FileMoved)
--: Runs = { discriminator = "runs", command = results.Content(String), directory = Optional(String) }
--: Changes = { discriminator = "changes", files = List(FileChange) }
--: Delegates = { discriminator = "delegates", task = results.Content(String), session = Optional(Session) }
--: OtherDoing = { discriminator = "other", name = String, given = results.Content(String) }
--: Doing = OneOf(Runs, Changes, Delegates, OtherDoing)
--: Speaker = OneOf("person", "agent", "program")
--: How = OneOf("running", "done", "failed", "refused", "stopped", "unknown")
--: Text = { discriminator = "text", by = Speaker, text = results.Content(String), at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ Entry }, { Boolean }) }
--: Thought = { discriminator = "thought", text = results.Content(String), at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ Entry }, { Boolean }) }
--: Action = { discriminator = "action", does = Doing, how = How, result = Optional(results.Content(String)), at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ Entry }, { Boolean }) }
--: Notice = { discriminator = "notice", text = results.Content(String), is_trouble = Boolean, at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ Entry }, { Boolean }) }
--: Unknown = { discriminator = "unknown", called = String, text = results.Content(String), at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ Entry }, { Boolean }) }
--: Entry = OneOf(Text, Thought, Action, Notice, Unknown)
--: Choice = { text = results.Content(String), description = results.Content(String) }
--: Question = { text = results.Content(String), choices = List(Choice), can_choose_several = Boolean }
-- A Password, as an agent can ask for one: no log ever has it.
--: Chosen = { text = results.Confidential(String) }
--: WaitForPermission = { discriminator = "permission", does = Doing }
--: WaitForAnswer = { discriminator = "question", questions = List(Question), answer = Optional(Function({ List(List(Chosen)), results.ResultCallback(Nothing) }, { Running })), decline_to_answer = Optional(Function({ results.ResultCallback(Nothing) }, { Running })) }
--: Wait = OneOf(WaitForPermission, WaitForAnswer)
--: Idle = { discriminator = "idle" }
--: Working = { discriminator = "working" }
--: Waiting = { discriminator = "waiting", waits_for = List(Wait) }
--: Ended = { discriminator = "ended", why = String }
--: State = OneOf(Idle, Working, Waiting, Ended)
--: Added = { discriminator = "added", entry = Entry }
--: EntryChanged = { discriminator = "changed", entry = Entry }
--: Writing = { discriminator = "writing", is_thought = Boolean, piece = results.Content(String) }
--: StateChanged = { discriminator = "state", state = State }
--: Happening = OneOf(Added, EntryChanged, Writing, StateChanged)
--: About = { program_name = String, title = Optional(results.Content(String)), directory = Optional(String), model_name = Optional(String), started_at_unix_seconds = Optional(Number), changed_at_unix_seconds = Optional(Number) }
--: Usage = { input_tokens = Number, cached_input_tokens = Number, output_tokens = Number, estimated_us_dollars = Optional(Number) }
--: Talk = { hears_while_working = Boolean, send_text = Function({ results.Content(String), results.ResultCallback(Entry) }, { Running }), stop_working = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), end_session = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })) }
--: Session = { key = results.Key(String), about = About, list_entries = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Entry)) }, { Running })), find_usage = Optional(results.ReadOnly(Function({ results.ResultCallback(Usage) }, { Running }))), follow = Optional(results.ReadOnly(Function({ results.EventListener(Happening) }, { Running }))), talk = Optional(Talk) }
--: WayToAllow = { allows_what = String, is_only_once = Boolean, allow_it = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })) }
--: Request = { does = Doing, why = Optional(results.Content(String)), who_asks = Optional(String), is_same_as = Function({ Request }, { Boolean }), hears_reason = Boolean, ways_to_allow = List(WayToAllow), refuse = results.Idempotent(Function({ results.Content(String), results.ResultCallback(Nothing) }, { Running })) }
--: Asked = { discriminator = "asked", request = Request }
--: Settled = { discriminator = "settled", request = Request }
--: Asking = OneOf(Asked, Settled)
--: Permissions = { follow_requests = results.ReadOnly(Function({ results.EventListener(Asking) }, { Running })) }
--: SavedSessions = { list_sessions = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Session)) }, { Running })), find_one = results.ReadOnly(Function({ results.Key(String), results.ResultCallback(Optional(Session)) }, { Running })) }
--: Started = { session = Session, permissions = Permissions }
--: Agent = { start_session = Function({ results.ResultCallback(Started) }, { Running }), list_running = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Started)) }, { Running })), go_on = Optional(Function({ Session, results.ResultCallback(Started) }, { Running })), go_on_from = Optional(Function({ Entry, results.ResultCallback(Started) }, { Running })) }

local function without_answers(state)
	--: is(state, State)
	--: returns(State)
	if state.discriminator ~= "waiting" then return state end
	local all = {}
	--: is(all, List(Wait))
	for i, one in ipairs(state.waits_for) do
		all[i] = one.discriminator == "question" and { discriminator = "question", questions = one.questions } or one
	end
	return { discriminator = "waiting", waits_for = all }
end

function M.only_reading(session)
	--: is(session, Session)
	--: returns(Session)
	local follow = session.follow
	return { key = session.key, about = session.about, list_entries = session.list_entries, find_usage = session.find_usage, follow = follow and function(follower)
		--: is(follower, results.EventListener(Happening))
		return follow({ on_started = follower.on_started, on_interrupted = follower.on_interrupted, on_event = function(happening)
			--: is(happening, Happening)
			if happening.discriminator == "state" then follower.on_event({ discriminator = "state", state = without_answers(happening.state) }) else follower.on_event(happening) end
		end })
	end }
end

local function each_line(text, before)
	--: is(text, String)
	--: is(before, String)
	--: returns(String)
	if text == "" then return "" end
	return before .. text:gsub("\n$", ""):gsub("\n", "\n" .. before) .. "\n"
end

function M.describe(doing)
	--: is(doing, Doing)
	--: returns(String)
	if doing.discriminator == "runs" then return doing.command .. (doing.directory and "\nin " .. doing.directory or "") end
	if doing.discriminator == "delegates" then return "delegate: " .. doing.task end
	if doing.discriminator == "other" then return doing.name .. " " .. doing.given end
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(doing.files) do
		if one.discriminator == "written" then all[#all + 1] = "write " .. one.path .. "\n" .. each_line(one.content, "+")
		elseif one.discriminator == "removed" then all[#all + 1] = "remove " .. one.path
		elseif one.discriminator == "moved" then all[#all + 1] = "move " .. one.path .. " to " .. one.to_path
		else
			local text = "edit " .. one.path .. "\n"
			for _, part in ipairs(one.parts) do text = text .. each_line(part.old_text, "-") .. each_line(part.new_text, "+") end
			all[#all + 1] = text
		end
	end
	return (table.concat(all, "\n"):gsub("\n$", ""))
end

function M.properties_of(session)
	--: is(session, Session)
	--: returns(List(property.Property))
	local about, all = session.about, {}
	--: is(all, List(property.Property))
	if about.title then all[#all + 1] = property.create_title_property(about.title) end
	if about.directory then all[#all + 1] = { discriminator = "text", name = "directory", text = about.directory } end
	all[#all + 1] = { discriminator = "text", name = "program", text = about.program_name }
	local at = about.changed_at_unix_seconds
	if at then all[#all + 1] = { discriminator = "time", name = "changed", unix_seconds = at } end
	return all
end

function M.findable(saved)
	--: is(saved, SavedSessions)
	--: returns(finding.SearchableSource(Session))
	return finding.create_searchable_from_list(saved.list_sessions, M.properties_of)
end

function M.source(tools, saved)
	--: is(tools, results.EventLoop); is(saved, SavedSessions)
	--: returns(sources.IndexSource(Session))
	return sources.create_index_source_from_list({ event_loop = tools, list_all_items = saved.list_sessions, get_key = function(session) return session.key end, find_item_by_key = saved.find_one, properties_from_item = M.properties_of, subscribe_to_item_changes = nil, check_interval_ms = sources.DEFAULT_CHECK_INTERVAL_MS })
end

return M
