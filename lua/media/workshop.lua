-- Where a program works on files that are only made for that: its own folder, which nobody else uses. Everything that is put there is taken away again.
--
--   workshop.new({ tools, program, place, folder, environment }) -> a Workshop. place and folder: the same one, empty
--   workshop.work(workshop, inputs, start, told) -> a Running: writes the inputs, calls start(bench), and tells what bench.tell gets, once the folder is empty again
--   Bench: steps: as in results. name(ending) -> a name that is free, for something that the program makes. It's taken away, too, if it's there at the end, and so is all whose name begins
--       with it
--     folder: where that is, for what is made here
--     names: of the inputs, in their order. The program runs in the folder, so a name is all it needs
--     run(call, input, next): next(output, said) once the program ended well. If not, that's told. input: what it reads, or nil
--     feed(call, more, next): the same for a program that reads more than fits in memory. more(give): give(bytes) with what comes next, or give(nil) after the last. It's called again once the
--       program has read most of what it got. A program that ends well before it has read all is fine, too
--     find(name, next): next(File) that the program made
--     tell(result)
local commands = require("linux.commands")
local folders = require("folders.folder")
local places = require("commands.places")
local results = require("results")
local running = require("repositories.running")
local words = require("commands.words")

local M = {}

-- How much a program may have before it that it hasn't read, and how often that's looked at.
local MOST_WAITING, LOOK_MS = 2 ^ 24, 5

--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, folder = folders.Folder, environment = List(String) }
--: Workshop = { tools = results.Tools, folder = folders.Folder, runner = running.Runner, count = Number }
--: Input = { ending = String, content = String }
--: function Bench(T) return { folder = folders.Folder, steps = results.Steps, names = List(String), name = Function({ String }, { String }), run = Function({ words.Call, Optional(String), Function({ String, String }, {}) }, {}), feed = Function({ words.Call, Function({ Function({ Optional(String) }, {}) }, {}), Function({ String, String }, {}) }, {}), find = Function({ String, Function({ folders.File }, {}) }, {}), tell = results.Told(T) } end

function M.new(options)
	--: is(options, Options)
	local runner = running.new({ tools = options.tools, program = options.program, place = options.place, environment = options.environment, is_busy = function() return false end })
	return { tools = options.tools, folder = options.folder, runner = runner, count = 0 }
end
--: is_function(M.new, { Options }, { Workshop })

function M.work(workshop, inputs, start, told)
	--: is(workshop, Workshop)
	--: is(inputs, List(Input))
	--: is(start, Function({ Bench(T) }, {}))
	--: is(told, results.Told(T))
	local steps, used, names, is_told = results.steps(), {}, {}, false
	--: is(used, Set(String))
	--: is(names, List(String))
	local function name(ending)
		--: is(ending, String)
		workshop.count = workshop.count + 1
		local own = ("%d.%s"):format(workshop.count, ending)
		used[own] = true
		return own
	end
	--: is_function(name, { String }, { String })
	-- Nothing of this can be stopped, as then something would be left there.
	local function tell(result)
		--: is(result, results.Result(T))
		if is_told then return end
		is_told = true
		-- Some programs end by themselves when they are told to, with a number of their own, such as FFmpeg with 255. Nothing here lasts, so nothing is unclear then.
		if result.is ~= "done" and steps.is_stopped() then result = { is = "stopped" } end
		results.list_all(workshop.folder.list, function(listed)
			if listed.is ~= "done" then return told(result) end
			local left = {} --: is(left, List(folders.File))
			for _, entry in ipairs(listed.value) do
				if entry.is == "file" then
					if used[entry.name:match("^%d+%.%w+") or ""] then left[#left + 1] = entry end
				else continue end
			end
			local function go_on()
				local file = table.remove(left)
				if not file then return told(result) end
				file.remove(function() go_on() end)
			end
			--: is_function(go_on, {}, {})
			go_on()
		end)
	end
	--: is(tell, results.Told(T))
	local bench = { folder = workshop.folder, steps = steps, names = names, name = name, tell = tell, run = function(call, input, next_)
		--: is(call, words.Call)
		--: is(input, Optional(String))
		--: is(next_, Function({ String, String }, {}))
		running.ask(workshop.runner, steps, call, { is_change = false, input = input, environment = nil, network = nil }, tell, next_)
	end, feed = function(call, more, next_)
		--: is(call, words.Call)
		--: is(more, Function({ Function({ Optional(String) }, {}) }, {}))
		--: is(next_, Function({ String, String }, {}))
		local output, said, is_over, runner = {}, {}, false, workshop.runner
		--: is(output, List(String))
		--: is(said, List(String))
		local own, why, refusal = runner.program:run(call, { directory = runner.place, environment = runner.environment, input = true, network = nil, notes_files = nil }, {
			output = function(bytes) output[#output + 1] = bytes end, said = function(bytes) said[#said + 1] = bytes end, ended = function(ending)
				is_over = true
				local words_said = table.concat(said):gsub("%s+$", "")
				if ending.code == 0 then return next_(table.concat(output), table.concat(said)) end
				tell(results.failed(words_said ~= "" and words_said or runner.program.name .. " ended before it was done"))
			end })
		if not own then
			local reason = why or "it can't be started"
			return workshop.tools.wake(function() tell(refusal == "not_now" and { is = "not now", why = reason, again_in_ms = nil } or results.failed(reason)) end, workshop.tools.now_ms())
		end
		local running = own
		steps.now({ stop = function() running:stop() end })
		local function go_on()
			if is_over or steps.is_stopped() then return end
			if running:waiting() > MOST_WAITING then return workshop.tools.wake(go_on, workshop.tools.now_ms() + LOOK_MS) end
			local is_given = false
			more(function(bytes)
				if is_given or is_over then return end
				is_given = true
				if not bytes then return running:finish_input() end
				running:write(bytes)
				workshop.tools.wake(go_on, workshop.tools.now_ms())
			end)
		end
		--: is_function(go_on, {}, {})
		go_on()
	end, find = function(wanted, next_)
		--: is(wanted, String)
		--: is(next_, Function({ folders.File }, {}))
		steps.now(folders.find(workshop.folder, wanted, function(found)
			if found.is ~= "done" then return tell(found) end
			local entry = found.value
			if entry.is ~= "file" then return tell(results.failed("the program made something else than a file")) end
			next_(entry)
		end))
	end } --: is(bench, Bench(T))
	local function write()
		if steps.is_stopped() then return tell({ is = "stopped" }) end
		local input = inputs[#names + 1]
		if not input then return start(bench) end
		local own = name(input.ending)
		steps.now(workshop.folder.add_file({ name = own, content = input.content }, function(added)
			if added.is ~= "done" then return tell(added) end
			names[#names + 1] = own
			write()
		end))
	end
	--: is_function(write, {}, {})
	if #inputs == 0 then steps.now(results.later(workshop.tools, function() write() end, { is = "stopped" })) else write() end
	return steps.running
end
--: is_function(M.work, { Workshop, List(Input), Function({ Bench(T) }, {}), results.Told(T) }, { results.Running })

return M
