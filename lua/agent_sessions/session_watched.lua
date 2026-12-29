-- From lua/agent_sessions/session.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local session = require("agent_sessions.session")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("About.title", "Action.result", "Choice.description", "Choice.text", "Delegates.task", "Notice.text", "OtherDoing.given", "Part.new_text", "Part.old_text", "Question.text", "Request.refuse", "Request.why", "Runs.command", "Talk.send_text", "Text.text", "Thought.text", "Unknown.text", "Writing.piece", "Written.content")
--: Written = { is = "written", path = String, content = watching.Content }
--: Part = { old_text = watching.Content, new_text = watching.Content }
--: FileEdited = { is = "edited", path = String, parts = List(Part) }
--: FileChange = OneOf(Written, FileEdited, session.FileRemoved, session.FileMoved)
--: Runs = { is = "runs", command = watching.Content, directory = Optional(String) }
--: Changes = { is = "changes", files = List(FileChange) }
--: Delegates = { is = "delegates", task = watching.Content, session = Optional(Session) }
--: OtherDoing = { is = "other", name = String, given = watching.Content }
--: Doing = OneOf(Runs, Changes, Delegates, OtherDoing)
--: Text = { is = "text", by = session.Speaker, text = watching.Content, at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Thought = { is = "thought", text = watching.Content, at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Action = { is = "action", does = Doing, how = session.How, result = Optional(watching.Content), at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Notice = { is = "notice", text = watching.Content, is_trouble = Boolean, at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Unknown = { is = "unknown", called = String, text = watching.Content, at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Entry = OneOf(Text, Thought, Action, Notice, Unknown)
--: Choice = { text = watching.Content, description = watching.Content }
--: Question = { text = watching.Content, choices = List(Choice), can_choose_several = Boolean }
--: Chosen = {  }
--: WaitForPermission = { is = "permission", does = Doing }
--: WaitForAnswer = { is = "question", questions = List(Question), answer = Optional(Function({ List(List(session.Chosen)), results.Told(results.Nothing) }, { results.Running })), decline_to_answer = Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }
--: Wait = OneOf(WaitForPermission, WaitForAnswer)
--: Waiting = { is = "waiting", waits_for = List(Wait) }
--: State = OneOf(session.Idle, session.Working, Waiting, session.Ended)
--: Added = { is = "added", entry = Entry }
--: EntryChanged = { is = "changed", entry = Entry }
--: Writing = { is = "writing", is_thought = Boolean, piece = watching.Content }
--: StateChanged = { is = "state", state = State }
--: Happening = OneOf(Added, EntryChanged, Writing, StateChanged)
--: About = { program_name = String, title = Optional(watching.Content), directory = Optional(String), model_name = Optional(String), started_at_unix_seconds = Optional(Number), changed_at_unix_seconds = Optional(Number) }
--: Session = { key = String, about = About, list_entries = Function({ results.Told(results.Part(session.Entry)) }, { results.Running }), find_usage = Optional(Function({ results.Told(session.Usage) }, { results.Running })), follow = Optional(Function({ results.Follower(session.Happening) }, { results.Running })), talk = Optional(session.Talk) }
--: Request = { does = Doing, why = Optional(watching.Content), who_asks = Optional(String), is_same_as = Function({ session.Request }, { Boolean }), hears_reason = Boolean, ways_to_allow = List(session.WayToAllow), refuse = Function({ results.Content(String), results.Told(results.Nothing) }, { results.Running }) }
--: Asked = { is = "asked", request = Request }
--: Settled = { is = "settled", request = Request }
--: Asking = OneOf(Asked, Settled)
--: Started = { session = Session, permissions = session.Permissions }
--: WaitForAnswer_answer = { does = "session.WaitForAnswer.answer", on = WaitForAnswer, given = List(List(Chosen)), result = Optional(results.Result(results.Nothing)) }
--: WaitForAnswer_decline_to_answer = { does = "session.WaitForAnswer.decline_to_answer", on = WaitForAnswer, result = Optional(results.Result(results.Nothing)) }
--: Talk_send_text = { does = "session.Talk.send_text", on = session.Talk, given = watching.Content, result = Optional(results.Result(Entry)) }
--: Talk_stop_working = { does = "session.Talk.stop_working", on = session.Talk, result = Optional(results.Result(results.Nothing)) }
--: Talk_end_session = { does = "session.Talk.end_session", on = session.Talk, result = Optional(results.Result(results.Nothing)) }
--: Session_list_entries = { does = "session.Session.list_entries", on = Session, part = Number, result = Optional(results.Result(watching.SomeOf(Entry))) }
--: Session_find_usage = { does = "session.Session.find_usage", on = Session, result = Optional(results.Result(session.Usage)) }
--: Session_follow = { does = "session.Session.follow", on = Session, heard = Optional(watching.Heard(Happening)) }
--: WayToAllow_allow_it = { does = "session.WayToAllow.allow_it", on = session.WayToAllow, result = Optional(results.Result(results.Nothing)) }
--: Request_refuse = { does = "session.Request.refuse", on = Request, given = watching.Content, result = Optional(results.Result(results.Nothing)) }
--: Permissions_follow_requests = { does = "session.Permissions.follow_requests", on = session.Permissions, heard = Optional(watching.Heard(Asking)) }
--: SavedSessions_list_sessions = { does = "session.SavedSessions.list_sessions", on = session.SavedSessions, part = Number, result = Optional(results.Result(watching.SomeOf(Session))) }
--: SavedSessions_find_one = { does = "session.SavedSessions.find_one", on = session.SavedSessions, given = String, result = Optional(results.Result(Optional(Session))) }
--: Agent_start_session = { does = "session.Agent.start_session", on = session.Agent, result = Optional(results.Result(Started)) }
--: Agent_list_running = { does = "session.Agent.list_running", on = session.Agent, part = Number, result = Optional(results.Result(watching.SomeOf(Started))) }
--: Agent_go_on = { does = "session.Agent.go_on", on = session.Agent, given = Session, result = Optional(results.Result(Started)) }
--: Agent_go_on_from = { does = "session.Agent.go_on_from", on = session.Agent, given = Entry, result = Optional(results.Result(Started)) }
--: Call = OneOf(WaitForAnswer_answer, WaitForAnswer_decline_to_answer, Talk_send_text, Talk_stop_working, Talk_end_session, Session_list_entries, Session_find_usage, Session_follow, WayToAllow_allow_it, Request_refuse, Permissions_follow_requests, SavedSessions_list_sessions, SavedSessions_find_one, Agent_start_session, Agent_list_running, Agent_go_on, Agent_go_on_from)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Text = Optional(Function({ Text }, {})), Thought = Optional(Function({ Thought }, {})), Action = Optional(Function({ Action }, {})), Notice = Optional(Function({ Notice }, {})), Unknown = Optional(Function({ Unknown }, {})), WaitForAnswer = Optional(Function({ WaitForAnswer }, {})), Talk = Optional(Function({ session.Talk }, {})), Session = Optional(Function({ Session }, {})), WayToAllow = Optional(Function({ session.WayToAllow }, {})), Request = Optional(Function({ Request }, {})), Permissions = Optional(Function({ session.Permissions }, {})), SavedSessions = Optional(Function({ session.SavedSessions }, {})), Agent = Optional(Function({ session.Agent }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Text_originals = weak_map() --: is(Text_originals, Map(session.Text, session.Text))
local Thought_originals = weak_map() --: is(Thought_originals, Map(session.Thought, session.Thought))
local Action_originals = weak_map() --: is(Action_originals, Map(session.Action, session.Action))
local Notice_originals = weak_map() --: is(Notice_originals, Map(session.Notice, session.Notice))
local Unknown_originals = weak_map() --: is(Unknown_originals, Map(session.Unknown, session.Unknown))
local WaitForAnswer_originals = weak_map() --: is(WaitForAnswer_originals, Map(session.WaitForAnswer, session.WaitForAnswer))
local Talk_originals = weak_map() --: is(Talk_originals, Map(session.Talk, session.Talk))
local Session_originals = weak_map() --: is(Session_originals, Map(session.Session, session.Session))
local WayToAllow_originals = weak_map() --: is(WayToAllow_originals, Map(session.WayToAllow, session.WayToAllow))
local Request_originals = weak_map() --: is(Request_originals, Map(session.Request, session.Request))
local Permissions_originals = weak_map() --: is(Permissions_originals, Map(session.Permissions, session.Permissions))
local SavedSessions_originals = weak_map() --: is(SavedSessions_originals, Map(session.SavedSessions, session.SavedSessions))
local Agent_originals = weak_map() --: is(Agent_originals, Map(session.Agent, session.Agent))
local Text_whole = weak_map() --: is(Text_whole, Map(Text, session.Text))
local Thought_whole = weak_map() --: is(Thought_whole, Map(Thought, session.Thought))
local Action_whole = weak_map() --: is(Action_whole, Map(Action, session.Action))
local Notice_whole = weak_map() --: is(Notice_whole, Map(Notice, session.Notice))
local Unknown_whole = weak_map() --: is(Unknown_whole, Map(Unknown, session.Unknown))
local WaitForAnswer_whole = weak_map() --: is(WaitForAnswer_whole, Map(WaitForAnswer, session.WaitForAnswer))
local Session_whole = weak_map() --: is(Session_whole, Map(Session, session.Session))
local Request_whole = weak_map() --: is(Request_whole, Map(Request, session.Request))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Written(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Written)
		local own = { is = "written", path = value.path, content = watching.content(keeps(watcher, "Written.content")).note(value.content) } --: is(own, Written)
		return own
	end
	--: is_function(note, { session.Written }, { Written })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Written, { Watcher }, { watching.Kind(session.Written, Written) })
function texts.Written(value)
	--: is(value, Written)
	return watching.fields("Written", watching.field("path", watching.quoted(value.path)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.Part(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Part)
		local own = { old_text = watching.content(keeps(watcher, "Part.old_text")).note(value.old_text), new_text = watching.content(keeps(watcher, "Part.new_text")).note(value.new_text) } --: is(own, Part)
		return own
	end
	--: is_function(note, { session.Part }, { Part })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Part, { Watcher }, { watching.Kind(session.Part, Part) })
function texts.Part(value)
	--: is(value, Part)
	return watching.fields("Part", watching.field("old_text", watching.content_text(value.old_text)) .. watching.field("new_text", watching.content_text(value.new_text)))
end

function kinds.FileEdited(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.FileEdited)
		local own = { is = "edited", path = value.path, parts = watching.list(kinds.Part(watcher)).note(value.parts) } --: is(own, FileEdited)
		return own
	end
	--: is_function(note, { session.FileEdited }, { FileEdited })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.FileEdited, { Watcher }, { watching.Kind(session.FileEdited, FileEdited) })
function texts.FileEdited(value)
	--: is(value, FileEdited)
	return watching.fields("FileEdited", watching.field("path", watching.quoted(value.path)) .. watching.field("parts", watching.list_text(texts.Part)(value.parts)))
end

function kinds.FileRemoved(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.FileRemoved, { Watcher }, { watching.Kind(session.FileRemoved, session.FileRemoved) })
function texts.FileRemoved(value)
	--: is(value, session.FileRemoved)
	return watching.fields("FileRemoved", watching.field("path", watching.quoted(value.path)))
end

function kinds.FileMoved(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.FileMoved, { Watcher }, { watching.Kind(session.FileMoved, session.FileMoved) })
function texts.FileMoved(value)
	--: is(value, session.FileMoved)
	return watching.fields("FileMoved", watching.field("path", watching.quoted(value.path)) .. watching.field("to_path", watching.quoted(value.to_path)))
end

function kinds.FileChange(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.FileChange)
		if value.is == "written" then return kinds.Written(watcher).note(value)
		elseif value.is == "edited" then return kinds.FileEdited(watcher).note(value)
		elseif value.is == "removed" then return kinds.FileRemoved(watcher).note(value)
		else return kinds.FileMoved(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.FileChange, { Watcher }, { watching.Kind(session.FileChange, FileChange) })
function texts.FileChange(value)
	--: is(value, FileChange)
		if value.is == "written" then return texts.Written(value)
		elseif value.is == "edited" then return texts.FileEdited(value)
		elseif value.is == "removed" then return texts.FileRemoved(value)
		else return texts.FileMoved(value) end
end

function kinds.Runs(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Runs)
		local own = { is = "runs", command = watching.content(keeps(watcher, "Runs.command")).note(value.command), directory = value.directory } --: is(own, Runs)
		return own
	end
	--: is_function(note, { session.Runs }, { Runs })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Runs, { Watcher }, { watching.Kind(session.Runs, Runs) })
function texts.Runs(value)
	--: is(value, Runs)
	return watching.fields("Runs", watching.field("command", watching.content_text(value.command)) .. watching.field("directory", watching.optional_text(watching.quoted)(value.directory)))
end

function kinds.Changes(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Changes)
		local own = { is = "changes", files = watching.list(kinds.FileChange(watcher)).note(value.files) } --: is(own, Changes)
		return own
	end
	--: is_function(note, { session.Changes }, { Changes })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Changes, { Watcher }, { watching.Kind(session.Changes, Changes) })
function texts.Changes(value)
	--: is(value, Changes)
	return watching.fields("Changes", watching.field("files", watching.list_text(texts.FileChange)(value.files)))
end

function kinds.Delegates(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Delegates)
		local own = { is = "delegates", task = watching.content(keeps(watcher, "Delegates.task")).note(value.task), session = watching.optional(kinds.Session(watcher)).note(value.session) } --: is(own, Delegates)
		return own
	end
	--: is_function(note, { session.Delegates }, { Delegates })
	local function unwrap(value)
		--: is(value, session.Delegates)
		return { is = "delegates", task = value.task, session = watching.optional(kinds.Session(watcher)).unwrap(value.session) }
	end
	--: is_function(unwrap, { session.Delegates }, { session.Delegates })
	local function wrap(value)
		--: is(value, session.Delegates)
		return {
			is = "delegates",
			task = value.task,
			session = watching.optional(kinds.Session(watcher)).wrap(value.session),
		}
	end
	--: is_function(wrap, { session.Delegates }, { session.Delegates })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Delegates, { Watcher }, { watching.Kind(session.Delegates, Delegates) })
function texts.Delegates(value)
	--: is(value, Delegates)
	return watching.fields("Delegates", watching.field("task", watching.content_text(value.task)) .. watching.field("session", watching.optional_text(texts.Session)(value.session)))
end
function walks.Delegates(value, visitor)
	--: is(value, Delegates)
	--: is(visitor, Visitor)
	watching.walk_optional(walks.Session)(value.session, visitor)
end

function kinds.OtherDoing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.OtherDoing)
		local own = { is = "other", name = value.name, given = watching.content(keeps(watcher, "OtherDoing.given")).note(value.given) } --: is(own, OtherDoing)
		return own
	end
	--: is_function(note, { session.OtherDoing }, { OtherDoing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.OtherDoing, { Watcher }, { watching.Kind(session.OtherDoing, OtherDoing) })
function texts.OtherDoing(value)
	--: is(value, OtherDoing)
	return watching.fields("OtherDoing", watching.field("name", watching.quoted(value.name)) .. watching.field("given", watching.content_text(value.given)))
end

function kinds.Doing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Doing)
		if value.is == "runs" then return kinds.Runs(watcher).note(value)
		elseif value.is == "changes" then return kinds.Changes(watcher).note(value)
		elseif value.is == "delegates" then return kinds.Delegates(watcher).note(value)
		else return kinds.OtherDoing(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, session.Doing)
		if value.is == "runs" then return kinds.Runs(watcher).unwrap(value)
		elseif value.is == "changes" then return kinds.Changes(watcher).unwrap(value)
		elseif value.is == "delegates" then return kinds.Delegates(watcher).unwrap(value)
		else return kinds.OtherDoing(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Doing)
		if value.is == "runs" then return kinds.Runs(watcher).wrap(value)
		elseif value.is == "changes" then return kinds.Changes(watcher).wrap(value)
		elseif value.is == "delegates" then return kinds.Delegates(watcher).wrap(value)
		else return kinds.OtherDoing(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Doing, { Watcher }, { watching.Kind(session.Doing, Doing) })
function texts.Doing(value)
	--: is(value, Doing)
		if value.is == "runs" then return texts.Runs(value)
		elseif value.is == "changes" then return texts.Changes(value)
		elseif value.is == "delegates" then return texts.Delegates(value)
		else return texts.OtherDoing(value) end
end
function walks.Doing(value, visitor)
	--: is(value, Doing)
	--: is(visitor, Visitor)
		if value.is == "runs" then return
		elseif value.is == "changes" then return
		elseif value.is == "delegates" then walks.Delegates(value, visitor)
		else return end
end

function kinds.Speaker(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Speaker, { Watcher }, { watching.Kind(session.Speaker, session.Speaker) })
function texts.Speaker(value)
	--: is(value, session.Speaker)
	return watching.quoted(value)
end

function kinds.How(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.How, { Watcher }, { watching.Kind(session.How, session.How) })
function texts.How(value)
	--: is(value, session.How)
	return watching.quoted(value)
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Text)
		local own = { is = "text", by = value.by, text = watching.content(keeps(watcher, "Text.text")).note(value.text), at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Text)
		if keeps(watcher, "Text.text") then Text_whole[own] = value end
		return own
	end
	--: is_function(note, { session.Text }, { Text })
	local function unwrap(value)
		--: is(value, session.Text)
		return Text_originals[value] or value
	end
	--: is_function(unwrap, { session.Text }, { session.Text })
	local function wrap(value)
		--: is(value, session.Text)
		local kept = {} --: is(kept, List(session.Text))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			is = "text",
			by = value.by,
			text = value.text,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = watching.compared(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Text)
		kept[1] = wrapped
		Text_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Text }, { session.Text })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Text, { Watcher }, { watching.Kind(session.Text, Text) })
function texts.Text(value)
	--: is(value, Text)
	return watching.fields("Text", watching.field("by", texts.Speaker(value.by)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("at_unix_seconds", watching.optional_text(watching.number_text)(value.at_unix_seconds)) .. watching.field("can_go_on_from", watching.boolean_text(value.can_go_on_from)))
end
function walks.Text(value, visitor)
	--: is(value, Text)
	--: is(visitor, Visitor)
	local take = visitor.Text
	if take then take(value) end
end

function kinds.Thought(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Thought)
		local own = { is = "thought", text = watching.content(keeps(watcher, "Thought.text")).note(value.text), at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Thought)
		if keeps(watcher, "Thought.text") then Thought_whole[own] = value end
		return own
	end
	--: is_function(note, { session.Thought }, { Thought })
	local function unwrap(value)
		--: is(value, session.Thought)
		return Thought_originals[value] or value
	end
	--: is_function(unwrap, { session.Thought }, { session.Thought })
	local function wrap(value)
		--: is(value, session.Thought)
		local kept = {} --: is(kept, List(session.Thought))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			is = "thought",
			text = value.text,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = watching.compared(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Thought)
		kept[1] = wrapped
		Thought_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Thought }, { session.Thought })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Thought, { Watcher }, { watching.Kind(session.Thought, Thought) })
function texts.Thought(value)
	--: is(value, Thought)
	return watching.fields("Thought", watching.field("text", watching.content_text(value.text)) .. watching.field("at_unix_seconds", watching.optional_text(watching.number_text)(value.at_unix_seconds)) .. watching.field("can_go_on_from", watching.boolean_text(value.can_go_on_from)))
end
function walks.Thought(value, visitor)
	--: is(value, Thought)
	--: is(visitor, Visitor)
	local take = visitor.Thought
	if take then take(value) end
end

function kinds.Action(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Action)
		local own = { is = "action", does = kinds.Doing(watcher).note(value.does), how = value.how, result = watching.optional(watching.content(keeps(watcher, "Action.result"))).note(value.result), at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Action)
		if keeps(watcher, "About.title") and keeps(watcher, "Action.result") and keeps(watcher, "Delegates.task") and keeps(watcher, "OtherDoing.given") and keeps(watcher, "Part.new_text") and keeps(watcher, "Part.old_text") and keeps(watcher, "Runs.command") and keeps(watcher, "Written.content") then Action_whole[own] = value end
		return own
	end
	--: is_function(note, { session.Action }, { Action })
	local function unwrap(value)
		--: is(value, session.Action)
		return Action_originals[value] or value
	end
	--: is_function(unwrap, { session.Action }, { session.Action })
	local function wrap(value)
		--: is(value, session.Action)
		local kept = {} --: is(kept, List(session.Action))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			is = "action",
			does = kinds.Doing(watcher).wrap(value.does),
			how = value.how,
			result = value.result,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = watching.compared(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Action)
		kept[1] = wrapped
		Action_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Action }, { session.Action })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Action, { Watcher }, { watching.Kind(session.Action, Action) })
function texts.Action(value)
	--: is(value, Action)
	return watching.fields("Action", watching.field("does", texts.Doing(value.does)) .. watching.field("how", texts.How(value.how)) .. watching.field("result", watching.optional_text(watching.content_text)(value.result)) .. watching.field("at_unix_seconds", watching.optional_text(watching.number_text)(value.at_unix_seconds)) .. watching.field("can_go_on_from", watching.boolean_text(value.can_go_on_from)))
end
function walks.Action(value, visitor)
	--: is(value, Action)
	--: is(visitor, Visitor)
	local take = visitor.Action
	if take then take(value) end
	walks.Doing(value.does, visitor)
end

function kinds.Notice(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Notice)
		local own = { is = "notice", text = watching.content(keeps(watcher, "Notice.text")).note(value.text), is_trouble = value.is_trouble, at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Notice)
		if keeps(watcher, "Notice.text") then Notice_whole[own] = value end
		return own
	end
	--: is_function(note, { session.Notice }, { Notice })
	local function unwrap(value)
		--: is(value, session.Notice)
		return Notice_originals[value] or value
	end
	--: is_function(unwrap, { session.Notice }, { session.Notice })
	local function wrap(value)
		--: is(value, session.Notice)
		local kept = {} --: is(kept, List(session.Notice))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			is = "notice",
			text = value.text,
			is_trouble = value.is_trouble,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = watching.compared(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Notice)
		kept[1] = wrapped
		Notice_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Notice }, { session.Notice })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Notice, { Watcher }, { watching.Kind(session.Notice, Notice) })
function texts.Notice(value)
	--: is(value, Notice)
	return watching.fields("Notice", watching.field("text", watching.content_text(value.text)) .. watching.field("is_trouble", watching.boolean_text(value.is_trouble)) .. watching.field("at_unix_seconds", watching.optional_text(watching.number_text)(value.at_unix_seconds)) .. watching.field("can_go_on_from", watching.boolean_text(value.can_go_on_from)))
end
function walks.Notice(value, visitor)
	--: is(value, Notice)
	--: is(visitor, Visitor)
	local take = visitor.Notice
	if take then take(value) end
end

function kinds.Unknown(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Unknown)
		local own = { is = "unknown", called = value.called, text = watching.content(keeps(watcher, "Unknown.text")).note(value.text), at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Unknown)
		if keeps(watcher, "Unknown.text") then Unknown_whole[own] = value end
		return own
	end
	--: is_function(note, { session.Unknown }, { Unknown })
	local function unwrap(value)
		--: is(value, session.Unknown)
		return Unknown_originals[value] or value
	end
	--: is_function(unwrap, { session.Unknown }, { session.Unknown })
	local function wrap(value)
		--: is(value, session.Unknown)
		local kept = {} --: is(kept, List(session.Unknown))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			is = "unknown",
			called = value.called,
			text = value.text,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = watching.compared(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Unknown)
		kept[1] = wrapped
		Unknown_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Unknown }, { session.Unknown })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Unknown, { Watcher }, { watching.Kind(session.Unknown, Unknown) })
function texts.Unknown(value)
	--: is(value, Unknown)
	return watching.fields("Unknown", watching.field("called", watching.quoted(value.called)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("at_unix_seconds", watching.optional_text(watching.number_text)(value.at_unix_seconds)) .. watching.field("can_go_on_from", watching.boolean_text(value.can_go_on_from)))
end
function walks.Unknown(value, visitor)
	--: is(value, Unknown)
	--: is(visitor, Visitor)
	local take = visitor.Unknown
	if take then take(value) end
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Entry)
		if value.is == "text" then return kinds.Text(watcher).note(value)
		elseif value.is == "thought" then return kinds.Thought(watcher).note(value)
		elseif value.is == "action" then return kinds.Action(watcher).note(value)
		elseif value.is == "notice" then return kinds.Notice(watcher).note(value)
		else return kinds.Unknown(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, session.Entry)
		if value.is == "text" then return kinds.Text(watcher).unwrap(value)
		elseif value.is == "thought" then return kinds.Thought(watcher).unwrap(value)
		elseif value.is == "action" then return kinds.Action(watcher).unwrap(value)
		elseif value.is == "notice" then return kinds.Notice(watcher).unwrap(value)
		else return kinds.Unknown(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Entry)
		if value.is == "text" then return kinds.Text(watcher).wrap(value)
		elseif value.is == "thought" then return kinds.Thought(watcher).wrap(value)
		elseif value.is == "action" then return kinds.Action(watcher).wrap(value)
		elseif value.is == "notice" then return kinds.Notice(watcher).wrap(value)
		else return kinds.Unknown(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Entry, { Watcher }, { watching.Kind(session.Entry, Entry) })
function texts.Entry(value)
	--: is(value, Entry)
		if value.is == "text" then return texts.Text(value)
		elseif value.is == "thought" then return texts.Thought(value)
		elseif value.is == "action" then return texts.Action(value)
		elseif value.is == "notice" then return texts.Notice(value)
		else return texts.Unknown(value) end
end
function walks.Entry(value, visitor)
	--: is(value, Entry)
	--: is(visitor, Visitor)
		if value.is == "text" then walks.Text(value, visitor)
		elseif value.is == "thought" then walks.Thought(value, visitor)
		elseif value.is == "action" then walks.Action(value, visitor)
		elseif value.is == "notice" then walks.Notice(value, visitor)
		else walks.Unknown(value, visitor) end
end

function kinds.Choice(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Choice)
		local own = { text = watching.content(keeps(watcher, "Choice.text")).note(value.text), description = watching.content(keeps(watcher, "Choice.description")).note(value.description) } --: is(own, Choice)
		return own
	end
	--: is_function(note, { session.Choice }, { Choice })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Choice, { Watcher }, { watching.Kind(session.Choice, Choice) })
function texts.Choice(value)
	--: is(value, Choice)
	return watching.fields("Choice", watching.field("text", watching.content_text(value.text)) .. watching.field("description", watching.content_text(value.description)))
end

function kinds.Question(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Question)
		local own = { text = watching.content(keeps(watcher, "Question.text")).note(value.text), choices = watching.list(kinds.Choice(watcher)).note(value.choices), can_choose_several = value.can_choose_several } --: is(own, Question)
		return own
	end
	--: is_function(note, { session.Question }, { Question })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Question, { Watcher }, { watching.Kind(session.Question, Question) })
function texts.Question(value)
	--: is(value, Question)
	return watching.fields("Question", watching.field("text", watching.content_text(value.text)) .. watching.field("choices", watching.list_text(texts.Choice)(value.choices)) .. watching.field("can_choose_several", watching.boolean_text(value.can_choose_several)))
end

function kinds.Chosen(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Chosen)
		local own = {  } --: is(own, Chosen)
		return own
	end
	--: is_function(note, { session.Chosen }, { Chosen })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Chosen, { Watcher }, { watching.Kind(session.Chosen, Chosen) })
function texts.Chosen(_)
	--: is(_, Chosen)
	return "Chosen"
end

function kinds.WaitForPermission(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.WaitForPermission)
		local own = { is = "permission", does = kinds.Doing(watcher).note(value.does) } --: is(own, WaitForPermission)
		return own
	end
	--: is_function(note, { session.WaitForPermission }, { WaitForPermission })
	local function unwrap(value)
		--: is(value, session.WaitForPermission)
		return { is = "permission", does = kinds.Doing(watcher).unwrap(value.does) }
	end
	--: is_function(unwrap, { session.WaitForPermission }, { session.WaitForPermission })
	local function wrap(value)
		--: is(value, session.WaitForPermission)
		return {
			is = "permission",
			does = kinds.Doing(watcher).wrap(value.does),
		}
	end
	--: is_function(wrap, { session.WaitForPermission }, { session.WaitForPermission })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.WaitForPermission, { Watcher }, { watching.Kind(session.WaitForPermission, WaitForPermission) })
function texts.WaitForPermission(value)
	--: is(value, WaitForPermission)
	return watching.fields("WaitForPermission", watching.field("does", texts.Doing(value.does)))
end
function walks.WaitForPermission(value, visitor)
	--: is(value, WaitForPermission)
	--: is(visitor, Visitor)
	walks.Doing(value.does, visitor)
end

function kinds.WaitForAnswer(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.WaitForAnswer)
		local own = { is = "question", questions = watching.list(kinds.Question(watcher)).note(value.questions), answer = value.answer, decline_to_answer = value.decline_to_answer } --: is(own, WaitForAnswer)
		if keeps(watcher, "Choice.description") and keeps(watcher, "Choice.text") and keeps(watcher, "Question.text") then WaitForAnswer_whole[own] = value end
		return own
	end
	--: is_function(note, { session.WaitForAnswer }, { WaitForAnswer })
	local function unwrap(value)
		--: is(value, session.WaitForAnswer)
		return WaitForAnswer_originals[value] or value
	end
	--: is_function(unwrap, { session.WaitForAnswer }, { session.WaitForAnswer })
	local function wrap(value)
		--: is(value, session.WaitForAnswer)
		local own_answer = value.answer
		local own_decline_to_answer = value.decline_to_answer
		local kept = {} --: is(kept, List(session.WaitForAnswer))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			is = "question",
			questions = value.questions,
			answer = own_answer and function(given, told)
			local given_noted = watching.list(watching.list(kinds.Chosen(watcher))).note(given)
			return watching.called(function(own_told) return own_answer(watching.list(watching.list(kinds.Chosen(watcher))).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "session.WaitForAnswer.answer", on = on(), given = given_noted, result = result } --: is(call, WaitForAnswer_answer)
				return call
			end)(told)
		end or nil,
			decline_to_answer = own_decline_to_answer and watching.called(own_decline_to_answer, watching.nothing, watcher.began, function(result)
				local call = { does = "session.WaitForAnswer.decline_to_answer", on = on(), result = result } --: is(call, WaitForAnswer_decline_to_answer)
				return call
			end) or nil,
		} --: is(wrapped, session.WaitForAnswer)
		kept[1] = wrapped
		WaitForAnswer_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.WaitForAnswer }, { session.WaitForAnswer })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.WaitForAnswer, { Watcher }, { watching.Kind(session.WaitForAnswer, WaitForAnswer) })
function texts.WaitForAnswer(value)
	--: is(value, WaitForAnswer)
	return watching.fields("WaitForAnswer", watching.field("questions", watching.list_text(texts.Question)(value.questions)))
end
function walks.WaitForAnswer(value, visitor)
	--: is(value, WaitForAnswer)
	--: is(visitor, Visitor)
	local take = visitor.WaitForAnswer
	if take then take(value) end
end

function kinds.Wait(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Wait)
		if value.is == "permission" then return kinds.WaitForPermission(watcher).note(value)
		else return kinds.WaitForAnswer(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, session.Wait)
		if value.is == "permission" then return kinds.WaitForPermission(watcher).unwrap(value)
		else return kinds.WaitForAnswer(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Wait)
		if value.is == "permission" then return kinds.WaitForPermission(watcher).wrap(value)
		else return kinds.WaitForAnswer(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Wait, { Watcher }, { watching.Kind(session.Wait, Wait) })
function texts.Wait(value)
	--: is(value, Wait)
		if value.is == "permission" then return texts.WaitForPermission(value)
		else return texts.WaitForAnswer(value) end
end
function walks.Wait(value, visitor)
	--: is(value, Wait)
	--: is(visitor, Visitor)
		if value.is == "permission" then walks.WaitForPermission(value, visitor)
		else walks.WaitForAnswer(value, visitor) end
end

function kinds.Idle(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Idle, { Watcher }, { watching.Kind(session.Idle, session.Idle) })
function texts.Idle(_)
	--: is(_, session.Idle)
	return "Idle"
end

function kinds.Working(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Working, { Watcher }, { watching.Kind(session.Working, session.Working) })
function texts.Working(_)
	--: is(_, session.Working)
	return "Working"
end

function kinds.Waiting(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Waiting)
		local own = { is = "waiting", waits_for = watching.list(kinds.Wait(watcher)).note(value.waits_for) } --: is(own, Waiting)
		return own
	end
	--: is_function(note, { session.Waiting }, { Waiting })
	local function unwrap(value)
		--: is(value, session.Waiting)
		return { is = "waiting", waits_for = watching.list(kinds.Wait(watcher)).unwrap(value.waits_for) }
	end
	--: is_function(unwrap, { session.Waiting }, { session.Waiting })
	local function wrap(value)
		--: is(value, session.Waiting)
		return {
			is = "waiting",
			waits_for = watching.list(kinds.Wait(watcher)).wrap(value.waits_for),
		}
	end
	--: is_function(wrap, { session.Waiting }, { session.Waiting })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Waiting, { Watcher }, { watching.Kind(session.Waiting, Waiting) })
function texts.Waiting(value)
	--: is(value, Waiting)
	return watching.fields("Waiting", watching.field("waits_for", watching.list_text(texts.Wait)(value.waits_for)))
end
function walks.Waiting(value, visitor)
	--: is(value, Waiting)
	--: is(visitor, Visitor)
	watching.walk_list(walks.Wait)(value.waits_for, visitor)
end

function kinds.Ended(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Ended, { Watcher }, { watching.Kind(session.Ended, session.Ended) })
function texts.Ended(value)
	--: is(value, session.Ended)
	return watching.fields("Ended", watching.field("why", watching.quoted(value.why)))
end

function kinds.State(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.State)
		if value.is == "idle" then return kinds.Idle(watcher).note(value)
		elseif value.is == "working" then return kinds.Working(watcher).note(value)
		elseif value.is == "waiting" then return kinds.Waiting(watcher).note(value)
		else return kinds.Ended(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, session.State)
		if value.is == "idle" then return kinds.Idle(watcher).unwrap(value)
		elseif value.is == "working" then return kinds.Working(watcher).unwrap(value)
		elseif value.is == "waiting" then return kinds.Waiting(watcher).unwrap(value)
		else return kinds.Ended(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.State)
		if value.is == "idle" then return kinds.Idle(watcher).wrap(value)
		elseif value.is == "working" then return kinds.Working(watcher).wrap(value)
		elseif value.is == "waiting" then return kinds.Waiting(watcher).wrap(value)
		else return kinds.Ended(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.State, { Watcher }, { watching.Kind(session.State, State) })
function texts.State(value)
	--: is(value, State)
		if value.is == "idle" then return texts.Idle(value)
		elseif value.is == "working" then return texts.Working(value)
		elseif value.is == "waiting" then return texts.Waiting(value)
		else return texts.Ended(value) end
end
function walks.State(value, visitor)
	--: is(value, State)
	--: is(visitor, Visitor)
		if value.is == "idle" then return
		elseif value.is == "working" then return
		elseif value.is == "waiting" then walks.Waiting(value, visitor)
		else return end
end

function kinds.Added(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Added)
		local own = { is = "added", entry = kinds.Entry(watcher).note(value.entry) } --: is(own, Added)
		return own
	end
	--: is_function(note, { session.Added }, { Added })
	local function unwrap(value)
		--: is(value, session.Added)
		return { is = "added", entry = kinds.Entry(watcher).unwrap(value.entry) }
	end
	--: is_function(unwrap, { session.Added }, { session.Added })
	local function wrap(value)
		--: is(value, session.Added)
		return {
			is = "added",
			entry = kinds.Entry(watcher).wrap(value.entry),
		}
	end
	--: is_function(wrap, { session.Added }, { session.Added })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Added, { Watcher }, { watching.Kind(session.Added, Added) })
function texts.Added(value)
	--: is(value, Added)
	return watching.fields("Added", watching.field("entry", texts.Entry(value.entry)))
end
function walks.Added(value, visitor)
	--: is(value, Added)
	--: is(visitor, Visitor)
	walks.Entry(value.entry, visitor)
end

function kinds.EntryChanged(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.EntryChanged)
		local own = { is = "changed", entry = kinds.Entry(watcher).note(value.entry) } --: is(own, EntryChanged)
		return own
	end
	--: is_function(note, { session.EntryChanged }, { EntryChanged })
	local function unwrap(value)
		--: is(value, session.EntryChanged)
		return { is = "changed", entry = kinds.Entry(watcher).unwrap(value.entry) }
	end
	--: is_function(unwrap, { session.EntryChanged }, { session.EntryChanged })
	local function wrap(value)
		--: is(value, session.EntryChanged)
		return {
			is = "changed",
			entry = kinds.Entry(watcher).wrap(value.entry),
		}
	end
	--: is_function(wrap, { session.EntryChanged }, { session.EntryChanged })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.EntryChanged, { Watcher }, { watching.Kind(session.EntryChanged, EntryChanged) })
function texts.EntryChanged(value)
	--: is(value, EntryChanged)
	return watching.fields("EntryChanged", watching.field("entry", texts.Entry(value.entry)))
end
function walks.EntryChanged(value, visitor)
	--: is(value, EntryChanged)
	--: is(visitor, Visitor)
	walks.Entry(value.entry, visitor)
end

function kinds.Writing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Writing)
		local own = { is = "writing", is_thought = value.is_thought, piece = watching.content(keeps(watcher, "Writing.piece")).note(value.piece) } --: is(own, Writing)
		return own
	end
	--: is_function(note, { session.Writing }, { Writing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Writing, { Watcher }, { watching.Kind(session.Writing, Writing) })
function texts.Writing(value)
	--: is(value, Writing)
	return watching.fields("Writing", watching.field("is_thought", watching.boolean_text(value.is_thought)) .. watching.field("piece", watching.content_text(value.piece)))
end

function kinds.StateChanged(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.StateChanged)
		local own = { is = "state", state = kinds.State(watcher).note(value.state) } --: is(own, StateChanged)
		return own
	end
	--: is_function(note, { session.StateChanged }, { StateChanged })
	local function unwrap(value)
		--: is(value, session.StateChanged)
		return { is = "state", state = kinds.State(watcher).unwrap(value.state) }
	end
	--: is_function(unwrap, { session.StateChanged }, { session.StateChanged })
	local function wrap(value)
		--: is(value, session.StateChanged)
		return {
			is = "state",
			state = kinds.State(watcher).wrap(value.state),
		}
	end
	--: is_function(wrap, { session.StateChanged }, { session.StateChanged })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.StateChanged, { Watcher }, { watching.Kind(session.StateChanged, StateChanged) })
function texts.StateChanged(value)
	--: is(value, StateChanged)
	return watching.fields("StateChanged", watching.field("state", texts.State(value.state)))
end
function walks.StateChanged(value, visitor)
	--: is(value, StateChanged)
	--: is(visitor, Visitor)
	walks.State(value.state, visitor)
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Happening)
		if value.is == "added" then return kinds.Added(watcher).note(value)
		elseif value.is == "changed" then return kinds.EntryChanged(watcher).note(value)
		elseif value.is == "writing" then return kinds.Writing(watcher).note(value)
		else return kinds.StateChanged(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, session.Happening)
		if value.is == "added" then return kinds.Added(watcher).unwrap(value)
		elseif value.is == "changed" then return kinds.EntryChanged(watcher).unwrap(value)
		elseif value.is == "writing" then return kinds.Writing(watcher).unwrap(value)
		else return kinds.StateChanged(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Happening)
		if value.is == "added" then return kinds.Added(watcher).wrap(value)
		elseif value.is == "changed" then return kinds.EntryChanged(watcher).wrap(value)
		elseif value.is == "writing" then return kinds.Writing(watcher).wrap(value)
		else return kinds.StateChanged(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(session.Happening, Happening) })
function texts.Happening(value)
	--: is(value, Happening)
		if value.is == "added" then return texts.Added(value)
		elseif value.is == "changed" then return texts.EntryChanged(value)
		elseif value.is == "writing" then return texts.Writing(value)
		else return texts.StateChanged(value) end
end
function walks.Happening(value, visitor)
	--: is(value, Happening)
	--: is(visitor, Visitor)
		if value.is == "added" then walks.Added(value, visitor)
		elseif value.is == "changed" then walks.EntryChanged(value, visitor)
		elseif value.is == "writing" then return
		else walks.StateChanged(value, visitor) end
end

function kinds.About(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.About)
		local own = { program_name = value.program_name, title = watching.optional(watching.content(keeps(watcher, "About.title"))).note(value.title), directory = value.directory, model_name = value.model_name, started_at_unix_seconds = value.started_at_unix_seconds, changed_at_unix_seconds = value.changed_at_unix_seconds } --: is(own, About)
		return own
	end
	--: is_function(note, { session.About }, { About })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.About, { Watcher }, { watching.Kind(session.About, About) })
function texts.About(value)
	--: is(value, About)
	return watching.fields("About", watching.field("program_name", watching.quoted(value.program_name)) .. watching.field("title", watching.optional_text(watching.content_text)(value.title)) .. watching.field("directory", watching.optional_text(watching.quoted)(value.directory)) .. watching.field("model_name", watching.optional_text(watching.quoted)(value.model_name)) .. watching.field("started_at_unix_seconds", watching.optional_text(watching.number_text)(value.started_at_unix_seconds)) .. watching.field("changed_at_unix_seconds", watching.optional_text(watching.number_text)(value.changed_at_unix_seconds)))
end

function kinds.Usage(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Usage, { Watcher }, { watching.Kind(session.Usage, session.Usage) })
function texts.Usage(value)
	--: is(value, session.Usage)
	return watching.fields("Usage", watching.field("input_tokens", watching.number_text(value.input_tokens)) .. watching.field("cached_input_tokens", watching.number_text(value.cached_input_tokens)) .. watching.field("output_tokens", watching.number_text(value.output_tokens)) .. watching.field("estimated_us_dollars", watching.optional_text(watching.number_text)(value.estimated_us_dollars)))
end

function kinds.Talk(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, session.Talk)
		return Talk_originals[value] or value
	end
	--: is_function(unwrap, { session.Talk }, { session.Talk })
	local function wrap(value)
		--: is(value, session.Talk)
		local own_send_text = value.send_text
		local own_stop_working = value.stop_working
		local own_end_session = value.end_session
		local kept = {} --: is(kept, List(session.Talk))
		local function on() return kept[1] or value end
		local wrapped = {
			hears_while_working = value.hears_while_working,
			send_text = function(given, told)
			local given_noted = watching.content(keeps(watcher, "Talk.send_text")).note(given)
			return watching.called(function(own_told) return own_send_text(watching.content(keeps(watcher, "Talk.send_text")).unwrap(given), own_told) end, kinds.Entry(watcher), watcher.began, function(result)
				local call = { does = "session.Talk.send_text", on = on(), given = given_noted, result = result } --: is(call, Talk_send_text)
				return call
			end)(told)
		end,
			stop_working = watching.called(own_stop_working, watching.nothing, watcher.began, function(result)
				local call = { does = "session.Talk.stop_working", on = on(), result = result } --: is(call, Talk_stop_working)
				return call
			end),
			end_session = watching.called(own_end_session, watching.nothing, watcher.began, function(result)
				local call = { does = "session.Talk.end_session", on = on(), result = result } --: is(call, Talk_end_session)
				return call
			end),
		} --: is(wrapped, session.Talk)
		kept[1] = wrapped
		Talk_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Talk }, { session.Talk })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Talk, { Watcher }, { watching.Kind(session.Talk, session.Talk) })
function texts.Talk(value)
	--: is(value, session.Talk)
	return watching.fields("Talk", watching.field("hears_while_working", watching.boolean_text(value.hears_while_working)))
end
function walks.Talk(value, visitor)
	--: is(value, session.Talk)
	--: is(visitor, Visitor)
	local take = visitor.Talk
	if take then take(value) end
end

function kinds.Session(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Session)
		local own = { key = value.key, about = kinds.About(watcher).note(value.about), list_entries = value.list_entries, find_usage = value.find_usage, follow = value.follow, talk = value.talk } --: is(own, Session)
		if keeps(watcher, "About.title") then Session_whole[own] = value end
		return own
	end
	--: is_function(note, { session.Session }, { Session })
	local function unwrap(value)
		--: is(value, session.Session)
		return Session_originals[value] or value
	end
	--: is_function(unwrap, { session.Session }, { session.Session })
	local function wrap(value)
		--: is(value, session.Session)
		local own_list_entries = value.list_entries
		local own_find_usage = value.find_usage
		local own_follow = value.follow
		local kept = {} --: is(kept, List(session.Session))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			about = value.about,
			list_entries = watching.listed(own_list_entries, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "session.Session.list_entries", on = on(), part = part, result = result } --: is(call, Session_list_entries)
				return call
			end, 1),
			find_usage = own_find_usage and watching.called(own_find_usage, kinds.Usage(watcher), watcher.began, function(result)
				local call = { does = "session.Session.find_usage", on = on(), result = result } --: is(call, Session_find_usage)
				return call
			end) or nil,
			follow = own_follow and watching.followed(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "session.Session.follow", on = on(), heard = heard } --: is(call, Session_follow)
				return call
			end) or nil,
			talk = watching.optional(kinds.Talk(watcher)).wrap(value.talk),
		} --: is(wrapped, session.Session)
		kept[1] = wrapped
		Session_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Session }, { session.Session })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Session, { Watcher }, { watching.Kind(session.Session, Session) })
function texts.Session(value)
	--: is(value, Session)
	return watching.fields("Session", watching.field("key", watching.quoted(value.key)) .. watching.field("about", texts.About(value.about)) .. watching.field("talk", watching.optional_text(texts.Talk)(value.talk)))
end
function walks.Session(value, visitor)
	--: is(value, Session)
	--: is(visitor, Visitor)
	local take = visitor.Session
	if take then take(value) end
	watching.walk_optional(walks.Talk)(value.talk, visitor)
end

function kinds.WayToAllow(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, session.WayToAllow)
		return WayToAllow_originals[value] or value
	end
	--: is_function(unwrap, { session.WayToAllow }, { session.WayToAllow })
	local function wrap(value)
		--: is(value, session.WayToAllow)
		local own_allow_it = value.allow_it
		local kept = {} --: is(kept, List(session.WayToAllow))
		local function on() return kept[1] or value end
		local wrapped = {
			allows_what = value.allows_what,
			is_only_once = value.is_only_once,
			allow_it = watching.called(own_allow_it, watching.nothing, watcher.began, function(result)
				local call = { does = "session.WayToAllow.allow_it", on = on(), result = result } --: is(call, WayToAllow_allow_it)
				return call
			end),
		} --: is(wrapped, session.WayToAllow)
		kept[1] = wrapped
		WayToAllow_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.WayToAllow }, { session.WayToAllow })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.WayToAllow, { Watcher }, { watching.Kind(session.WayToAllow, session.WayToAllow) })
function texts.WayToAllow(value)
	--: is(value, session.WayToAllow)
	return watching.fields("WayToAllow", watching.field("allows_what", watching.quoted(value.allows_what)) .. watching.field("is_only_once", watching.boolean_text(value.is_only_once)))
end
function walks.WayToAllow(value, visitor)
	--: is(value, session.WayToAllow)
	--: is(visitor, Visitor)
	local take = visitor.WayToAllow
	if take then take(value) end
end

function kinds.Request(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Request)
		local own = { does = kinds.Doing(watcher).note(value.does), why = watching.optional(watching.content(keeps(watcher, "Request.why"))).note(value.why), who_asks = value.who_asks, is_same_as = value.is_same_as, hears_reason = value.hears_reason, ways_to_allow = value.ways_to_allow, refuse = value.refuse } --: is(own, Request)
		if keeps(watcher, "About.title") and keeps(watcher, "Delegates.task") and keeps(watcher, "OtherDoing.given") and keeps(watcher, "Part.new_text") and keeps(watcher, "Part.old_text") and keeps(watcher, "Request.why") and keeps(watcher, "Runs.command") and keeps(watcher, "Written.content") then Request_whole[own] = value end
		return own
	end
	--: is_function(note, { session.Request }, { Request })
	local function unwrap(value)
		--: is(value, session.Request)
		return Request_originals[value] or value
	end
	--: is_function(unwrap, { session.Request }, { session.Request })
	local function wrap(value)
		--: is(value, session.Request)
		local own_refuse = value.refuse
		local kept = {} --: is(kept, List(session.Request))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			does = kinds.Doing(watcher).wrap(value.does),
			why = value.why,
			who_asks = value.who_asks,
			is_same_as = watching.compared(value.is_same_as, kinds.Request(watcher)),
			hears_reason = value.hears_reason,
			ways_to_allow = watching.list(kinds.WayToAllow(watcher)).wrap(value.ways_to_allow),
			refuse = function(given, told)
			local given_noted = watching.content(keeps(watcher, "Request.refuse")).note(given)
			return watching.called(function(own_told) return own_refuse(watching.content(keeps(watcher, "Request.refuse")).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "session.Request.refuse", on = on(), given = given_noted, result = result } --: is(call, Request_refuse)
				return call
			end)(told)
		end,
		} --: is(wrapped, session.Request)
		kept[1] = wrapped
		Request_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Request }, { session.Request })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Request, { Watcher }, { watching.Kind(session.Request, Request) })
function texts.Request(value)
	--: is(value, Request)
	return watching.fields("Request", watching.field("does", texts.Doing(value.does)) .. watching.field("why", watching.optional_text(watching.content_text)(value.why)) .. watching.field("who_asks", watching.optional_text(watching.quoted)(value.who_asks)) .. watching.field("hears_reason", watching.boolean_text(value.hears_reason)) .. watching.field("ways_to_allow", watching.list_text(texts.WayToAllow)(value.ways_to_allow)))
end
function walks.Request(value, visitor)
	--: is(value, Request)
	--: is(visitor, Visitor)
	local take = visitor.Request
	if take then take(value) end
	walks.Doing(value.does, visitor)
	watching.walk_list(walks.WayToAllow)(value.ways_to_allow, visitor)
end

function kinds.Asked(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Asked)
		local own = { is = "asked", request = kinds.Request(watcher).note(value.request) } --: is(own, Asked)
		return own
	end
	--: is_function(note, { session.Asked }, { Asked })
	local function unwrap(value)
		--: is(value, session.Asked)
		return { is = "asked", request = kinds.Request(watcher).unwrap(value.request) }
	end
	--: is_function(unwrap, { session.Asked }, { session.Asked })
	local function wrap(value)
		--: is(value, session.Asked)
		return {
			is = "asked",
			request = kinds.Request(watcher).wrap(value.request),
		}
	end
	--: is_function(wrap, { session.Asked }, { session.Asked })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Asked, { Watcher }, { watching.Kind(session.Asked, Asked) })
function texts.Asked(value)
	--: is(value, Asked)
	return watching.fields("Asked", watching.field("request", texts.Request(value.request)))
end
function walks.Asked(value, visitor)
	--: is(value, Asked)
	--: is(visitor, Visitor)
	walks.Request(value.request, visitor)
end

function kinds.Settled(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Settled)
		local own = { is = "settled", request = kinds.Request(watcher).note(value.request) } --: is(own, Settled)
		return own
	end
	--: is_function(note, { session.Settled }, { Settled })
	local function unwrap(value)
		--: is(value, session.Settled)
		return { is = "settled", request = kinds.Request(watcher).unwrap(value.request) }
	end
	--: is_function(unwrap, { session.Settled }, { session.Settled })
	local function wrap(value)
		--: is(value, session.Settled)
		return {
			is = "settled",
			request = kinds.Request(watcher).wrap(value.request),
		}
	end
	--: is_function(wrap, { session.Settled }, { session.Settled })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Settled, { Watcher }, { watching.Kind(session.Settled, Settled) })
function texts.Settled(value)
	--: is(value, Settled)
	return watching.fields("Settled", watching.field("request", texts.Request(value.request)))
end
function walks.Settled(value, visitor)
	--: is(value, Settled)
	--: is(visitor, Visitor)
	walks.Request(value.request, visitor)
end

function kinds.Asking(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Asking)
		if value.is == "asked" then return kinds.Asked(watcher).note(value)
		else return kinds.Settled(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, session.Asking)
		if value.is == "asked" then return kinds.Asked(watcher).unwrap(value)
		else return kinds.Settled(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Asking)
		if value.is == "asked" then return kinds.Asked(watcher).wrap(value)
		else return kinds.Settled(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Asking, { Watcher }, { watching.Kind(session.Asking, Asking) })
function texts.Asking(value)
	--: is(value, Asking)
		if value.is == "asked" then return texts.Asked(value)
		else return texts.Settled(value) end
end
function walks.Asking(value, visitor)
	--: is(value, Asking)
	--: is(visitor, Visitor)
		if value.is == "asked" then walks.Asked(value, visitor)
		else walks.Settled(value, visitor) end
end

function kinds.Permissions(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, session.Permissions)
		return Permissions_originals[value] or value
	end
	--: is_function(unwrap, { session.Permissions }, { session.Permissions })
	local function wrap(value)
		--: is(value, session.Permissions)
		local own_follow_requests = value.follow_requests
		local kept = {} --: is(kept, List(session.Permissions))
		local function on() return kept[1] or value end
		local wrapped = {
			follow_requests = watching.followed(own_follow_requests, kinds.Asking(watcher), watcher.began, function(heard)
				local call = { does = "session.Permissions.follow_requests", on = on(), heard = heard } --: is(call, Permissions_follow_requests)
				return call
			end),
		} --: is(wrapped, session.Permissions)
		kept[1] = wrapped
		Permissions_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Permissions }, { session.Permissions })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Permissions, { Watcher }, { watching.Kind(session.Permissions, session.Permissions) })
function texts.Permissions(_)
	--: is(_, session.Permissions)
	return "Permissions"
end
function walks.Permissions(value, visitor)
	--: is(value, session.Permissions)
	--: is(visitor, Visitor)
	local take = visitor.Permissions
	if take then take(value) end
end

function kinds.SavedSessions(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, session.SavedSessions)
		return SavedSessions_originals[value] or value
	end
	--: is_function(unwrap, { session.SavedSessions }, { session.SavedSessions })
	local function wrap(value)
		--: is(value, session.SavedSessions)
		local own_list_sessions = value.list_sessions
		local own_find_one = value.find_one
		local kept = {} --: is(kept, List(session.SavedSessions))
		local function on() return kept[1] or value end
		local wrapped = {
			list_sessions = watching.listed(own_list_sessions, kinds.Session(watcher), watcher.began, function(part, result)
				local call = { does = "session.SavedSessions.list_sessions", on = on(), part = part, result = result } --: is(call, SavedSessions_list_sessions)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Session(watcher)), watcher.began, function(result)
				local call = { does = "session.SavedSessions.find_one", on = on(), given = given_noted, result = result } --: is(call, SavedSessions_find_one)
				return call
			end)(told)
		end,
		} --: is(wrapped, session.SavedSessions)
		kept[1] = wrapped
		SavedSessions_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.SavedSessions }, { session.SavedSessions })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.SavedSessions, { Watcher }, { watching.Kind(session.SavedSessions, session.SavedSessions) })
function texts.SavedSessions(_)
	--: is(_, session.SavedSessions)
	return "SavedSessions"
end
function walks.SavedSessions(value, visitor)
	--: is(value, session.SavedSessions)
	--: is(visitor, Visitor)
	local take = visitor.SavedSessions
	if take then take(value) end
end

function kinds.Started(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, session.Started)
		local own = { session = kinds.Session(watcher).note(value.session), permissions = value.permissions } --: is(own, Started)
		return own
	end
	--: is_function(note, { session.Started }, { Started })
	local function unwrap(value)
		--: is(value, session.Started)
		return { session = kinds.Session(watcher).unwrap(value.session), permissions = kinds.Permissions(watcher).unwrap(value.permissions) }
	end
	--: is_function(unwrap, { session.Started }, { session.Started })
	local function wrap(value)
		--: is(value, session.Started)
		return {
			session = kinds.Session(watcher).wrap(value.session),
			permissions = kinds.Permissions(watcher).wrap(value.permissions),
		}
	end
	--: is_function(wrap, { session.Started }, { session.Started })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Started, { Watcher }, { watching.Kind(session.Started, Started) })
function texts.Started(value)
	--: is(value, Started)
	return watching.fields("Started", watching.field("session", texts.Session(value.session)) .. watching.field("permissions", texts.Permissions(value.permissions)))
end
function walks.Started(value, visitor)
	--: is(value, Started)
	--: is(visitor, Visitor)
	walks.Session(value.session, visitor)
	walks.Permissions(value.permissions, visitor)
end

function kinds.Agent(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, session.Agent)
		return Agent_originals[value] or value
	end
	--: is_function(unwrap, { session.Agent }, { session.Agent })
	local function wrap(value)
		--: is(value, session.Agent)
		local own_start_session = value.start_session
		local own_list_running = value.list_running
		local own_go_on = value.go_on
		local own_go_on_from = value.go_on_from
		local kept = {} --: is(kept, List(session.Agent))
		local function on() return kept[1] or value end
		local wrapped = {
			start_session = watching.called(own_start_session, kinds.Started(watcher), watcher.began, function(result)
				local call = { does = "session.Agent.start_session", on = on(), result = result } --: is(call, Agent_start_session)
				return call
			end),
			list_running = watching.listed(own_list_running, kinds.Started(watcher), watcher.began, function(part, result)
				local call = { does = "session.Agent.list_running", on = on(), part = part, result = result } --: is(call, Agent_list_running)
				return call
			end, 1),
			go_on = own_go_on and function(given, told)
			local given_noted = kinds.Session(watcher).note(given)
			return watching.called(function(own_told) return own_go_on(kinds.Session(watcher).unwrap(given), own_told) end, kinds.Started(watcher), watcher.began, function(result)
				local call = { does = "session.Agent.go_on", on = on(), given = given_noted, result = result } --: is(call, Agent_go_on)
				return call
			end)(told)
		end or nil,
			go_on_from = own_go_on_from and function(given, told)
			local given_noted = kinds.Entry(watcher).note(given)
			return watching.called(function(own_told) return own_go_on_from(kinds.Entry(watcher).unwrap(given), own_told) end, kinds.Started(watcher), watcher.began, function(result)
				local call = { does = "session.Agent.go_on_from", on = on(), given = given_noted, result = result } --: is(call, Agent_go_on_from)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, session.Agent)
		kept[1] = wrapped
		Agent_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { session.Agent }, { session.Agent })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Agent, { Watcher }, { watching.Kind(session.Agent, session.Agent) })
function texts.Agent(_)
	--: is(_, session.Agent)
	return "Agent"
end
function walks.Agent(value, visitor)
	--: is(value, session.Agent)
	--: is(visitor, Visitor)
	local take = visitor.Agent
	if take then take(value) end
end

function M.Text(value, watcher)
	--: is(value, session.Text)
	--: is(watcher, Watcher)
	return kinds.Text(watcher).wrap(value)
end
--: is_function(M.Text, { session.Text, Watcher }, { session.Text })

function M.Thought(value, watcher)
	--: is(value, session.Thought)
	--: is(watcher, Watcher)
	return kinds.Thought(watcher).wrap(value)
end
--: is_function(M.Thought, { session.Thought, Watcher }, { session.Thought })

function M.Action(value, watcher)
	--: is(value, session.Action)
	--: is(watcher, Watcher)
	return kinds.Action(watcher).wrap(value)
end
--: is_function(M.Action, { session.Action, Watcher }, { session.Action })

function M.Notice(value, watcher)
	--: is(value, session.Notice)
	--: is(watcher, Watcher)
	return kinds.Notice(watcher).wrap(value)
end
--: is_function(M.Notice, { session.Notice, Watcher }, { session.Notice })

function M.Unknown(value, watcher)
	--: is(value, session.Unknown)
	--: is(watcher, Watcher)
	return kinds.Unknown(watcher).wrap(value)
end
--: is_function(M.Unknown, { session.Unknown, Watcher }, { session.Unknown })

function M.WaitForAnswer(value, watcher)
	--: is(value, session.WaitForAnswer)
	--: is(watcher, Watcher)
	return kinds.WaitForAnswer(watcher).wrap(value)
end
--: is_function(M.WaitForAnswer, { session.WaitForAnswer, Watcher }, { session.WaitForAnswer })

function M.Talk(value, watcher)
	--: is(value, session.Talk)
	--: is(watcher, Watcher)
	return kinds.Talk(watcher).wrap(value)
end
--: is_function(M.Talk, { session.Talk, Watcher }, { session.Talk })

function M.Session(value, watcher)
	--: is(value, session.Session)
	--: is(watcher, Watcher)
	return kinds.Session(watcher).wrap(value)
end
--: is_function(M.Session, { session.Session, Watcher }, { session.Session })

function M.WayToAllow(value, watcher)
	--: is(value, session.WayToAllow)
	--: is(watcher, Watcher)
	return kinds.WayToAllow(watcher).wrap(value)
end
--: is_function(M.WayToAllow, { session.WayToAllow, Watcher }, { session.WayToAllow })

function M.Request(value, watcher)
	--: is(value, session.Request)
	--: is(watcher, Watcher)
	return kinds.Request(watcher).wrap(value)
end
--: is_function(M.Request, { session.Request, Watcher }, { session.Request })

function M.Permissions(value, watcher)
	--: is(value, session.Permissions)
	--: is(watcher, Watcher)
	return kinds.Permissions(watcher).wrap(value)
end
--: is_function(M.Permissions, { session.Permissions, Watcher }, { session.Permissions })

function M.SavedSessions(value, watcher)
	--: is(value, session.SavedSessions)
	--: is(watcher, Watcher)
	return kinds.SavedSessions(watcher).wrap(value)
end
--: is_function(M.SavedSessions, { session.SavedSessions, Watcher }, { session.SavedSessions })

function M.Agent(value, watcher)
	--: is(value, session.Agent)
	--: is(watcher, Watcher)
	return kinds.Agent(watcher).wrap(value)
end
--: is_function(M.Agent, { session.Agent, Watcher }, { session.Agent })

function M.whole_Text(value)
	--: is(value, Text)
	return Text_whole[value]
end
--: is_function(M.whole_Text, { Text }, { Optional(session.Text) })

function M.whole_Thought(value)
	--: is(value, Thought)
	return Thought_whole[value]
end
--: is_function(M.whole_Thought, { Thought }, { Optional(session.Thought) })

function M.whole_Action(value)
	--: is(value, Action)
	return Action_whole[value]
end
--: is_function(M.whole_Action, { Action }, { Optional(session.Action) })

function M.whole_Notice(value)
	--: is(value, Notice)
	return Notice_whole[value]
end
--: is_function(M.whole_Notice, { Notice }, { Optional(session.Notice) })

function M.whole_Unknown(value)
	--: is(value, Unknown)
	return Unknown_whole[value]
end
--: is_function(M.whole_Unknown, { Unknown }, { Optional(session.Unknown) })

function M.whole_WaitForAnswer(value)
	--: is(value, WaitForAnswer)
	return WaitForAnswer_whole[value]
end
--: is_function(M.whole_WaitForAnswer, { WaitForAnswer }, { Optional(session.WaitForAnswer) })

function M.whole_Session(value)
	--: is(value, Session)
	return Session_whole[value]
end
--: is_function(M.whole_Session, { Session }, { Optional(session.Session) })

function M.whole_Request(value)
	--: is(value, Request)
	return Request_whole[value]
end
--: is_function(M.whole_Request, { Request }, { Optional(session.Request) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "session.WaitForAnswer.answer" then
		walks.WaitForAnswer(call.on, visitor)
	elseif call.does == "session.WaitForAnswer.decline_to_answer" then
		walks.WaitForAnswer(call.on, visitor)
	elseif call.does == "session.Talk.send_text" then
		walks.Talk(call.on, visitor)
		watching.walk_result(walks.Entry)(call.result, visitor)
	elseif call.does == "session.Talk.stop_working" then
		walks.Talk(call.on, visitor)
	elseif call.does == "session.Talk.end_session" then
		walks.Talk(call.on, visitor)
	elseif call.does == "session.Session.list_entries" then
		walks.Session(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Entry))(call.result, visitor)
	elseif call.does == "session.Session.find_usage" then
		walks.Session(call.on, visitor)
	elseif call.does == "session.Session.follow" then
		walks.Session(call.on, visitor)
		watching.walk_heard(walks.Happening)(call.heard, visitor)
	elseif call.does == "session.WayToAllow.allow_it" then
		walks.WayToAllow(call.on, visitor)
	elseif call.does == "session.Request.refuse" then
		walks.Request(call.on, visitor)
	elseif call.does == "session.Permissions.follow_requests" then
		walks.Permissions(call.on, visitor)
		watching.walk_heard(walks.Asking)(call.heard, visitor)
	elseif call.does == "session.SavedSessions.list_sessions" then
		walks.SavedSessions(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Session))(call.result, visitor)
	elseif call.does == "session.SavedSessions.find_one" then
		walks.SavedSessions(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Session))(call.result, visitor)
	elseif call.does == "session.Agent.start_session" then
		walks.Agent(call.on, visitor)
		watching.walk_result(walks.Started)(call.result, visitor)
	elseif call.does == "session.Agent.list_running" then
		walks.Agent(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Started))(call.result, visitor)
	elseif call.does == "session.Agent.go_on" then
		walks.Agent(call.on, visitor)
		walks.Session(call.given, visitor)
		watching.walk_result(walks.Started)(call.result, visitor)
	else
		walks.Agent(call.on, visitor)
		walks.Entry(call.given, visitor)
		watching.walk_result(walks.Started)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "session.WaitForAnswer.answer" then
		return texts.WaitForAnswer(call.on) .. ": answer(" .. watching.list_text(watching.list_text(texts.Chosen))(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "session.WaitForAnswer.decline_to_answer" then
		return texts.WaitForAnswer(call.on) .. ": decline_to_answer()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "session.Talk.send_text" then
		return texts.Talk(call.on) .. ": send_text(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Entry)(call.result)
	elseif call.does == "session.Talk.stop_working" then
		return texts.Talk(call.on) .. ": stop_working()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "session.Talk.end_session" then
		return texts.Talk(call.on) .. ": end_session()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "session.Session.list_entries" then
		return texts.Session(call.on) .. ": list_entries(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Entry))(call.result)
	elseif call.does == "session.Session.find_usage" then
		return texts.Session(call.on) .. ": find_usage()" .. watching.result_text(texts.Usage)(call.result)
	elseif call.does == "session.Session.follow" then
		return texts.Session(call.on) .. ": follow()" .. watching.heard_text(texts.Happening)(call.heard)
	elseif call.does == "session.WayToAllow.allow_it" then
		return texts.WayToAllow(call.on) .. ": allow_it()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "session.Request.refuse" then
		return texts.Request(call.on) .. ": refuse(" .. watching.content_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "session.Permissions.follow_requests" then
		return texts.Permissions(call.on) .. ": follow_requests()" .. watching.heard_text(texts.Asking)(call.heard)
	elseif call.does == "session.SavedSessions.list_sessions" then
		return texts.SavedSessions(call.on) .. ": list_sessions(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Session))(call.result)
	elseif call.does == "session.SavedSessions.find_one" then
		return texts.SavedSessions(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Session))(call.result)
	elseif call.does == "session.Agent.start_session" then
		return texts.Agent(call.on) .. ": start_session()" .. watching.result_text(texts.Started)(call.result)
	elseif call.does == "session.Agent.list_running" then
		return texts.Agent(call.on) .. ": list_running(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Started))(call.result)
	elseif call.does == "session.Agent.go_on" then
		return texts.Agent(call.on) .. ": go_on(" .. texts.Session(call.given) .. ")" .. watching.result_text(texts.Started)(call.result)
	else
		return texts.Agent(call.on) .. ": go_on_from(" .. texts.Entry(call.given) .. ")" .. watching.result_text(texts.Started)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
