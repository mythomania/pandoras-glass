-- From lua/networks/network.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local network = require("networks.network")
local results = require("results")
local watching = require("watching")

--: NeedsPassword_go_on = { does = "network.NeedsPassword.go_on", on = network.NeedsPassword, given = watching.RedactedCredentials, result = Optional(results.Result(network.Joined)) }
--: Network_join = { does = "network.Network.join", on = network.Network, result = Optional(results.Result(network.Joined)) }
--: Network_leave = { does = "network.Network.leave", on = network.Network, result = Optional(results.Result(results.NoValue)) }
--: Network_forget = { does = "network.Network.forget", on = network.Network, result = Optional(results.Result(results.NoValue)) }
--: Radio_find_whether_on = { does = "network.Radio.find_whether_on", on = network.Radio, result = Optional(results.Result(Boolean)) }
--: Radio_change = { does = "network.Radio.change", on = network.Radio, given = Boolean, result = Optional(results.Result(results.NoValue)) }
--: Networks_list = { does = "network.Networks.list", on = network.Networks, result = Optional(results.Result(List(network.Network))) }
--: Networks_look_around = { does = "network.Networks.look_around", on = network.Networks, result = Optional(results.Result(results.NoValue)) }
--: Networks_follow = { does = "network.Networks.follow", on = network.Networks, heard = Optional(watching.SubscriptionEvent(List(network.Network))) }
--: Call = OneOf(NeedsPassword_go_on, Network_join, Network_leave, Network_forget, Radio_find_whether_on, Radio_change, Networks_list, Networks_look_around, Networks_follow)
--: Watcher = { began = watching.CallStartedCallback(Call) }
--: Visitor = { NeedsPassword = Optional(Function({ network.NeedsPassword }, {})), Network = Optional(Function({ network.Network }, {})), Radio = Optional(Function({ network.Radio }, {})), Networks = Optional(Function({ network.Networks }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local NeedsPassword_originals = weak_map() --: is(NeedsPassword_originals, Map(network.NeedsPassword, network.NeedsPassword))
local Network_originals = weak_map() --: is(Network_originals, Map(network.Network, network.Network))
local Radio_originals = weak_map() --: is(Radio_originals, Map(network.Radio, network.Radio))
local Networks_originals = weak_map() --: is(Networks_originals, Map(network.Networks, network.Networks))

function kinds.NetworkKind(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(network.NetworkKind, network.NetworkKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NetworkKind(value)
	--: is(value, network.NetworkKind)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Protection(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(network.Protection, network.Protection))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Protection(value)
	--: is(value, network.Protection)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.InIt(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(network.InIt, network.InIt))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.InIt(_)
	--: is(_, network.InIt)
	--: returns(String)
	return "InIt"
end

function kinds.NeedsPassword(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(network.NeedsPassword, network.NeedsPassword))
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
			local given_noted = watching.login.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_go_on(watching.login.unwrap(given), own_told) end, kinds.Joined(watcher), watcher.began, function(result)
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
	return watching.fields("NeedsPassword", watching.field("is_first", watching.boolean_text(value.is_first)))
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
	--: returns(watching.ValueWrapper(network.Joined, network.Joined))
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
	--: returns(watching.ValueWrapper(network.Network, network.Network))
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
			join = watching.wrap_async_function(own_join, kinds.Joined(watcher), watcher.began, function(result)
				local call = { does = "network.Network.join", on = on(), result = result } --: is(call, Network_join)
				return call
			end),
			leave = own_leave and watching.wrap_async_function(own_leave, watching.no_value, watcher.began, function(result)
				local call = { does = "network.Network.leave", on = on(), result = result } --: is(call, Network_leave)
				return call
			end) or nil,
			forget = own_forget and watching.wrap_async_function(own_forget, watching.no_value, watcher.began, function(result)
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
	return watching.fields("Network", watching.field("name", watching.quoted(value.name)) .. watching.field("of_kind", texts.NetworkKind(value.of_kind)) .. watching.field("is_joined", watching.boolean_text(value.is_joined)) .. watching.field("is_known", watching.boolean_text(value.is_known)) .. watching.field("is_in_reach", watching.boolean_text(value.is_in_reach)) .. watching.field("strength", watching.optional_text(watching.number_text)(value.strength)) .. watching.field("protection", texts.Protection(value.protection)))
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
	--: returns(watching.ValueWrapper(network.Radio, network.Radio))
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
			find_whether_on = watching.wrap_async_function(own_find_whether_on, watching.boolean, watcher.began, function(result)
				local call = { does = "network.Radio.find_whether_on", on = on(), result = result } --: is(call, Radio_find_whether_on)
				return call
			end),
			change = function(given, told)
			local given_noted = watching.boolean.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_change(watching.boolean.unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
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
	--: returns(watching.ValueWrapper(network.Networks, network.Networks))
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
			list = watching.wrap_async_function(own_list, watching.list(kinds.Network(watcher)), watcher.began, function(result)
				local call = { does = "network.Networks.list", on = on(), result = result } --: is(call, Networks_list)
				return call
			end),
			look_around = own_look_around and watching.wrap_async_function(own_look_around, watching.no_value, watcher.began, function(result)
				local call = { does = "network.Networks.look_around", on = on(), result = result } --: is(call, Networks_look_around)
				return call
			end) or nil,
			radio = watching.optional(kinds.Radio(watcher)).wrap(value.radio),
			follow = own_follow and watching.observe_subscription(own_follow, watching.list(kinds.Network(watcher)), watcher.began, function(heard)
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
	return watching.fields("Networks", watching.field("radio", watching.optional_text(texts.Radio)(value.radio)))
end
function walks.Networks(value, visitor)
	--: is(value, network.Networks)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Networks
	if take then take(value) end
	watching.walk_optional(walks.Radio)(value.radio, visitor)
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
		watching.walk_result(walks.Joined)(call.result, visitor)
	elseif call.does == "network.Network.join" then
		walks.Network(call.on, visitor)
		watching.walk_result(walks.Joined)(call.result, visitor)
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
		watching.walk_result(watching.walk_list(walks.Network))(call.result, visitor)
	elseif call.does == "network.Networks.look_around" then
		walks.Networks(call.on, visitor)
	else
		walks.Networks(call.on, visitor)
		watching.walk_heard(watching.walk_list(walks.Network))(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "network.NeedsPassword.go_on" then
		return texts.NeedsPassword(call.on) .. ": go_on(" .. watching.login_text(call.given) .. ")" .. watching.result_text(texts.Joined)(call.result)
	elseif call.does == "network.Network.join" then
		return texts.Network(call.on) .. ": join()" .. watching.result_text(texts.Joined)(call.result)
	elseif call.does == "network.Network.leave" then
		return texts.Network(call.on) .. ": leave()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "network.Network.forget" then
		return texts.Network(call.on) .. ": forget()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "network.Radio.find_whether_on" then
		return texts.Radio(call.on) .. ": find_whether_on()" .. watching.result_text(watching.boolean_text)(call.result)
	elseif call.does == "network.Radio.change" then
		return texts.Radio(call.on) .. ": change(" .. watching.boolean_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "network.Networks.list" then
		return texts.Networks(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Network))(call.result)
	elseif call.does == "network.Networks.look_around" then
		return texts.Networks(call.on) .. ": look_around()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.Networks(call.on) .. ": follow()" .. watching.heard_text(watching.list_text(texts.Network))(call.heard)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
