-- From lua/power/computer.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local computer = require("power.computer")
local results = require("results")
local watching = require("watching")

--: Hold_let_go = { does = "computer.Hold.let_go", on = computer.Hold, result = Optional(results.Result(results.Nothing)) }
--: Computer_turn_off = { does = "computer.Computer.turn_off", on = computer.Computer, result = Optional(results.Result(results.Nothing)) }
--: Computer_restart = { does = "computer.Computer.restart", on = computer.Computer, result = Optional(results.Result(results.Nothing)) }
--: Computer_sleep = { does = "computer.Computer.sleep", on = computer.Computer, result = Optional(results.Result(results.Nothing)) }
--: Computer_hibernate = { does = "computer.Computer.hibernate", on = computer.Computer, result = Optional(results.Result(results.Nothing)) }
--: Computer_keep_awake = { does = "computer.Computer.keep_awake", on = computer.Computer, given = String, result = Optional(results.Result(computer.Hold)) }
--: Computer_follow = { does = "computer.Computer.follow", on = computer.Computer, heard = Optional(watching.Heard(computer.Happening)) }
--: Call = OneOf(Hold_let_go, Computer_turn_off, Computer_restart, Computer_sleep, Computer_hibernate, Computer_keep_awake, Computer_follow)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Hold = Optional(Function({ computer.Hold }, {})), Computer = Optional(Function({ computer.Computer }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Hold_originals = weak_map() --: is(Hold_originals, Map(computer.Hold, computer.Hold))
local Computer_originals = weak_map() --: is(Computer_originals, Map(computer.Computer, computer.Computer))

function kinds.Hold(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, computer.Hold)
		return Hold_originals[value] or value
	end
	--: is_function(unwrap, { computer.Hold }, { computer.Hold })
	local function wrap(value)
		--: is(value, computer.Hold)
		local own_let_go = value.let_go
		local kept = {} --: is(kept, List(computer.Hold))
		local function on() return kept[1] or value end
		local wrapped = {
			let_go = watching.called(own_let_go, watching.nothing, watcher.began, function(result)
				local call = { does = "computer.Hold.let_go", on = on(), result = result } --: is(call, Hold_let_go)
				return call
			end),
		} --: is(wrapped, computer.Hold)
		kept[1] = wrapped
		Hold_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { computer.Hold }, { computer.Hold })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Hold, { Watcher }, { watching.Kind(computer.Hold, computer.Hold) })
function texts.Hold(_)
	--: is(_, computer.Hold)
	return "Hold"
end
function walks.Hold(value, visitor)
	--: is(value, computer.Hold)
	--: is(visitor, Visitor)
	local take = visitor.Hold
	if take then take(value) end
end

function kinds.Happening(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(computer.Happening, computer.Happening) })
function texts.Happening(value)
	--: is(value, computer.Happening)
	return watching.quoted(value)
end

function kinds.Computer(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, computer.Computer)
		return Computer_originals[value] or value
	end
	--: is_function(unwrap, { computer.Computer }, { computer.Computer })
	local function wrap(value)
		--: is(value, computer.Computer)
		local own_turn_off = value.turn_off
		local own_restart = value.restart
		local own_sleep = value.sleep
		local own_hibernate = value.hibernate
		local own_keep_awake = value.keep_awake
		local own_follow = value.follow
		local kept = {} --: is(kept, List(computer.Computer))
		local function on() return kept[1] or value end
		local wrapped = {
			turn_off = watching.called(own_turn_off, watching.nothing, watcher.began, function(result)
				local call = { does = "computer.Computer.turn_off", on = on(), result = result } --: is(call, Computer_turn_off)
				return call
			end),
			restart = watching.called(own_restart, watching.nothing, watcher.began, function(result)
				local call = { does = "computer.Computer.restart", on = on(), result = result } --: is(call, Computer_restart)
				return call
			end),
			sleep = own_sleep and watching.called(own_sleep, watching.nothing, watcher.began, function(result)
				local call = { does = "computer.Computer.sleep", on = on(), result = result } --: is(call, Computer_sleep)
				return call
			end) or nil,
			hibernate = own_hibernate and watching.called(own_hibernate, watching.nothing, watcher.began, function(result)
				local call = { does = "computer.Computer.hibernate", on = on(), result = result } --: is(call, Computer_hibernate)
				return call
			end) or nil,
			keep_awake = own_keep_awake and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_keep_awake(watching.text.unwrap(given), own_told) end, kinds.Hold(watcher), watcher.began, function(result)
				local call = { does = "computer.Computer.keep_awake", on = on(), given = given_noted, result = result } --: is(call, Computer_keep_awake)
				return call
			end)(told)
		end or nil,
			follow = own_follow and watching.followed(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "computer.Computer.follow", on = on(), heard = heard } --: is(call, Computer_follow)
				return call
			end) or nil,
		} --: is(wrapped, computer.Computer)
		kept[1] = wrapped
		Computer_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { computer.Computer }, { computer.Computer })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Computer, { Watcher }, { watching.Kind(computer.Computer, computer.Computer) })
function texts.Computer(_)
	--: is(_, computer.Computer)
	return "Computer"
end
function walks.Computer(value, visitor)
	--: is(value, computer.Computer)
	--: is(visitor, Visitor)
	local take = visitor.Computer
	if take then take(value) end
end

function M.Hold(value, watcher)
	--: is(value, computer.Hold)
	--: is(watcher, Watcher)
	return kinds.Hold(watcher).wrap(value)
end
--: is_function(M.Hold, { computer.Hold, Watcher }, { computer.Hold })

function M.Computer(value, watcher)
	--: is(value, computer.Computer)
	--: is(watcher, Watcher)
	return kinds.Computer(watcher).wrap(value)
end
--: is_function(M.Computer, { computer.Computer, Watcher }, { computer.Computer })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "computer.Hold.let_go" then
		walks.Hold(call.on, visitor)
	elseif call.does == "computer.Computer.turn_off" then
		walks.Computer(call.on, visitor)
	elseif call.does == "computer.Computer.restart" then
		walks.Computer(call.on, visitor)
	elseif call.does == "computer.Computer.sleep" then
		walks.Computer(call.on, visitor)
	elseif call.does == "computer.Computer.hibernate" then
		walks.Computer(call.on, visitor)
	elseif call.does == "computer.Computer.keep_awake" then
		walks.Computer(call.on, visitor)
		watching.walk_result(walks.Hold)(call.result, visitor)
	else
		walks.Computer(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "computer.Hold.let_go" then
		return texts.Hold(call.on) .. ": let_go()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "computer.Computer.turn_off" then
		return texts.Computer(call.on) .. ": turn_off()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "computer.Computer.restart" then
		return texts.Computer(call.on) .. ": restart()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "computer.Computer.sleep" then
		return texts.Computer(call.on) .. ": sleep()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "computer.Computer.hibernate" then
		return texts.Computer(call.on) .. ": hibernate()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "computer.Computer.keep_awake" then
		return texts.Computer(call.on) .. ": keep_awake(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Hold)(call.result)
	else
		return texts.Computer(call.on) .. ": follow()" .. watching.heard_text(texts.Happening)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
