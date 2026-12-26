-- From lua/power/computer.lua. Made by tools/watched/write.lua: don't change it here.
local computer = require("power.computer")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Hold_originals = weak_map() --: is(Hold_originals, Map(computer.Hold, computer.Hold))
local Computer_originals = weak_map() --: is(Computer_originals, Map(computer.Computer, computer.Computer))

function kinds.Hold(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Hold"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, computer.Hold)
		return Hold_originals[value] or value
	end, wrap = function(value)
		--: is(value, computer.Hold)
		local function on() return describe() end
		local wrapped = {
			let_go = watching.called(watcher, on, "let_go", value.let_go, watching.nothing),
		} --: is(wrapped, computer.Hold)
		Hold_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Hold, { Watcher }, { watching.Kind(computer.Hold) })

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, computer.Happening)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, computer.Happening)
		return value
	end, unwrap = function(value)
		--: is(value, computer.Happening)
		return value
	end }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(computer.Happening) })

function kinds.Computer(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Computer"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, computer.Computer)
		return Computer_originals[value] or value
	end, wrap = function(value)
		--: is(value, computer.Computer)
		local function on() return describe() end
		local wrapped = {
			turn_off = watching.called(watcher, on, "turn_off", value.turn_off, watching.nothing),
			restart = watching.called(watcher, on, "restart", value.restart, watching.nothing),
			sleep = value.sleep and watching.called(watcher, on, "sleep", value.sleep, watching.nothing) or nil,
			hibernate = value.hibernate and watching.called(watcher, on, "hibernate", value.hibernate, watching.nothing) or nil,
			keep_awake = value.keep_awake and watching.called_with(watcher, on, "keep_awake", value.keep_awake, watching.text(watcher, "Computer.keep_awake"), kinds.Hold(watcher)) or nil,
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, kinds.Happening(watcher)) or nil,
		} --: is(wrapped, computer.Computer)
		Computer_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Computer, { Watcher }, { watching.Kind(computer.Computer) })

function M.Computer(value, watcher)
	--: is(value, computer.Computer)
	--: is(watcher, Watcher)
	return kinds.Computer(watcher).wrap(value)
end
--: is_function(M.Computer, { computer.Computer, Watcher }, { computer.Computer })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
