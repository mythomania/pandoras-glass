-- From lua/nearby/nearby_device.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local nearby_device = require("nearby.nearby_device")
local results = require("results")
local watching = require("watching")

--: Compare_go_on = { does = "nearby_device.Compare.go_on", on = nearby_device.Compare, given = Boolean, result = Optional(results.Result(nearby_device.Pairing)) }
--: TypeThere_go_on = { does = "nearby_device.TypeThere.go_on", on = nearby_device.TypeThere, result = Optional(results.Result(nearby_device.Pairing)) }
--: TypeHere_go_on = { does = "nearby_device.TypeHere.go_on", on = nearby_device.TypeHere, given = String, result = Optional(results.Result(nearby_device.Pairing)) }
--: NearbyDevice_pair = { does = "nearby_device.NearbyDevice.pair", on = nearby_device.NearbyDevice, result = Optional(results.Result(nearby_device.Pairing)) }
--: NearbyDevice_connect = { does = "nearby_device.NearbyDevice.connect", on = nearby_device.NearbyDevice, result = Optional(results.Result(results.Nothing)) }
--: NearbyDevice_disconnect = { does = "nearby_device.NearbyDevice.disconnect", on = nearby_device.NearbyDevice, result = Optional(results.Result(results.Nothing)) }
--: NearbyDevice_forget = { does = "nearby_device.NearbyDevice.forget", on = nearby_device.NearbyDevice, result = Optional(results.Result(results.Nothing)) }
--: Radio_find_whether_on = { does = "nearby_device.Radio.find_whether_on", on = nearby_device.Radio, result = Optional(results.Result(Boolean)) }
--: Radio_change = { does = "nearby_device.Radio.change", on = nearby_device.Radio, given = Boolean, result = Optional(results.Result(results.Nothing)) }
--: NearbyDevices_list = { does = "nearby_device.NearbyDevices.list", on = nearby_device.NearbyDevices, result = Optional(results.Result(List(nearby_device.NearbyDevice))) }
--: NearbyDevices_look_around = { does = "nearby_device.NearbyDevices.look_around", on = nearby_device.NearbyDevices, heard = Optional(watching.Heard(nearby_device.NearbyDevice)) }
--: Call = OneOf(Compare_go_on, TypeThere_go_on, TypeHere_go_on, NearbyDevice_pair, NearbyDevice_connect, NearbyDevice_disconnect, NearbyDevice_forget, Radio_find_whether_on, Radio_change, NearbyDevices_list, NearbyDevices_look_around)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Compare = Optional(Function({ nearby_device.Compare }, {})), TypeThere = Optional(Function({ nearby_device.TypeThere }, {})), TypeHere = Optional(Function({ nearby_device.TypeHere }, {})), NearbyDevice = Optional(Function({ nearby_device.NearbyDevice }, {})), Radio = Optional(Function({ nearby_device.Radio }, {})), NearbyDevices = Optional(Function({ nearby_device.NearbyDevices }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Compare_originals = weak_map() --: is(Compare_originals, Map(nearby_device.Compare, nearby_device.Compare))
local TypeThere_originals = weak_map() --: is(TypeThere_originals, Map(nearby_device.TypeThere, nearby_device.TypeThere))
local TypeHere_originals = weak_map() --: is(TypeHere_originals, Map(nearby_device.TypeHere, nearby_device.TypeHere))
local NearbyDevice_originals = weak_map() --: is(NearbyDevice_originals, Map(nearby_device.NearbyDevice, nearby_device.NearbyDevice))
local Radio_originals = weak_map() --: is(Radio_originals, Map(nearby_device.Radio, nearby_device.Radio))
local NearbyDevices_originals = weak_map() --: is(NearbyDevices_originals, Map(nearby_device.NearbyDevices, nearby_device.NearbyDevices))

function kinds.Paired(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Paired, { Watcher }, { watching.Kind(nearby_device.Paired, nearby_device.Paired) })
function texts.Paired(_)
	--: is(_, nearby_device.Paired)
	return "Paired"
end

function kinds.Compare(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, nearby_device.Compare)
		return Compare_originals[value] or value
	end
	--: is_function(unwrap, { nearby_device.Compare }, { nearby_device.Compare })
	local function wrap(value)
		--: is(value, nearby_device.Compare)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(nearby_device.Compare))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "compare",
			code = value.code,
			go_on = function(given, told)
			local given_noted = watching.boolean.note(given)
			return watching.called(function(own_told) return own_go_on(watching.boolean.unwrap(given), own_told) end, kinds.Pairing(watcher), watcher.began, function(result)
				local call = { does = "nearby_device.Compare.go_on", on = on(), given = given_noted, result = result } --: is(call, Compare_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, nearby_device.Compare)
		kept[1] = wrapped
		Compare_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { nearby_device.Compare }, { nearby_device.Compare })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Compare, { Watcher }, { watching.Kind(nearby_device.Compare, nearby_device.Compare) })
function texts.Compare(value)
	--: is(value, nearby_device.Compare)
	return watching.fields("Compare", watching.field("code", watching.quoted(value.code)))
end
function walks.Compare(value, visitor)
	--: is(value, nearby_device.Compare)
	--: is(visitor, Visitor)
	local take = visitor.Compare
	if take then take(value) end
end

function kinds.TypeThere(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, nearby_device.TypeThere)
		return TypeThere_originals[value] or value
	end
	--: is_function(unwrap, { nearby_device.TypeThere }, { nearby_device.TypeThere })
	local function wrap(value)
		--: is(value, nearby_device.TypeThere)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(nearby_device.TypeThere))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "type there",
			code = value.code,
			go_on = watching.called(own_go_on, kinds.Pairing(watcher), watcher.began, function(result)
				local call = { does = "nearby_device.TypeThere.go_on", on = on(), result = result } --: is(call, TypeThere_go_on)
				return call
			end),
		} --: is(wrapped, nearby_device.TypeThere)
		kept[1] = wrapped
		TypeThere_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { nearby_device.TypeThere }, { nearby_device.TypeThere })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.TypeThere, { Watcher }, { watching.Kind(nearby_device.TypeThere, nearby_device.TypeThere) })
function texts.TypeThere(value)
	--: is(value, nearby_device.TypeThere)
	return watching.fields("TypeThere", watching.field("code", watching.quoted(value.code)))
end
function walks.TypeThere(value, visitor)
	--: is(value, nearby_device.TypeThere)
	--: is(visitor, Visitor)
	local take = visitor.TypeThere
	if take then take(value) end
end

function kinds.TypeHere(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, nearby_device.TypeHere)
		return TypeHere_originals[value] or value
	end
	--: is_function(unwrap, { nearby_device.TypeHere }, { nearby_device.TypeHere })
	local function wrap(value)
		--: is(value, nearby_device.TypeHere)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(nearby_device.TypeHere))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "type here",
			go_on = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_go_on(watching.text.unwrap(given), own_told) end, kinds.Pairing(watcher), watcher.began, function(result)
				local call = { does = "nearby_device.TypeHere.go_on", on = on(), given = given_noted, result = result } --: is(call, TypeHere_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, nearby_device.TypeHere)
		kept[1] = wrapped
		TypeHere_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { nearby_device.TypeHere }, { nearby_device.TypeHere })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.TypeHere, { Watcher }, { watching.Kind(nearby_device.TypeHere, nearby_device.TypeHere) })
function texts.TypeHere(_)
	--: is(_, nearby_device.TypeHere)
	return "TypeHere"
end
function walks.TypeHere(value, visitor)
	--: is(value, nearby_device.TypeHere)
	--: is(visitor, Visitor)
	local take = visitor.TypeHere
	if take then take(value) end
end

function kinds.Pairing(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, nearby_device.Pairing)
		if value.is == "paired" then return kinds.Paired(watcher).unwrap(value)
		elseif value.is == "compare" then return kinds.Compare(watcher).unwrap(value)
		elseif value.is == "type there" then return kinds.TypeThere(watcher).unwrap(value)
		else return kinds.TypeHere(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, nearby_device.Pairing)
		if value.is == "paired" then return kinds.Paired(watcher).wrap(value)
		elseif value.is == "compare" then return kinds.Compare(watcher).wrap(value)
		elseif value.is == "type there" then return kinds.TypeThere(watcher).wrap(value)
		else return kinds.TypeHere(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Pairing, { Watcher }, { watching.Kind(nearby_device.Pairing, nearby_device.Pairing) })
function texts.Pairing(value)
	--: is(value, nearby_device.Pairing)
		if value.is == "paired" then return texts.Paired(value)
		elseif value.is == "compare" then return texts.Compare(value)
		elseif value.is == "type there" then return texts.TypeThere(value)
		else return texts.TypeHere(value) end
end
function walks.Pairing(value, visitor)
	--: is(value, nearby_device.Pairing)
	--: is(visitor, Visitor)
		if value.is == "paired" then return
		elseif value.is == "compare" then walks.Compare(value, visitor)
		elseif value.is == "type there" then walks.TypeThere(value, visitor)
		else walks.TypeHere(value, visitor) end
end

function kinds.NearbyDevice(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, nearby_device.NearbyDevice)
		return NearbyDevice_originals[value] or value
	end
	--: is_function(unwrap, { nearby_device.NearbyDevice }, { nearby_device.NearbyDevice })
	local function wrap(value)
		--: is(value, nearby_device.NearbyDevice)
		local own_pair = value.pair
		local own_connect = value.connect
		local own_disconnect = value.disconnect
		local own_forget = value.forget
		local kept = {} --: is(kept, List(nearby_device.NearbyDevice))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			what = value.what,
			belongs_here = value.belongs_here,
			is_connected = value.is_connected,
			charge = value.charge,
			pair = own_pair and watching.called(own_pair, kinds.Pairing(watcher), watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevice.pair", on = on(), result = result } --: is(call, NearbyDevice_pair)
				return call
			end) or nil,
			connect = own_connect and watching.called(own_connect, watching.nothing, watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevice.connect", on = on(), result = result } --: is(call, NearbyDevice_connect)
				return call
			end) or nil,
			disconnect = own_disconnect and watching.called(own_disconnect, watching.nothing, watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevice.disconnect", on = on(), result = result } --: is(call, NearbyDevice_disconnect)
				return call
			end) or nil,
			forget = own_forget and watching.called(own_forget, watching.nothing, watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevice.forget", on = on(), result = result } --: is(call, NearbyDevice_forget)
				return call
			end) or nil,
		} --: is(wrapped, nearby_device.NearbyDevice)
		kept[1] = wrapped
		NearbyDevice_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { nearby_device.NearbyDevice }, { nearby_device.NearbyDevice })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.NearbyDevice, { Watcher }, { watching.Kind(nearby_device.NearbyDevice, nearby_device.NearbyDevice) })
function texts.NearbyDevice(value)
	--: is(value, nearby_device.NearbyDevice)
	return watching.fields("NearbyDevice", watching.field("name", watching.quoted(value.name)) .. watching.field("what", watching.optional_text(watching.quoted)(value.what)) .. watching.field("belongs_here", watching.boolean_text(value.belongs_here)) .. watching.field("is_connected", watching.boolean_text(value.is_connected)) .. watching.field("charge", watching.optional_text(watching.number_text)(value.charge)))
end
function walks.NearbyDevice(value, visitor)
	--: is(value, nearby_device.NearbyDevice)
	--: is(visitor, Visitor)
	local take = visitor.NearbyDevice
	if take then take(value) end
end

function kinds.Radio(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, nearby_device.Radio)
		return Radio_originals[value] or value
	end
	--: is_function(unwrap, { nearby_device.Radio }, { nearby_device.Radio })
	local function wrap(value)
		--: is(value, nearby_device.Radio)
		local own_find_whether_on = value.find_whether_on
		local own_change = value.change
		local kept = {} --: is(kept, List(nearby_device.Radio))
		local function on() return kept[1] or value end
		local wrapped = {
			find_whether_on = watching.called(own_find_whether_on, watching.boolean, watcher.began, function(result)
				local call = { does = "nearby_device.Radio.find_whether_on", on = on(), result = result } --: is(call, Radio_find_whether_on)
				return call
			end),
			change = function(given, told)
			local given_noted = watching.boolean.note(given)
			return watching.called(function(own_told) return own_change(watching.boolean.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "nearby_device.Radio.change", on = on(), given = given_noted, result = result } --: is(call, Radio_change)
				return call
			end)(told)
		end,
		} --: is(wrapped, nearby_device.Radio)
		kept[1] = wrapped
		Radio_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { nearby_device.Radio }, { nearby_device.Radio })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Radio, { Watcher }, { watching.Kind(nearby_device.Radio, nearby_device.Radio) })
function texts.Radio(_)
	--: is(_, nearby_device.Radio)
	return "Radio"
end
function walks.Radio(value, visitor)
	--: is(value, nearby_device.Radio)
	--: is(visitor, Visitor)
	local take = visitor.Radio
	if take then take(value) end
end

function kinds.NearbyDevices(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, nearby_device.NearbyDevices)
		return NearbyDevices_originals[value] or value
	end
	--: is_function(unwrap, { nearby_device.NearbyDevices }, { nearby_device.NearbyDevices })
	local function wrap(value)
		--: is(value, nearby_device.NearbyDevices)
		local own_list = value.list
		local own_look_around = value.look_around
		local kept = {} --: is(kept, List(nearby_device.NearbyDevices))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.called(own_list, watching.list(kinds.NearbyDevice(watcher)), watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevices.list", on = on(), result = result } --: is(call, NearbyDevices_list)
				return call
			end),
			look_around = watching.followed(own_look_around, kinds.NearbyDevice(watcher), watcher.began, function(heard)
				local call = { does = "nearby_device.NearbyDevices.look_around", on = on(), heard = heard } --: is(call, NearbyDevices_look_around)
				return call
			end),
			radio = watching.optional(kinds.Radio(watcher)).wrap(value.radio),
		} --: is(wrapped, nearby_device.NearbyDevices)
		kept[1] = wrapped
		NearbyDevices_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { nearby_device.NearbyDevices }, { nearby_device.NearbyDevices })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.NearbyDevices, { Watcher }, { watching.Kind(nearby_device.NearbyDevices, nearby_device.NearbyDevices) })
function texts.NearbyDevices(value)
	--: is(value, nearby_device.NearbyDevices)
	return watching.fields("NearbyDevices", watching.field("radio", watching.optional_text(texts.Radio)(value.radio)))
end
function walks.NearbyDevices(value, visitor)
	--: is(value, nearby_device.NearbyDevices)
	--: is(visitor, Visitor)
	local take = visitor.NearbyDevices
	if take then take(value) end
	watching.walk_optional(walks.Radio)(value.radio, visitor)
end

function M.Compare(value, watcher)
	--: is(value, nearby_device.Compare)
	--: is(watcher, Watcher)
	return kinds.Compare(watcher).wrap(value)
end
--: is_function(M.Compare, { nearby_device.Compare, Watcher }, { nearby_device.Compare })

function M.TypeThere(value, watcher)
	--: is(value, nearby_device.TypeThere)
	--: is(watcher, Watcher)
	return kinds.TypeThere(watcher).wrap(value)
end
--: is_function(M.TypeThere, { nearby_device.TypeThere, Watcher }, { nearby_device.TypeThere })

function M.TypeHere(value, watcher)
	--: is(value, nearby_device.TypeHere)
	--: is(watcher, Watcher)
	return kinds.TypeHere(watcher).wrap(value)
end
--: is_function(M.TypeHere, { nearby_device.TypeHere, Watcher }, { nearby_device.TypeHere })

function M.NearbyDevice(value, watcher)
	--: is(value, nearby_device.NearbyDevice)
	--: is(watcher, Watcher)
	return kinds.NearbyDevice(watcher).wrap(value)
end
--: is_function(M.NearbyDevice, { nearby_device.NearbyDevice, Watcher }, { nearby_device.NearbyDevice })

function M.Radio(value, watcher)
	--: is(value, nearby_device.Radio)
	--: is(watcher, Watcher)
	return kinds.Radio(watcher).wrap(value)
end
--: is_function(M.Radio, { nearby_device.Radio, Watcher }, { nearby_device.Radio })

function M.NearbyDevices(value, watcher)
	--: is(value, nearby_device.NearbyDevices)
	--: is(watcher, Watcher)
	return kinds.NearbyDevices(watcher).wrap(value)
end
--: is_function(M.NearbyDevices, { nearby_device.NearbyDevices, Watcher }, { nearby_device.NearbyDevices })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "nearby_device.Compare.go_on" then
		walks.Compare(call.on, visitor)
		watching.walk_result(walks.Pairing)(call.result, visitor)
	elseif call.does == "nearby_device.TypeThere.go_on" then
		walks.TypeThere(call.on, visitor)
		watching.walk_result(walks.Pairing)(call.result, visitor)
	elseif call.does == "nearby_device.TypeHere.go_on" then
		walks.TypeHere(call.on, visitor)
		watching.walk_result(walks.Pairing)(call.result, visitor)
	elseif call.does == "nearby_device.NearbyDevice.pair" then
		walks.NearbyDevice(call.on, visitor)
		watching.walk_result(walks.Pairing)(call.result, visitor)
	elseif call.does == "nearby_device.NearbyDevice.connect" then
		walks.NearbyDevice(call.on, visitor)
	elseif call.does == "nearby_device.NearbyDevice.disconnect" then
		walks.NearbyDevice(call.on, visitor)
	elseif call.does == "nearby_device.NearbyDevice.forget" then
		walks.NearbyDevice(call.on, visitor)
	elseif call.does == "nearby_device.Radio.find_whether_on" then
		walks.Radio(call.on, visitor)
	elseif call.does == "nearby_device.Radio.change" then
		walks.Radio(call.on, visitor)
	elseif call.does == "nearby_device.NearbyDevices.list" then
		walks.NearbyDevices(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.NearbyDevice))(call.result, visitor)
	else
		walks.NearbyDevices(call.on, visitor)
		watching.walk_heard(walks.NearbyDevice)(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "nearby_device.Compare.go_on" then
		return texts.Compare(call.on) .. ": go_on(" .. watching.boolean_text(call.given) .. ")" .. watching.result_text(texts.Pairing)(call.result)
	elseif call.does == "nearby_device.TypeThere.go_on" then
		return texts.TypeThere(call.on) .. ": go_on()" .. watching.result_text(texts.Pairing)(call.result)
	elseif call.does == "nearby_device.TypeHere.go_on" then
		return texts.TypeHere(call.on) .. ": go_on(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Pairing)(call.result)
	elseif call.does == "nearby_device.NearbyDevice.pair" then
		return texts.NearbyDevice(call.on) .. ": pair()" .. watching.result_text(texts.Pairing)(call.result)
	elseif call.does == "nearby_device.NearbyDevice.connect" then
		return texts.NearbyDevice(call.on) .. ": connect()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "nearby_device.NearbyDevice.disconnect" then
		return texts.NearbyDevice(call.on) .. ": disconnect()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "nearby_device.NearbyDevice.forget" then
		return texts.NearbyDevice(call.on) .. ": forget()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "nearby_device.Radio.find_whether_on" then
		return texts.Radio(call.on) .. ": find_whether_on()" .. watching.result_text(watching.boolean_text)(call.result)
	elseif call.does == "nearby_device.Radio.change" then
		return texts.Radio(call.on) .. ": change(" .. watching.boolean_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "nearby_device.NearbyDevices.list" then
		return texts.NearbyDevices(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.NearbyDevice))(call.result)
	else
		return texts.NearbyDevices(call.on) .. ": look_around()" .. watching.heard_text(texts.NearbyDevice)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
