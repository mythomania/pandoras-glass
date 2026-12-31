-- From lua/nearby_devices/nearby_device.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local nearby_device = require("nearby_devices.nearby_device")
local results = require("results")
local call_observer = require("call_observer")

--: Compare_go_on = { does = "nearby_device.Compare.go_on", on = nearby_device.Compare, given = Boolean, result = Optional(results.Result(nearby_device.Pairing)) }
--: TypeThere_go_on = { does = "nearby_device.TypeThere.go_on", on = nearby_device.TypeThere, result = Optional(results.Result(nearby_device.Pairing)) }
--: TypeHere_go_on = { does = "nearby_device.TypeHere.go_on", on = nearby_device.TypeHere, given = String, result = Optional(results.Result(nearby_device.Pairing)) }
--: NearbyDevice_pair = { does = "nearby_device.NearbyDevice.pair", on = nearby_device.NearbyDevice, result = Optional(results.Result(nearby_device.Pairing)) }
--: NearbyDevice_connect = { does = "nearby_device.NearbyDevice.connect", on = nearby_device.NearbyDevice, result = Optional(results.Result(results.NoValue)) }
--: NearbyDevice_disconnect = { does = "nearby_device.NearbyDevice.disconnect", on = nearby_device.NearbyDevice, result = Optional(results.Result(results.NoValue)) }
--: NearbyDevice_forget = { does = "nearby_device.NearbyDevice.forget", on = nearby_device.NearbyDevice, result = Optional(results.Result(results.NoValue)) }
--: Radio_find_whether_on = { does = "nearby_device.Radio.find_whether_on", on = nearby_device.Radio, result = Optional(results.Result(Boolean)) }
--: Radio_change = { does = "nearby_device.Radio.change", on = nearby_device.Radio, given = Boolean, result = Optional(results.Result(results.NoValue)) }
--: NearbyDevices_list = { does = "nearby_device.NearbyDevices.list", on = nearby_device.NearbyDevices, result = Optional(results.Result(List(nearby_device.NearbyDevice))) }
--: NearbyDevices_look_around = { does = "nearby_device.NearbyDevices.look_around", on = nearby_device.NearbyDevices, heard = Optional(call_observer.SubscriptionEvent(nearby_device.NearbyDevice)) }
--: Call = OneOf(Compare_go_on, TypeThere_go_on, TypeHere_go_on, NearbyDevice_pair, NearbyDevice_connect, NearbyDevice_disconnect, NearbyDevice_forget, Radio_find_whether_on, Radio_change, NearbyDevices_list, NearbyDevices_look_around)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Compare = Optional(Function({ nearby_device.Compare }, {})), TypeThere = Optional(Function({ nearby_device.TypeThere }, {})), TypeHere = Optional(Function({ nearby_device.TypeHere }, {})), NearbyDevice = Optional(Function({ nearby_device.NearbyDevice }, {})), Radio = Optional(Function({ nearby_device.Radio }, {})), NearbyDevices = Optional(Function({ nearby_device.NearbyDevices }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Compare_originals = weak_map() --: is(Compare_originals, Map(nearby_device.Compare, nearby_device.Compare))
local TypeThere_originals = weak_map() --: is(TypeThere_originals, Map(nearby_device.TypeThere, nearby_device.TypeThere))
local TypeHere_originals = weak_map() --: is(TypeHere_originals, Map(nearby_device.TypeHere, nearby_device.TypeHere))
local NearbyDevice_originals = weak_map() --: is(NearbyDevice_originals, Map(nearby_device.NearbyDevice, nearby_device.NearbyDevice))
local Radio_originals = weak_map() --: is(Radio_originals, Map(nearby_device.Radio, nearby_device.Radio))
local NearbyDevices_originals = weak_map() --: is(NearbyDevices_originals, Map(nearby_device.NearbyDevices, nearby_device.NearbyDevices))

function kinds.Paired(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(nearby_device.Paired, nearby_device.Paired))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Paired(_)
	--: is(_, nearby_device.Paired)
	--: returns(String)
	return "Paired"
end

function kinds.Compare(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(nearby_device.Compare, nearby_device.Compare))
	local function unwrap(value)
		--: is(value, nearby_device.Compare)
		--: returns(nearby_device.Compare)
		return Compare_originals[value] or value
	end
	local function wrap(value)
		--: is(value, nearby_device.Compare)
		--: returns(nearby_device.Compare)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(nearby_device.Compare))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "compare",
			code = value.code,
			go_on = function(given, told)
			local given_noted = call_observer.boolean_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_go_on(call_observer.boolean_wrapper.unwrap(given), own_told) end, kinds.Pairing(watcher), watcher.began, function(result)
				local call = { does = "nearby_device.Compare.go_on", on = on(), given = given_noted, result = result } --: is(call, Compare_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, nearby_device.Compare)
		kept[1] = wrapped
		Compare_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Compare(value)
	--: is(value, nearby_device.Compare)
	--: returns(String)
	return call_observer.format_record("Compare", call_observer.format_field("code", call_observer.quote_text(value.code)))
end
function walks.Compare(value, visitor)
	--: is(value, nearby_device.Compare)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Compare
	if take then take(value) end
end

function kinds.TypeThere(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(nearby_device.TypeThere, nearby_device.TypeThere))
	local function unwrap(value)
		--: is(value, nearby_device.TypeThere)
		--: returns(nearby_device.TypeThere)
		return TypeThere_originals[value] or value
	end
	local function wrap(value)
		--: is(value, nearby_device.TypeThere)
		--: returns(nearby_device.TypeThere)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(nearby_device.TypeThere))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "type there",
			code = value.code,
			go_on = call_observer.wrap_async_function(own_go_on, kinds.Pairing(watcher), watcher.began, function(result)
				local call = { does = "nearby_device.TypeThere.go_on", on = on(), result = result } --: is(call, TypeThere_go_on)
				return call
			end),
		} --: is(wrapped, nearby_device.TypeThere)
		kept[1] = wrapped
		TypeThere_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.TypeThere(value)
	--: is(value, nearby_device.TypeThere)
	--: returns(String)
	return call_observer.format_record("TypeThere", call_observer.format_field("code", call_observer.quote_text(value.code)))
end
function walks.TypeThere(value, visitor)
	--: is(value, nearby_device.TypeThere)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.TypeThere
	if take then take(value) end
end

function kinds.TypeHere(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(nearby_device.TypeHere, nearby_device.TypeHere))
	local function unwrap(value)
		--: is(value, nearby_device.TypeHere)
		--: returns(nearby_device.TypeHere)
		return TypeHere_originals[value] or value
	end
	local function wrap(value)
		--: is(value, nearby_device.TypeHere)
		--: returns(nearby_device.TypeHere)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(nearby_device.TypeHere))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "type here",
			go_on = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_go_on(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Pairing(watcher), watcher.began, function(result)
				local call = { does = "nearby_device.TypeHere.go_on", on = on(), given = given_noted, result = result } --: is(call, TypeHere_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, nearby_device.TypeHere)
		kept[1] = wrapped
		TypeHere_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.TypeHere(_)
	--: is(_, nearby_device.TypeHere)
	--: returns(String)
	return "TypeHere"
end
function walks.TypeHere(value, visitor)
	--: is(value, nearby_device.TypeHere)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.TypeHere
	if take then take(value) end
end

function kinds.Pairing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(nearby_device.Pairing, nearby_device.Pairing))
	local function unwrap(value)
		--: is(value, nearby_device.Pairing)
		--: returns(nearby_device.Pairing)
		if value.discriminator == "paired" then return kinds.Paired(watcher).unwrap(value)
		elseif value.discriminator == "compare" then return kinds.Compare(watcher).unwrap(value)
		elseif value.discriminator == "type there" then return kinds.TypeThere(watcher).unwrap(value)
		else return kinds.TypeHere(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, nearby_device.Pairing)
		--: returns(nearby_device.Pairing)
		if value.discriminator == "paired" then return kinds.Paired(watcher).wrap(value)
		elseif value.discriminator == "compare" then return kinds.Compare(watcher).wrap(value)
		elseif value.discriminator == "type there" then return kinds.TypeThere(watcher).wrap(value)
		else return kinds.TypeHere(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Pairing(value)
	--: is(value, nearby_device.Pairing)
	--: returns(String)
		if value.discriminator == "paired" then return texts.Paired(value)
		elseif value.discriminator == "compare" then return texts.Compare(value)
		elseif value.discriminator == "type there" then return texts.TypeThere(value)
		else return texts.TypeHere(value) end
end
function walks.Pairing(value, visitor)
	--: is(value, nearby_device.Pairing)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "paired" then return
		elseif value.discriminator == "compare" then walks.Compare(value, visitor)
		elseif value.discriminator == "type there" then walks.TypeThere(value, visitor)
		else walks.TypeHere(value, visitor) end
end

function kinds.NearbyDevice(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(nearby_device.NearbyDevice, nearby_device.NearbyDevice))
	local function unwrap(value)
		--: is(value, nearby_device.NearbyDevice)
		--: returns(nearby_device.NearbyDevice)
		return NearbyDevice_originals[value] or value
	end
	local function wrap(value)
		--: is(value, nearby_device.NearbyDevice)
		--: returns(nearby_device.NearbyDevice)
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
			pair = own_pair and call_observer.wrap_async_function(own_pair, kinds.Pairing(watcher), watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevice.pair", on = on(), result = result } --: is(call, NearbyDevice_pair)
				return call
			end) or nil,
			connect = own_connect and call_observer.wrap_async_function(own_connect, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevice.connect", on = on(), result = result } --: is(call, NearbyDevice_connect)
				return call
			end) or nil,
			disconnect = own_disconnect and call_observer.wrap_async_function(own_disconnect, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevice.disconnect", on = on(), result = result } --: is(call, NearbyDevice_disconnect)
				return call
			end) or nil,
			forget = own_forget and call_observer.wrap_async_function(own_forget, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevice.forget", on = on(), result = result } --: is(call, NearbyDevice_forget)
				return call
			end) or nil,
		} --: is(wrapped, nearby_device.NearbyDevice)
		kept[1] = wrapped
		NearbyDevice_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NearbyDevice(value)
	--: is(value, nearby_device.NearbyDevice)
	--: returns(String)
	return call_observer.format_record("NearbyDevice", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("what", call_observer.create_optional_formatter(call_observer.quote_text)(value.what)) .. call_observer.format_field("belongs_here", call_observer.text_from_boolean(value.belongs_here)) .. call_observer.format_field("is_connected", call_observer.text_from_boolean(value.is_connected)) .. call_observer.format_field("charge", call_observer.create_optional_formatter(call_observer.text_from_number)(value.charge)))
end
function walks.NearbyDevice(value, visitor)
	--: is(value, nearby_device.NearbyDevice)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NearbyDevice
	if take then take(value) end
end

function kinds.Radio(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(nearby_device.Radio, nearby_device.Radio))
	local function unwrap(value)
		--: is(value, nearby_device.Radio)
		--: returns(nearby_device.Radio)
		return Radio_originals[value] or value
	end
	local function wrap(value)
		--: is(value, nearby_device.Radio)
		--: returns(nearby_device.Radio)
		local own_find_whether_on = value.find_whether_on
		local own_change = value.change
		local kept = {} --: is(kept, List(nearby_device.Radio))
		local function on() return kept[1] or value end
		local wrapped = {
			find_whether_on = call_observer.wrap_async_function(own_find_whether_on, call_observer.boolean_wrapper, watcher.began, function(result)
				local call = { does = "nearby_device.Radio.find_whether_on", on = on(), result = result } --: is(call, Radio_find_whether_on)
				return call
			end),
			change = function(given, told)
			local given_noted = call_observer.boolean_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(call_observer.boolean_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "nearby_device.Radio.change", on = on(), given = given_noted, result = result } --: is(call, Radio_change)
				return call
			end)(told)
		end,
		} --: is(wrapped, nearby_device.Radio)
		kept[1] = wrapped
		Radio_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Radio(_)
	--: is(_, nearby_device.Radio)
	--: returns(String)
	return "Radio"
end
function walks.Radio(value, visitor)
	--: is(value, nearby_device.Radio)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Radio
	if take then take(value) end
end

function kinds.NearbyDevices(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(nearby_device.NearbyDevices, nearby_device.NearbyDevices))
	local function unwrap(value)
		--: is(value, nearby_device.NearbyDevices)
		--: returns(nearby_device.NearbyDevices)
		return NearbyDevices_originals[value] or value
	end
	local function wrap(value)
		--: is(value, nearby_device.NearbyDevices)
		--: returns(nearby_device.NearbyDevices)
		local own_list = value.list
		local own_look_around = value.look_around
		local kept = {} --: is(kept, List(nearby_device.NearbyDevices))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.NearbyDevice(watcher)), watcher.began, function(result)
				local call = { does = "nearby_device.NearbyDevices.list", on = on(), result = result } --: is(call, NearbyDevices_list)
				return call
			end),
			look_around = call_observer.observe_subscription(own_look_around, kinds.NearbyDevice(watcher), watcher.began, function(heard)
				local call = { does = "nearby_device.NearbyDevices.look_around", on = on(), heard = heard } --: is(call, NearbyDevices_look_around)
				return call
			end),
			radio = call_observer.create_optional_wrapper(kinds.Radio(watcher)).wrap(value.radio),
		} --: is(wrapped, nearby_device.NearbyDevices)
		kept[1] = wrapped
		NearbyDevices_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NearbyDevices(value)
	--: is(value, nearby_device.NearbyDevices)
	--: returns(String)
	return call_observer.format_record("NearbyDevices", call_observer.format_field("radio", call_observer.create_optional_formatter(texts.Radio)(value.radio)))
end
function walks.NearbyDevices(value, visitor)
	--: is(value, nearby_device.NearbyDevices)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NearbyDevices
	if take then take(value) end
	call_observer.walk_optional(walks.Radio)(value.radio, visitor)
end

function M.Compare(value, watcher)
	--: is(value, nearby_device.Compare)
	--: is(watcher, Watcher)
	--: returns(nearby_device.Compare)
	return kinds.Compare(watcher).wrap(value)
end

function M.TypeThere(value, watcher)
	--: is(value, nearby_device.TypeThere)
	--: is(watcher, Watcher)
	--: returns(nearby_device.TypeThere)
	return kinds.TypeThere(watcher).wrap(value)
end

function M.TypeHere(value, watcher)
	--: is(value, nearby_device.TypeHere)
	--: is(watcher, Watcher)
	--: returns(nearby_device.TypeHere)
	return kinds.TypeHere(watcher).wrap(value)
end

function M.NearbyDevice(value, watcher)
	--: is(value, nearby_device.NearbyDevice)
	--: is(watcher, Watcher)
	--: returns(nearby_device.NearbyDevice)
	return kinds.NearbyDevice(watcher).wrap(value)
end

function M.Radio(value, watcher)
	--: is(value, nearby_device.Radio)
	--: is(watcher, Watcher)
	--: returns(nearby_device.Radio)
	return kinds.Radio(watcher).wrap(value)
end

function M.NearbyDevices(value, watcher)
	--: is(value, nearby_device.NearbyDevices)
	--: is(watcher, Watcher)
	--: returns(nearby_device.NearbyDevices)
	return kinds.NearbyDevices(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "nearby_device.Compare.go_on" then
		walks.Compare(call.on, visitor)
		call_observer.walk_result(walks.Pairing)(call.result, visitor)
	elseif call.does == "nearby_device.TypeThere.go_on" then
		walks.TypeThere(call.on, visitor)
		call_observer.walk_result(walks.Pairing)(call.result, visitor)
	elseif call.does == "nearby_device.TypeHere.go_on" then
		walks.TypeHere(call.on, visitor)
		call_observer.walk_result(walks.Pairing)(call.result, visitor)
	elseif call.does == "nearby_device.NearbyDevice.pair" then
		walks.NearbyDevice(call.on, visitor)
		call_observer.walk_result(walks.Pairing)(call.result, visitor)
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
		call_observer.walk_result(call_observer.walk_list(walks.NearbyDevice))(call.result, visitor)
	else
		walks.NearbyDevices(call.on, visitor)
		call_observer.walk_subscription_event(walks.NearbyDevice)(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "nearby_device.Compare.go_on" then
		return texts.Compare(call.on) .. ": go_on(" .. call_observer.text_from_boolean(call.given) .. ")" .. call_observer.create_result_formatter(texts.Pairing)(call.result)
	elseif call.does == "nearby_device.TypeThere.go_on" then
		return texts.TypeThere(call.on) .. ": go_on()" .. call_observer.create_result_formatter(texts.Pairing)(call.result)
	elseif call.does == "nearby_device.TypeHere.go_on" then
		return texts.TypeHere(call.on) .. ": go_on(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Pairing)(call.result)
	elseif call.does == "nearby_device.NearbyDevice.pair" then
		return texts.NearbyDevice(call.on) .. ": pair()" .. call_observer.create_result_formatter(texts.Pairing)(call.result)
	elseif call.does == "nearby_device.NearbyDevice.connect" then
		return texts.NearbyDevice(call.on) .. ": connect()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "nearby_device.NearbyDevice.disconnect" then
		return texts.NearbyDevice(call.on) .. ": disconnect()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "nearby_device.NearbyDevice.forget" then
		return texts.NearbyDevice(call.on) .. ": forget()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "nearby_device.Radio.find_whether_on" then
		return texts.Radio(call.on) .. ": find_whether_on()" .. call_observer.create_result_formatter(call_observer.text_from_boolean)(call.result)
	elseif call.does == "nearby_device.Radio.change" then
		return texts.Radio(call.on) .. ": change(" .. call_observer.text_from_boolean(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "nearby_device.NearbyDevices.list" then
		return texts.NearbyDevices(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.NearbyDevice))(call.result)
	else
		return texts.NearbyDevices(call.on) .. ": look_around()" .. call_observer.create_subscription_event_formatter(texts.NearbyDevice)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
