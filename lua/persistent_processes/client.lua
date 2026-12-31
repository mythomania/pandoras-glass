-- Kept programs that another process has: the other side of persistent_processes.server, over any way that leads there.
--
--   reaching(tools, reach) -> KeptPrograms, close(). reach: opened when something is wanted, and again whenever it breaks while something still is
-- If the way breaks, all that isn't answered is asked again: nothing that can be asked does more when it's asked twice (persistent_process.lua). Who follows a program goes on after the last
-- message that they heard. If the other process has ended, its programs have as well, which is told as an end of which nobody knows more.
local json = require("web.json")
local kept_programs = require("persistent_processes.persistent_process")
local message_streams = require("net.reconnecting_message_stream")
local results = require("results")
local schema = require("net.json_schema")
local streams = require("net.streams")
local wire = require("persistent_processes.protocol")

--: local KeptProgram = kept_programs.KeptProgram
--: local Fields = schema.Fields
--: local Json = json.Json
-- put_request(): as it's asked now. take_answer(answer, body): one of them. has_many_answers: until it's stopped. request_broke(why): nil: it's just asked again
--: ProgramRequest = { put_request = Function({}, { Fields, String }), take_answer = Function({ Fields, String }, {}), has_many_answers = Boolean, request_broke = Optional(Function({ String }, {})) }

local fields_of, items_of, text_of, number_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.number_from_json
local GONE = "what kept the program has ended, and with it the program"

return function(tools, reach)
	--: is(tools, results.EventLoop); is(reach, streams.Connector)
	local last, is_ready, way = 0, false, nil
	--: is(is_ready, Boolean); is(way, Optional(message_streams.ReconnectingMessageStream))
	local requests = {}
	--: is(requests, Map(Number, ProgramRequest))

	local function send(id, request)
		--: is(id, Number)
		--: is(request, ProgramRequest)
		--: returns()
		local to = way
		if not to or not is_ready then return end
		local fields, body = request.put_request()
		fields.id = id
		to.send_encoded_message(wire.framed(fields, body))
	end
	local function ask(request)
		--: is(request, ProgramRequest)
		--: returns(results.Operation)
		last = last + 1
		local id = last
		requests[id] = request
		if is_ready then send(id, request) elseif way then way.open_if_needed() end
		return { cancel = function()
			if not requests[id] or not request.has_many_answers then return end
			requests[id] = nil
			last = last + 1
			if way and is_ready then way.send_encoded_message(wire.framed({ id = last, does = "stop", of = id }, "")) end
		end }
	end

	way = message_streams.create_message_stream(tools, reach, { is_connection_needed = function() return next(requests) ~= nil end, on_connection_failed = function(why)
		is_ready = false
		local all = {}
		--: is(all, List(ProgramRequest))
		for _, one in pairs(requests) do all[#all + 1] = one end
		for _, one in ipairs(all) do
			local broke = one.request_broke
			if broke then broke(why) end
		end
	end, on_message = function(message)
		local answer, body = wire.read(message)
		if not answer then error("what keeps the programs said something that isn't understood", 0) end
		local id = number_of(answer.id)
		if not id then
			if is_ready or answer.is ~= "hello" then return end
			is_ready = true
			if way then way.reset_retry_delay() end
			local ids = {}
			--: is(ids, List(Number))
			for one in pairs(requests) do ids[#ids + 1] = one end
			table.sort(ids)
			for _, one in ipairs(ids) do
				local request = requests[one]
				if request then send(one, request) end
			end
			return
		end
		local request = requests[id]
		if not request then return end
		if not request.has_many_answers then requests[id] = nil end
		request.take_answer(answer, body)
	end }, "what keeps the programs has gone")

	local function trouble(answer)
		--: is(answer, Fields)
		--: returns(results.ErrorResult)
		local why = text_of(answer.why) or ""
		if answer.is == "not now" then return { discriminator = "not now", error_message = why } end
		return results.failed(why)
	end
	-- One that is answered once, with nothing.
	local function change(told, put)
		--: is(told, results.ResultCallback(results.NoValue))
		--: is(put, Function({}, { Fields, String }))
		--: returns(results.Operation)
		return ask({ put_request = put, has_many_answers = false, take_answer = function(answer) if answer.is == "done" then told(results.success_without_value) else told(trouble(answer)) end end })
	end

	local function made(about)
		--: is(about, Fields)
		--: returns(KeptProgram)
		local id = text_of(about.program_id) or ""
		return { kept_id = id, program_kind = text_of(about.kind) or "", program_note = text_of(about.note) or "", runs_in_directory = text_of(about.directory) or "", most_kept_bytes = number_of(about.most_kept_bytes) or 0, follow_happenings = function(after, follower)
			local heard, was_up_to_now, running, own = after, false, nil, results.create_order_enforcing_listener(follower)
			--: is(running, Optional(results.Operation))
			local function finish(happening)
				--: is(happening, kept_programs.ProgramHappening)
				--: returns()
				if running then running.cancel() end
				own.on_event(happening)
			end
			running = ask({ put_request = function() return { does = "follow", program_id = id, after = heard }, "" end, has_many_answers = true, request_broke = own.on_interrupted, take_answer = function(answer, body)
				-- Nothing can be missed: it goes on after the last message.
				own.on_started({ can_have_missed_events = false })
				local kind = answer.is
				if kind == "message" then
					local number = number_of(answer.number) or heard + 1
					heard = number
					own.on_event({ discriminator = "message", message_number = number, stands_from = number_of(answer.from) or number, written_by = answer.by == "us" and "us" or "program", message_text = body, told_at_unix_seconds = number_of(answer.at) or 0 })
				elseif kind == "up to now" then
					if not was_up_to_now then own.on_event({ discriminator = "up to now", last_by_us = number_of(answer.last_by_us) or 0, lost_messages = number_of(answer.lost) or 0, is_ended_by_then = answer.has_ended == true }) end
					was_up_to_now = true
				elseif kind == "full" then own.on_event({ discriminator = "full", has_to_wait = answer.is_full == true, kept_until = number_of(answer.last) or 0 })
				elseif kind == "ended" then finish({ discriminator = "ended", exit_status = number_of(answer.exit_code), ended_by_signal = number_of(answer.signal), end_reason = text_of(answer.why), stderr_tail = text_of(answer.said) or "", was_asked = answer.was_asked == true })
				elseif kind == "lost track" then finish({ discriminator = "lost track" })
				elseif kind == "failed" then finish({ discriminator = "ended", end_reason = GONE, stderr_tail = "", was_asked = false }) end
			end })
			return running
		end, write_message = function(writing, told)
			return ask({ put_request = function() return { does = "write", program_id = id, after = writing.heard_number, tag = writing.writing_tag }, writing.written_text end, has_many_answers = false, take_answer = function(answer)
				local number = number_of(answer.number)
				if answer.is == "done" and number then told(kept_programs.create_written_result(number))
				elseif answer.is == "others wrote" then told(kept_programs.others_wrote())
				else told(trouble(answer)) end
			end })
		end, shorten_messages = function(shortening, told)
			return ask({ has_many_answers = false, take_answer = function(answer)
				local fullness = { discriminator = "full", has_to_wait = answer.is_full == true, kept_until = number_of(answer.last) or 0 } --: is(fullness, kept_programs.Fullness)
				if answer.is == "done" then told(results.success(fullness)) else told(trouble(answer)) end
			end, put_request = function()
				local numbers, text = {}, shortening.stand_in_text
				--: is(numbers, List(Json))
				for i, one in ipairs(shortening.shortened_numbers) do numbers[i] = one end
				return { does = "shorten", program_id = id, numbers = { discriminator = "list", items = numbers }, is_loss = shortening.is_loss, has_text = text ~= nil }, text or ""
			end })
		end, end_program = function(patience_ms, told) return change(told, function() return { does = "end", program_id = id, patience_ms = patience_ms }, "" end) end,
			remove_program = function(told) return change(told, function() return { does = "remove", program_id = id }, "" end) end }
	end

	local function texts(list)
		--: is(list, List(String))
		--: returns(Json)
		local items = {}
		--: is(items, List(Json))
		for i, one in ipairs(list) do items[i] = one end
		return { discriminator = "list", items = items }
	end

	local programs = { follow_programs = function(follower)
		local own = results.create_order_enforcing_listener(follower)
		return ask({ put_request = function() return { does = "follow list" }, "" end, has_many_answers = true, request_broke = own.on_interrupted, take_answer = function(answer)
			if answer.is ~= "list" then return own.on_interrupted(text_of(answer.why) or "") end
			local all = {}
			--: is(all, List(KeptProgram))
			for _, one in ipairs(items_of(answer.programs) or {}) do all[#all + 1] = made(fields_of(one) or {}) end
			own.on_started({ can_have_missed_events = false })
			own.on_event(all)
		end })
	end, start_program = function(new, told)
		return ask({ put_request = function()
			return { does = "start", program = { discriminator = "object", fields = { program_id = new.kept_id, kind = new.program_kind, note = new.program_note, path = new.program_path, words = texts(new.program_words), directory = new.runs_in_directory, variables = texts(new.program_variables), framing = new.message_framing, is_kept = new.lives_on } } }, ""
		end, has_many_answers = false, take_answer = function(answer)
			local about = fields_of(answer.program)
			if answer.is == "done" and about then told(results.success(made(about))) else told(trouble(answer)) end
		end })
	end } --: is(programs, kept_programs.KeptPrograms)
	return programs, function()
		requests = {}
		if way then way.close_stream() end
	end
end
