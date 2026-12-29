-- What all agents have in common whose programs are kept (kept_programs), so that a session goes on when this process ends: starting one, finding those that run, and ending one.
--
--   kept.new(tools, programs, kind, directory, attach) -> KeptSessions, for the programs of this kind that work in this directory. kind: such as "claude code"
--     attach(program, told): makes the session of what the program has said and says, and says to it what is missing until there is one. Asked once for each program
--     AgentBasics: runs_among: the KeptPrograms where it runs. works_in: the directory, absolute
--   KeptSessions: start_session_program(new, told): the Started. If the program can't begin, it's ended
--     list_kept(told): as session.Agent.list_running. end_or_find(key, told): the Started of the session with this key if it runs, or nil: then one that had ended is gone, and it can be started
--   kept.beginning(tools, program, told) -> SessionBeginning, for `attach`: has_now_begun(session, how_is_it), once. fail_to_begin(trouble): it couldn't begin, so the program is ended. ends_early(ending): what
--     TalkUses.has_ended said before it had begun. wait_for_it(): from now on it has
--     a while to begin. was_told()
--   kept.end_program(program, told): it has a while to end by itself, and isn't in the list any more after that
--   kept.until_now(tools, known, session, key, told): FromBefore, and the entries it has now
--   kept.why_ended(ending) -> for people; ending: as TalkUses.has_ended has it
--   kept.note_earlier(fields, before), earlier_in(fields) -> FromBefore: into the fields of a program's note, and out of them
--   kept.earlier(tools, known, saved, key, entry_id): the list_entries of the saved session with this key, up to the entry with this id (known.Id's). saved: nil: it only says that they're missing

local kept_programs = require("kept_programs.kept_program")
local known_ones = require("agent_sessions.known")
local results = require("results")
local running = require("agent_sessions.running")
local schema = require("net.schema")
local sessions = require("agent_sessions.session")

local M = {}

--: local Running = results.Running
--: local Started = sessions.Started
--: local KeptProgram = kept_programs.KeptProgram
--: local ListEntries = running.ListEntries
-- What every such agent gets. random_bytes(count). program_environment: "NAME=value", all that the program gets. its_saved_sessions: for what was said before a session was gone on with, once
-- another process has that one; nil: that's a loss then
--: AgentBasics = { runs_among = kept_programs.KeptPrograms, works_in = String, random_bytes = Function({ Number }, { String }), program_environment = List(String), its_saved_sessions = Optional(sessions.SavedSessions) }
-- goes_on_with: the session that a new program begins with. before_it: its entries, which only who starts it has at hand
--: BeginsFrom = { goes_on_with = Optional(FromBefore), before_it = Optional(ListEntries) }
-- "lost": its program can go on, but this client has to hear it anew.
--: HowItIs = OneOf("runs", "ended", "lost")
--: RunningSession = { started_session = Started, how_is_it = Function({}, { HowItIs }), its_program = KeptProgram }
--: Attach = Function({ KeptProgram, results.Told(RunningSession) }, {})
--: Attached = { attached_as = Optional(RunningSession), waiting_for_it = List(results.Told(RunningSession)) }
--: SessionBeginning = { has_now_begun = Function({ Started, Function({}, { HowItIs }) }, {}), fail_to_begin = Function({ results.Trouble }, {}), ends_early = Function({ Optional(kept_programs.ProgramEnded) }, {}), wait_for_it = Function({}, {}), was_told = Function({}, { Boolean }) }
--: KeptSessions = { start_session_program = Function({ kept_programs.NewProgram, results.Told(Started) }, { Running }), list_kept = Function({ results.Told(results.Part(Started)) }, { Running }), end_or_find = Function({ String, results.Told(Optional(Started)) }, { Running }) }
-- What the program's note says to all agents alike: which session it began with, if any, up to which of its entries, and what that one had taken by then.
--: FromBefore = { began_with_session = String, last_entry_id = String, taken_before = Optional(sessions.Usage) }

local STARTING_MS, ENDING_MS = 60000, 5000
local fields_of, text_of, number_of = schema.fields, schema.text, schema.number

function M.end_program(program, told)
	--: is(program, KeptProgram); is(told, results.Told(results.Nothing))
	program.end_program(ENDING_MS, function(result)
		if result.is ~= "done" then return told(result) end
		program.remove_program(told)
	end)
end
--: is_function(M.end_program, { KeptProgram, results.Told(results.Nothing) }, {})

function M.why_ended(ending)
	--: is(ending, Optional(kept_programs.ProgramEnded))
	if not ending then return "much was said while nobody was connected, so it has to be read anew: it's still among those that run" end
	if ending.was_asked then return "it was ended" end
	local said = ending.last_said:match("%S.*%S")
	local all = {}
	--: is(all, List(String))
	local status, signal = ending.exit_status, ending.ended_by_signal
	all[1] = ending.end_reason or "the program ended" .. (signal and " by signal " .. signal or status and status ~= 0 and " with status " .. status or "")
	if type(said) == "string" then all[2] = said end
	return table.concat(all, ": ")
end
--: is_function(M.why_ended, { Optional(kept_programs.ProgramEnded) }, { String })

function M.beginning(tools, program, told)
	--: is(tools, results.Tools); is(program, KeptProgram); is(told, results.Told(RunningSession))
	local is_told = false
	local function fail(trouble)
		--: is(trouble, results.Trouble)
		if is_told then return end
		is_told = true
		M.end_program(program, function() told(trouble) end)
	end
	--: is_function(fail, { results.Trouble }, {})
	return { has_now_begun = function(session, how_is_it)
		if is_told then return end
		is_told = true
		local one = { started_session = session, how_is_it = how_is_it, its_program = program } --: is(one, RunningSession)
		told(results.done(one))
	end, fail_to_begin = fail, ends_early = function(ending)
		if ending then return fail(results.failed(M.why_ended(ending))) end
		if is_told then return end
		is_told = true
		told({ is = "not now", why = M.why_ended(nil) })
	end, wait_for_it = function()
		if not is_told then tools.wake(function() fail({ is = "not now", why = "it didn't answer in time" }) end, tools.now_ms() + STARTING_MS) end
	end, was_told = function() return is_told end }
end
--: is_function(M.beginning, { results.Tools, KeptProgram, results.Told(RunningSession) }, { SessionBeginning })

function M.earlier(tools, known, saved, key, entry_id)
	--: is(tools, results.Tools); is(known, known_ones.Known); is(saved, Optional(sessions.SavedSessions)); is(key, String); is(entry_id, String)
	return function(told)
		--: is(told, results.Told(results.Part(sessions.Entry)))
		local function missing(why)
			--: is(why, String)
			local none, loss = {}, { what = "what was said before the session was gone on with", why = why } --: is(none, List(sessions.Entry)); is(loss, results.Loss)
			return results.part(none, nil, { loss })
		end
		--: is_function(missing, { String }, { results.Done(results.Part(sessions.Entry)) })
		if not saved then return results.later(tools, told, missing("nobody reads the saved sessions of this program")) end
		local steps = results.steps()
		steps.now(saved.find_one(key, function(found)
			if found.is ~= "done" then return told(found) end
			local session = found.value
			if not session then return told(missing("the saved session isn't there")) end
			steps.now(running.up_to(session.list_entries, function(entry)
				local id = known.entry_id(entry)
				return id ~= nil and id.id == entry_id
			end)(told))
		end))
		return steps.running
	end
end
--: is_function(M.earlier, { results.Tools, known_ones.Known, Optional(sessions.SavedSessions), String, String }, { ListEntries })

-- What a session has said and taken until now, for one that goes on with it. told(before, list): list: its entries as they are now, also once there are more. nil if `before` isn't "done"
function M.until_now(tools, known, session, key, told)
	--: is(tools, results.Tools); is(known, known_ones.Known); is(session, sessions.Session); is(key, String)
	--: is(told, Function({ results.Result(FromBefore), Optional(ListEntries) }, {}))
	local steps = results.steps()
	steps.now(session.list_entries(function(listed)
		if listed.is ~= "done" then return told(listed, nil) end
		local function tell(usage)
			--: is(usage, Optional(sessions.Usage))
			local last = listed.value.items[1]
			local id = last and known.entry_id(last)
			local before = { began_with_session = key, last_entry_id = id and id.id or "", taken_before = usage } --: is(before, FromBefore)
			told(results.done(before), function(hear) return results.later(tools, hear, listed) end)
		end
		local find_usage = session.find_usage
		if not find_usage then return tell(nil) end
		steps.now(find_usage(function(used) if used.is == "done" then tell(used.value) else told(used, nil) end end))
	end))
	return steps.running
end
--: is_function(M.until_now, { results.Tools, known_ones.Known, sessions.Session, String, Function({ results.Result(FromBefore), Optional(ListEntries) }, {}) }, { Running })

-- Into the fields of a note, and out of them.
function M.note_earlier(fields, before)
	--: is(fields, schema.Fields); is(before, FromBefore)
	fields.began_with_session, fields.last_entry_id = before.began_with_session, before.last_entry_id
	local usage = before.taken_before
	if not usage then return end
	fields.taken_before = { is = "object", fields = { input_tokens = usage.input_tokens, cached_input_tokens = usage.cached_input_tokens, output_tokens = usage.output_tokens, estimated_us_dollars = usage.estimated_us_dollars } }
end
--: is_function(M.note_earlier, { schema.Fields, FromBefore }, {})
function M.earlier_in(fields)
	--: is(fields, schema.Fields)
	local key, id, taken = text_of(fields.began_with_session), text_of(fields.last_entry_id), fields_of(fields.taken_before)
	if not key then return nil end
	local usage = nil --: is(usage, Optional(sessions.Usage))
	if taken then usage = { input_tokens = number_of(taken.input_tokens) or 0, cached_input_tokens = number_of(taken.cached_input_tokens) or 0, output_tokens = number_of(taken.output_tokens) or 0, estimated_us_dollars = number_of(taken.estimated_us_dollars) } end
	return { began_with_session = key, last_entry_id = id or "", taken_before = usage }
end
--: is_function(M.earlier_in, { schema.Fields }, { Optional(FromBefore) })

function M.new(tools, programs, kind, directory, attach)
	--: is(tools, results.Tools); is(programs, kept_programs.KeptPrograms); is(kind, String); is(directory, String); is(attach, Attach)
	local attached = {}
	--: is(attached, Map(String, Attached))

	local function attach_once(program, told)
		--: is(program, KeptProgram); is(told, results.Told(RunningSession))
		local id = program.kept_id
		local one = attached[id]
		local there = one and one.attached_as
		if there then return told(results.done(there)) end
		if one then
			one.waiting_for_it[#one.waiting_for_it + 1] = told
			return
		end
		local new = { waiting_for_it = { told } } --: is(new, Attached)
		attached[id] = new
		attach(program, function(result)
			local all = new.waiting_for_it
			new.waiting_for_it = {}
			if result.is == "done" then new.attached_as = result.value else attached[id] = nil end
			for _, each in ipairs(all) do each(result) end
		end)
	end
	--: is_function(attach_once, { KeptProgram, results.Told(RunningSession) }, {})

	-- Those of this kind and directory that are there now.
	local function find_programs(told)
		--: is(told, results.Told(List(KeptProgram)))
		local steps, is_over = results.steps(), false
		local function finish(result)
			--: is(result, results.Result(List(KeptProgram)))
			if is_over then return end
			is_over = true
			steps.running.stop()
			told(result)
		end
		--: is_function(finish, { results.Result(List(KeptProgram)) }, {})
		steps.now(programs.follow_programs({ started = function() end, interrupted = function(why) finish({ is = "not now", why = why }) end, heard = function(all)
			local ours, there = {}, {}
			--: is(ours, List(KeptProgram)); is(there, Set(String))
			for _, one in ipairs(all) do
				if one.program_kind == kind and one.runs_in_directory == directory then ours[#ours + 1], there[one.kept_id] = one, true end
			end
			for id, one in pairs(attached) do
				local own = one.attached_as
				if own and (not there[id] or own.how_is_it() == "lost") then attached[id] = nil end
			end
			finish(results.done(ours))
		end }))
		return { stop = function() finish({ is = "stopped" }) end }
	end
	--: is_function(find_programs, { results.Told(List(KeptProgram)) }, { Running })

	-- Each program with what became of attaching to it.
	local function attach_all(told)
		--: is(told, results.Told(List(results.Result(RunningSession))))
		return find_programs(function(found)
			if found.is ~= "done" then return told(found) end
			local all, left = {}, #found.value
			--: is(all, List(results.Result(RunningSession)))
			if left == 0 then return told(results.done(all)) end
			for i, program in ipairs(found.value) do
				all[i] = { is = "stopped" }
				attach_once(program, function(result)
					all[i], left = result, left - 1
					if left == 0 then told(results.done(all)) end
				end)
			end
		end)
	end
	--: is_function(attach_all, { results.Told(List(results.Result(RunningSession))) }, { Running })

	return { list_kept = function(told)
		return attach_all(function(found)
			if found.is ~= "done" then return told(found) end
			local all, losses = {}, {}
			--: is(all, List(Started)); is(losses, List(results.Loss))
			for _, one in ipairs(found.value) do
				if one.is == "done" then all[#all + 1] = one.value.started_session else losses[#losses + 1] = { what = "a session that was running", why = results.why(one) } end
			end
			told(results.part(all, nil, losses))
		end)
	end, end_or_find = function(key, told)
		return attach_all(function(found)
			if found.is ~= "done" then return told(found) end
			local ended, unknown = nil, nil
			--: is(ended, Optional(RunningSession)); is(unknown, Optional(String))
			for _, one in ipairs(found.value) do
				if one.is == "done" then
					local own = one.value
					if own.started_session.session.key == key then
						if own.how_is_it() ~= "ended" then return told(results.done(own.started_session)) end
						ended = own
					end
				else unknown = results.why(one) end
			end
			-- Two that write into the same session would break it.
			if unknown then return told({ is = "not now", why = "it isn't known whether it runs already: " .. unknown }) end
			if not ended then return told(results.done(nil)) end
			attached[ended.its_program.kept_id] = nil
			M.end_program(ended.its_program, function(result) if result.is == "done" then told(results.done(nil)) else told(result) end end)
		end)
	end, start_session_program = function(new, told)
		local is_over, program = false, nil --: is(program, Optional(KeptProgram))
		local function finish(result)
			--: is(result, results.Result(Started))
			if is_over then return end
			is_over = true
			told(result)
		end
		--: is_function(finish, { results.Result(Started) }, {})
		programs.start_program(new, function(result)
			if result.is ~= "done" then return finish(result) end
			local own = result.value
			program = own
			if is_over then return M.end_program(own, function() end) end
			attach_once(own, function(one)
				if one.is == "done" then finish(results.done(one.value.started_session)) else finish(one) end
			end)
		end)
		return { stop = function()
			if is_over then return end
			finish({ is = "stopped" })
			local own = program
			if own then M.end_program(own, function() end) end
		end }
	end }
end
--: is_function(M.new, { results.Tools, kept_programs.KeptPrograms, String, String, Attach }, { KeptSessions })

return M
