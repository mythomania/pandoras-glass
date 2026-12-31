-- From lua/screens/screens.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local screens = require("screens.screens")
local results = require("results")
local call_observer = require("call_observer")

--: ScreenManager_list = { does = "screens.ScreenManager.list", on = screens.ScreenManager, result = Optional(results.Result(List(screens.Screen))) }
--: ScreenManager_arrange = { does = "screens.ScreenManager.arrange", on = screens.ScreenManager, given = List(screens.ScreenPlacement), result = Optional(results.Result(results.NoValue)) }
--: ScreenManager_check_arrangement = { does = "screens.ScreenManager.check_arrangement", on = screens.ScreenManager, given = List(screens.ScreenPlacement), result = Optional(results.Result(results.NoValue)) }
--: ScreenManager_subscribe_to_changes = { does = "screens.ScreenManager.subscribe_to_changes", on = screens.ScreenManager, heard = Optional(call_observer.SubscriptionEvent(List(screens.Screen))) }
--: ScreenManager_set_asleep = { does = "screens.ScreenManager.set_asleep", on = screens.ScreenManager, given = Boolean, result = Optional(results.Result(results.NoValue)) }
--: TemporaryArrangement_keep = { does = "screens.TemporaryArrangement.keep", on = screens.TemporaryArrangement, result = Optional(results.Result(results.NoValue)) }
--: TemporaryArrangement_restore = { does = "screens.TemporaryArrangement.restore", on = screens.TemporaryArrangement, result = Optional(results.Result(results.NoValue)) }
--: Call = OneOf(ScreenManager_list, ScreenManager_arrange, ScreenManager_check_arrangement, ScreenManager_subscribe_to_changes, ScreenManager_set_asleep, TemporaryArrangement_keep, TemporaryArrangement_restore)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { ScreenManager = Optional(Function({ screens.ScreenManager }, {})), TemporaryArrangement = Optional(Function({ screens.TemporaryArrangement }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local ScreenManager_originals = weak_map() --: is(ScreenManager_originals, Map(screens.ScreenManager, screens.ScreenManager))
local TemporaryArrangement_originals = weak_map() --: is(TemporaryArrangement_originals, Map(screens.TemporaryArrangement, screens.TemporaryArrangement))

function kinds.ScreenRotation(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.ScreenRotation, screens.ScreenRotation))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ScreenRotation(value)
	--: is(value, screens.ScreenRotation)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.DisplayMode(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.DisplayMode, screens.DisplayMode))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.DisplayMode(value)
	--: is(value, screens.DisplayMode)
	--: returns(String)
	return call_observer.format_record("DisplayMode", call_observer.format_field("width_pixels", call_observer.text_from_number(value.width_pixels)) .. call_observer.format_field("height_pixels", call_observer.text_from_number(value.height_pixels)) .. call_observer.format_field("refresh_rate_hertz", call_observer.text_from_number(value.refresh_rate_hertz)))
end

function kinds.ScreenOn(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.ScreenOn, screens.ScreenOn))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ScreenOn(value)
	--: is(value, screens.ScreenOn)
	--: returns(String)
	return call_observer.format_record("ScreenOn", call_observer.format_field("mode", texts.DisplayMode(value.mode)) .. call_observer.format_field("x", call_observer.text_from_number(value.x)) .. call_observer.format_field("y", call_observer.text_from_number(value.y)) .. call_observer.format_field("scale", call_observer.text_from_number(value.scale)) .. call_observer.format_field("clockwise_rotation", texts.ScreenRotation(value.clockwise_rotation)) .. call_observer.format_field("is_mirrored", call_observer.text_from_boolean(value.is_mirrored)))
end

function kinds.ScreenOff(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.ScreenOff, screens.ScreenOff))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ScreenOff(_)
	--: is(_, screens.ScreenOff)
	--: returns(String)
	return "ScreenOff"
end

function kinds.ScreenConfiguration(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.ScreenConfiguration, screens.ScreenConfiguration))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ScreenConfiguration(value)
	--: is(value, screens.ScreenConfiguration)
	--: returns(String)
		if value.discriminator == "off" then return texts.ScreenOff(value)
		else return texts.ScreenOn(value) end
end

function kinds.Screen(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.Screen, screens.Screen))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Screen(value)
	--: is(value, screens.Screen)
	--: returns(String)
	return call_observer.format_record("Screen", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("model", call_observer.create_optional_formatter(call_observer.quote_text)(value.model)) .. call_observer.format_field("width_mm", call_observer.create_optional_formatter(call_observer.text_from_number)(value.width_mm)) .. call_observer.format_field("height_mm", call_observer.create_optional_formatter(call_observer.text_from_number)(value.height_mm)) .. call_observer.format_field("modes", call_observer.create_list_formatter(texts.DisplayMode)(value.modes)) .. call_observer.format_field("configuration", texts.ScreenConfiguration(value.configuration)) .. call_observer.format_field("is_asleep", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_asleep)))
end

function kinds.ScreenPlacement(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.ScreenPlacement, screens.ScreenPlacement))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ScreenPlacement(value)
	--: is(value, screens.ScreenPlacement)
	--: returns(String)
	return call_observer.format_record("ScreenPlacement", call_observer.format_field("screen", texts.Screen(value.screen)) .. call_observer.format_field("configuration", texts.ScreenConfiguration(value.configuration)))
end

function kinds.ScreenManager(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screens.ScreenManager, screens.ScreenManager))
	local function unwrap(value)
		--: is(value, screens.ScreenManager)
		--: returns(screens.ScreenManager)
		return ScreenManager_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screens.ScreenManager)
		--: returns(screens.ScreenManager)
		local own_list = value.list
		local own_arrange = value.arrange
		local own_check_arrangement = value.check_arrangement
		local own_subscribe_to_changes = value.subscribe_to_changes
		local own_set_asleep = value.set_asleep
		local kept = {} --: is(kept, List(screens.ScreenManager))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.Screen(watcher)), watcher.began, function(result)
				local call = { does = "screens.ScreenManager.list", on = on(), result = result } --: is(call, ScreenManager_list)
				return call
			end),
			arrange = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.ScreenPlacement(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_arrange(call_observer.create_list_wrapper(kinds.ScreenPlacement(watcher)).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.ScreenManager.arrange", on = on(), given = given_noted, result = result } --: is(call, ScreenManager_arrange)
				return call
			end)(told)
		end,
			check_arrangement = own_check_arrangement and function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.ScreenPlacement(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_check_arrangement(call_observer.create_list_wrapper(kinds.ScreenPlacement(watcher)).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.ScreenManager.check_arrangement", on = on(), given = given_noted, result = result } --: is(call, ScreenManager_check_arrangement)
				return call
			end)(told)
		end or nil,
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, call_observer.create_list_wrapper(kinds.Screen(watcher)), watcher.began, function(heard)
				local call = { does = "screens.ScreenManager.subscribe_to_changes", on = on(), heard = heard } --: is(call, ScreenManager_subscribe_to_changes)
				return call
			end) or nil,
			set_asleep = own_set_asleep and function(given, told)
			local given_noted = call_observer.boolean_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_asleep(call_observer.boolean_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.ScreenManager.set_asleep", on = on(), given = given_noted, result = result } --: is(call, ScreenManager_set_asleep)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, screens.ScreenManager)
		kept[1] = wrapped
		ScreenManager_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ScreenManager(_)
	--: is(_, screens.ScreenManager)
	--: returns(String)
	return "ScreenManager"
end
function walks.ScreenManager(value, visitor)
	--: is(value, screens.ScreenManager)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ScreenManager
	if take then take(value) end
end

function kinds.TemporaryArrangement(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screens.TemporaryArrangement, screens.TemporaryArrangement))
	local function unwrap(value)
		--: is(value, screens.TemporaryArrangement)
		--: returns(screens.TemporaryArrangement)
		return TemporaryArrangement_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screens.TemporaryArrangement)
		--: returns(screens.TemporaryArrangement)
		local own_keep = value.keep
		local own_restore = value.restore
		local kept = {} --: is(kept, List(screens.TemporaryArrangement))
		local function on() return kept[1] or value end
		local wrapped = {
			keep = call_observer.wrap_async_function(own_keep, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.TemporaryArrangement.keep", on = on(), result = result } --: is(call, TemporaryArrangement_keep)
				return call
			end),
			restore = call_observer.wrap_async_function(own_restore, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.TemporaryArrangement.restore", on = on(), result = result } --: is(call, TemporaryArrangement_restore)
				return call
			end),
		} --: is(wrapped, screens.TemporaryArrangement)
		kept[1] = wrapped
		TemporaryArrangement_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.TemporaryArrangement(_)
	--: is(_, screens.TemporaryArrangement)
	--: returns(String)
	return "TemporaryArrangement"
end
function walks.TemporaryArrangement(value, visitor)
	--: is(value, screens.TemporaryArrangement)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.TemporaryArrangement
	if take then take(value) end
end

function M.ScreenManager(value, watcher)
	--: is(value, screens.ScreenManager)
	--: is(watcher, Watcher)
	--: returns(screens.ScreenManager)
	return kinds.ScreenManager(watcher).wrap(value)
end

function M.TemporaryArrangement(value, watcher)
	--: is(value, screens.TemporaryArrangement)
	--: is(watcher, Watcher)
	--: returns(screens.TemporaryArrangement)
	return kinds.TemporaryArrangement(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "screens.ScreenManager.list" then
		walks.ScreenManager(call.on, visitor)
	elseif call.does == "screens.ScreenManager.arrange" then
		walks.ScreenManager(call.on, visitor)
	elseif call.does == "screens.ScreenManager.check_arrangement" then
		walks.ScreenManager(call.on, visitor)
	elseif call.does == "screens.ScreenManager.subscribe_to_changes" then
		walks.ScreenManager(call.on, visitor)
	elseif call.does == "screens.ScreenManager.set_asleep" then
		walks.ScreenManager(call.on, visitor)
	elseif call.does == "screens.TemporaryArrangement.keep" then
		walks.TemporaryArrangement(call.on, visitor)
	else
		walks.TemporaryArrangement(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "screens.ScreenManager.list" then
		return texts.ScreenManager(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Screen))(call.result)
	elseif call.does == "screens.ScreenManager.arrange" then
		return texts.ScreenManager(call.on) .. ": arrange(" .. call_observer.create_list_formatter(texts.ScreenPlacement)(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screens.ScreenManager.check_arrangement" then
		return texts.ScreenManager(call.on) .. ": check_arrangement(" .. call_observer.create_list_formatter(texts.ScreenPlacement)(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screens.ScreenManager.subscribe_to_changes" then
		return texts.ScreenManager(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(call_observer.create_list_formatter(texts.Screen))(call.heard)
	elseif call.does == "screens.ScreenManager.set_asleep" then
		return texts.ScreenManager(call.on) .. ": set_asleep(" .. call_observer.text_from_boolean(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screens.TemporaryArrangement.keep" then
		return texts.TemporaryArrangement(call.on) .. ": keep()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	else
		return texts.TemporaryArrangement(call.on) .. ": restore()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
