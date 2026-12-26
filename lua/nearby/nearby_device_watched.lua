-- From lua/nearby/nearby_device.lua. Made by tools/watched/write.lua: don't change it here.
local nearby_device = require("nearby.nearby_device")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Compare_originals = weak_map() --: is(Compare_originals, Map(nearby_device.Compare, nearby_device.Compare))
local TypeThere_originals = weak_map() --: is(TypeThere_originals, Map(nearby_device.TypeThere, nearby_device.TypeThere))
local TypeHere_originals = weak_map() --: is(TypeHere_originals, Map(nearby_device.TypeHere, nearby_device.TypeHere))
local NearbyDevice_originals = weak_map() --: is(NearbyDevice_originals, Map(nearby_device.NearbyDevice, nearby_device.NearbyDevice))
local Radio_originals = weak_map() --: is(Radio_originals, Map(nearby_device.Radio, nearby_device.Radio))
local NearbyDevices_originals = weak_map() --: is(NearbyDevices_originals, Map(nearby_device.NearbyDevices, nearby_device.NearbyDevices))

function kinds.Paired(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Paired"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Paired, { Watcher }, { watching.Kind(nearby_device.Paired) })

function kinds.Compare(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, nearby_device.Compare)
		return "Compare { code = " .. watching.text(watcher, "Compare.code").describe(value.code) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, nearby_device.Compare)
		return Compare_originals[value] or value
	end, wrap = function(value)
		--: is(value, nearby_device.Compare)
		local function on() return describe(value) end
		local wrapped = {
			is = "compare",
			code = value.code,
			go_on = watching.called_with(watcher, on, "go_on", value.go_on, watching.boolean, kinds.Pairing(watcher)),
		} --: is(wrapped, nearby_device.Compare)
		Compare_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Compare, { Watcher }, { watching.Kind(nearby_device.Compare) })

function kinds.TypeThere(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, nearby_device.TypeThere)
		return "TypeThere { code = " .. watching.text(watcher, "TypeThere.code").describe(value.code) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, nearby_device.TypeThere)
		return TypeThere_originals[value] or value
	end, wrap = function(value)
		--: is(value, nearby_device.TypeThere)
		local function on() return describe(value) end
		local wrapped = {
			is = "type there",
			code = value.code,
			go_on = watching.called(watcher, on, "go_on", value.go_on, kinds.Pairing(watcher)),
		} --: is(wrapped, nearby_device.TypeThere)
		TypeThere_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.TypeThere, { Watcher }, { watching.Kind(nearby_device.TypeThere) })

function kinds.TypeHere(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "TypeHere"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, nearby_device.TypeHere)
		return TypeHere_originals[value] or value
	end, wrap = function(value)
		--: is(value, nearby_device.TypeHere)
		local function on() return describe() end
		local wrapped = {
			is = "type here",
			go_on = watching.called_with(watcher, on, "go_on", value.go_on, watching.text(watcher, "TypeHere.go_on"), kinds.Pairing(watcher)),
		} --: is(wrapped, nearby_device.TypeHere)
		TypeHere_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.TypeHere, { Watcher }, { watching.Kind(nearby_device.TypeHere) })

function kinds.Pairing(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, nearby_device.Pairing)
		if value.is == "paired" then return kinds.Paired(watcher).describe(value)
		elseif value.is == "compare" then return kinds.Compare(watcher).describe(value)
		elseif value.is == "type there" then return kinds.TypeThere(watcher).describe(value)
		else return kinds.TypeHere(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, nearby_device.Pairing)
		if value.is == "paired" then return kinds.Paired(watcher).wrap(value)
		elseif value.is == "compare" then return kinds.Compare(watcher).wrap(value)
		elseif value.is == "type there" then return kinds.TypeThere(watcher).wrap(value)
		else return kinds.TypeHere(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, nearby_device.Pairing)
		if value.is == "paired" then return kinds.Paired(watcher).unwrap(value)
		elseif value.is == "compare" then return kinds.Compare(watcher).unwrap(value)
		elseif value.is == "type there" then return kinds.TypeThere(watcher).unwrap(value)
		else return kinds.TypeHere(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Pairing, { Watcher }, { watching.Kind(nearby_device.Pairing) })

function kinds.NearbyDevice(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, nearby_device.NearbyDevice)
		return "NearbyDevice { name = " .. watching.text(watcher, "NearbyDevice.name").describe(value.name) .. ", what = " .. watching.optional(watching.text(watcher, "NearbyDevice.what")).describe(value.what) .. ", belongs_here = " .. watching.boolean.describe(value.belongs_here) .. ", is_connected = " .. watching.boolean.describe(value.is_connected) .. ", charge = " .. watching.optional(watching.number).describe(value.charge) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, nearby_device.NearbyDevice)
		return NearbyDevice_originals[value] or value
	end, wrap = function(value)
		--: is(value, nearby_device.NearbyDevice)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			what = value.what,
			belongs_here = value.belongs_here,
			is_connected = value.is_connected,
			charge = value.charge,
			pair = value.pair and watching.called(watcher, on, "pair", value.pair, kinds.Pairing(watcher)) or nil,
			connect = value.connect and watching.called(watcher, on, "connect", value.connect, watching.nothing) or nil,
			disconnect = value.disconnect and watching.called(watcher, on, "disconnect", value.disconnect, watching.nothing) or nil,
			forget = value.forget and watching.called(watcher, on, "forget", value.forget, watching.nothing) or nil,
		} --: is(wrapped, nearby_device.NearbyDevice)
		NearbyDevice_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.NearbyDevice, { Watcher }, { watching.Kind(nearby_device.NearbyDevice) })

function kinds.Radio(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Radio"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, nearby_device.Radio)
		return Radio_originals[value] or value
	end, wrap = function(value)
		--: is(value, nearby_device.Radio)
		local function on() return describe() end
		local wrapped = {
			find_whether_on = watching.called(watcher, on, "find_whether_on", value.find_whether_on, watching.boolean),
			change = watching.called_with(watcher, on, "change", value.change, watching.boolean, watching.nothing),
		} --: is(wrapped, nearby_device.Radio)
		Radio_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Radio, { Watcher }, { watching.Kind(nearby_device.Radio) })

function kinds.NearbyDevices(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, nearby_device.NearbyDevices)
		return "NearbyDevices { radio = " .. watching.optional(kinds.Radio(watcher)).describe(value.radio) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, nearby_device.NearbyDevices)
		return NearbyDevices_originals[value] or value
	end, wrap = function(value)
		--: is(value, nearby_device.NearbyDevices)
		local function on() return describe(value) end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.NearbyDevice(watcher))),
			look_around = watching.following(watcher, on, "look_around", value.look_around, kinds.NearbyDevice(watcher)),
			radio = watching.optional(kinds.Radio(watcher)).wrap(value.radio),
		} --: is(wrapped, nearby_device.NearbyDevices)
		NearbyDevices_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.NearbyDevices, { Watcher }, { watching.Kind(nearby_device.NearbyDevices) })

function M.NearbyDevices(value, watcher)
	--: is(value, nearby_device.NearbyDevices)
	--: is(watcher, Watcher)
	return kinds.NearbyDevices(watcher).wrap(value)
end
--: is_function(M.NearbyDevices, { nearby_device.NearbyDevices, Watcher }, { nearby_device.NearbyDevices })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
