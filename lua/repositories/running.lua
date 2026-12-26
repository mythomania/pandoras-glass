-- What the repositories have in common: running one program in one place, one thing after the other.
--
--   running.new({ tools, program, place, environment, is_busy }) -> a Runner. environment: what the program gets besides what all get. is_busy(said): whether what
--     it said means that somebody else is using the repository now
--   running.run(runner, steps, call, fail, next): next(output) if it returned 0, or else fail(Trouble)
--   running.look(...): the same, for a command that changes nothing: if it was ended from outside, that isn't unclear
--   running.ask(runner, steps, call, how, fail, next): the same as both, next(output, said): said: what it told people. how:
--     { is_change, input, environment, network }: input: what the program reads. environment: besides that of the runner. network: whether it needs that
--   running.queued(runner, start, told) -> a Running: start(steps, told) once all before it have told what became of them
--   running.clash(folder, tracked, wanted, steps, fail, next): next(path) with one of the paths `wanted` that would take the place of something that
--     isn't one of the paths `tracked`, or next(nil)
local commands = require("commands.running")
local folders = require("folders.folder")
local places = require("commands.places")
local results = require("results")
local words = require("commands.words")

local M = {}

--: Runner = { tools = results.Tools, program = commands.Program, place = places.Place, environment = List(String), is_busy = Function({ String }, { Boolean }), waiting = List(Function({}, {})), is_running = Boolean }
--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, environment = List(String), is_busy = Function({ String }, { Boolean }) }

function M.new(options)
	--: is(options, Options)
	return { tools = options.tools, program = options.program, place = options.place, environment = options.environment, is_busy = options.is_busy, waiting = {}, is_running = false }
end
--: is_function(M.new, { Options }, { Runner })

--: How = { is_change = Boolean, input = Optional(String), environment = Optional(List(String)), network = Optional(Boolean) }
function M.ask(runner, steps, call, how, fail, next_)
	--: is(runner, Runner)
	--: is(steps, results.Steps)
	--: is(call, words.Call)
	--: is(how, How)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ String, String }, {}))
	local output, said, input, environment = {}, {}, how.input, {}
	--: is(output, List(String)); is(said, List(String)); is(environment, List(String))
	for _, one in ipairs(runner.environment) do environment[#environment + 1] = one end
	for _, one in ipairs(how.environment or {}) do environment[#environment + 1] = one end
	local own, why, refusal = runner.program:run(call, { directory = runner.place, environment = environment, input = input ~= nil, network = how.network, notes_files = nil }, {
		output = function(bytes) output[#output + 1] = bytes end, said = function(bytes) said[#said + 1] = bytes end, ended = function(ending)
			if ending.code == 0 then return next_(table.concat(output), table.concat(said)) end
			local words_said = table.concat(said):gsub("%s+$", "")
			local code = ending.code
			if code then
				if runner.is_busy(words_said) then return fail({ is = "not now", why = words_said, again_in_ms = nil }) end
				return fail(results.failed(words_said ~= "" and words_said or ("%s ended with %d"):format(runner.program.name, code)))
			end
			if how.is_change then return fail({ is = "unclear", why = runner.program.name .. " was ended while it changed something" }) end
			if ending.stopped then return fail({ is = "stopped" }) end
			fail({ is = "not now", why = runner.program.name .. " was ended", again_in_ms = nil })
		end })
	if own then
		local running = own
		if input then
			running:write(input)
			running:finish_input()
		end
		return steps.now({ stop = function() running:stop() end })
	end
	local reason = why or "it can't be started"
	runner.tools.wake(function()
		if refusal == "not_now" then fail({ is = "not now", why = reason, again_in_ms = nil }) else fail(results.failed(reason)) end
	end, runner.tools.now_ms())
end
--: is_function(M.ask, { Runner, results.Steps, words.Call, How, Function({ results.Trouble }, {}), Function({ String, String }, {}) }, {})

function M.run(runner, steps, call, fail, next_) M.ask(runner, steps, call, { is_change = true }, fail, function(output) next_(output) end) end
--: is_function(M.run, { Runner, results.Steps, words.Call, Function({ results.Trouble }, {}), Function({ String }, {}) }, {})
function M.look(runner, steps, call, fail, next_) M.ask(runner, steps, call, { is_change = false }, fail, function(output) next_(output) end) end
--: is_function(M.look, { Runner, results.Steps, words.Call, Function({ results.Trouble }, {}), Function({ String }, {}) }, {})

function M.queued(runner, start, told)
	--: is(runner, Runner)
	local steps, has_begun, is_over = results.steps(), false, false
	local function go_on()
		local following = table.remove(runner.waiting, 1)
		runner.is_running = following ~= nil
		if following then following() end
	end
	local function begin()
		has_begun = true
		if is_over then return go_on() end
		start(steps, function(result)
			-- Before the next: whoever hears it can ask for something else first.
			told(result)
			go_on()
		end)
	end
	runner.waiting[#runner.waiting + 1] = begin
	if not runner.is_running then
		runner.is_running = true
		runner.tools.wake(go_on, runner.tools.now_ms())
	end
	return { stop = function()
		if has_begun then return steps.running.stop() end
		if is_over then return end
		is_over = true
		runner.tools.wake(function() told({ is = "stopped" }) end, runner.tools.now_ms())
	end }
end
--: is_function(M.queued, { Runner, Function({ results.Steps, results.Told(T) }, {}), results.Told(T) }, { results.Running })

function M.clash(folder, tracked, wanted, steps, fail, next_)
	--: is(folder, folders.Folder)
	--: is(tracked, Set(String))
	--: is(wanted, List(String))
	--: is(steps, results.Steps)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Optional(String) }, {}))
	-- Only the folders on the way to a path that isn't tracked yet are looked into, and what is where a file is to be.
	local places_to_be, on_the_way, is_any = {}, {}, false
	--: is(places_to_be, Set(String)); is(on_the_way, Set(String))
	for _, path in ipairs(wanted) do
		if not tracked[path] then
			places_to_be[path], is_any = true, true
			local up = path:match("^(.*)/")
			while up do
				on_the_way[up] = true
				up = up:match("^(.*)/")
			end
		end
	end
	local function look(at, prefix, is_inside, done)
		--: is(at, folders.Folder)
		--: is(prefix, String)
		--: is(is_inside, Boolean)
		--: is(done, Function({ Optional(String) }, {}))
		steps.now(results.list_all(at.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return fail(listed) end
			local left = listed.value
			local function go()
				local entry = table.remove(left)
				if not entry then return done(nil) end
				local path = prefix .. entry.name
				local matters = is_inside or places_to_be[path] or on_the_way[path]
				if not matters then return go() end
				if entry.is == "folder" then
					return look(entry, path .. "/", is_inside or places_to_be[path] == true, function(found)
						if found then done(found) else go() end
					end)
				end
				if tracked[path] then return go() end
				return done(path)
			end
			--: is_function(go, {}, {})
			go()
		end))
	end
	--: is_function(look, { folders.Folder, String, Boolean, Function({ Optional(String) }, {}) }, {})
	if not is_any then return next_(nil) end
	look(folder, "", false, next_)
end

return M
