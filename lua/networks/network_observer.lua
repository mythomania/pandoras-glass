-- From lua/networks/network.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local network = require("networks.network")
local results = require("results")
local call_observer = require("call_observer")

--: NeedsPassword_go_on = { does = "network.NeedsPassword.go_on", on = network.NeedsPassword, given = call_observer.RedactedCredentials, result = Optional(results.Result(network.Joined)) }
--: Network_join = { does = "network.Network.join", on = network.Network, result = Optional(results.Result(network.Joined)) }
--: Network_leave = { does = "network.Network.leave", on = network.Network, result = Optional(results.Result(results.NoValue)) }
--: Network_forget = { does = "network.Network.forget", on = network.Network, result = Optional(results.Result(results.NoValue)) }
--: Radio_find_whether_on = { does = "network.Radio.find_whether_on", on = network.Radio, result = Optional(results.Result(Boolean)) }
--: Radio_change = { does = "network.Radio.change", on = network.Radio, given = Boolean, result = Optional(results.Result(results.NoValue)) }
--: Networks_list = { does = "network.Networks.list", on = network.Networks, result = Optional(results.Result(List(network.Network))) }
--: Networks_look_around = { does = "network.Networks.look_around", on = network.Networks, result = Optional(results.Result(results.NoValue)) }
--: Networks_follow = { does = "network.Networks.follow", on = network.Networks, heard = Optional(call_observer.SubscriptionEvent(List(network.Network))) }
--: Call = OneOf(NeedsPassword_go_on, Network_join, Network_leave, Network_forget, Radio_find_whether_on, Radio_change, Networks_list, Networks_look_around, Networks_follow)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { NeedsPassword = Optional(Function({ network.NeedsPassword }, {})), Network = Optional(Function({ network.Network }, {})), Radio = Optional(Function({ network.Radio }, {})), Networks = Optional(Function({ network.Networks }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local NeedsPassword_originals = weak_map() --: is(NeedsPassword_originals, Map(network.NeedsPassword, network.NeedsPassword))
local Network_originals = weak_map() --: is(Network_originals, Map(network.Network, network.Network))
local Radio_originals = weak_map() --: is(Radio_originals, Map(network.Radio, network.Radio))
local Networks_originals = weak_map() --: is(Networks_originals, Map(network.Networks, network.Networks))

function kinds.NetworkKind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(network.NetworkKind, network.NetworkKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NetworkKind(value)
	--: is(value, network.NetworkKind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Protection(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(network.Protection, network.Protection))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Protection(value)
	--: is(value, network.Protection)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.InIt(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(network.InIt, network.InIt))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.InIt(_)
	--: is(_, network.InIt)
	--: returns(String)
	return "InIt"
end

function kinds.NeedsPassword(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(network.NeedsPassword, network.NeedsPassword))
	local function unwrap(value)
		--: is(value, network.NeedsPassword)
		--: returns(network.NeedsPassword)
		return NeedsPassword_originals[value] or value
	end
	local function wrap(value)
		--: is(value, network.NeedsPassword)
		--: returns(network.NeedsPassword)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(network.NeedsPassword))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "needs password",
			is_first = value.is_first,
			go_on = function(given, told)
			local given_noted = call_observer.credentials_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_go_on(call_observer.credentials_wrapper.unwrap(given), own_told) end, kinds.Joined(watcher), watcher.began, function(result)
				local call = { does = "network.NeedsPassword.go_on", on = on(), given = given_noted, result = result } --: is(call, NeedsPassword_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, network.NeedsPassword)
		kept[1] = wrapped
		NeedsPassword_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NeedsPassword(value)
	--: is(value, network.NeedsPassword)
	--: returns(String)
	return call_observer.format_record("NeedsPassword", call_observer.format_field("is_first", call_observer.text_from_boolean(value.is_first)))
end
function walks.NeedsPassword(value, visitor)
	--: is(value, network.NeedsPassword)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NeedsPassword
	if take then take(value) end
end

function kinds.Joined(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(network.Joined, network.Joined))
	local function unwrap(value)
		--: is(value, network.Joined)
		--: returns(network.Joined)
		if value.discriminator == "joined" then return kinds.InIt(watcher).unwrap(value)
		else return kinds.NeedsPassword(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, network.Joined)
		--: returns(network.Joined)
		if value.discriminator == "joined" then return kinds.InIt(watcher).wrap(value)
		else return kinds.NeedsPassword(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Joined(value)
	--: is(value, network.Joined)
	--: returns(String)
		if value.discriminator == "joined" then return texts.InIt(value)
		else return texts.NeedsPassword(value) end
end
function walks.Joined(value, visitor)
	--: is(value, network.Joined)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "joined" then return
		else walks.NeedsPassword(value, visitor) end
end

function kinds.Network(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(network.Network, network.Network))
	local function unwrap(value)
		--: is(value, network.Network)
		--: returns(network.Network)
		return Network_originals[value] or value
	end
	local function wrap(value)
		--: is(value, network.Network)
		--: returns(network.Network)
		local own_join = value.join
		local own_leave = value.leave
		local own_forget = value.forget
		local kept = {} --: is(kept, List(network.Network))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			of_kind = value.of_kind,
			is_joined = value.is_joined,
			is_known = value.is_known,
			is_in_reach = value.is_in_reach,
			strength = value.strength,
			protection = value.protection,
			join = call_observer.wrap_async_function(own_join, kinds.Joined(watcher), watcher.began, function(result)
				local call = { does = "network.Network.join", on = on(), result = result } --: is(call, Network_join)
				return call
			end),
			leave = own_leave and call_observer.wrap_async_function(own_leave, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "network.Network.leave", on = on(), result = result } --: is(call, Network_leave)
				return call
			end) or nil,
			forget = own_forget and call_observer.wrap_async_function(own_forget, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "network.Network.forget", on = on(), result = result } --: is(call, Network_forget)
				return call
			end) or nil,
		} --: is(wrapped, network.Network)
		kept[1] = wrapped
		Network_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Network(value)
	--: is(value, network.Network)
	--: returns(String)
	return call_observer.format_record("Network", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("of_kind", texts.NetworkKind(value.of_kind)) .. call_observer.format_field("is_joined", call_observer.text_from_boolean(value.is_joined)) .. call_observer.format_field("is_known", call_observer.text_from_boolean(value.is_known)) .. call_observer.format_field("is_in_reach", call_observer.text_from_boolean(value.is_in_reach)) .. call_observer.format_field("strength", call_observer.create_optional_formatter(call_observer.text_from_number)(value.strength)) .. call_observer.format_field("protection", texts.Protection(value.protection)))
end
function walks.Network(value, visitor)
	--: is(value, network.Network)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Network
	if take then take(value) end
end

function kinds.Radio(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(network.Radio, network.Radio))
	local function unwrap(value)
		--: is(value, network.Radio)
		--: returns(network.Radio)
		return Radio_originals[value] or value
	end
	local function wrap(value)
		--: is(value, network.Radio)
		--: returns(network.Radio)
		local own_find_whether_on = value.find_whether_on
		local own_change = value.change
		local kept = {} --: is(kept, List(network.Radio))
		local function on() return kept[1] or value end
		local wrapped = {
			find_whether_on = call_observer.wrap_async_function(own_find_whether_on, call_observer.boolean_wrapper, watcher.began, function(result)
				local call = { does = "network.Radio.find_whether_on", on = on(), result = result } --: is(call, Radio_find_whether_on)
				return call
			end),
			change = function(given, told)
			local given_noted = call_observer.boolean_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(call_observer.boolean_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "network.Radio.change", on = on(), given = given_noted, result = result } --: is(call, Radio_change)
				return call
			end)(told)
		end,
		} --: is(wrapped, network.Radio)
		kept[1] = wrapped
		Radio_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Radio(_)
	--: is(_, network.Radio)
	--: returns(String)
	return "Radio"
end
function walks.Radio(value, visitor)
	--: is(value, network.Radio)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Radio
	if take then take(value) end
end

function kinds.Networks(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(network.Networks, network.Networks))
	local function unwrap(value)
		--: is(value, network.Networks)
		--: returns(network.Networks)
		return Networks_originals[value] or value
	end
	local function wrap(value)
		--: is(value, network.Networks)
		--: returns(network.Networks)
		local own_list = value.list
		local own_look_around = value.look_around
		local own_follow = value.follow
		local kept = {} --: is(kept, List(network.Networks))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.Network(watcher)), watcher.began, function(result)
				local call = { does = "network.Networks.list", on = on(), result = result } --: is(call, Networks_list)
				return call
			end),
			look_around = own_look_around and call_observer.wrap_async_function(own_look_around, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "network.Networks.look_around", on = on(), result = result } --: is(call, Networks_look_around)
				return call
			end) or nil,
			radio = call_observer.create_optional_wrapper(kinds.Radio(watcher)).wrap(value.radio),
			follow = own_follow and call_observer.observe_subscription(own_follow, call_observer.create_list_wrapper(kinds.Network(watcher)), watcher.began, function(heard)
				local call = { does = "network.Networks.follow", on = on(), heard = heard } --: is(call, Networks_follow)
				return call
			end) or nil,
		} --: is(wrapped, network.Networks)
		kept[1] = wrapped
		Networks_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Networks(value)
	--: is(value, network.Networks)
	--: returns(String)
	return call_observer.format_record("Networks", call_observer.format_field("radio", call_observer.create_optional_formatter(texts.Radio)(value.radio)))
end
function walks.Networks(value, visitor)
	--: is(value, network.Networks)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Networks
	if take then take(value) end
	call_observer.walk_optional(walks.Radio)(value.radio, visitor)
end

function M.NeedsPassword(value, watcher)
	--: is(value, network.NeedsPassword)
	--: is(watcher, Watcher)
	--: returns(network.NeedsPassword)
	return kinds.NeedsPassword(watcher).wrap(value)
end

function M.Network(value, watcher)
	--: is(value, network.Network)
	--: is(watcher, Watcher)
	--: returns(network.Network)
	return kinds.Network(watcher).wrap(value)
end

function M.Radio(value, watcher)
	--: is(value, network.Radio)
	--: is(watcher, Watcher)
	--: returns(network.Radio)
	return kinds.Radio(watcher).wrap(value)
end

function M.Networks(value, watcher)
	--: is(value, network.Networks)
	--: is(watcher, Watcher)
	--: returns(network.Networks)
	return kinds.Networks(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "network.NeedsPassword.go_on" then
		walks.NeedsPassword(call.on, visitor)
		call_observer.walk_result(walks.Joined)(call.result, visitor)
	elseif call.does == "network.Network.join" then
		walks.Network(call.on, visitor)
		call_observer.walk_result(walks.Joined)(call.result, visitor)
	elseif call.does == "network.Network.leave" then
		walks.Network(call.on, visitor)
	elseif call.does == "network.Network.forget" then
		walks.Network(call.on, visitor)
	elseif call.does == "network.Radio.find_whether_on" then
		walks.Radio(call.on, visitor)
	elseif call.does == "network.Radio.change" then
		walks.Radio(call.on, visitor)
	elseif call.does == "network.Networks.list" then
		walks.Networks(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Network))(call.result, visitor)
	elseif call.does == "network.Networks.look_around" then
		walks.Networks(call.on, visitor)
	else
		walks.Networks(call.on, visitor)
		call_observer.walk_subscription_event(call_observer.walk_list(walks.Network))(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "network.NeedsPassword.go_on" then
		return texts.NeedsPassword(call.on) .. ": go_on(" .. call_observer.text_from_credentials(call.given) .. ")" .. call_observer.create_result_formatter(texts.Joined)(call.result)
	elseif call.does == "network.Network.join" then
		return texts.Network(call.on) .. ": join()" .. call_observer.create_result_formatter(texts.Joined)(call.result)
	elseif call.does == "network.Network.leave" then
		return texts.Network(call.on) .. ": leave()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "network.Network.forget" then
		return texts.Network(call.on) .. ": forget()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "network.Radio.find_whether_on" then
		return texts.Radio(call.on) .. ": find_whether_on()" .. call_observer.create_result_formatter(call_observer.text_from_boolean)(call.result)
	elseif call.does == "network.Radio.change" then
		return texts.Radio(call.on) .. ": change(" .. call_observer.text_from_boolean(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "network.Networks.list" then
		return texts.Networks(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Network))(call.result)
	elseif call.does == "network.Networks.look_around" then
		return texts.Networks(call.on) .. ": look_around()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	else
		return texts.Networks(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(call_observer.create_list_formatter(texts.Network))(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
