-- Where a program works on files that are only made for that. What it reads may come from anybody, so it only runs shut in (linux.commands), without a network, and gets the files that it is
-- handed and no others. That's no option: a program that isn't shut in isn't started.
--
--   workshop.new({ tools, program, place, folder, environment }) -> a Workshop. place and folder: the same one, which is only for such work, and can be that of several
--   workshop.for_longer(workshop, seconds) -> the same one, for what takes so long. workshop.MOST_SECONDS otherwise. Every process gets at most workshop.MOST_MEMORY_BYTES
--   workshop.work(workshop, inputs, start, told) -> a Running: makes a folder in it for this alone, writes the inputs there, calls start(bench), and tells what bench.tell gets, once the folder is
--     gone again
--   workshop.ask(workshop, place, call, told) -> a Running: only runs it there; told gets { output, said }
--   Bench: steps: as in results. name(ending) -> a name that is free, for something that the program makes
--     folder, place: that of its own, where the program runs, so a name is all it needs
--     names: of the inputs, in their order. add(name, content, next): one more
--     run(call, input, next): next(output, said) once the program ended well. If not, that's told. input: what it reads, or nil
--     feed(call, more, next): the same for a program that reads more than fits in memory. more(give): give(bytes) with what comes next, or give(nil) after the last. It's called again once the
--       program has read most of what it got. It can take any time, but not if the program doesn't read any more. One that ends well before it has read all is fine, too
--     find(name, next): next(File) that the program made
--     tell(result)
local commands = require("commands.running")
local files = require("files.file")
local folders = require("folders.folder")
local places = require("commands.places")
local results = require("results")
local words = require("commands.words")

local M = {}

-- How much a program may have before it that it hasn't read, and how often that's looked at.
local MOST_WAITING, LOOK_MS = 2 ^ 24, 5
-- Somebody else, or this program before it died, can have left folders there.
local MOST_TRIES = 1000
-- A picture of 16384 x 16384 px has 2 GB with 16 bits, and what changes it needs two.
M.MOST_MEMORY_BYTES, M.MOST_SECONDS = 4 * 2 ^ 30, 600

--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, folder = folders.Folder, environment = List(String) }
--: Workshop = { tools = results.Tools, program = commands.Program, place = places.Place, folder = folders.Folder, environment = List(String), most_seconds = Number, count = Number }
--: Input = { ending = String, content = String }
--: Output = { output = String, said = String }
--: function Bench(T) return { folder = folders.Folder, place = places.Place, steps = results.Steps, names = List(String), name = Function({ String }, { String }), add = Function({ String, String, Function({}, {}) }, {}), run = Function({ words.Call, Optional(String), Function({ String, String }, {}) }, {}), feed = Function({ words.Call, Function({ Function({ Optional(String) }, {}) }, {}), Function({ String, String }, {}) }, {}), find = Function({ String, Function({ files.File }, {}) }, {}), tell = results.Told(T) } end

function M.new(options)
	--: is(options, Options)
	return { tools = options.tools, program = options.program, place = options.place, folder = options.folder, environment = options.environment, most_seconds = M.MOST_SECONDS, count = 0 }
end
--: is_function(M.new, { Options }, { Workshop })

function M.for_longer(workshop, seconds)
	--: is(workshop, Workshop)
	--: is(seconds, Number)
	return { tools = workshop.tools, program = workshop.program, place = workshop.place, folder = workshop.folder, environment = workshop.environment, most_seconds = math.max(M.MOST_SECONDS, seconds), count = 0 }
end
--: is_function(M.for_longer, { Workshop, Number }, { Workshop })

-- Starts it, and tells how it ended. seconds: nil: whoever feeds it looks after that
local function start_program(workshop, place, call, has_input, seconds, told)
	--: is(workshop, Workshop)
	--: is(place, places.Place)
	--: is(call, words.Call)
	--: is(has_input, Boolean)
	--: is(seconds, Optional(Number))
	--: is(told, results.Told(Output))
	local program, output, said = workshop.program, {}, {}
	--: is(output, List(String))
	--: is(said, List(String))
	local function later(trouble)
		--: is(trouble, results.Trouble)
		workshop.tools.wake(function() told(trouble) end, workshop.tools.now_ms())
		return nil
	end
	--: is_function(later, { results.Trouble }, { Optional(commands.Run) })
	if not program.is_shut_in then return later(results.failed(program.name .. " isn't shut in, and it's given what may come from strangers")) end
	local run, why, refusal = program:run(call, { directory = place, environment = workshop.environment, input = has_input, network = false, notes_files = nil, limits = { memory_bytes = M.MOST_MEMORY_BYTES, seconds = seconds } }, {
		output = function(bytes) output[#output + 1] = bytes end, said = function(bytes) said[#said + 1] = bytes end, ended = function(ending)
			local words_said = table.concat(said):gsub("%s+$", "")
			local all = { output = table.concat(output), said = table.concat(said) } --: is(all, Output)
			if ending.code == 0 then return told(results.done(all)) end
			if ending.is_too_long then return told(results.failed(("%s took longer than %.0f s"):format(program.name, seconds or 0))) end
			if ending.stopped then return told({ is = "stopped" }) end
			if words_said ~= "" then return told(results.failed(words_said)) end
			told(results.failed(program.name .. " ended before it was done"))
		end })
	if run then return run end
	local reason = why or "it can't be started"
	return later(refusal == "not_now" and { is = "not now", why = reason, again_in_ms = nil } or results.failed(reason))
end
--: is_function(start_program, { Workshop, places.Place, words.Call, Boolean, Optional(Number), results.Told(Output) }, { Optional(commands.Run) })

-- Some programs end by themselves when they are told to, with a number of their own, such as FFmpeg with 255. Nothing here lasts, so nothing is unclear then.
local function as_stopped(steps, result)
	--: is(steps, results.Steps)
	--: is(result, results.Result(T))
	if result.is ~= "done" and steps.is_stopped() then return { is = "stopped" } end
	return result
end
--: is_function(as_stopped, { results.Steps, results.Result(T) }, { results.Result(T) })

function M.ask(workshop, place, call, told)
	--: is(workshop, Workshop)
	--: is(place, places.Place)
	--: is(call, words.Call)
	--: is(told, results.Told(Output))
	local steps = results.steps()
	local run = start_program(workshop, place, call, false, workshop.most_seconds, function(result) told(as_stopped(steps, result)) end)
	if run then
		local own = run
		steps.now({ stop = function() own:stop() end })
	end
	return steps.running
end
--: is_function(M.ask, { Workshop, places.Place, words.Call, results.Told(Output) }, { results.Running })

function M.work(workshop, inputs, start, told)
	--: is(workshop, Workshop)
	--: is(inputs, List(Input))
	--: is(start, Function({ Bench(T) }, {}))
	--: is(told, results.Told(T))
	local steps, names, count, tries, is_told = results.steps(), {}, 0, 0, false
	--: is(names, List(String))
	local function begin(own, place)
		--: is(own, folders.Subfolder)
		--: is(place, places.Place)
		local function name(ending)
			--: is(ending, String)
			count = count + 1
			return ("%d.%s"):format(count, ending)
		end
		--: is_function(name, { String }, { String })
		-- Nothing of this can be stopped, as then something would be left there.
		local function tell(result)
			--: is(result, results.Result(T))
			if is_told then return end
			is_told = true
			folders.remove_with_contents(own, function() told(as_stopped(steps, result)) end)
		end
		--: is(tell, results.Told(T))
		local function run_it(call, seconds, has_input, next_)
			--: is(call, words.Call)
			--: is(seconds, Optional(Number))
			--: is(has_input, Boolean)
			--: is(next_, Function({ String, String }, {}))
			local run = start_program(workshop, place, call, has_input, seconds, function(result)
				if result.is ~= "done" then return tell(result) end
				next_(result.value.output, result.value.said)
			end)
			if run then
				local running = run
				steps.now({ stop = function() running:stop() end })
			end
			return run
		end
		--: is_function(run_it, { words.Call, Optional(Number), Boolean, Function({ String, String }, {}) }, { Optional(commands.Run) })
		local function add(wanted, content, next_)
			--: is(wanted, String)
			--: is(content, String)
			--: is(next_, Function({}, {}))
			local add_file = own.add_file
			if not add_file then return tell(results.failed("nothing can be added there")) end
			steps.now(add_file({ name = wanted, content = content }, function(added)
				if added.is ~= "done" then return tell(added) end
				next_()
			end))
		end
		--: is_function(add, { String, String, Function({}, {}) }, {})
		local bench = { folder = own, place = place, steps = steps, names = names, name = name, add = add, tell = tell, run = function(call, input, next_)
			local run = run_it(call, workshop.most_seconds, input ~= nil, next_)
			if not run or not input then return end
			run:write(input)
			run:finish_input()
		end, feed = function(call, more, next_)
			local is_over, tools = false, workshop.tools
			local started = run_it(call, nil, true, function(output, said)
				is_over = true
				next_(output, said)
			end)
			if not started then return end
			local run, waited, since = started, 0, tools.now_ms()
			local function is_stuck()
				local waiting = run:waiting()
				if waiting ~= waited then waited, since = waiting, tools.now_ms() end
				if tools.now_ms() - since < workshop.most_seconds * 1000 then return false end
				is_over = true
				run:stop()
				tell(results.failed(("%s stood still for %.0f s"):format(workshop.program.name, workshop.most_seconds)))
				return true
			end
			--: is_function(is_stuck, {}, { Boolean })
			local function wait_for_end()
				if is_over or is_told or steps.is_stopped() or is_stuck() then return end
				tools.wake(wait_for_end, tools.now_ms() + 1000)
			end
			--: is_function(wait_for_end, {}, {})
			local function go_on()
				if is_over or is_told or steps.is_stopped() then return end
				if run:waiting() > MOST_WAITING then
					if is_stuck() then return end
					return tools.wake(go_on, tools.now_ms() + LOOK_MS)
				end
				local is_given = false
				more(function(bytes)
					if is_given or is_over then return end
					is_given, since = true, tools.now_ms()
					if not bytes then
						run:finish_input()
						return wait_for_end()
					end
					run:write(bytes)
					tools.wake(go_on, tools.now_ms())
				end)
			end
			--: is_function(go_on, {}, {})
			go_on()
		end, find = function(wanted, next_)
			steps.now(folders.find(own, wanted, function(found)
				if found.is ~= "done" then return tell(found) end
				local entry = found.value
				if entry.is ~= "file" then return tell(results.failed("the program made something else than a file")) end
				next_(entry.file)
			end))
		end } --: is(bench, Bench(T))
		local function write()
			if steps.is_stopped() then return tell({ is = "stopped" }) end
			local input = inputs[#names + 1]
			if not input then return start(bench) end
			local wanted = name(input.ending)
			add(wanted, input.content, function()
				names[#names + 1] = wanted
				write()
			end)
		end
		--: is_function(write, {}, {})
		write()
	end
	--: is_function(begin, { folders.Subfolder, places.Place }, {})
	local add_folder = workshop.folder.add_folder
	if not add_folder then return results.later(workshop.tools, told, results.failed("nothing can be added there")) end
	local add = add_folder
	local function make()
		workshop.count, tries = workshop.count + 1, tries + 1
		local name = ("%d"):format(workshop.count)
		steps.now(add(name, function(added)
			if added.is == "failed" and tries < MOST_TRIES and not steps.is_stopped() then return make() end
			if added.is ~= "done" then return told(added) end
			local own, place = added.value, workshop.place:only(name, "write")
			if place then return begin(own, place) end
			folders.remove_with_contents(own, function() told(results.failed("this place can't be given to a program that writes")) end)
		end))
	end
	--: is_function(make, {}, {})
	make()
	return steps.running
end
--: is_function(M.work, { Workshop, List(Input), Function({ Bench(T) }, {}), results.Told(T) }, { results.Running })

return M
