-- Kept programs that this process starts, and that end with it: linux.program_keeper has them in one of its own, and where there is none they are just this process's.
--
--   holding.new(tools, unix_time, commands, most_kept_bytes, changed) -> HeldPrograms
--     commands: commands.running's, whose programs only get the environment that a NewProgram has
--     most_kept_bytes: once so much is kept of one program, it has to wait. A single message that is longer ends it, as it could never be whole
--     changed(count): how many there are now, those that have ended, too
--   HeldPrograms: end_all_held(): asks all to end, at once
local running = require("commands.running")
local kept_programs = require("kept_programs.kept_program")
local logs = require("kept_programs.log")
local lsp_texts = require("writing.lsp_texts")
local results = require("results")
local rpc = require("net.rpc")

local M = {}

--: local KeptProgram = kept_programs.KeptProgram
--: HeldPrograms = { held_programs = kept_programs.KeptPrograms, end_all_held = Function({}, {}) }
--: TaggedWriting = { tagged_number = Number, given_tag = String }

-- What it writes for people is kept up to so many bytes, from the end.
local MOST_SAID = 4000
-- After it had to wait, it goes on once so much of what may be kept is free again.
local FREE = 0.25
-- How many tags are known, so that a message that is sent again isn't written again.
local MOST_TAGS = 1000
-- Told to one who follows before others have their turn.
local IN_A_ROW = 256
local PIECE = 65536

local function begin(tools, unix_time, commands, most, new, removed)
	--: is(tools, results.Tools); is(unix_time, Function({}, { Number })); is(commands, running.Commands); is(most, Number)
	--: is(new, kept_programs.NewProgram)
	--: is(removed, Function({}, {}))
	local log = logs.new()
	local run, ended, is_full, was_asked, said, unread, trouble, last_number = nil, nil, false, false, "", 0, nil, 0
	--: is(run, Optional(running.Run)); is(ended, Optional(kept_programs.ProgramEnded)); is(trouble, Optional(String))
	local listening, waiting, tags = {}, {}, {}
	--: is(listening, Set(Function({}, {}))); is(waiting, List(results.Told(results.Nothing))); is(tags, List(TaggedWriting))

	local function tell_all()
		local all = {}
		--: is(all, List(Function({}, {})))
		for one in pairs(listening) do all[#all + 1] = one end
		for _, one in ipairs(all) do one() end
	end
	local function look_at_size()
		local own, bytes = run, log.kept_bytes()
		if not own or ended then return end
		if not is_full and bytes > most then
			is_full = true
			own:hold()
		elseif is_full and bytes <= most * (1 - FREE) then
			is_full = false
			own:go_on()
		end
	end
	local function end_with(why)
		--: is(why, String)
		local own = run
		if trouble or not own then return end
		trouble = why
		own:stop()
	end

	local function emit(text)
		--: is(text, String)
		if new.message_framing ~= "lines" then unread = 0 end
		last_number = log.add_message("program", text, unix_time())
	end
	local push = new.message_framing == "lines" and rpc.lines(emit) or lsp_texts.framed(emit, function() end_with("it wrote something that isn't a message") end)
	local program, why = commands.open(new.program_path)
	if not program then return nil, why end
	local own, problem = program:run({ program = program.name, words = new.program_words, places = {} }, { directory = commands.place(new.runs_in_directory, "write"), environment = new.program_variables, input = true }, {
		output = function(bytes)
			--: is(bytes, String)
			if trouble then return end
			local rest = bytes:match("\n([^\n]*)$")
			unread = type(rest) == "string" and new.message_framing == "lines" and #rest or unread + #bytes
			push(bytes)
			if unread > most then end_with(("a single message of it is longer than %d bytes"):format(most)) end
			look_at_size()
			tell_all()
		end, said = function(bytes)
			--: is(bytes, String)
			said = (said .. bytes):sub(-MOST_SAID)
		end, ended = function(ending)
			if unread > 0 and not trouble then trouble = "it ended in the middle of a message" end
			ended = { is = "ended", exit_status = ending.code, ended_by_signal = ending.signal, end_reason = trouble, last_said = said, was_asked = was_asked }
			run, is_full = nil, false
			tell_all()
			local all = waiting
			waiting = {}
			for _, told in ipairs(all) do told(results.nothing) end
		end })
	if not own then return nil, problem end
	run = own

	local kept = { kept_id = new.kept_id, program_kind = new.program_kind, program_note = new.program_note, runs_in_directory = new.runs_in_directory, most_kept_bytes = most, follow_happenings = function(after, follower)
		local is_over, has_begun, was_full, reader = false, false, false, log.read_after(after)
		local tell
		local function finish()
			is_over = true
			listening[tell] = nil
			if reader then reader.stop_reading() end
		end
		function tell()
			if is_over then return end
			for _ = 1, IN_A_ROW do
				local message = reader and reader.next_message()
				if not message then
					if not reader or reader.has_lost_track() then
						finish()
						return follower.heard({ is = "lost track" })
					end
					if not has_begun then
						has_begun = true
						follower.heard({ is = "up to now", last_by_us = log.last_written(), lost_messages = log.lost_count(), is_ended_by_then = ended ~= nil })
					end
					if is_over then return end
					if was_full ~= is_full then
						was_full = is_full
						follower.heard({ is = "full", has_to_wait = is_full, kept_until = last_number })
					end
					local ending = ended
					if ending and not is_over then
						finish()
						follower.heard(ending)
					end
					return
				end
				follower.heard(message)
				if is_over then return end
			end
			tools.wake(tell, tools.now_ms())
		end
		tools.wake(function()
			if is_over then return end
			listening[tell] = true
			follower.started({ can_have_missed_some = false })
			tell()
		end, tools.now_ms())
		return { stop = finish }
	end, write_message = function(writing, told)
		for i = #tags, 1, -1 do
			local one = tags[i]
			if one and one.given_tag == writing.writing_tag then return results.later(tools, told, kept_programs.written(one.tagged_number)) end
		end
		local to = run
		if not to or was_asked then return results.later(tools, told, results.failed("the program has ended")) end
		if log.last_written() ~= writing.heard_number then return results.later(tools, told, kept_programs.others_wrote()) end
		local text = writing.written_text
		if to:waiting() > most then return results.later(tools, told, { is = "not now", why = "the program doesn't read what it's sent" }) end
		if new.message_framing == "lines" then
			if text:find("\n", 1, true) then return results.later(tools, told, results.failed("a message can't have several lines")) end
			text = text .. "\n"
		else text = lsp_texts.frame(text) end
		local number = log.add_message("us", writing.written_text, unix_time())
		last_number = number
		tags[#tags + 1] = { tagged_number = number, given_tag = writing.writing_tag }
		if #tags > MOST_TAGS then table.remove(tags, 1) end
		-- In pieces, as what a pipe doesn't take at once is cut anew each time.
		for at = 1, #text, PIECE do to:write(text:sub(at, at + PIECE - 1)) end
		look_at_size()
		tell_all()
		return results.later(tools, told, kept_programs.written(number))
	end, shorten_messages = function(shortening, told)
		local refused = log.drop_messages(shortening, is_full)
		look_at_size()
		tell_all()
		if refused then return results.later(tools, told, results.failed(refused)) end
		local fullness = { is = "full", has_to_wait = is_full, kept_until = last_number } --: is(fullness, kept_programs.Fullness)
		return results.later(tools, told, results.done(fullness))
	end, end_program = function(patience_ms, told)
		local to = run
		if not to then return results.later(tools, told, results.nothing) end
		waiting[#waiting + 1] = told
		if not was_asked then
			was_asked = true
			-- It has to be read to its end, or it can't end by itself.
			is_full = false
			to:go_on()
			to:finish_input()
			tools.wake(function() if run then to:stop() end end, tools.now_ms() + patience_ms)
		end
		return { stop = function() end }
	end, remove_program = function(told)
		if run then return results.later(tools, told, results.failed("it's still running")) end
		removed()
		return results.later(tools, told, results.nothing)
	end } --: is(kept, KeptProgram)
	return kept, nil, function()
		local to = run
		if to then to:stop() end
	end
end
--: is_function(begin, { results.Tools, Function({}, { Number }), running.Commands, Number, kept_programs.NewProgram, Function({}, {}) }, { Optional(KeptProgram), Optional(String), Optional(Function({}, {})) })

function M.new(tools, unix_time, commands, most, changed)
	--: is(tools, results.Tools); is(unix_time, Function({}, { Number })); is(commands, running.Commands); is(most, Number)
	local all, ends, following = {}, {}, {}
	--: is(all, List(KeptProgram)); is(ends, Map(String, Function({}, {}))); is(following, Set(results.Follower(List(KeptProgram))))
	local function listed()
		local list = {}
		--: is(list, List(KeptProgram))
		for i, one in ipairs(all) do list[i] = one end
		return list
	end
	--: is_function(listed, {}, { List(KeptProgram) })
	local function tell_changed()
		changed(#all)
		local now = {}
		--: is(now, List(results.Follower(List(KeptProgram))))
		for one in pairs(following) do now[#now + 1] = one end
		for _, one in ipairs(now) do one.heard(listed()) end
	end
	return { held_programs = { follow_programs = function(follower)
		local is_over = false
		tools.wake(function()
			if is_over then return end
			following[follower] = true
			follower.started({ can_have_missed_some = false })
			follower.heard(listed())
		end, tools.now_ms())
		return { stop = function() is_over, following[follower] = true, nil end }
	end, start_program = function(new, told)
		for _, one in ipairs(all) do if one.kept_id == new.kept_id then return results.later(tools, told, results.done(one)) end end
		local program, why, stop = begin(tools, unix_time, commands, most, new, function()
			for i, one in ipairs(all) do
				if one.kept_id == new.kept_id then
					table.remove(all, i)
					ends[new.kept_id] = nil
					return tell_changed()
				end
			end
		end)
		if not program then return results.later(tools, told, results.failed(why or "it can't be started")) end
		all[#all + 1], ends[new.kept_id] = program, stop
		tell_changed()
		return results.later(tools, told, results.done(program))
	end }, end_all_held = function() for _, stop in pairs(ends) do stop() end end }
end
--: is_function(M.new, { results.Tools, Function({}, { Number }), running.Commands, Number, Function({ Number }, {}) }, { HeldPrograms })

return M
