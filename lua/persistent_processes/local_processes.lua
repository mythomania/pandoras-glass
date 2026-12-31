-- Kept programs that this process starts, and that end with it: linux.process_daemon has them in one of its own, and where there is none they are just this process's.
--
--   holding.new(tools, unix_time, commands, most_kept_bytes, changed) -> HeldPrograms
--     commands: commands.process_runner's, whose programs only get the environment that a NewProgram has
--     most_kept_bytes: once so much is kept of one program, it has to wait. A single message that is longer ends it, as it could never be whole
--     changed(count): how many there are now, those that have ended, too
--   HeldPrograms: end_all_held(): asks all to end, at once
local running = require("commands.process_runner")
local kept_programs = require("persistent_processes.persistent_process")
local logs = require("persistent_processes.message_log")
local language_server_protocol = require("writing.language_server_protocol")
local results = require("results")
local rpc = require("net.json_rpc_peer")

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
	--: is(tools, results.EventLoop); is(unix_time, Function({}, { Number })); is(commands, running.ProgramOpener); is(most, Number)
	--: is(new, kept_programs.NewProgram)
	--: is(removed, Function({}, {}))
	--: returns(Optional(KeptProgram), Optional(String), Optional(Function({}, {})))
	local log = logs.new()
	local run, ended, is_full, was_asked, said, unread, trouble, last_number = nil, nil, false, false, "", 0, nil, 0
	--: is(run, Optional(running.RunningProcess)); is(ended, Optional(kept_programs.ProgramEnded)); is(trouble, Optional(String))
	local listening, waiting, tags = {}, {}, {}
	--: is(listening, Set(Function({}, {}))); is(waiting, List(results.ResultCallback(results.NoValue))); is(tags, List(TaggedWriting))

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
			own:pause_reading()
		elseif is_full and bytes <= most * (1 - FREE) then
			is_full = false
			own:resume_reading()
		end
	end
	local function end_with(why)
		--: is(why, String)
		--: returns()
		local own = run
		if trouble or not own then return end
		trouble = why
		own:stop()
	end

	local function emit(text)
		--: is(text, String)
		--: returns()
		if new.message_framing ~= "lines" then unread = 0 end
		last_number = log.add_message("program", text, unix_time())
	end
	local push = new.message_framing == "lines" and rpc.create_line_splitter(emit) or language_server_protocol.create_message_decoder(emit, function() end_with("it wrote something that isn't a message") end)
	local program, why = commands.open(new.program_path)
	if not program then return nil, why end
	local own, problem = program:run({ program = program.name, arguments = new.program_words, path_capabilities = {} }, { process_working_directory = commands.create_path_capability(new.runs_in_directory, "write"), environment = new.program_variables, accepts_input = true }, {
		on_output = function(bytes)
			--: is(bytes, String)
			if trouble then return end
			local rest = bytes:match("\n([^\n]*)$")
			unread = type(rest) == "string" and new.message_framing == "lines" and #rest or unread + #bytes
			push(bytes)
			if unread > most then end_with(("a single message of it is longer than %d bytes"):format(most)) end
			look_at_size()
			tell_all()
		end, on_stderr = function(bytes)
			--: is(bytes, String)
			said = (said .. bytes):sub(-MOST_SAID)
		end, on_exit = function(ending)
			if unread > 0 and not trouble then trouble = "it ended in the middle of a message" end
			ended = { discriminator = "ended", exit_status = ending.process_exit_code, ended_by_signal = ending.termination_signal, end_reason = trouble, stderr_tail = said, was_asked = was_asked }
			run, is_full = nil, false
			tell_all()
			local all = waiting
			waiting = {}
			for _, told in ipairs(all) do told(results.success_without_value) end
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
						return follower.on_event({ discriminator = "lost track" })
					end
					if not has_begun then
						has_begun = true
						follower.on_event({ discriminator = "up to now", last_by_us = log.last_written(), lost_messages = log.lost_count(), is_ended_by_then = ended ~= nil })
					end
					if is_over then return end
					if was_full ~= is_full then
						was_full = is_full
						follower.on_event({ discriminator = "full", has_to_wait = is_full, kept_until = last_number })
					end
					local ending = ended
					if ending and not is_over then
						finish()
						follower.on_event(ending)
					end
					return
				end
				follower.on_event(message)
				if is_over then return end
			end
			tools.schedule(tell, tools.now_ms())
		end
		tools.schedule(function()
			if is_over then return end
			listening[tell] = true
			follower.on_started({ can_have_missed_events = false })
			tell()
		end, tools.now_ms())
		return { cancel = finish }
	end, write_message = function(writing, told)
		for i = #tags, 1, -1 do
			local one = tags[i]
			if one and one.given_tag == writing.writing_tag then return results.deliver_later(tools, told, kept_programs.create_written_result(one.tagged_number)) end
		end
		local to = run
		if not to or was_asked then return results.deliver_later(tools, told, results.failed("the program has ended")) end
		if log.last_written() ~= writing.heard_number then return results.deliver_later(tools, told, kept_programs.others_wrote()) end
		local text = writing.written_text
		if to:get_buffered_byte_count() > most then return results.deliver_later(tools, told, { discriminator = "not now", error_message = "the program doesn't read what it's sent" }) end
		if new.message_framing == "lines" then
			if text:find("\n", 1, true) then return results.deliver_later(tools, told, results.failed("a message can't have several lines")) end
			text = text .. "\n"
		else text = language_server_protocol.encode_message(text) end
		local number = log.add_message("us", writing.written_text, unix_time())
		last_number = number
		tags[#tags + 1] = { tagged_number = number, given_tag = writing.writing_tag }
		if #tags > MOST_TAGS then table.remove(tags, 1) end
		-- In pieces, as what a pipe doesn't take at once is cut anew each time.
		for at = 1, #text, PIECE do to:write(text:sub(at, at + PIECE - 1)) end
		look_at_size()
		tell_all()
		return results.deliver_later(tools, told, kept_programs.create_written_result(number))
	end, shorten_messages = function(shortening, told)
		local refused = log.drop_messages(shortening, is_full)
		look_at_size()
		tell_all()
		if refused then return results.deliver_later(tools, told, results.failed(refused)) end
		local fullness = { discriminator = "full", has_to_wait = is_full, kept_until = last_number } --: is(fullness, kept_programs.Fullness)
		return results.deliver_later(tools, told, results.success(fullness))
	end, end_program = function(patience_ms, told)
		local to = run
		if not to then return results.deliver_later(tools, told, results.success_without_value) end
		waiting[#waiting + 1] = told
		if not was_asked then
			was_asked = true
			-- It has to be read to its end, or it can't end by itself.
			is_full = false
			to:resume_reading()
			to:finish_input()
			tools.schedule(function() if run then to:stop() end end, tools.now_ms() + patience_ms)
		end
		return { cancel = function() end }
	end, remove_program = function(told)
		if run then return results.deliver_later(tools, told, results.failed("it's still running")) end
		removed()
		return results.deliver_later(tools, told, results.success_without_value)
	end } --: is(kept, KeptProgram)
	return kept, nil, function()
		local to = run
		if to then to:stop() end
	end
end

function M.new(tools, unix_time, commands, most, changed)
	--: is(tools, results.EventLoop); is(unix_time, Function({}, { Number })); is(commands, running.ProgramOpener); is(most, Number)
	--: is(changed, Function({ Number }, {}))
	--: returns(HeldPrograms)
	local all, ends, following = {}, {}, {}
	--: is(all, List(KeptProgram)); is(ends, Map(String, Function({}, {}))); is(following, Set(results.EventListener(List(KeptProgram))))
	local function listed()
		--: returns(List(KeptProgram))
		local list = {}
		--: is(list, List(KeptProgram))
		for i, one in ipairs(all) do list[i] = one end
		return list
	end
	local function tell_changed()
		changed(#all)
		local now = {}
		--: is(now, List(results.EventListener(List(KeptProgram))))
		for one in pairs(following) do now[#now + 1] = one end
		for _, one in ipairs(now) do one.on_event(listed()) end
	end
	return { held_programs = { follow_programs = function(follower)
		local is_over = false
		tools.schedule(function()
			if is_over then return end
			following[follower] = true
			follower.on_started({ can_have_missed_events = false })
			follower.on_event(listed())
		end, tools.now_ms())
		return { cancel = function() is_over, following[follower] = true, nil end }
	end, start_program = function(new, told)
		for _, one in ipairs(all) do if one.kept_id == new.kept_id then return results.deliver_later(tools, told, results.success(one)) end end
		local program, why, stop = begin(tools, unix_time, commands, most, new, function()
			for i, one in ipairs(all) do
				if one.kept_id == new.kept_id then
					table.remove(all, i)
					ends[new.kept_id] = nil
					return tell_changed()
				end
			end
		end)
		if not program then return results.deliver_later(tools, told, results.failed(why or "it can't be started")) end
		all[#all + 1], ends[new.kept_id] = program, stop
		tell_changed()
		return results.deliver_later(tools, told, results.success(program))
	end }, end_all_held = function() for _, stop in pairs(ends) do stop() end end }
end

return M
