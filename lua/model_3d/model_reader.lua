-- Models from files that come from anywhere. The JSON of one is read in a locked process (sandboxed_process.process,
-- model_3d.sandboxed_model_reader), which gets that one file and nothing else, and what the process answers is checked again here (model_3d.scene_serialization)
-- before it's a Scene: a broken file may have taken the process over. docs/models.md, "Reading a file that comes from
-- anywhere", has the reasons.
--
--   readings(opts) -> { read }; opts: { start, memory, root, wake, now_ms }: as linux.system has them; start: sandboxed_process.process'.
--     Limits, each optional: most_made, most_described (bytes), most_memory (bytes), most_ms: see below
--   read(file, done) -> { cancel }: file: the open file of the model (files.file_system), which belongs to this from now on.
--     done(model, why) is called once, while the app waits for something: with the Model, or with nil and why there is
--     none, as a sentence for the user. cancel(): done is never called, and nothing is left
--   Model: whoever has one closes it: it has an open file
--     scene: model_3d.scene's Scene. `least` and `most` of its primitives are nil. Its Views lie within their buffers as the
--       Scene says their sizes, which needn't be what the files have: scene.check_primitive compares with the bytes
--     read(at, into) -> whether `into` (bind.memory's Bytes) now has the bytes of the file from byte `at`. They are what the
--       file has at that moment: anything, and other bytes than the JSON was read from if somebody changed the file
--     close()
--
-- Nothing here waits. The process is ended as soon as its answer is here, so a model that is shown has none.
local files = require("files.file_system")
local flat = require("model_3d.scene_serialization")
local json = require("web.json")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local processes = require("sandboxed_process.process")
local scenes = require("model_3d.scene")

-- For how long the process may calculate until it's ready, and to read the description (ms, all threads together).
local START_MS, MOST_MS = 20000, 20000
-- The addresses that the process may have (bytes): the file's JSON, what model_3d.gltf makes of it, and the Scene. This ends
-- it long before the time does: 13 MB of JSON with 200,000 nodes took 2.1 s and more than 400 MiB.
local MOST_MEMORY = 2 ^ 29
-- The most bytes of "made" buffers, and of everything else that the process hands over. A Scene takes two to four times as
-- much memory in this app as its numbers and texts take on the way: 200,000 nodes with poses are 57 MB there.
local MOST_MADE, MOST_DESCRIBED = 2 ^ 28, 2 ^ 26
-- The most bytes of the sentence that says why there's no Scene.
local MOST_REASON = 4096
-- For how long this side calculates until the app can do something else (ms), and after how many numbers it looks.
local SLICE, LOOK = 4, 1024
-- How many bytes are fetched from the process at once, and how many are fetched ahead for numbers and for texts.
local PIECE, AHEAD = 2 ^ 22, 2 ^ 16

local TOO_LARGE = "Can't read this model: its JSON is too large."

--: ModelReaderOptions = { start = Function({ processes.SandboxedProcessOptions }, { Optional(processes.SandboxedProcess), Optional(String) }), memory = memories.Memory, root = String,
--:     schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), most_made = Optional(Number),
--:     most_described = Optional(Number), most_memory = Optional(Number), max_cpu_ms = Optional(Number) }
--: is_data_type(ModelReaderOptions)
--: Model = { scene = scenes.Scene, read = Function({ Number, memories.Bytes }, { Boolean }), close = Function({}, {}) }
--: ModelReadCallback = Function({ Optional(Model), Optional(String) }, {})
local Request = {} --: is_interface(Request)
function Request.cancel()
	--: returns()
end
--: Reading = { read = Function({ files.OpenFile, ModelReadCallback }, { Request }) }

return function(opts)
	--: is(opts, ModelReaderOptions)
	local memory, wake, now_ms = opts.memory, opts.schedule, opts.now_ms
	local most_made, most_described = opts.most_made or MOST_MADE, opts.most_described or MOST_DESCRIBED

	local function new_model(file, scene)
		--: is(file, files.OpenFile)
		--: is(scene, scenes.Scene)
		--: returns(Model)
		local is_closed = false
		local model = { scene = scene, read = function(at, into)
			--: is(at, Number)
			--: is(into, memories.Bytes)
			if is_closed or not (at >= 0 and at % 1 == 0) or not file:seek(at) then return false end
			return file:read_into(into) == into:size()
		end, close = function()
			if is_closed then return end
			is_closed = true
			file:close()
		end }
		--: is(model, Model)
		return model
	end

	-- The Scene that the process has written: `count` numbers and then `size` bytes. Fetches each byte once, as the process
	-- can change them at any time. rest: called wherever the app can do something else.
	local function take_scene(process, count, size, rest)
		--: is(process, processes.SandboxedProcess)
		--: is(count, Number)
		--: is(size, Number)
		--: is(rest, Function({}, {}))
		--: returns(scenes.Scene)
		local function fetch(at, into)
			--: is(at, Number)
			--: is(into, memories.Bytes)
			--: returns()
			for done = 0, into:size() - 1, PIECE do
				if not process:read_from_shared_memory(at + done, into:subarray(done, math.min(PIECE, into:size() - done))) then error("it's gone, or wrote less than it said", 0) end
				rest()
			end
		end
		-- numbers: those from number numbers_at on, as many as were fetched ahead. ahead: the bytes from byte ahead_at of what the
		-- process wrote, ahead_size of them.
		local numbers, numbers_at, next_number = memory.Doubles(AHEAD / 8), -AHEAD / 8, 0
		local text_at, text_end, text_left = count * 8, count * 8 + size, most_described - count * 8
		local ahead, ahead_at, ahead_size = memory.Bytes(AHEAD), 0, 0
		local function take_bytes(wanted)
			--: is(wanted, Number)
			--: returns(String)
			if wanted > text_end - text_at then error("fewer bytes than its texts need", 0) end
			local at = text_at
			text_at = at + wanted
			if wanted == 0 then return "" end
			if wanted > AHEAD then
				local room = memory.Bytes(wanted)
				fetch(at, room)
				return room:text(0, wanted)
			end
			if at < ahead_at or at + wanted > ahead_at + ahead_size then
				ahead_at, ahead_size = at, math.min(AHEAD, text_end - at)
				fetch(at, ahead:subarray(0, ahead_size))
			end
			return ahead:text(at - ahead_at, wanted)
		end
		local scene = flat.read({ take_number = function()
			if next_number >= count then error("fewer numbers than a Scene has", 0) end
			if next_number >= numbers_at + AHEAD / 8 then
				numbers_at = next_number
				fetch(next_number * 8, numbers:subarray(0, math.min(AHEAD / 8, count - next_number)):bytes())
			end
			local value = numbers:get(next_number - numbers_at)
			next_number = next_number + 1
			if next_number % LOOK == 0 then rest() end
			return value
		end, take_text = function(wanted)
			--: is(wanted, Number)
			-- Before memory is taken for it.
			text_left = text_left - wanted
			if text_left < 0 then error("more text than is allowed", 0) end
			return take_bytes(wanted)
		end, take_bytes = take_bytes, count_left = function() return count - next_number end, pause = rest }, most_made)
		if next_number ~= count or text_at ~= text_end then error("more than a Scene has", 0) end
		return scene
	end

	local function read(file, done)
		--: is(file, files.OpenFile)
		--: is(done, ModelReadCallback)
		--: returns(Request)
		local process = nil --: is(process, Optional(processes.SandboxedProcess))
		local is_over = false
		local step = function() end
		local function leave()
			is_over = true
			wake(step, nil)
			local it = process
			process = nil
			if it then it:close() end
		end
		local function fail(why)
			--: is(why, String)
			--: returns()
			if is_over then return end
			leave()
			file:close()
			done(nil, why)
		end
		-- why: what sandboxed_process.process says, or what was wrong with the answer.
		local function fail_process(why)
			--: is(why, Optional(String))
			--: returns()
			local said = why or "the reader process failed"
			if said == "it took too long" or said:find("not enough memory", 1, true) then return fail(TOO_LARGE) end
			-- LuaJIT ends with 1 where it has no memory left even to say so. linux.luajit_processes and windows.sandboxed_process have the words.
			if said:find("^it ended") or said:find("^it was ended") or said:find("^signal %d+ ended it") then
				return fail("Can't read this model: the reader process ended before it finished.")
			end
			fail("Can't read this model: " .. said .. ".")
		end
		local function later(f)
			--: is(f, Function({}, {}))
			--: returns()
			step = f
			wake(step, 0)
		end
		local request = { cancel = function()
			if is_over then return end
			leave()
			file:close()
		end }
		--: is(request, Request)

		local function take(it, count, size)
			--: is(it, processes.SandboxedProcess)
			--: is(count, Number)
			--: is(size, Number)
			--: returns()
			local late_at, scene = 0, nil
			--: is(scene, Optional(scenes.Scene))
			local go_on = create_step_function(function(pause)
				scene = take_scene(it, count, size, function()
					if now_ms() >= late_at then pause() end
				end)
			end)
			local function go()
				if is_over then return end
				late_at = now_ms() + SLICE
				local worked, state = pcall(function() return go_on() and "done" or "more" end)
				local found = scene
				if not worked then return fail_process("the reader process sent invalid data: " .. state) end
				if state == "more" or not found then return later(go) end
				leave()
				done(new_model(file, found), nil)
			end
			go()
		end

		local function answered(answer, why)
			--: is(answer, Optional(message.Message))
			--: is(why, Optional(String))
			local it = process
			if is_over or not it then return end
			if not answer then return fail_process(why) end
			local is_scene, count, size = answer.numbers[1] or 0, answer.numbers[2] or 0, answer.numbers[3] or 0
			if is_scene == 0 then
				local room = count == 0 and size >= 1 and size <= MOST_REASON and memory.Bytes(size)
				local text = room and it:read_from_shared_memory(0, room) and room:text(0, size)
				if not text or text:find("%c") or not json.is_utf8(text) then return fail_process("the reader process sent invalid data") end
				return fail(text)
			end
			-- Before memory is taken for any of it.
			if is_scene ~= 1 or count < 1 or count * 8 > most_described or size < 0 or size > most_described - count * 8 + most_made then
				return fail_process("the reader process sent invalid data: sizes that aren't allowed")
			end
			take(it, count, size)
		end
		--: is(answered, processes.SandboxResponseCallback)

		local size, why = file:size()
		if not size then
			later(function() fail("Can't read this model: " .. (why or "the file can't be read") .. ".") end)
			return request
		end
		local work = { module_folder_path = opts.root .. "/lua/", module_name = "model_3d/sandboxed_model_reader", libraries = {}, input_file = file, readable_file_paths = {},
			limits = { max_memory_bytes = opts.most_memory or MOST_MEMORY, max_shared_memory_bytes = most_described + most_made }, max_start_cpu_ms = START_MS }
		--: is(work, processes.SandboxedProcessOptions)
		local started, trouble = opts.start(work)
		process = started
		if not started then
			later(function() fail("Can't read this model: " .. (trouble or "the reader process can't be started") .. ".") end)
			return request
		end
		started:send_request({ size, most_made, most_described }, "read", opts.max_cpu_ms or MOST_MS, answered)
		return request
	end

	local reading = { read = read }
	--: is(reading, Reading)
	return reading
end
