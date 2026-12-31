-- From lua/agent_sessions/session.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local session = require("agent_sessions.session")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("About.title", "Action.result", "Choice.description", "Choice.text", "Delegates.task", "Notice.text", "OtherDoing.given", "Part.new_text", "Part.old_text", "Question.text", "Request.refuse", "Request.why", "Runs.command", "Talk.send_text", "Text.text", "Thought.text", "Unknown.text", "Writing.piece", "Written.content")
--: Written = { discriminator = "written", path = String, content = call_observer.ObservedContent }
--: Part = { old_text = call_observer.ObservedContent, new_text = call_observer.ObservedContent }
--: FileEdited = { discriminator = "edited", path = String, parts = List(Part) }
--: FileChange = OneOf(Written, FileEdited, session.FileRemoved, session.FileMoved)
--: Runs = { discriminator = "runs", command = call_observer.ObservedContent, directory = Optional(String) }
--: Changes = { discriminator = "changes", files = List(FileChange) }
--: Delegates = { discriminator = "delegates", task = call_observer.ObservedContent, session = Optional(Session) }
--: OtherDoing = { discriminator = "other", name = String, given = call_observer.ObservedContent }
--: Doing = OneOf(Runs, Changes, Delegates, OtherDoing)
--: Text = { discriminator = "text", by = session.Speaker, text = call_observer.ObservedContent, at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Thought = { discriminator = "thought", text = call_observer.ObservedContent, at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Action = { discriminator = "action", does = Doing, how = session.How, result = Optional(call_observer.ObservedContent), at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Notice = { discriminator = "notice", text = call_observer.ObservedContent, is_trouble = Boolean, at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Unknown = { discriminator = "unknown", called = String, text = call_observer.ObservedContent, at_unix_seconds = Optional(Number), can_go_on_from = Boolean, is_same_as = Function({ session.Entry }, { Boolean }) }
--: Entry = OneOf(Text, Thought, Action, Notice, Unknown)
--: Choice = { text = call_observer.ObservedContent, description = call_observer.ObservedContent }
--: Question = { text = call_observer.ObservedContent, choices = List(Choice), can_choose_several = Boolean }
--: Chosen = {  }
--: WaitForPermission = { discriminator = "permission", does = Doing }
--: WaitForAnswer = { discriminator = "question", questions = List(Question), answer = Optional(Function({ List(List(session.Chosen)), results.ResultCallback(results.NoValue) }, { results.Operation })), decline_to_answer = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })) }
--: Wait = OneOf(WaitForPermission, WaitForAnswer)
--: Waiting = { discriminator = "waiting", waits_for = List(Wait) }
--: State = OneOf(session.Idle, session.Working, Waiting, session.Ended)
--: Added = { discriminator = "added", entry = Entry }
--: EntryChanged = { discriminator = "changed", entry = Entry }
--: Writing = { discriminator = "writing", is_thought = Boolean, piece = call_observer.ObservedContent }
--: StateChanged = { discriminator = "state", state = State }
--: Happening = OneOf(Added, EntryChanged, Writing, StateChanged)
--: About = { program_name = String, title = Optional(call_observer.ObservedContent), directory = Optional(String), model_name = Optional(String), started_at_unix_seconds = Optional(Number), changed_at_unix_seconds = Optional(Number) }
--: Session = { key = String, about = About, list_entries = Function({ results.ResultCallback(results.ListPage(session.Entry)) }, { results.Operation }), find_usage = Optional(Function({ results.ResultCallback(session.Usage) }, { results.Operation })), follow = Optional(Function({ results.EventListener(session.Happening) }, { results.Operation })), talk = Optional(session.Talk) }
--: Request = { does = Doing, why = Optional(call_observer.ObservedContent), who_asks = Optional(String), is_same_as = Function({ session.Request }, { Boolean }), hears_reason = Boolean, ways_to_allow = List(session.WayToAllow), refuse = Function({ results.Content(String), results.ResultCallback(results.NoValue) }, { results.Operation }) }
--: Asked = { discriminator = "asked", request = Request }
--: Settled = { discriminator = "settled", request = Request }
--: Asking = OneOf(Asked, Settled)
--: Started = { session = Session, permissions = session.Permissions }
--: WaitForAnswer_answer = { does = "session.WaitForAnswer.answer", on = WaitForAnswer, given = List(List(Chosen)), result = Optional(results.Result(results.NoValue)) }
--: WaitForAnswer_decline_to_answer = { does = "session.WaitForAnswer.decline_to_answer", on = WaitForAnswer, result = Optional(results.Result(results.NoValue)) }
--: Talk_send_text = { does = "session.Talk.send_text", on = session.Talk, given = call_observer.ObservedContent, result = Optional(results.Result(Entry)) }
--: Talk_stop_working = { does = "session.Talk.stop_working", on = session.Talk, result = Optional(results.Result(results.NoValue)) }
--: Talk_end_session = { does = "session.Talk.end_session", on = session.Talk, result = Optional(results.Result(results.NoValue)) }
--: Session_list_entries = { does = "session.Session.list_entries", on = Session, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Entry))) }
--: Session_find_usage = { does = "session.Session.find_usage", on = Session, result = Optional(results.Result(session.Usage)) }
--: Session_follow = { does = "session.Session.follow", on = Session, heard = Optional(call_observer.SubscriptionEvent(Happening)) }
--: WayToAllow_allow_it = { does = "session.WayToAllow.allow_it", on = session.WayToAllow, result = Optional(results.Result(results.NoValue)) }
--: Request_refuse = { does = "session.Request.refuse", on = Request, given = call_observer.ObservedContent, result = Optional(results.Result(results.NoValue)) }
--: Permissions_follow_requests = { does = "session.Permissions.follow_requests", on = session.Permissions, heard = Optional(call_observer.SubscriptionEvent(Asking)) }
--: SavedSessions_list_sessions = { does = "session.SavedSessions.list_sessions", on = session.SavedSessions, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Session))) }
--: SavedSessions_find_one = { does = "session.SavedSessions.find_one", on = session.SavedSessions, given = String, result = Optional(results.Result(Optional(Session))) }
--: Agent_start_session = { does = "session.Agent.start_session", on = session.Agent, result = Optional(results.Result(Started)) }
--: Agent_list_running = { does = "session.Agent.list_running", on = session.Agent, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Started))) }
--: Agent_go_on = { does = "session.Agent.go_on", on = session.Agent, given = Session, result = Optional(results.Result(Started)) }
--: Agent_go_on_from = { does = "session.Agent.go_on_from", on = session.Agent, given = Entry, result = Optional(results.Result(Started)) }
--: Call = OneOf(WaitForAnswer_answer, WaitForAnswer_decline_to_answer, Talk_send_text, Talk_stop_working, Talk_end_session, Session_list_entries, Session_find_usage, Session_follow, WayToAllow_allow_it, Request_refuse, Permissions_follow_requests, SavedSessions_list_sessions, SavedSessions_find_one, Agent_start_session, Agent_list_running, Agent_go_on, Agent_go_on_from)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Text = Optional(Function({ Text }, {})), Thought = Optional(Function({ Thought }, {})), Action = Optional(Function({ Action }, {})), Notice = Optional(Function({ Notice }, {})), Unknown = Optional(Function({ Unknown }, {})), WaitForAnswer = Optional(Function({ WaitForAnswer }, {})), Talk = Optional(Function({ session.Talk }, {})), Session = Optional(Function({ Session }, {})), WayToAllow = Optional(Function({ session.WayToAllow }, {})), Request = Optional(Function({ Request }, {})), Permissions = Optional(Function({ session.Permissions }, {})), SavedSessions = Optional(Function({ session.SavedSessions }, {})), Agent = Optional(Function({ session.Agent }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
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
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Written(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Written, Written))
	local function create_observed_value(value)
		--: is(value, session.Written)
		--: returns(Written)
		local own = { discriminator = "written", path = value.path, content = call_observer.create_content_wrapper(keeps(watcher, "Written.content")).create_observed_value(value.content) } --: is(own, Written)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Written(value)
	--: is(value, Written)
	--: returns(String)
	return call_observer.format_record("Written", call_observer.format_field("path", call_observer.quote_text(value.path)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.Part(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Part, Part))
	local function create_observed_value(value)
		--: is(value, session.Part)
		--: returns(Part)
		local own = { old_text = call_observer.create_content_wrapper(keeps(watcher, "Part.old_text")).create_observed_value(value.old_text), new_text = call_observer.create_content_wrapper(keeps(watcher, "Part.new_text")).create_observed_value(value.new_text) } --: is(own, Part)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Part(value)
	--: is(value, Part)
	--: returns(String)
	return call_observer.format_record("Part", call_observer.format_field("old_text", call_observer.text_from_content(value.old_text)) .. call_observer.format_field("new_text", call_observer.text_from_content(value.new_text)))
end

function kinds.FileEdited(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.FileEdited, FileEdited))
	local function create_observed_value(value)
		--: is(value, session.FileEdited)
		--: returns(FileEdited)
		local own = { discriminator = "edited", path = value.path, parts = call_observer.create_list_wrapper(kinds.Part(watcher)).create_observed_value(value.parts) } --: is(own, FileEdited)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FileEdited(value)
	--: is(value, FileEdited)
	--: returns(String)
	return call_observer.format_record("FileEdited", call_observer.format_field("path", call_observer.quote_text(value.path)) .. call_observer.format_field("parts", call_observer.create_list_formatter(texts.Part)(value.parts)))
end

function kinds.FileRemoved(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(session.FileRemoved, session.FileRemoved))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FileRemoved(value)
	--: is(value, session.FileRemoved)
	--: returns(String)
	return call_observer.format_record("FileRemoved", call_observer.format_field("path", call_observer.quote_text(value.path)))
end

function kinds.FileMoved(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(session.FileMoved, session.FileMoved))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FileMoved(value)
	--: is(value, session.FileMoved)
	--: returns(String)
	return call_observer.format_record("FileMoved", call_observer.format_field("path", call_observer.quote_text(value.path)) .. call_observer.format_field("to_path", call_observer.quote_text(value.to_path)))
end

function kinds.FileChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.FileChange, FileChange))
	local function create_observed_value(value)
		--: is(value, session.FileChange)
		--: returns(FileChange)
		if value.discriminator == "written" then return kinds.Written(watcher).create_observed_value(value)
		elseif value.discriminator == "edited" then return kinds.FileEdited(watcher).create_observed_value(value)
		elseif value.discriminator == "removed" then return kinds.FileRemoved(watcher).create_observed_value(value)
		else return kinds.FileMoved(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FileChange(value)
	--: is(value, FileChange)
	--: returns(String)
		if value.discriminator == "written" then return texts.Written(value)
		elseif value.discriminator == "edited" then return texts.FileEdited(value)
		elseif value.discriminator == "removed" then return texts.FileRemoved(value)
		else return texts.FileMoved(value) end
end

function kinds.Runs(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Runs, Runs))
	local function create_observed_value(value)
		--: is(value, session.Runs)
		--: returns(Runs)
		local own = { discriminator = "runs", command = call_observer.create_content_wrapper(keeps(watcher, "Runs.command")).create_observed_value(value.command), directory = value.directory } --: is(own, Runs)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Runs(value)
	--: is(value, Runs)
	--: returns(String)
	return call_observer.format_record("Runs", call_observer.format_field("command", call_observer.text_from_content(value.command)) .. call_observer.format_field("directory", call_observer.create_optional_formatter(call_observer.quote_text)(value.directory)))
end

function kinds.Changes(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Changes, Changes))
	local function create_observed_value(value)
		--: is(value, session.Changes)
		--: returns(Changes)
		local own = { discriminator = "changes", files = call_observer.create_list_wrapper(kinds.FileChange(watcher)).create_observed_value(value.files) } --: is(own, Changes)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Changes(value)
	--: is(value, Changes)
	--: returns(String)
	return call_observer.format_record("Changes", call_observer.format_field("files", call_observer.create_list_formatter(texts.FileChange)(value.files)))
end

function kinds.Delegates(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Delegates, Delegates))
	local function create_observed_value(value)
		--: is(value, session.Delegates)
		--: returns(Delegates)
		local own = { discriminator = "delegates", task = call_observer.create_content_wrapper(keeps(watcher, "Delegates.task")).create_observed_value(value.task), session = call_observer.create_optional_wrapper(kinds.Session(watcher)).create_observed_value(value.session) } --: is(own, Delegates)
		return own
	end
	local function unwrap(value)
		--: is(value, session.Delegates)
		--: returns(session.Delegates)
		return { discriminator = "delegates", task = value.task, session = call_observer.create_optional_wrapper(kinds.Session(watcher)).unwrap(value.session) }
	end
	local function wrap(value)
		--: is(value, session.Delegates)
		--: returns(session.Delegates)
		return {
			discriminator = "delegates",
			task = value.task,
			session = call_observer.create_optional_wrapper(kinds.Session(watcher)).wrap(value.session),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Delegates(value)
	--: is(value, Delegates)
	--: returns(String)
	return call_observer.format_record("Delegates", call_observer.format_field("task", call_observer.text_from_content(value.task)) .. call_observer.format_field("session", call_observer.create_optional_formatter(texts.Session)(value.session)))
end
function walks.Delegates(value, visitor)
	--: is(value, Delegates)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_optional(walks.Session)(value.session, visitor)
end

function kinds.OtherDoing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.OtherDoing, OtherDoing))
	local function create_observed_value(value)
		--: is(value, session.OtherDoing)
		--: returns(OtherDoing)
		local own = { discriminator = "other", name = value.name, given = call_observer.create_content_wrapper(keeps(watcher, "OtherDoing.given")).create_observed_value(value.given) } --: is(own, OtherDoing)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.OtherDoing(value)
	--: is(value, OtherDoing)
	--: returns(String)
	return call_observer.format_record("OtherDoing", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("given", call_observer.text_from_content(value.given)))
end

function kinds.Doing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Doing, Doing))
	local function create_observed_value(value)
		--: is(value, session.Doing)
		--: returns(Doing)
		if value.discriminator == "runs" then return kinds.Runs(watcher).create_observed_value(value)
		elseif value.discriminator == "changes" then return kinds.Changes(watcher).create_observed_value(value)
		elseif value.discriminator == "delegates" then return kinds.Delegates(watcher).create_observed_value(value)
		else return kinds.OtherDoing(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, session.Doing)
		--: returns(session.Doing)
		if value.discriminator == "runs" then return kinds.Runs(watcher).unwrap(value)
		elseif value.discriminator == "changes" then return kinds.Changes(watcher).unwrap(value)
		elseif value.discriminator == "delegates" then return kinds.Delegates(watcher).unwrap(value)
		else return kinds.OtherDoing(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Doing)
		--: returns(session.Doing)
		if value.discriminator == "runs" then return kinds.Runs(watcher).wrap(value)
		elseif value.discriminator == "changes" then return kinds.Changes(watcher).wrap(value)
		elseif value.discriminator == "delegates" then return kinds.Delegates(watcher).wrap(value)
		else return kinds.OtherDoing(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Doing(value)
	--: is(value, Doing)
	--: returns(String)
		if value.discriminator == "runs" then return texts.Runs(value)
		elseif value.discriminator == "changes" then return texts.Changes(value)
		elseif value.discriminator == "delegates" then return texts.Delegates(value)
		else return texts.OtherDoing(value) end
end
function walks.Doing(value, visitor)
	--: is(value, Doing)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "runs" then return
		elseif value.discriminator == "changes" then return
		elseif value.discriminator == "delegates" then walks.Delegates(value, visitor)
		else return end
end

function kinds.Speaker(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(session.Speaker, session.Speaker))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Speaker(value)
	--: is(value, session.Speaker)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.How(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(session.How, session.How))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.How(value)
	--: is(value, session.How)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Text, Text))
	local function create_observed_value(value)
		--: is(value, session.Text)
		--: returns(Text)
		local own = { discriminator = "text", by = value.by, text = call_observer.create_content_wrapper(keeps(watcher, "Text.text")).create_observed_value(value.text), at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Text)
		if keeps(watcher, "Text.text") then Text_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, session.Text)
		--: returns(session.Text)
		return Text_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Text)
		--: returns(session.Text)
		local kept = {} --: is(kept, List(session.Text))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "text",
			by = value.by,
			text = value.text,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Text)
		kept[1] = wrapped
		Text_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Text(value)
	--: is(value, Text)
	--: returns(String)
	return call_observer.format_record("Text", call_observer.format_field("by", texts.Speaker(value.by)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_unix_seconds)) .. call_observer.format_field("can_go_on_from", call_observer.text_from_boolean(value.can_go_on_from)))
end
function walks.Text(value, visitor)
	--: is(value, Text)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Text
	if take then take(value) end
end

function kinds.Thought(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Thought, Thought))
	local function create_observed_value(value)
		--: is(value, session.Thought)
		--: returns(Thought)
		local own = { discriminator = "thought", text = call_observer.create_content_wrapper(keeps(watcher, "Thought.text")).create_observed_value(value.text), at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Thought)
		if keeps(watcher, "Thought.text") then Thought_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, session.Thought)
		--: returns(session.Thought)
		return Thought_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Thought)
		--: returns(session.Thought)
		local kept = {} --: is(kept, List(session.Thought))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "thought",
			text = value.text,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Thought)
		kept[1] = wrapped
		Thought_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Thought(value)
	--: is(value, Thought)
	--: returns(String)
	return call_observer.format_record("Thought", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_unix_seconds)) .. call_observer.format_field("can_go_on_from", call_observer.text_from_boolean(value.can_go_on_from)))
end
function walks.Thought(value, visitor)
	--: is(value, Thought)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Thought
	if take then take(value) end
end

function kinds.Action(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Action, Action))
	local function create_observed_value(value)
		--: is(value, session.Action)
		--: returns(Action)
		local own = { discriminator = "action", does = kinds.Doing(watcher).create_observed_value(value.does), how = value.how, result = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Action.result"))).create_observed_value(value.result), at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Action)
		if keeps(watcher, "About.title") and keeps(watcher, "Action.result") and keeps(watcher, "Delegates.task") and keeps(watcher, "OtherDoing.given") and keeps(watcher, "Part.new_text") and keeps(watcher, "Part.old_text") and keeps(watcher, "Runs.command") and keeps(watcher, "Written.content") then Action_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, session.Action)
		--: returns(session.Action)
		return Action_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Action)
		--: returns(session.Action)
		local kept = {} --: is(kept, List(session.Action))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "action",
			does = kinds.Doing(watcher).wrap(value.does),
			how = value.how,
			result = value.result,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Action)
		kept[1] = wrapped
		Action_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Action(value)
	--: is(value, Action)
	--: returns(String)
	return call_observer.format_record("Action", call_observer.format_field("does", texts.Doing(value.does)) .. call_observer.format_field("how", texts.How(value.how)) .. call_observer.format_field("result", call_observer.create_optional_formatter(call_observer.text_from_content)(value.result)) .. call_observer.format_field("at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_unix_seconds)) .. call_observer.format_field("can_go_on_from", call_observer.text_from_boolean(value.can_go_on_from)))
end
function walks.Action(value, visitor)
	--: is(value, Action)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Action
	if take then take(value) end
	walks.Doing(value.does, visitor)
end

function kinds.Notice(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Notice, Notice))
	local function create_observed_value(value)
		--: is(value, session.Notice)
		--: returns(Notice)
		local own = { discriminator = "notice", text = call_observer.create_content_wrapper(keeps(watcher, "Notice.text")).create_observed_value(value.text), is_trouble = value.is_trouble, at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Notice)
		if keeps(watcher, "Notice.text") then Notice_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, session.Notice)
		--: returns(session.Notice)
		return Notice_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Notice)
		--: returns(session.Notice)
		local kept = {} --: is(kept, List(session.Notice))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "notice",
			text = value.text,
			is_trouble = value.is_trouble,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Notice)
		kept[1] = wrapped
		Notice_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Notice(value)
	--: is(value, Notice)
	--: returns(String)
	return call_observer.format_record("Notice", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("is_trouble", call_observer.text_from_boolean(value.is_trouble)) .. call_observer.format_field("at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_unix_seconds)) .. call_observer.format_field("can_go_on_from", call_observer.text_from_boolean(value.can_go_on_from)))
end
function walks.Notice(value, visitor)
	--: is(value, Notice)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Notice
	if take then take(value) end
end

function kinds.Unknown(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Unknown, Unknown))
	local function create_observed_value(value)
		--: is(value, session.Unknown)
		--: returns(Unknown)
		local own = { discriminator = "unknown", called = value.called, text = call_observer.create_content_wrapper(keeps(watcher, "Unknown.text")).create_observed_value(value.text), at_unix_seconds = value.at_unix_seconds, can_go_on_from = value.can_go_on_from, is_same_as = value.is_same_as } --: is(own, Unknown)
		if keeps(watcher, "Unknown.text") then Unknown_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, session.Unknown)
		--: returns(session.Unknown)
		return Unknown_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Unknown)
		--: returns(session.Unknown)
		local kept = {} --: is(kept, List(session.Unknown))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "unknown",
			called = value.called,
			text = value.text,
			at_unix_seconds = value.at_unix_seconds,
			can_go_on_from = value.can_go_on_from,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Entry(watcher)),
		} --: is(wrapped, session.Unknown)
		kept[1] = wrapped
		Unknown_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Unknown(value)
	--: is(value, Unknown)
	--: returns(String)
	return call_observer.format_record("Unknown", call_observer.format_field("called", call_observer.quote_text(value.called)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_unix_seconds)) .. call_observer.format_field("can_go_on_from", call_observer.text_from_boolean(value.can_go_on_from)))
end
function walks.Unknown(value, visitor)
	--: is(value, Unknown)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Unknown
	if take then take(value) end
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Entry, Entry))
	local function create_observed_value(value)
		--: is(value, session.Entry)
		--: returns(Entry)
		if value.discriminator == "text" then return kinds.Text(watcher).create_observed_value(value)
		elseif value.discriminator == "thought" then return kinds.Thought(watcher).create_observed_value(value)
		elseif value.discriminator == "action" then return kinds.Action(watcher).create_observed_value(value)
		elseif value.discriminator == "notice" then return kinds.Notice(watcher).create_observed_value(value)
		else return kinds.Unknown(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, session.Entry)
		--: returns(session.Entry)
		if value.discriminator == "text" then return kinds.Text(watcher).unwrap(value)
		elseif value.discriminator == "thought" then return kinds.Thought(watcher).unwrap(value)
		elseif value.discriminator == "action" then return kinds.Action(watcher).unwrap(value)
		elseif value.discriminator == "notice" then return kinds.Notice(watcher).unwrap(value)
		else return kinds.Unknown(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Entry)
		--: returns(session.Entry)
		if value.discriminator == "text" then return kinds.Text(watcher).wrap(value)
		elseif value.discriminator == "thought" then return kinds.Thought(watcher).wrap(value)
		elseif value.discriminator == "action" then return kinds.Action(watcher).wrap(value)
		elseif value.discriminator == "notice" then return kinds.Notice(watcher).wrap(value)
		else return kinds.Unknown(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Entry(value)
	--: is(value, Entry)
	--: returns(String)
		if value.discriminator == "text" then return texts.Text(value)
		elseif value.discriminator == "thought" then return texts.Thought(value)
		elseif value.discriminator == "action" then return texts.Action(value)
		elseif value.discriminator == "notice" then return texts.Notice(value)
		else return texts.Unknown(value) end
end
function walks.Entry(value, visitor)
	--: is(value, Entry)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "text" then walks.Text(value, visitor)
		elseif value.discriminator == "thought" then walks.Thought(value, visitor)
		elseif value.discriminator == "action" then walks.Action(value, visitor)
		elseif value.discriminator == "notice" then walks.Notice(value, visitor)
		else walks.Unknown(value, visitor) end
end

function kinds.Choice(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Choice, Choice))
	local function create_observed_value(value)
		--: is(value, session.Choice)
		--: returns(Choice)
		local own = { text = call_observer.create_content_wrapper(keeps(watcher, "Choice.text")).create_observed_value(value.text), description = call_observer.create_content_wrapper(keeps(watcher, "Choice.description")).create_observed_value(value.description) } --: is(own, Choice)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Choice(value)
	--: is(value, Choice)
	--: returns(String)
	return call_observer.format_record("Choice", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("description", call_observer.text_from_content(value.description)))
end

function kinds.Question(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Question, Question))
	local function create_observed_value(value)
		--: is(value, session.Question)
		--: returns(Question)
		local own = { text = call_observer.create_content_wrapper(keeps(watcher, "Question.text")).create_observed_value(value.text), choices = call_observer.create_list_wrapper(kinds.Choice(watcher)).create_observed_value(value.choices), can_choose_several = value.can_choose_several } --: is(own, Question)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Question(value)
	--: is(value, Question)
	--: returns(String)
	return call_observer.format_record("Question", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("choices", call_observer.create_list_formatter(texts.Choice)(value.choices)) .. call_observer.format_field("can_choose_several", call_observer.text_from_boolean(value.can_choose_several)))
end

function kinds.Chosen(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Chosen, Chosen))
	local function create_observed_value(value)
		--: is(value, session.Chosen)
		--: returns(Chosen)
		local own = {  } --: is(own, Chosen)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Chosen(_)
	--: is(_, Chosen)
	--: returns(String)
	return "Chosen"
end

function kinds.WaitForPermission(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.WaitForPermission, WaitForPermission))
	local function create_observed_value(value)
		--: is(value, session.WaitForPermission)
		--: returns(WaitForPermission)
		local own = { discriminator = "permission", does = kinds.Doing(watcher).create_observed_value(value.does) } --: is(own, WaitForPermission)
		return own
	end
	local function unwrap(value)
		--: is(value, session.WaitForPermission)
		--: returns(session.WaitForPermission)
		return { discriminator = "permission", does = kinds.Doing(watcher).unwrap(value.does) }
	end
	local function wrap(value)
		--: is(value, session.WaitForPermission)
		--: returns(session.WaitForPermission)
		return {
			discriminator = "permission",
			does = kinds.Doing(watcher).wrap(value.does),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.WaitForPermission(value)
	--: is(value, WaitForPermission)
	--: returns(String)
	return call_observer.format_record("WaitForPermission", call_observer.format_field("does", texts.Doing(value.does)))
end
function walks.WaitForPermission(value, visitor)
	--: is(value, WaitForPermission)
	--: is(visitor, Visitor)
	--: returns()
	walks.Doing(value.does, visitor)
end

function kinds.WaitForAnswer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.WaitForAnswer, WaitForAnswer))
	local function create_observed_value(value)
		--: is(value, session.WaitForAnswer)
		--: returns(WaitForAnswer)
		local own = { discriminator = "question", questions = call_observer.create_list_wrapper(kinds.Question(watcher)).create_observed_value(value.questions), answer = value.answer, decline_to_answer = value.decline_to_answer } --: is(own, WaitForAnswer)
		if keeps(watcher, "Choice.description") and keeps(watcher, "Choice.text") and keeps(watcher, "Question.text") then WaitForAnswer_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, session.WaitForAnswer)
		--: returns(session.WaitForAnswer)
		return WaitForAnswer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.WaitForAnswer)
		--: returns(session.WaitForAnswer)
		local own_answer = value.answer
		local own_decline_to_answer = value.decline_to_answer
		local kept = {} --: is(kept, List(session.WaitForAnswer))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "question",
			questions = value.questions,
			answer = own_answer and function(given, told)
			local given_noted = call_observer.create_list_wrapper(call_observer.create_list_wrapper(kinds.Chosen(watcher))).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_answer(call_observer.create_list_wrapper(call_observer.create_list_wrapper(kinds.Chosen(watcher))).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "session.WaitForAnswer.answer", on = on(), given = given_noted, result = result } --: is(call, WaitForAnswer_answer)
				return call
			end)(told)
		end or nil,
			decline_to_answer = own_decline_to_answer and call_observer.wrap_async_function(own_decline_to_answer, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "session.WaitForAnswer.decline_to_answer", on = on(), result = result } --: is(call, WaitForAnswer_decline_to_answer)
				return call
			end) or nil,
		} --: is(wrapped, session.WaitForAnswer)
		kept[1] = wrapped
		WaitForAnswer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.WaitForAnswer(value)
	--: is(value, WaitForAnswer)
	--: returns(String)
	return call_observer.format_record("WaitForAnswer", call_observer.format_field("questions", call_observer.create_list_formatter(texts.Question)(value.questions)))
end
function walks.WaitForAnswer(value, visitor)
	--: is(value, WaitForAnswer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.WaitForAnswer
	if take then take(value) end
end

function kinds.Wait(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Wait, Wait))
	local function create_observed_value(value)
		--: is(value, session.Wait)
		--: returns(Wait)
		if value.discriminator == "permission" then return kinds.WaitForPermission(watcher).create_observed_value(value)
		else return kinds.WaitForAnswer(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, session.Wait)
		--: returns(session.Wait)
		if value.discriminator == "permission" then return kinds.WaitForPermission(watcher).unwrap(value)
		else return kinds.WaitForAnswer(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Wait)
		--: returns(session.Wait)
		if value.discriminator == "permission" then return kinds.WaitForPermission(watcher).wrap(value)
		else return kinds.WaitForAnswer(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Wait(value)
	--: is(value, Wait)
	--: returns(String)
		if value.discriminator == "permission" then return texts.WaitForPermission(value)
		else return texts.WaitForAnswer(value) end
end
function walks.Wait(value, visitor)
	--: is(value, Wait)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "permission" then walks.WaitForPermission(value, visitor)
		else walks.WaitForAnswer(value, visitor) end
end

function kinds.Idle(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(session.Idle, session.Idle))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Idle(_)
	--: is(_, session.Idle)
	--: returns(String)
	return "Idle"
end

function kinds.Working(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(session.Working, session.Working))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Working(_)
	--: is(_, session.Working)
	--: returns(String)
	return "Working"
end

function kinds.Waiting(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Waiting, Waiting))
	local function create_observed_value(value)
		--: is(value, session.Waiting)
		--: returns(Waiting)
		local own = { discriminator = "waiting", waits_for = call_observer.create_list_wrapper(kinds.Wait(watcher)).create_observed_value(value.waits_for) } --: is(own, Waiting)
		return own
	end
	local function unwrap(value)
		--: is(value, session.Waiting)
		--: returns(session.Waiting)
		return { discriminator = "waiting", waits_for = call_observer.create_list_wrapper(kinds.Wait(watcher)).unwrap(value.waits_for) }
	end
	local function wrap(value)
		--: is(value, session.Waiting)
		--: returns(session.Waiting)
		return {
			discriminator = "waiting",
			waits_for = call_observer.create_list_wrapper(kinds.Wait(watcher)).wrap(value.waits_for),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Waiting(value)
	--: is(value, Waiting)
	--: returns(String)
	return call_observer.format_record("Waiting", call_observer.format_field("waits_for", call_observer.create_list_formatter(texts.Wait)(value.waits_for)))
end
function walks.Waiting(value, visitor)
	--: is(value, Waiting)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Wait)(value.waits_for, visitor)
end

function kinds.Ended(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(session.Ended, session.Ended))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Ended(value)
	--: is(value, session.Ended)
	--: returns(String)
	return call_observer.format_record("Ended", call_observer.format_field("why", call_observer.quote_text(value.why)))
end

function kinds.State(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.State, State))
	local function create_observed_value(value)
		--: is(value, session.State)
		--: returns(State)
		if value.discriminator == "idle" then return kinds.Idle(watcher).create_observed_value(value)
		elseif value.discriminator == "working" then return kinds.Working(watcher).create_observed_value(value)
		elseif value.discriminator == "waiting" then return kinds.Waiting(watcher).create_observed_value(value)
		else return kinds.Ended(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, session.State)
		--: returns(session.State)
		if value.discriminator == "idle" then return kinds.Idle(watcher).unwrap(value)
		elseif value.discriminator == "working" then return kinds.Working(watcher).unwrap(value)
		elseif value.discriminator == "waiting" then return kinds.Waiting(watcher).unwrap(value)
		else return kinds.Ended(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.State)
		--: returns(session.State)
		if value.discriminator == "idle" then return kinds.Idle(watcher).wrap(value)
		elseif value.discriminator == "working" then return kinds.Working(watcher).wrap(value)
		elseif value.discriminator == "waiting" then return kinds.Waiting(watcher).wrap(value)
		else return kinds.Ended(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.State(value)
	--: is(value, State)
	--: returns(String)
		if value.discriminator == "idle" then return texts.Idle(value)
		elseif value.discriminator == "working" then return texts.Working(value)
		elseif value.discriminator == "waiting" then return texts.Waiting(value)
		else return texts.Ended(value) end
end
function walks.State(value, visitor)
	--: is(value, State)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "idle" then return
		elseif value.discriminator == "working" then return
		elseif value.discriminator == "waiting" then walks.Waiting(value, visitor)
		else return end
end

function kinds.Added(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Added, Added))
	local function create_observed_value(value)
		--: is(value, session.Added)
		--: returns(Added)
		local own = { discriminator = "added", entry = kinds.Entry(watcher).create_observed_value(value.entry) } --: is(own, Added)
		return own
	end
	local function unwrap(value)
		--: is(value, session.Added)
		--: returns(session.Added)
		return { discriminator = "added", entry = kinds.Entry(watcher).unwrap(value.entry) }
	end
	local function wrap(value)
		--: is(value, session.Added)
		--: returns(session.Added)
		return {
			discriminator = "added",
			entry = kinds.Entry(watcher).wrap(value.entry),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Added(value)
	--: is(value, Added)
	--: returns(String)
	return call_observer.format_record("Added", call_observer.format_field("entry", texts.Entry(value.entry)))
end
function walks.Added(value, visitor)
	--: is(value, Added)
	--: is(visitor, Visitor)
	--: returns()
	walks.Entry(value.entry, visitor)
end

function kinds.EntryChanged(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.EntryChanged, EntryChanged))
	local function create_observed_value(value)
		--: is(value, session.EntryChanged)
		--: returns(EntryChanged)
		local own = { discriminator = "changed", entry = kinds.Entry(watcher).create_observed_value(value.entry) } --: is(own, EntryChanged)
		return own
	end
	local function unwrap(value)
		--: is(value, session.EntryChanged)
		--: returns(session.EntryChanged)
		return { discriminator = "changed", entry = kinds.Entry(watcher).unwrap(value.entry) }
	end
	local function wrap(value)
		--: is(value, session.EntryChanged)
		--: returns(session.EntryChanged)
		return {
			discriminator = "changed",
			entry = kinds.Entry(watcher).wrap(value.entry),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.EntryChanged(value)
	--: is(value, EntryChanged)
	--: returns(String)
	return call_observer.format_record("EntryChanged", call_observer.format_field("entry", texts.Entry(value.entry)))
end
function walks.EntryChanged(value, visitor)
	--: is(value, EntryChanged)
	--: is(visitor, Visitor)
	--: returns()
	walks.Entry(value.entry, visitor)
end

function kinds.Writing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Writing, Writing))
	local function create_observed_value(value)
		--: is(value, session.Writing)
		--: returns(Writing)
		local own = { discriminator = "writing", is_thought = value.is_thought, piece = call_observer.create_content_wrapper(keeps(watcher, "Writing.piece")).create_observed_value(value.piece) } --: is(own, Writing)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Writing(value)
	--: is(value, Writing)
	--: returns(String)
	return call_observer.format_record("Writing", call_observer.format_field("is_thought", call_observer.text_from_boolean(value.is_thought)) .. call_observer.format_field("piece", call_observer.text_from_content(value.piece)))
end

function kinds.StateChanged(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.StateChanged, StateChanged))
	local function create_observed_value(value)
		--: is(value, session.StateChanged)
		--: returns(StateChanged)
		local own = { discriminator = "state", state = kinds.State(watcher).create_observed_value(value.state) } --: is(own, StateChanged)
		return own
	end
	local function unwrap(value)
		--: is(value, session.StateChanged)
		--: returns(session.StateChanged)
		return { discriminator = "state", state = kinds.State(watcher).unwrap(value.state) }
	end
	local function wrap(value)
		--: is(value, session.StateChanged)
		--: returns(session.StateChanged)
		return {
			discriminator = "state",
			state = kinds.State(watcher).wrap(value.state),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.StateChanged(value)
	--: is(value, StateChanged)
	--: returns(String)
	return call_observer.format_record("StateChanged", call_observer.format_field("state", texts.State(value.state)))
end
function walks.StateChanged(value, visitor)
	--: is(value, StateChanged)
	--: is(visitor, Visitor)
	--: returns()
	walks.State(value.state, visitor)
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Happening, Happening))
	local function create_observed_value(value)
		--: is(value, session.Happening)
		--: returns(Happening)
		if value.discriminator == "added" then return kinds.Added(watcher).create_observed_value(value)
		elseif value.discriminator == "changed" then return kinds.EntryChanged(watcher).create_observed_value(value)
		elseif value.discriminator == "writing" then return kinds.Writing(watcher).create_observed_value(value)
		else return kinds.StateChanged(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, session.Happening)
		--: returns(session.Happening)
		if value.discriminator == "added" then return kinds.Added(watcher).unwrap(value)
		elseif value.discriminator == "changed" then return kinds.EntryChanged(watcher).unwrap(value)
		elseif value.discriminator == "writing" then return kinds.Writing(watcher).unwrap(value)
		else return kinds.StateChanged(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Happening)
		--: returns(session.Happening)
		if value.discriminator == "added" then return kinds.Added(watcher).wrap(value)
		elseif value.discriminator == "changed" then return kinds.EntryChanged(watcher).wrap(value)
		elseif value.discriminator == "writing" then return kinds.Writing(watcher).wrap(value)
		else return kinds.StateChanged(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Happening(value)
	--: is(value, Happening)
	--: returns(String)
		if value.discriminator == "added" then return texts.Added(value)
		elseif value.discriminator == "changed" then return texts.EntryChanged(value)
		elseif value.discriminator == "writing" then return texts.Writing(value)
		else return texts.StateChanged(value) end
end
function walks.Happening(value, visitor)
	--: is(value, Happening)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "added" then walks.Added(value, visitor)
		elseif value.discriminator == "changed" then walks.EntryChanged(value, visitor)
		elseif value.discriminator == "writing" then return
		else walks.StateChanged(value, visitor) end
end

function kinds.About(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.About, About))
	local function create_observed_value(value)
		--: is(value, session.About)
		--: returns(About)
		local own = { program_name = value.program_name, title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "About.title"))).create_observed_value(value.title), directory = value.directory, model_name = value.model_name, started_at_unix_seconds = value.started_at_unix_seconds, changed_at_unix_seconds = value.changed_at_unix_seconds } --: is(own, About)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.About(value)
	--: is(value, About)
	--: returns(String)
	return call_observer.format_record("About", call_observer.format_field("program_name", call_observer.quote_text(value.program_name)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("directory", call_observer.create_optional_formatter(call_observer.quote_text)(value.directory)) .. call_observer.format_field("model_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.model_name)) .. call_observer.format_field("started_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.started_at_unix_seconds)) .. call_observer.format_field("changed_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.changed_at_unix_seconds)))
end

function kinds.Usage(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(session.Usage, session.Usage))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Usage(value)
	--: is(value, session.Usage)
	--: returns(String)
	return call_observer.format_record("Usage", call_observer.format_field("input_tokens", call_observer.text_from_number(value.input_tokens)) .. call_observer.format_field("cached_input_tokens", call_observer.text_from_number(value.cached_input_tokens)) .. call_observer.format_field("output_tokens", call_observer.text_from_number(value.output_tokens)) .. call_observer.format_field("estimated_us_dollars", call_observer.create_optional_formatter(call_observer.text_from_number)(value.estimated_us_dollars)))
end

function kinds.Talk(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Talk, session.Talk))
	local function unwrap(value)
		--: is(value, session.Talk)
		--: returns(session.Talk)
		return Talk_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Talk)
		--: returns(session.Talk)
		local own_send_text = value.send_text
		local own_stop_working = value.stop_working
		local own_end_session = value.end_session
		local kept = {} --: is(kept, List(session.Talk))
		local function on() return kept[1] or value end
		local wrapped = {
			hears_while_working = value.hears_while_working,
			send_text = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "Talk.send_text")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_send_text(call_observer.create_content_wrapper(keeps(watcher, "Talk.send_text")).unwrap(given), own_told) end, kinds.Entry(watcher), watcher.began, function(result)
				local call = { does = "session.Talk.send_text", on = on(), given = given_noted, result = result } --: is(call, Talk_send_text)
				return call
			end)(told)
		end,
			stop_working = call_observer.wrap_async_function(own_stop_working, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "session.Talk.stop_working", on = on(), result = result } --: is(call, Talk_stop_working)
				return call
			end),
			end_session = call_observer.wrap_async_function(own_end_session, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "session.Talk.end_session", on = on(), result = result } --: is(call, Talk_end_session)
				return call
			end),
		} --: is(wrapped, session.Talk)
		kept[1] = wrapped
		Talk_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Talk(value)
	--: is(value, session.Talk)
	--: returns(String)
	return call_observer.format_record("Talk", call_observer.format_field("hears_while_working", call_observer.text_from_boolean(value.hears_while_working)))
end
function walks.Talk(value, visitor)
	--: is(value, session.Talk)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Talk
	if take then take(value) end
end

function kinds.Session(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Session, Session))
	local function create_observed_value(value)
		--: is(value, session.Session)
		--: returns(Session)
		local own = { key = value.key, about = kinds.About(watcher).create_observed_value(value.about), list_entries = value.list_entries, find_usage = value.find_usage, follow = value.follow, talk = value.talk } --: is(own, Session)
		if keeps(watcher, "About.title") then Session_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, session.Session)
		--: returns(session.Session)
		return Session_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Session)
		--: returns(session.Session)
		local own_list_entries = value.list_entries
		local own_find_usage = value.find_usage
		local own_follow = value.follow
		local kept = {} --: is(kept, List(session.Session))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			key = value.key,
			about = value.about,
			list_entries = call_observer.wrap_list_function(own_list_entries, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "session.Session.list_entries", on = on(), part = part, result = result } --: is(call, Session_list_entries)
				return call
			end, 1),
			find_usage = own_find_usage and call_observer.wrap_async_function(own_find_usage, kinds.Usage(watcher), watcher.began, function(result)
				local call = { does = "session.Session.find_usage", on = on(), result = result } --: is(call, Session_find_usage)
				return call
			end) or nil,
			follow = own_follow and call_observer.observe_subscription(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "session.Session.follow", on = on(), heard = heard } --: is(call, Session_follow)
				return call
			end) or nil,
			talk = call_observer.create_optional_wrapper(kinds.Talk(watcher)).wrap(value.talk),
		} --: is(wrapped, session.Session)
		kept[1] = wrapped
		Session_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Session(value)
	--: is(value, Session)
	--: returns(String)
	return call_observer.format_record("Session", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("about", texts.About(value.about)) .. call_observer.format_field("talk", call_observer.create_optional_formatter(texts.Talk)(value.talk)))
end
function walks.Session(value, visitor)
	--: is(value, Session)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Session
	if take then take(value) end
	call_observer.walk_optional(walks.Talk)(value.talk, visitor)
end

function kinds.WayToAllow(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.WayToAllow, session.WayToAllow))
	local function unwrap(value)
		--: is(value, session.WayToAllow)
		--: returns(session.WayToAllow)
		return WayToAllow_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.WayToAllow)
		--: returns(session.WayToAllow)
		local own_allow_it = value.allow_it
		local kept = {} --: is(kept, List(session.WayToAllow))
		local function on() return kept[1] or value end
		local wrapped = {
			allows_what = value.allows_what,
			is_only_once = value.is_only_once,
			allow_it = call_observer.wrap_async_function(own_allow_it, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "session.WayToAllow.allow_it", on = on(), result = result } --: is(call, WayToAllow_allow_it)
				return call
			end),
		} --: is(wrapped, session.WayToAllow)
		kept[1] = wrapped
		WayToAllow_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.WayToAllow(value)
	--: is(value, session.WayToAllow)
	--: returns(String)
	return call_observer.format_record("WayToAllow", call_observer.format_field("allows_what", call_observer.quote_text(value.allows_what)) .. call_observer.format_field("is_only_once", call_observer.text_from_boolean(value.is_only_once)))
end
function walks.WayToAllow(value, visitor)
	--: is(value, session.WayToAllow)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.WayToAllow
	if take then take(value) end
end

function kinds.Request(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Request, Request))
	local function create_observed_value(value)
		--: is(value, session.Request)
		--: returns(Request)
		local own = { does = kinds.Doing(watcher).create_observed_value(value.does), why = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Request.why"))).create_observed_value(value.why), who_asks = value.who_asks, is_same_as = value.is_same_as, hears_reason = value.hears_reason, ways_to_allow = value.ways_to_allow, refuse = value.refuse } --: is(own, Request)
		if keeps(watcher, "About.title") and keeps(watcher, "Delegates.task") and keeps(watcher, "OtherDoing.given") and keeps(watcher, "Part.new_text") and keeps(watcher, "Part.old_text") and keeps(watcher, "Request.why") and keeps(watcher, "Runs.command") and keeps(watcher, "Written.content") then Request_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, session.Request)
		--: returns(session.Request)
		return Request_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Request)
		--: returns(session.Request)
		local own_refuse = value.refuse
		local kept = {} --: is(kept, List(session.Request))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			does = kinds.Doing(watcher).wrap(value.does),
			why = value.why,
			who_asks = value.who_asks,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Request(watcher)),
			hears_reason = value.hears_reason,
			ways_to_allow = call_observer.create_list_wrapper(kinds.WayToAllow(watcher)).wrap(value.ways_to_allow),
			refuse = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "Request.refuse")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_refuse(call_observer.create_content_wrapper(keeps(watcher, "Request.refuse")).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "session.Request.refuse", on = on(), given = given_noted, result = result } --: is(call, Request_refuse)
				return call
			end)(told)
		end,
		} --: is(wrapped, session.Request)
		kept[1] = wrapped
		Request_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Request(value)
	--: is(value, Request)
	--: returns(String)
	return call_observer.format_record("Request", call_observer.format_field("does", texts.Doing(value.does)) .. call_observer.format_field("why", call_observer.create_optional_formatter(call_observer.text_from_content)(value.why)) .. call_observer.format_field("who_asks", call_observer.create_optional_formatter(call_observer.quote_text)(value.who_asks)) .. call_observer.format_field("hears_reason", call_observer.text_from_boolean(value.hears_reason)) .. call_observer.format_field("ways_to_allow", call_observer.create_list_formatter(texts.WayToAllow)(value.ways_to_allow)))
end
function walks.Request(value, visitor)
	--: is(value, Request)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Request
	if take then take(value) end
	walks.Doing(value.does, visitor)
	call_observer.walk_list(walks.WayToAllow)(value.ways_to_allow, visitor)
end

function kinds.Asked(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Asked, Asked))
	local function create_observed_value(value)
		--: is(value, session.Asked)
		--: returns(Asked)
		local own = { discriminator = "asked", request = kinds.Request(watcher).create_observed_value(value.request) } --: is(own, Asked)
		return own
	end
	local function unwrap(value)
		--: is(value, session.Asked)
		--: returns(session.Asked)
		return { discriminator = "asked", request = kinds.Request(watcher).unwrap(value.request) }
	end
	local function wrap(value)
		--: is(value, session.Asked)
		--: returns(session.Asked)
		return {
			discriminator = "asked",
			request = kinds.Request(watcher).wrap(value.request),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Asked(value)
	--: is(value, Asked)
	--: returns(String)
	return call_observer.format_record("Asked", call_observer.format_field("request", texts.Request(value.request)))
end
function walks.Asked(value, visitor)
	--: is(value, Asked)
	--: is(visitor, Visitor)
	--: returns()
	walks.Request(value.request, visitor)
end

function kinds.Settled(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Settled, Settled))
	local function create_observed_value(value)
		--: is(value, session.Settled)
		--: returns(Settled)
		local own = { discriminator = "settled", request = kinds.Request(watcher).create_observed_value(value.request) } --: is(own, Settled)
		return own
	end
	local function unwrap(value)
		--: is(value, session.Settled)
		--: returns(session.Settled)
		return { discriminator = "settled", request = kinds.Request(watcher).unwrap(value.request) }
	end
	local function wrap(value)
		--: is(value, session.Settled)
		--: returns(session.Settled)
		return {
			discriminator = "settled",
			request = kinds.Request(watcher).wrap(value.request),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Settled(value)
	--: is(value, Settled)
	--: returns(String)
	return call_observer.format_record("Settled", call_observer.format_field("request", texts.Request(value.request)))
end
function walks.Settled(value, visitor)
	--: is(value, Settled)
	--: is(visitor, Visitor)
	--: returns()
	walks.Request(value.request, visitor)
end

function kinds.Asking(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Asking, Asking))
	local function create_observed_value(value)
		--: is(value, session.Asking)
		--: returns(Asking)
		if value.discriminator == "asked" then return kinds.Asked(watcher).create_observed_value(value)
		else return kinds.Settled(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, session.Asking)
		--: returns(session.Asking)
		if value.discriminator == "asked" then return kinds.Asked(watcher).unwrap(value)
		else return kinds.Settled(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, session.Asking)
		--: returns(session.Asking)
		if value.discriminator == "asked" then return kinds.Asked(watcher).wrap(value)
		else return kinds.Settled(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Asking(value)
	--: is(value, Asking)
	--: returns(String)
		if value.discriminator == "asked" then return texts.Asked(value)
		else return texts.Settled(value) end
end
function walks.Asking(value, visitor)
	--: is(value, Asking)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "asked" then walks.Asked(value, visitor)
		else walks.Settled(value, visitor) end
end

function kinds.Permissions(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Permissions, session.Permissions))
	local function unwrap(value)
		--: is(value, session.Permissions)
		--: returns(session.Permissions)
		return Permissions_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Permissions)
		--: returns(session.Permissions)
		local own_follow_requests = value.follow_requests
		local kept = {} --: is(kept, List(session.Permissions))
		local function on() return kept[1] or value end
		local wrapped = {
			follow_requests = call_observer.observe_subscription(own_follow_requests, kinds.Asking(watcher), watcher.began, function(heard)
				local call = { does = "session.Permissions.follow_requests", on = on(), heard = heard } --: is(call, Permissions_follow_requests)
				return call
			end),
		} --: is(wrapped, session.Permissions)
		kept[1] = wrapped
		Permissions_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Permissions(_)
	--: is(_, session.Permissions)
	--: returns(String)
	return "Permissions"
end
function walks.Permissions(value, visitor)
	--: is(value, session.Permissions)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Permissions
	if take then take(value) end
end

function kinds.SavedSessions(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.SavedSessions, session.SavedSessions))
	local function unwrap(value)
		--: is(value, session.SavedSessions)
		--: returns(session.SavedSessions)
		return SavedSessions_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.SavedSessions)
		--: returns(session.SavedSessions)
		local own_list_sessions = value.list_sessions
		local own_find_one = value.find_one
		local kept = {} --: is(kept, List(session.SavedSessions))
		local function on() return kept[1] or value end
		local wrapped = {
			list_sessions = call_observer.wrap_list_function(own_list_sessions, kinds.Session(watcher), watcher.began, function(part, result)
				local call = { does = "session.SavedSessions.list_sessions", on = on(), part = part, result = result } --: is(call, SavedSessions_list_sessions)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Session(watcher)), watcher.began, function(result)
				local call = { does = "session.SavedSessions.find_one", on = on(), given = given_noted, result = result } --: is(call, SavedSessions_find_one)
				return call
			end)(told)
		end,
		} --: is(wrapped, session.SavedSessions)
		kept[1] = wrapped
		SavedSessions_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SavedSessions(_)
	--: is(_, session.SavedSessions)
	--: returns(String)
	return "SavedSessions"
end
function walks.SavedSessions(value, visitor)
	--: is(value, session.SavedSessions)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SavedSessions
	if take then take(value) end
end

function kinds.Started(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Started, Started))
	local function create_observed_value(value)
		--: is(value, session.Started)
		--: returns(Started)
		local own = { session = kinds.Session(watcher).create_observed_value(value.session), permissions = value.permissions } --: is(own, Started)
		return own
	end
	local function unwrap(value)
		--: is(value, session.Started)
		--: returns(session.Started)
		return { session = kinds.Session(watcher).unwrap(value.session), permissions = kinds.Permissions(watcher).unwrap(value.permissions) }
	end
	local function wrap(value)
		--: is(value, session.Started)
		--: returns(session.Started)
		return {
			session = kinds.Session(watcher).wrap(value.session),
			permissions = kinds.Permissions(watcher).wrap(value.permissions),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Started(value)
	--: is(value, Started)
	--: returns(String)
	return call_observer.format_record("Started", call_observer.format_field("session", texts.Session(value.session)) .. call_observer.format_field("permissions", texts.Permissions(value.permissions)))
end
function walks.Started(value, visitor)
	--: is(value, Started)
	--: is(visitor, Visitor)
	--: returns()
	walks.Session(value.session, visitor)
	walks.Permissions(value.permissions, visitor)
end

function kinds.Agent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(session.Agent, session.Agent))
	local function unwrap(value)
		--: is(value, session.Agent)
		--: returns(session.Agent)
		return Agent_originals[value] or value
	end
	local function wrap(value)
		--: is(value, session.Agent)
		--: returns(session.Agent)
		local own_start_session = value.start_session
		local own_list_running = value.list_running
		local own_go_on = value.go_on
		local own_go_on_from = value.go_on_from
		local kept = {} --: is(kept, List(session.Agent))
		local function on() return kept[1] or value end
		local wrapped = {
			start_session = call_observer.wrap_async_function(own_start_session, kinds.Started(watcher), watcher.began, function(result)
				local call = { does = "session.Agent.start_session", on = on(), result = result } --: is(call, Agent_start_session)
				return call
			end),
			list_running = call_observer.wrap_list_function(own_list_running, kinds.Started(watcher), watcher.began, function(part, result)
				local call = { does = "session.Agent.list_running", on = on(), part = part, result = result } --: is(call, Agent_list_running)
				return call
			end, 1),
			go_on = own_go_on and function(given, told)
			local given_noted = kinds.Session(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_go_on(kinds.Session(watcher).unwrap(given), own_told) end, kinds.Started(watcher), watcher.began, function(result)
				local call = { does = "session.Agent.go_on", on = on(), given = given_noted, result = result } --: is(call, Agent_go_on)
				return call
			end)(told)
		end or nil,
			go_on_from = own_go_on_from and function(given, told)
			local given_noted = kinds.Entry(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_go_on_from(kinds.Entry(watcher).unwrap(given), own_told) end, kinds.Started(watcher), watcher.began, function(result)
				local call = { does = "session.Agent.go_on_from", on = on(), given = given_noted, result = result } --: is(call, Agent_go_on_from)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, session.Agent)
		kept[1] = wrapped
		Agent_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Agent(_)
	--: is(_, session.Agent)
	--: returns(String)
	return "Agent"
end
function walks.Agent(value, visitor)
	--: is(value, session.Agent)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Agent
	if take then take(value) end
end

function M.Text(value, watcher)
	--: is(value, session.Text)
	--: is(watcher, Watcher)
	--: returns(session.Text)
	return kinds.Text(watcher).wrap(value)
end

function M.Thought(value, watcher)
	--: is(value, session.Thought)
	--: is(watcher, Watcher)
	--: returns(session.Thought)
	return kinds.Thought(watcher).wrap(value)
end

function M.Action(value, watcher)
	--: is(value, session.Action)
	--: is(watcher, Watcher)
	--: returns(session.Action)
	return kinds.Action(watcher).wrap(value)
end

function M.Notice(value, watcher)
	--: is(value, session.Notice)
	--: is(watcher, Watcher)
	--: returns(session.Notice)
	return kinds.Notice(watcher).wrap(value)
end

function M.Unknown(value, watcher)
	--: is(value, session.Unknown)
	--: is(watcher, Watcher)
	--: returns(session.Unknown)
	return kinds.Unknown(watcher).wrap(value)
end

function M.WaitForAnswer(value, watcher)
	--: is(value, session.WaitForAnswer)
	--: is(watcher, Watcher)
	--: returns(session.WaitForAnswer)
	return kinds.WaitForAnswer(watcher).wrap(value)
end

function M.Talk(value, watcher)
	--: is(value, session.Talk)
	--: is(watcher, Watcher)
	--: returns(session.Talk)
	return kinds.Talk(watcher).wrap(value)
end

function M.Session(value, watcher)
	--: is(value, session.Session)
	--: is(watcher, Watcher)
	--: returns(session.Session)
	return kinds.Session(watcher).wrap(value)
end

function M.WayToAllow(value, watcher)
	--: is(value, session.WayToAllow)
	--: is(watcher, Watcher)
	--: returns(session.WayToAllow)
	return kinds.WayToAllow(watcher).wrap(value)
end

function M.Request(value, watcher)
	--: is(value, session.Request)
	--: is(watcher, Watcher)
	--: returns(session.Request)
	return kinds.Request(watcher).wrap(value)
end

function M.Permissions(value, watcher)
	--: is(value, session.Permissions)
	--: is(watcher, Watcher)
	--: returns(session.Permissions)
	return kinds.Permissions(watcher).wrap(value)
end

function M.SavedSessions(value, watcher)
	--: is(value, session.SavedSessions)
	--: is(watcher, Watcher)
	--: returns(session.SavedSessions)
	return kinds.SavedSessions(watcher).wrap(value)
end

function M.Agent(value, watcher)
	--: is(value, session.Agent)
	--: is(watcher, Watcher)
	--: returns(session.Agent)
	return kinds.Agent(watcher).wrap(value)
end

function M.whole_Text(value)
	--: is(value, Text)
	--: returns(Optional(session.Text))
	return Text_whole[value]
end

function M.whole_Thought(value)
	--: is(value, Thought)
	--: returns(Optional(session.Thought))
	return Thought_whole[value]
end

function M.whole_Action(value)
	--: is(value, Action)
	--: returns(Optional(session.Action))
	return Action_whole[value]
end

function M.whole_Notice(value)
	--: is(value, Notice)
	--: returns(Optional(session.Notice))
	return Notice_whole[value]
end

function M.whole_Unknown(value)
	--: is(value, Unknown)
	--: returns(Optional(session.Unknown))
	return Unknown_whole[value]
end

function M.whole_WaitForAnswer(value)
	--: is(value, WaitForAnswer)
	--: returns(Optional(session.WaitForAnswer))
	return WaitForAnswer_whole[value]
end

function M.whole_Session(value)
	--: is(value, Session)
	--: returns(Optional(session.Session))
	return Session_whole[value]
end

function M.whole_Request(value)
	--: is(value, Request)
	--: returns(Optional(session.Request))
	return Request_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "session.WaitForAnswer.answer" then
		walks.WaitForAnswer(call.on, visitor)
	elseif call.does == "session.WaitForAnswer.decline_to_answer" then
		walks.WaitForAnswer(call.on, visitor)
	elseif call.does == "session.Talk.send_text" then
		walks.Talk(call.on, visitor)
		call_observer.walk_result(walks.Entry)(call.result, visitor)
	elseif call.does == "session.Talk.stop_working" then
		walks.Talk(call.on, visitor)
	elseif call.does == "session.Talk.end_session" then
		walks.Talk(call.on, visitor)
	elseif call.does == "session.Session.list_entries" then
		walks.Session(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Entry))(call.result, visitor)
	elseif call.does == "session.Session.find_usage" then
		walks.Session(call.on, visitor)
	elseif call.does == "session.Session.follow" then
		walks.Session(call.on, visitor)
		call_observer.walk_subscription_event(walks.Happening)(call.heard, visitor)
	elseif call.does == "session.WayToAllow.allow_it" then
		walks.WayToAllow(call.on, visitor)
	elseif call.does == "session.Request.refuse" then
		walks.Request(call.on, visitor)
	elseif call.does == "session.Permissions.follow_requests" then
		walks.Permissions(call.on, visitor)
		call_observer.walk_subscription_event(walks.Asking)(call.heard, visitor)
	elseif call.does == "session.SavedSessions.list_sessions" then
		walks.SavedSessions(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Session))(call.result, visitor)
	elseif call.does == "session.SavedSessions.find_one" then
		walks.SavedSessions(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Session))(call.result, visitor)
	elseif call.does == "session.Agent.start_session" then
		walks.Agent(call.on, visitor)
		call_observer.walk_result(walks.Started)(call.result, visitor)
	elseif call.does == "session.Agent.list_running" then
		walks.Agent(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Started))(call.result, visitor)
	elseif call.does == "session.Agent.go_on" then
		walks.Agent(call.on, visitor)
		walks.Session(call.given, visitor)
		call_observer.walk_result(walks.Started)(call.result, visitor)
	else
		walks.Agent(call.on, visitor)
		walks.Entry(call.given, visitor)
		call_observer.walk_result(walks.Started)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "session.WaitForAnswer.answer" then
		return texts.WaitForAnswer(call.on) .. ": answer(" .. call_observer.create_list_formatter(call_observer.create_list_formatter(texts.Chosen))(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "session.WaitForAnswer.decline_to_answer" then
		return texts.WaitForAnswer(call.on) .. ": decline_to_answer()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "session.Talk.send_text" then
		return texts.Talk(call.on) .. ": send_text(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.Entry)(call.result)
	elseif call.does == "session.Talk.stop_working" then
		return texts.Talk(call.on) .. ": stop_working()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "session.Talk.end_session" then
		return texts.Talk(call.on) .. ": end_session()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "session.Session.list_entries" then
		return texts.Session(call.on) .. ": list_entries(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Entry))(call.result)
	elseif call.does == "session.Session.find_usage" then
		return texts.Session(call.on) .. ": find_usage()" .. call_observer.create_result_formatter(texts.Usage)(call.result)
	elseif call.does == "session.Session.follow" then
		return texts.Session(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.Happening)(call.heard)
	elseif call.does == "session.WayToAllow.allow_it" then
		return texts.WayToAllow(call.on) .. ": allow_it()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "session.Request.refuse" then
		return texts.Request(call.on) .. ": refuse(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "session.Permissions.follow_requests" then
		return texts.Permissions(call.on) .. ": follow_requests()" .. call_observer.create_subscription_event_formatter(texts.Asking)(call.heard)
	elseif call.does == "session.SavedSessions.list_sessions" then
		return texts.SavedSessions(call.on) .. ": list_sessions(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Session))(call.result)
	elseif call.does == "session.SavedSessions.find_one" then
		return texts.SavedSessions(call.on) .. ": find_one(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Session))(call.result)
	elseif call.does == "session.Agent.start_session" then
		return texts.Agent(call.on) .. ": start_session()" .. call_observer.create_result_formatter(texts.Started)(call.result)
	elseif call.does == "session.Agent.list_running" then
		return texts.Agent(call.on) .. ": list_running(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Started))(call.result)
	elseif call.does == "session.Agent.go_on" then
		return texts.Agent(call.on) .. ": go_on(" .. texts.Session(call.given) .. ")" .. call_observer.create_result_formatter(texts.Started)(call.result)
	else
		return texts.Agent(call.on) .. ": go_on_from(" .. texts.Entry(call.given) .. ")" .. call_observer.create_result_formatter(texts.Started)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
