-- From lua/networks/network.lua. Made by tools/watched/write.lua: don't change it here.
local network = require("networks.network")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local NeedsPassword_originals = weak_map() --: is(NeedsPassword_originals, Map(network.NeedsPassword, network.NeedsPassword))
local Network_originals = weak_map() --: is(Network_originals, Map(network.Network, network.Network))
local Radio_originals = weak_map() --: is(Radio_originals, Map(network.Radio, network.Radio))
local Networks_originals = weak_map() --: is(Networks_originals, Map(network.Networks, network.Networks))

function kinds.NetworkKind(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, network.NetworkKind)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, network.NetworkKind)
		return value
	end, unwrap = function(value)
		--: is(value, network.NetworkKind)
		return value
	end }
end
--: is_function(kinds.NetworkKind, { Watcher }, { watching.Kind(network.NetworkKind) })

function kinds.Protection(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, network.Protection)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, network.Protection)
		return value
	end, unwrap = function(value)
		--: is(value, network.Protection)
		return value
	end }
end
--: is_function(kinds.Protection, { Watcher }, { watching.Kind(network.Protection) })

function kinds.InIt(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "InIt"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.InIt, { Watcher }, { watching.Kind(network.InIt) })

function kinds.NeedsPassword(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, network.NeedsPassword)
		return "NeedsPassword { is_first = " .. watching.boolean.describe(value.is_first) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, network.NeedsPassword)
		return NeedsPassword_originals[value] or value
	end, wrap = function(value)
		--: is(value, network.NeedsPassword)
		local function on() return describe(value) end
		local wrapped = {
			is = "needs password",
			is_first = value.is_first,
			go_on = watching.called_with(watcher, on, "go_on", value.go_on, watching.login(watcher), kinds.Joined(watcher)),
		} --: is(wrapped, network.NeedsPassword)
		NeedsPassword_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.NeedsPassword, { Watcher }, { watching.Kind(network.NeedsPassword) })

function kinds.Joined(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, network.Joined)
		if value.is == "joined" then return kinds.InIt(watcher).describe(value)
		else return kinds.NeedsPassword(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, network.Joined)
		if value.is == "joined" then return kinds.InIt(watcher).wrap(value)
		else return kinds.NeedsPassword(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, network.Joined)
		if value.is == "joined" then return kinds.InIt(watcher).unwrap(value)
		else return kinds.NeedsPassword(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Joined, { Watcher }, { watching.Kind(network.Joined) })

function kinds.Network(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, network.Network)
		return "Network { name = " .. watching.text(watcher, "Network.name").describe(value.name) .. ", of_kind = " .. kinds.NetworkKind(watcher).describe(value.of_kind) .. ", is_joined = " .. watching.boolean.describe(value.is_joined) .. ", is_known = " .. watching.boolean.describe(value.is_known) .. ", is_in_reach = " .. watching.boolean.describe(value.is_in_reach) .. ", strength = " .. watching.optional(watching.number).describe(value.strength) .. ", protection = " .. kinds.Protection(watcher).describe(value.protection) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, network.Network)
		return Network_originals[value] or value
	end, wrap = function(value)
		--: is(value, network.Network)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			of_kind = value.of_kind,
			is_joined = value.is_joined,
			is_known = value.is_known,
			is_in_reach = value.is_in_reach,
			strength = value.strength,
			protection = value.protection,
			join = watching.called(watcher, on, "join", value.join, kinds.Joined(watcher)),
			leave = value.leave and watching.called(watcher, on, "leave", value.leave, watching.nothing) or nil,
			forget = value.forget and watching.called(watcher, on, "forget", value.forget, watching.nothing) or nil,
		} --: is(wrapped, network.Network)
		Network_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Network, { Watcher }, { watching.Kind(network.Network) })

function kinds.Radio(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Radio"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, network.Radio)
		return Radio_originals[value] or value
	end, wrap = function(value)
		--: is(value, network.Radio)
		local function on() return describe() end
		local wrapped = {
			find_whether_on = watching.called(watcher, on, "find_whether_on", value.find_whether_on, watching.boolean),
			change = watching.called_with(watcher, on, "change", value.change, watching.boolean, watching.nothing),
		} --: is(wrapped, network.Radio)
		Radio_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Radio, { Watcher }, { watching.Kind(network.Radio) })

function kinds.Networks(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, network.Networks)
		return "Networks { radio = " .. watching.optional(kinds.Radio(watcher)).describe(value.radio) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, network.Networks)
		return Networks_originals[value] or value
	end, wrap = function(value)
		--: is(value, network.Networks)
		local function on() return describe(value) end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.Network(watcher))),
			look_around = value.look_around and watching.called(watcher, on, "look_around", value.look_around, watching.nothing) or nil,
			radio = watching.optional(kinds.Radio(watcher)).wrap(value.radio),
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, watching.list(kinds.Network(watcher))) or nil,
		} --: is(wrapped, network.Networks)
		Networks_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Networks, { Watcher }, { watching.Kind(network.Networks) })

function M.Networks(value, watcher)
	--: is(value, network.Networks)
	--: is(watcher, Watcher)
	return kinds.Networks(watcher).wrap(value)
end
--: is_function(M.Networks, { network.Networks, Watcher }, { network.Networks })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
