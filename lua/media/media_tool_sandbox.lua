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
local commands = require("commands.process_runner")
local files = require("files.file")
local folders = require("folders.folder")
local places = require("commands.path_capabilities")
local results = require("results")
local words = require("commands.argument_list")

local M = {}

-- How much a program may have before it that it hasn't read, and how often that's looked at.
local MOST_WAITING, LOOK_MS = 2 ^ 24, 5
-- Somebody else, or this program before it died, can have left folders there.
local MOST_TRIES = 1000
-- A picture of 16384 x 16384 px has 2 GB with 16 bits, and what changes it needs two.
M.MOST_MEMORY_BYTES, M.MOST_SECONDS = 4 * 2 ^ 30, 600

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, folder = folders.Folder, environment = List(String) }
--: Workshop = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, folder = folders.Folder, environment = List(String), most_seconds = Number, count = Number }
--: Input = { ending = String, content = String }
--: Output = { output = String, said = String }
--: function Bench(T) return { folder = folders.Folder, place = places.PathCapability, steps = results.OperationSequence, names = List(String), name = Function({ String }, { String }), add = Function({ String, String, Function({}, {}) }, {}), run = Function({ words.Call, Optional(String), Function({ String, String }, {}) }, {}), feed = Function({ words.Call, Function({ Function({ Optional(String) }, {}) }, {}), Function({ String, String }, {}) }, {}), find = Function({ String, Function({ files.File }, {}) }, {}), tell = results.ResultCallback(T) } end

function M.new(options)
	--: is(options, Options)
	--: returns(Workshop)
	return { tools = options.tools, program = options.program, place = options.place, folder = options.folder, environment = options.environment, most_seconds = M.MOST_SECONDS, count = 0 }
end

function M.for_longer(workshop, seconds)
	--: is(workshop, Workshop)
	--: is(seconds, Number)
	--: returns(Workshop)
	return { tools = workshop.tools, program = workshop.program, place = workshop.place, folder = workshop.folder, environment = workshop.environment, most_seconds = math.max(M.MOST_SECONDS, seconds), count = 0 }
end

-- Starts it, and tells how it ended. seconds: nil: whoever feeds it looks after that
local function start_program(workshop, place, call, has_input, seconds, told)
	--: is(workshop, Workshop)
	--: is(place, places.PathCapability)
	--: is(call, words.Call)
	--: is(has_input, Boolean)
	--: is(seconds, Optional(Number))
	--: is(told, results.ResultCallback(Output))
	--: returns(Optional(commands.RunningProcess))
	local program, output, said = workshop.program, {}, {}
	--: is(output, List(String))
	--: is(said, List(String))
	local function later(trouble)
		--: is(trouble, results.ErrorResult)
		--: returns(Optional(commands.RunningProcess))
		workshop.tools.schedule(function() told(trouble) end, workshop.tools.now_ms())
		return nil
	end
	if not program.is_sandboxed then return later(results.failed(program.name .. " isn't shut in, and it's given what may come from strangers")) end
	local run, why, refusal = program:run(call, { process_working_directory = place, environment = workshop.environment, accepts_input = has_input, allows_network = false, records_file_changes = nil, resource_limits = { max_memory_bytes = M.MOST_MEMORY_BYTES, max_duration_seconds = seconds } }, {
		on_output = function(bytes) output[#output + 1] = bytes end, on_stderr = function(bytes) said[#said + 1] = bytes end, on_exit = function(ending)
			local words_said = table.concat(said):gsub("%s+$", "")
			local all = { output = table.concat(output), said = table.concat(said) } --: is(all, Output)
			if ending.process_exit_code == 0 then return told(results.success(all)) end
			if ending.has_exceeded_time_limit then return told(results.failed(("%s took longer than %.0f s"):format(program.name, seconds or 0))) end
			if ending.was_stopped then return told({ discriminator = "stopped" }) end
			if words_said ~= "" then return told(results.failed(words_said)) end
			told(results.failed(program.name .. " ended before it was done"))
		end })
	if run then return run end
	local reason = why or "it can't be started"
	return later(refusal == "not_now" and { discriminator = "not now", error_message = reason, retry_after_ms = nil } or results.failed(reason))
end

-- Some programs end by themselves when they are told to, with a number of their own, such as FFmpeg with 255. Nothing here lasts, so nothing is unclear then.
local function as_stopped(steps, result)
	--: is(steps, results.OperationSequence)
	--: is(result, results.Result(T))
	--: returns(results.Result(T))
	if result.discriminator ~= "done" and steps.is_canceled() then return { discriminator = "stopped" } end
	return result
end

function M.ask(workshop, place, call, told)
	--: is(workshop, Workshop)
	--: is(place, places.PathCapability)
	--: is(call, words.Call)
	--: is(told, results.ResultCallback(Output))
	--: returns(results.Operation)
	local steps = results.create_operation_sequence()
	local run = start_program(workshop, place, call, false, workshop.most_seconds, function(result) told(as_stopped(steps, result)) end)
	if run then
		local own = run
		steps.set_current_operation({ cancel = function() own:stop() end })
	end
	return steps.operation
end

function M.work(workshop, inputs, start, told)
	--: is(workshop, Workshop)
	--: is(inputs, List(Input))
	--: is(start, Function({ Bench(T) }, {}))
	--: is(told, results.ResultCallback(T))
	--: returns(results.Operation)
	local steps, names, count, tries, is_told = results.create_operation_sequence(), {}, 0, 0, false
	--: is(names, List(String))
	local function begin(own, place)
		--: is(own, folders.Subfolder)
		--: is(place, places.PathCapability)
		--: returns()
		local function name(ending)
			--: is(ending, String)
			--: returns(String)
			count = count + 1
			return ("%d.%s"):format(count, ending)
		end
		-- Nothing of this can be stopped, as then something would be left there.
		local function tell(result)
			--: is(result, results.Result(T))
			if is_told then return end
			is_told = true
			folders.remove_with_contents(own, function() told(as_stopped(steps, result)) end)
		end
		--: is(tell, results.ResultCallback(T))
		local function run_it(call, seconds, has_input, next_)
			--: is(call, words.Call)
			--: is(seconds, Optional(Number))
			--: is(has_input, Boolean)
			--: is(next_, Function({ String, String }, {}))
			--: returns(Optional(commands.RunningProcess))
			local run = start_program(workshop, place, call, has_input, seconds, function(result)
				if result.discriminator ~= "done" then return tell(result) end
				next_(result.value.output, result.value.said)
			end)
			if run then
				local running = run
				steps.set_current_operation({ cancel = function() running:stop() end })
			end
			return run
		end
		local function add(wanted, content, next_)
			--: is(wanted, String)
			--: is(content, String)
			--: is(next_, Function({}, {}))
			--: returns()
			local add_file = own.add_file
			if not add_file then return tell(results.failed("nothing can be added there")) end
			steps.set_current_operation(add_file({ name = wanted, content = content }, function(added)
				if added.discriminator ~= "done" then return tell(added) end
				next_()
			end))
		end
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
				--: returns(Boolean)
				local waiting = run:get_buffered_byte_count()
				if waiting ~= waited then waited, since = waiting, tools.now_ms() end
				if tools.now_ms() - since < workshop.most_seconds * 1000 then return false end
				is_over = true
				run:stop()
				tell(results.failed(("%s stood still for %.0f s"):format(workshop.program.name, workshop.most_seconds)))
				return true
			end
			local function wait_for_end()
				--: returns()
				if is_over or is_told or steps.is_canceled() or is_stuck() then return end
				tools.schedule(wait_for_end, tools.now_ms() + 1000)
			end
			local function go_on()
				--: returns()
				if is_over or is_told or steps.is_canceled() then return end
				if run:get_buffered_byte_count() > MOST_WAITING then
					if is_stuck() then return end
					return tools.schedule(go_on, tools.now_ms() + LOOK_MS)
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
					tools.schedule(go_on, tools.now_ms())
				end)
			end
			go_on()
		end, find = function(wanted, next_)
			steps.set_current_operation(folders.get_entry_by_name(own, wanted, function(found)
				if found.discriminator ~= "done" then return tell(found) end
				local entry = found.value
				if entry.discriminator ~= "file" then return tell(results.failed("the program made something else than a file")) end
				next_(entry.file)
			end))
		end } --: is(bench, Bench(T))
		local function write()
			--: returns()
			if steps.is_canceled() then return tell({ discriminator = "stopped" }) end
			local input = inputs[#names + 1]
			if not input then return start(bench) end
			local wanted = name(input.ending)
			add(wanted, input.content, function()
				names[#names + 1] = wanted
				write()
			end)
		end
		write()
	end
	local add_folder = workshop.folder.add_folder
	if not add_folder then return results.deliver_later(workshop.tools, told, results.failed("nothing can be added there")) end
	local add = add_folder
	local function make()
		--: returns()
		workshop.count, tries = workshop.count + 1, tries + 1
		local name = ("%d"):format(workshop.count)
		steps.set_current_operation(add(name, function(added)
			if added.discriminator == "failed" and tries < MOST_TRIES and not steps.is_canceled() then return make() end
			if added.discriminator ~= "done" then return told(added) end
			local own, place = added.value, workshop.place.create_restricted_child(name, "write")
			if place then return begin(own, place) end
			folders.remove_with_contents(own, function() told(results.failed("this place can't be given to a program that writes")) end)
		end))
	end
	make()
	return steps.operation
end

return M
