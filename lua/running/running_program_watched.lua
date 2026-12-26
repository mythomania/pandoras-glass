-- From lua/running/running_program.lua. Made by tools/watched/write.lua: don't change it here.
local running_program = require("running.running_program")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Pausing_originals = weak_map() --: is(Pausing_originals, Map(running_program.Pausing, running_program.Pausing))
local RunningProgram_originals = weak_map() --: is(RunningProgram_originals, Map(running_program.RunningProgram, running_program.RunningProgram))
local RunningPrograms_originals = weak_map() --: is(RunningPrograms_originals, Map(running_program.RunningPrograms, running_program.RunningPrograms))

function kinds.State(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, running_program.State)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, running_program.State)
		return value
	end, unwrap = function(value)
		--: is(value, running_program.State)
		return value
	end }
end
--: is_function(kinds.State, { Watcher }, { watching.Kind(running_program.State) })

function kinds.Use(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, running_program.Use)
		return "Use { processor_seconds = " .. watching.optional(watching.number).describe(value.processor_seconds) .. ", memory_bytes = " .. watching.number.describe(value.memory_bytes) .. ", read_bytes = " .. watching.optional(watching.number).describe(value.read_bytes) .. ", written_bytes = " .. watching.optional(watching.number).describe(value.written_bytes) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Use, { Watcher }, { watching.Kind(running_program.Use) })

function kinds.Pausing(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Pausing"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, running_program.Pausing)
		return Pausing_originals[value] or value
	end, wrap = function(value)
		--: is(value, running_program.Pausing)
		local function on() return describe() end
		local wrapped = {
			pause = watching.called(watcher, on, "pause", value.pause, watching.nothing),
			go_on = watching.called(watcher, on, "go_on", value.go_on, watching.nothing),
		} --: is(wrapped, running_program.Pausing)
		Pausing_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Pausing, { Watcher }, { watching.Kind(running_program.Pausing) })

function kinds.RunningProgram(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, running_program.RunningProgram)
		return "RunningProgram { name = " .. watching.text(watcher, "RunningProgram.name").describe(value.name) .. ", command = " .. watching.optional(watching.text(watcher, "RunningProgram.command")).describe(value.command) .. ", started_at_unix_seconds = " .. watching.optional(watching.number).describe(value.started_at_unix_seconds) .. ", pausing = " .. watching.optional(kinds.Pausing(watcher)).describe(value.pausing) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, running_program.RunningProgram)
		return RunningProgram_originals[value] or value
	end, wrap = function(value)
		--: is(value, running_program.RunningProgram)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			command = value.command,
			started_at_unix_seconds = value.started_at_unix_seconds,
			find_state = watching.called(watcher, on, "find_state", value.find_state, kinds.State(watcher)),
			measure = watching.called(watcher, on, "measure", value.measure, kinds.Use(watcher)),
			pausing = watching.optional(kinds.Pausing(watcher)).wrap(value.pausing),
			ask_to_end = watching.called(watcher, on, "ask_to_end", value.ask_to_end, watching.nothing),
			end_now = watching.called(watcher, on, "end_now", value.end_now, watching.nothing),
			is_same_as = watching.same(value.is_same_as, kinds.RunningProgram(watcher)),
		} --: is(wrapped, running_program.RunningProgram)
		RunningProgram_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.RunningProgram, { Watcher }, { watching.Kind(running_program.RunningProgram) })

function kinds.RunningPrograms(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "RunningPrograms"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, running_program.RunningPrograms)
		return RunningPrograms_originals[value] or value
	end, wrap = function(value)
		--: is(value, running_program.RunningPrograms)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.RunningProgram(watcher))),
		} --: is(wrapped, running_program.RunningPrograms)
		RunningPrograms_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.RunningPrograms, { Watcher }, { watching.Kind(running_program.RunningPrograms) })

function M.RunningPrograms(value, watcher)
	--: is(value, running_program.RunningPrograms)
	--: is(watcher, Watcher)
	return kinds.RunningPrograms(watcher).wrap(value)
end
--: is_function(M.RunningPrograms, { running_program.RunningPrograms, Watcher }, { running_program.RunningPrograms })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
