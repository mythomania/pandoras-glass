-- Kept programs for those that are at the other end of a connection: the other side is persistent_processes.client, and persistent_processes.protocol says what is between them.
--
--   serving(kept, tools) -> serve(stream, ended): whoever is there can start any program, and see and end all of them. So who may connect has to be settled before. ended(): once it's over
-- Who doesn't read as fast as a program writes is told later, from what is kept, so nothing piles up for them.
local json = require("web.json")
local kept_programs = require("persistent_processes.persistent_process")
local messages = require("object_store.length_prefixed_messages")
local results = require("results")
local schema = require("net.json_schema")
local streams = require("net.streams")
local wire = require("persistent_processes.protocol")

--: local KeptProgram = kept_programs.KeptProgram
--: local Fields = schema.Fields

local fields_of, items_of, text_of, number_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.number_from_json
-- With more waiting to leave, whoever follows waits (bytes).
local FULL = 1048576
-- What isn't kept has so long to end by itself once nobody is there any more.
local PATIENCE_MS = 1000

local function described(program)
	--: is(program, KeptProgram)
	--: returns(json.Json)
	return { discriminator = "object", fields = { program_id = program.kept_id, kind = program.program_kind, note = program.program_note, directory = program.runs_in_directory, most_kept_bytes = program.most_kept_bytes } }
end

return function(kept, tools)
	--: is(kept, kept_programs.KeptPrograms); is(tools, results.EventLoop)
	local programs = {}
	--: is(programs, Map(String, KeptProgram))
	kept.follow_programs({ on_started = function() end, on_interrupted = function() end, on_event = function(list)
		programs = {}
		for _, one in ipairs(list) do programs[one.kept_id] = one end
	end })

	return function(stream, ended)
		--: is(stream, streams.Stream)
		--: is(ended, Function({}, {}))
		local link, is_over = nil, false
		--: is(link, Optional(streams.Link))
		local running, pausing, own_programs = {}, {}, {}
		--: is(running, Map(Number, results.Operation)); is(pausing, Map(Number, Function({}, {}))); is(own_programs, List(KeptProgram))

		local function say(id, fields, body)
			--: is(id, Number)
			--: is(fields, Fields)
			--: is(body, String)
			--: returns()
			fields.id = id
			if link then link:send(wire.framed(fields, body)) end
		end
		local function trouble(id, result)
			--: is(id, Number)
			--: is(result, results.ErrorResult)
			--: returns()
			say(id, { is = result.discriminator == "not now" and "not now" or "failed", why = results.error_message_from_result(result) }, "")
		end
		local function plain(id)
			--: is(id, Number)
			--: returns(results.ResultCallback(results.NoValue))
			return function(result)
				if result.discriminator ~= "done" then return trouble(id, result) end
				say(id, { is = "done" }, "")
			end
		end

		-- Only a program tells as it's asked to, so whoever is slow makes it wait: it's stopped to follow, and followed again from the last message that left.
		local function follow(id, program, after)
			--: is(id, Number)
			--: is(program, KeptProgram)
			--: is(after, Number)
			--: returns(results.Operation)
			local heard, was_up_to_now, following = after, false, nil
			--: is(following, Optional(results.Operation))
			local function go_on()
				--: returns()
				pausing[id] = nil
				following = program.follow_happenings(heard, { on_started = function() end, on_interrupted = function() end, on_event = function(happening)
					if happening.discriminator == "message" then
						heard = happening.message_number
						say(id, { is = "message", number = happening.message_number, from = happening.stands_from, by = happening.written_by, at = happening.told_at_unix_seconds }, happening.message_text)
						if link and link:get_buffered_byte_count() > FULL then
							local own = following
							if own then own.cancel() end
							pausing[id] = go_on
						end
					elseif happening.discriminator == "up to now" then
						if not was_up_to_now then say(id, { is = "up to now", last_by_us = happening.last_by_us, lost = happening.lost_messages, has_ended = happening.is_ended_by_then }, "") end
						was_up_to_now = true
					elseif happening.discriminator == "full" then say(id, { is = "full", is_full = happening.has_to_wait, last = happening.kept_until }, "")
					elseif happening.discriminator == "ended" then
						local fields = { is = "ended", said = happening.stderr_tail, was_asked = happening.was_asked } --: is(fields, Fields)
						fields.exit_code, fields.signal, fields.why = happening.exit_status, happening.ended_by_signal, happening.end_reason
						say(id, fields, "")
					else say(id, { is = "lost track" }, "") end
				end })
			end
			go_on()
			return { cancel = function()
				pausing[id] = nil
				local own = following
				if own then own.cancel() end
			end }
		end

		local function start(id, asked)
			--: is(id, Number)
			--: is(asked, Fields)
			--: returns()
			local program_id, kind, path, directory = text_of(asked.program_id), text_of(asked.kind), text_of(asked.path), text_of(asked.directory)
			local framing, is_kept = text_of(asked.framing), asked.is_kept ~= false
			if not program_id or not kind or not path or not directory then return trouble(id, results.failed("something is missing in the request")) end
			if framing ~= "lines" and framing ~= "content lengths" then return trouble(id, results.failed("what keeps the programs doesn't know this framing: " .. (framing or "none"))) end
			kept.start_program({ kept_id = program_id, program_kind = kind, program_note = text_of(asked.note) or "", program_path = path, program_words = wire.texts(asked.words), runs_in_directory = directory, program_variables = wire.texts(asked.variables),
				message_framing = framing == "lines" and "lines" or "content lengths", lives_on = is_kept }, function(result)
				if result.discriminator ~= "done" then return trouble(id, result) end
				local program = result.value
				programs[program.kept_id] = program
				if not is_kept then own_programs[#own_programs + 1] = program end
				say(id, { is = "done", program = described(program) }, "")
			end)
		end

		local function heard(message)
			--: is(message, String)
			--: returns()
			local asked, body = wire.read(message)
			local id, does = asked and number_of(asked.id), asked and text_of(asked.does)
			-- Without a number, nobody could be answered.
			if not asked or not id or not does then return end
			if does == "follow list" then
				running[id] = kept.follow_programs({ on_started = function() end, on_interrupted = function() end, on_event = function(list)
					local all = {}
					--: is(all, List(json.Json))
					for i, one in ipairs(list) do all[i] = described(one) end
					say(id, { is = "list", programs = { discriminator = "list", items = all } }, "")
				end })
				return
			end
			if does == "stop" then
				local of = number_of(asked.of) or 0
				local one = running[of]
				running[of] = nil
				if one then one.cancel() end
				return say(id, { is = "done" }, "")
			end
			if does == "start" then return start(id, fields_of(asked.program) or {}) end
			local program = programs[text_of(asked.program_id) or ""]
			if not program then return trouble(id, results.failed("the program isn't kept here")) end
			if does == "follow" then running[id] = follow(id, program, number_of(asked.after) or 0)
			elseif does == "write" then
				program.write_message({ heard_number = number_of(asked.after) or 0, writing_tag = text_of(asked.tag) or "", written_text = body }, function(result)
					if result.discriminator ~= "done" then return trouble(id, result) end
					local written = result.value
					if written.discriminator == "written" then say(id, { is = "done", number = written.written_number }, "") else say(id, { is = "others wrote" }, "") end
				end)
			elseif does == "shorten" then
				local numbers = {}
				--: is(numbers, List(Number))
				for _, one in ipairs(items_of(asked.numbers) or {}) do numbers[#numbers + 1] = number_of(one) end
				program.shorten_messages({ shortened_numbers = numbers, stand_in_text = asked.has_text == true and body or nil, is_loss = asked.is_loss == true }, function(result)
					if result.discriminator ~= "done" then return trouble(id, result) end
					say(id, { is = "done", is_full = result.value.has_to_wait, last = result.value.kept_until }, "")
				end)
			elseif does == "end" then program.end_program(number_of(asked.patience_ms) or 0, plain(id))
			elseif does == "remove" then program.remove_program(plain(id))
			else trouble(id, results.failed("what keeps the programs doesn't know how to: " .. does)) end
		end

		local function finish()
			if is_over then return end
			is_over = true
			for _, one in pairs(running) do one.cancel() end
			running, pausing = {}, {}
			if link then link:close() end
			for _, one in ipairs(own_programs) do one.end_program(PATIENCE_MS, function() one.remove_program(function() end) end) end
			ended()
		end
		local read = messages.create_message_decoder()
		link = streams.create_link(stream, { on_data = function(data)
			for _, message in ipairs(read(data)) do if not is_over then heard(message) end end
		end, on_ended = finish, on_bytes_sent = function()
			if not link or link:get_buffered_byte_count() > FULL / 2 then return end
			local all = {}
			--: is(all, List(Function({}, {})))
			for _, one in pairs(pausing) do all[#all + 1] = one end
			for _, one in ipairs(all) do one() end
		end })
		link:send(wire.framed({ is = "hello" }, ""))
	end
end
