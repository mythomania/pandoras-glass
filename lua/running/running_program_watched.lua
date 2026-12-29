-- From lua/running/running_program.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local running_program = require("running.running_program")
local results = require("results")
local watching = require("watching")

--: Pausing_pause = { does = "running_program.Pausing.pause", on = running_program.Pausing, result = Optional(results.Result(results.Nothing)) }
--: Pausing_go_on = { does = "running_program.Pausing.go_on", on = running_program.Pausing, result = Optional(results.Result(results.Nothing)) }
--: RunningProgram_find_state = { does = "running_program.RunningProgram.find_state", on = running_program.RunningProgram, result = Optional(results.Result(running_program.State)) }
--: RunningProgram_measure = { does = "running_program.RunningProgram.measure", on = running_program.RunningProgram, result = Optional(results.Result(running_program.Use)) }
--: RunningProgram_ask_to_end = { does = "running_program.RunningProgram.ask_to_end", on = running_program.RunningProgram, result = Optional(results.Result(results.Nothing)) }
--: RunningProgram_end_now = { does = "running_program.RunningProgram.end_now", on = running_program.RunningProgram, result = Optional(results.Result(results.Nothing)) }
--: RunningPrograms_list = { does = "running_program.RunningPrograms.list", on = running_program.RunningPrograms, result = Optional(results.Result(List(running_program.RunningProgram))) }
--: Call = OneOf(Pausing_pause, Pausing_go_on, RunningProgram_find_state, RunningProgram_measure, RunningProgram_ask_to_end, RunningProgram_end_now, RunningPrograms_list)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Pausing = Optional(Function({ running_program.Pausing }, {})), RunningProgram = Optional(Function({ running_program.RunningProgram }, {})), RunningPrograms = Optional(Function({ running_program.RunningPrograms }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Pausing_originals = weak_map() --: is(Pausing_originals, Map(running_program.Pausing, running_program.Pausing))
local RunningProgram_originals = weak_map() --: is(RunningProgram_originals, Map(running_program.RunningProgram, running_program.RunningProgram))
local RunningPrograms_originals = weak_map() --: is(RunningPrograms_originals, Map(running_program.RunningPrograms, running_program.RunningPrograms))

function kinds.State(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.State, { Watcher }, { watching.Kind(running_program.State, running_program.State) })
function texts.State(value)
	--: is(value, running_program.State)
	return watching.quoted(value)
end

function kinds.Use(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Use, { Watcher }, { watching.Kind(running_program.Use, running_program.Use) })
function texts.Use(value)
	--: is(value, running_program.Use)
	return watching.fields("Use", watching.field("processor_seconds", watching.optional_text(watching.number_text)(value.processor_seconds)) .. watching.field("memory_bytes", watching.number_text(value.memory_bytes)) .. watching.field("read_bytes", watching.optional_text(watching.number_text)(value.read_bytes)) .. watching.field("written_bytes", watching.optional_text(watching.number_text)(value.written_bytes)))
end

function kinds.Pausing(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, running_program.Pausing)
		return Pausing_originals[value] or value
	end
	--: is_function(unwrap, { running_program.Pausing }, { running_program.Pausing })
	local function wrap(value)
		--: is(value, running_program.Pausing)
		local own_pause = value.pause
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(running_program.Pausing))
		local function on() return kept[1] or value end
		local wrapped = {
			pause = watching.called(own_pause, watching.nothing, watcher.began, function(result)
				local call = { does = "running_program.Pausing.pause", on = on(), result = result } --: is(call, Pausing_pause)
				return call
			end),
			go_on = watching.called(own_go_on, watching.nothing, watcher.began, function(result)
				local call = { does = "running_program.Pausing.go_on", on = on(), result = result } --: is(call, Pausing_go_on)
				return call
			end),
		} --: is(wrapped, running_program.Pausing)
		kept[1] = wrapped
		Pausing_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { running_program.Pausing }, { running_program.Pausing })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Pausing, { Watcher }, { watching.Kind(running_program.Pausing, running_program.Pausing) })
function texts.Pausing(_)
	--: is(_, running_program.Pausing)
	return "Pausing"
end
function walks.Pausing(value, visitor)
	--: is(value, running_program.Pausing)
	--: is(visitor, Visitor)
	local take = visitor.Pausing
	if take then take(value) end
end

function kinds.RunningProgram(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, running_program.RunningProgram)
		return RunningProgram_originals[value] or value
	end
	--: is_function(unwrap, { running_program.RunningProgram }, { running_program.RunningProgram })
	local function wrap(value)
		--: is(value, running_program.RunningProgram)
		local own_find_state = value.find_state
		local own_measure = value.measure
		local own_ask_to_end = value.ask_to_end
		local own_end_now = value.end_now
		local kept = {} --: is(kept, List(running_program.RunningProgram))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			command = value.command,
			started_at_unix_seconds = value.started_at_unix_seconds,
			find_state = watching.called(own_find_state, kinds.State(watcher), watcher.began, function(result)
				local call = { does = "running_program.RunningProgram.find_state", on = on(), result = result } --: is(call, RunningProgram_find_state)
				return call
			end),
			measure = watching.called(own_measure, kinds.Use(watcher), watcher.began, function(result)
				local call = { does = "running_program.RunningProgram.measure", on = on(), result = result } --: is(call, RunningProgram_measure)
				return call
			end),
			pausing = watching.optional(kinds.Pausing(watcher)).wrap(value.pausing),
			ask_to_end = watching.called(own_ask_to_end, watching.nothing, watcher.began, function(result)
				local call = { does = "running_program.RunningProgram.ask_to_end", on = on(), result = result } --: is(call, RunningProgram_ask_to_end)
				return call
			end),
			end_now = watching.called(own_end_now, watching.nothing, watcher.began, function(result)
				local call = { does = "running_program.RunningProgram.end_now", on = on(), result = result } --: is(call, RunningProgram_end_now)
				return call
			end),
			is_same_as = watching.compared(value.is_same_as, kinds.RunningProgram(watcher)),
		} --: is(wrapped, running_program.RunningProgram)
		kept[1] = wrapped
		RunningProgram_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { running_program.RunningProgram }, { running_program.RunningProgram })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.RunningProgram, { Watcher }, { watching.Kind(running_program.RunningProgram, running_program.RunningProgram) })
function texts.RunningProgram(value)
	--: is(value, running_program.RunningProgram)
	return watching.fields("RunningProgram", watching.field("name", watching.quoted(value.name)) .. watching.field("command", watching.optional_text(watching.quoted)(value.command)) .. watching.field("started_at_unix_seconds", watching.optional_text(watching.number_text)(value.started_at_unix_seconds)) .. watching.field("pausing", watching.optional_text(texts.Pausing)(value.pausing)))
end
function walks.RunningProgram(value, visitor)
	--: is(value, running_program.RunningProgram)
	--: is(visitor, Visitor)
	local take = visitor.RunningProgram
	if take then take(value) end
	watching.walk_optional(walks.Pausing)(value.pausing, visitor)
end

function kinds.RunningPrograms(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, running_program.RunningPrograms)
		return RunningPrograms_originals[value] or value
	end
	--: is_function(unwrap, { running_program.RunningPrograms }, { running_program.RunningPrograms })
	local function wrap(value)
		--: is(value, running_program.RunningPrograms)
		local own_list = value.list
		local kept = {} --: is(kept, List(running_program.RunningPrograms))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.called(own_list, watching.list(kinds.RunningProgram(watcher)), watcher.began, function(result)
				local call = { does = "running_program.RunningPrograms.list", on = on(), result = result } --: is(call, RunningPrograms_list)
				return call
			end),
		} --: is(wrapped, running_program.RunningPrograms)
		kept[1] = wrapped
		RunningPrograms_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { running_program.RunningPrograms }, { running_program.RunningPrograms })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.RunningPrograms, { Watcher }, { watching.Kind(running_program.RunningPrograms, running_program.RunningPrograms) })
function texts.RunningPrograms(_)
	--: is(_, running_program.RunningPrograms)
	return "RunningPrograms"
end
function walks.RunningPrograms(value, visitor)
	--: is(value, running_program.RunningPrograms)
	--: is(visitor, Visitor)
	local take = visitor.RunningPrograms
	if take then take(value) end
end

function M.Pausing(value, watcher)
	--: is(value, running_program.Pausing)
	--: is(watcher, Watcher)
	return kinds.Pausing(watcher).wrap(value)
end
--: is_function(M.Pausing, { running_program.Pausing, Watcher }, { running_program.Pausing })

function M.RunningProgram(value, watcher)
	--: is(value, running_program.RunningProgram)
	--: is(watcher, Watcher)
	return kinds.RunningProgram(watcher).wrap(value)
end
--: is_function(M.RunningProgram, { running_program.RunningProgram, Watcher }, { running_program.RunningProgram })

function M.RunningPrograms(value, watcher)
	--: is(value, running_program.RunningPrograms)
	--: is(watcher, Watcher)
	return kinds.RunningPrograms(watcher).wrap(value)
end
--: is_function(M.RunningPrograms, { running_program.RunningPrograms, Watcher }, { running_program.RunningPrograms })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "running_program.Pausing.pause" then
		walks.Pausing(call.on, visitor)
	elseif call.does == "running_program.Pausing.go_on" then
		walks.Pausing(call.on, visitor)
	elseif call.does == "running_program.RunningProgram.find_state" then
		walks.RunningProgram(call.on, visitor)
	elseif call.does == "running_program.RunningProgram.measure" then
		walks.RunningProgram(call.on, visitor)
	elseif call.does == "running_program.RunningProgram.ask_to_end" then
		walks.RunningProgram(call.on, visitor)
	elseif call.does == "running_program.RunningProgram.end_now" then
		walks.RunningProgram(call.on, visitor)
	else
		walks.RunningPrograms(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.RunningProgram))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "running_program.Pausing.pause" then
		return texts.Pausing(call.on) .. ": pause()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "running_program.Pausing.go_on" then
		return texts.Pausing(call.on) .. ": go_on()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "running_program.RunningProgram.find_state" then
		return texts.RunningProgram(call.on) .. ": find_state()" .. watching.result_text(texts.State)(call.result)
	elseif call.does == "running_program.RunningProgram.measure" then
		return texts.RunningProgram(call.on) .. ": measure()" .. watching.result_text(texts.Use)(call.result)
	elseif call.does == "running_program.RunningProgram.ask_to_end" then
		return texts.RunningProgram(call.on) .. ": ask_to_end()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "running_program.RunningProgram.end_now" then
		return texts.RunningProgram(call.on) .. ": end_now()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.RunningPrograms(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.RunningProgram))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
