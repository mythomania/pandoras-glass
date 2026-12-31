-- From lua/processes/running_program.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local running_program = require("processes.running_program")
local results = require("results")
local call_observer = require("call_observer")

--: Pausing_pause = { does = "running_program.Pausing.pause", on = running_program.Pausing, result = Optional(results.Result(results.NoValue)) }
--: Pausing_go_on = { does = "running_program.Pausing.go_on", on = running_program.Pausing, result = Optional(results.Result(results.NoValue)) }
--: RunningProgram_find_state = { does = "running_program.RunningProgram.find_state", on = running_program.RunningProgram, result = Optional(results.Result(running_program.State)) }
--: RunningProgram_measure = { does = "running_program.RunningProgram.measure", on = running_program.RunningProgram, result = Optional(results.Result(running_program.Use)) }
--: RunningProgram_ask_to_end = { does = "running_program.RunningProgram.ask_to_end", on = running_program.RunningProgram, result = Optional(results.Result(results.NoValue)) }
--: RunningProgram_end_now = { does = "running_program.RunningProgram.end_now", on = running_program.RunningProgram, result = Optional(results.Result(results.NoValue)) }
--: RunningPrograms_list = { does = "running_program.RunningPrograms.list", on = running_program.RunningPrograms, result = Optional(results.Result(List(running_program.RunningProgram))) }
--: Call = OneOf(Pausing_pause, Pausing_go_on, RunningProgram_find_state, RunningProgram_measure, RunningProgram_ask_to_end, RunningProgram_end_now, RunningPrograms_list)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Pausing = Optional(Function({ running_program.Pausing }, {})), RunningProgram = Optional(Function({ running_program.RunningProgram }, {})), RunningPrograms = Optional(Function({ running_program.RunningPrograms }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Pausing_originals = weak_map() --: is(Pausing_originals, Map(running_program.Pausing, running_program.Pausing))
local RunningProgram_originals = weak_map() --: is(RunningProgram_originals, Map(running_program.RunningProgram, running_program.RunningProgram))
local RunningPrograms_originals = weak_map() --: is(RunningPrograms_originals, Map(running_program.RunningPrograms, running_program.RunningPrograms))

function kinds.State(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(running_program.State, running_program.State))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.State(value)
	--: is(value, running_program.State)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Use(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(running_program.Use, running_program.Use))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Use(value)
	--: is(value, running_program.Use)
	--: returns(String)
	return call_observer.format_record("Use", call_observer.format_field("processor_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.processor_seconds)) .. call_observer.format_field("memory_bytes", call_observer.text_from_number(value.memory_bytes)) .. call_observer.format_field("read_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.read_bytes)) .. call_observer.format_field("written_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.written_bytes)))
end

function kinds.Pausing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(running_program.Pausing, running_program.Pausing))
	local function unwrap(value)
		--: is(value, running_program.Pausing)
		--: returns(running_program.Pausing)
		return Pausing_originals[value] or value
	end
	local function wrap(value)
		--: is(value, running_program.Pausing)
		--: returns(running_program.Pausing)
		local own_pause = value.pause
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(running_program.Pausing))
		local function on() return kept[1] or value end
		local wrapped = {
			pause = call_observer.wrap_async_function(own_pause, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "running_program.Pausing.pause", on = on(), result = result } --: is(call, Pausing_pause)
				return call
			end),
			go_on = call_observer.wrap_async_function(own_go_on, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "running_program.Pausing.go_on", on = on(), result = result } --: is(call, Pausing_go_on)
				return call
			end),
		} --: is(wrapped, running_program.Pausing)
		kept[1] = wrapped
		Pausing_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Pausing(_)
	--: is(_, running_program.Pausing)
	--: returns(String)
	return "Pausing"
end
function walks.Pausing(value, visitor)
	--: is(value, running_program.Pausing)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Pausing
	if take then take(value) end
end

function kinds.RunningProgram(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(running_program.RunningProgram, running_program.RunningProgram))
	local function unwrap(value)
		--: is(value, running_program.RunningProgram)
		--: returns(running_program.RunningProgram)
		return RunningProgram_originals[value] or value
	end
	local function wrap(value)
		--: is(value, running_program.RunningProgram)
		--: returns(running_program.RunningProgram)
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
			find_state = call_observer.wrap_async_function(own_find_state, kinds.State(watcher), watcher.began, function(result)
				local call = { does = "running_program.RunningProgram.find_state", on = on(), result = result } --: is(call, RunningProgram_find_state)
				return call
			end),
			measure = call_observer.wrap_async_function(own_measure, kinds.Use(watcher), watcher.began, function(result)
				local call = { does = "running_program.RunningProgram.measure", on = on(), result = result } --: is(call, RunningProgram_measure)
				return call
			end),
			pausing = call_observer.create_optional_wrapper(kinds.Pausing(watcher)).wrap(value.pausing),
			ask_to_end = call_observer.wrap_async_function(own_ask_to_end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "running_program.RunningProgram.ask_to_end", on = on(), result = result } --: is(call, RunningProgram_ask_to_end)
				return call
			end),
			end_now = call_observer.wrap_async_function(own_end_now, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "running_program.RunningProgram.end_now", on = on(), result = result } --: is(call, RunningProgram_end_now)
				return call
			end),
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.RunningProgram(watcher)),
		} --: is(wrapped, running_program.RunningProgram)
		kept[1] = wrapped
		RunningProgram_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.RunningProgram(value)
	--: is(value, running_program.RunningProgram)
	--: returns(String)
	return call_observer.format_record("RunningProgram", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("command", call_observer.create_optional_formatter(call_observer.quote_text)(value.command)) .. call_observer.format_field("started_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.started_at_unix_seconds)) .. call_observer.format_field("pausing", call_observer.create_optional_formatter(texts.Pausing)(value.pausing)))
end
function walks.RunningProgram(value, visitor)
	--: is(value, running_program.RunningProgram)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.RunningProgram
	if take then take(value) end
	call_observer.walk_optional(walks.Pausing)(value.pausing, visitor)
end

function kinds.RunningPrograms(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(running_program.RunningPrograms, running_program.RunningPrograms))
	local function unwrap(value)
		--: is(value, running_program.RunningPrograms)
		--: returns(running_program.RunningPrograms)
		return RunningPrograms_originals[value] or value
	end
	local function wrap(value)
		--: is(value, running_program.RunningPrograms)
		--: returns(running_program.RunningPrograms)
		local own_list = value.list
		local kept = {} --: is(kept, List(running_program.RunningPrograms))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.RunningProgram(watcher)), watcher.began, function(result)
				local call = { does = "running_program.RunningPrograms.list", on = on(), result = result } --: is(call, RunningPrograms_list)
				return call
			end),
		} --: is(wrapped, running_program.RunningPrograms)
		kept[1] = wrapped
		RunningPrograms_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.RunningPrograms(_)
	--: is(_, running_program.RunningPrograms)
	--: returns(String)
	return "RunningPrograms"
end
function walks.RunningPrograms(value, visitor)
	--: is(value, running_program.RunningPrograms)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.RunningPrograms
	if take then take(value) end
end

function M.Pausing(value, watcher)
	--: is(value, running_program.Pausing)
	--: is(watcher, Watcher)
	--: returns(running_program.Pausing)
	return kinds.Pausing(watcher).wrap(value)
end

function M.RunningProgram(value, watcher)
	--: is(value, running_program.RunningProgram)
	--: is(watcher, Watcher)
	--: returns(running_program.RunningProgram)
	return kinds.RunningProgram(watcher).wrap(value)
end

function M.RunningPrograms(value, watcher)
	--: is(value, running_program.RunningPrograms)
	--: is(watcher, Watcher)
	--: returns(running_program.RunningPrograms)
	return kinds.RunningPrograms(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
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
		call_observer.walk_result(call_observer.walk_list(walks.RunningProgram))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "running_program.Pausing.pause" then
		return texts.Pausing(call.on) .. ": pause()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "running_program.Pausing.go_on" then
		return texts.Pausing(call.on) .. ": go_on()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "running_program.RunningProgram.find_state" then
		return texts.RunningProgram(call.on) .. ": find_state()" .. call_observer.create_result_formatter(texts.State)(call.result)
	elseif call.does == "running_program.RunningProgram.measure" then
		return texts.RunningProgram(call.on) .. ": measure()" .. call_observer.create_result_formatter(texts.Use)(call.result)
	elseif call.does == "running_program.RunningProgram.ask_to_end" then
		return texts.RunningProgram(call.on) .. ": ask_to_end()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "running_program.RunningProgram.end_now" then
		return texts.RunningProgram(call.on) .. ": end_now()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	else
		return texts.RunningPrograms(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.RunningProgram))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
