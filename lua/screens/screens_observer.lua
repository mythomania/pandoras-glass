-- From lua/screens/screens.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local screens = require("screens.screens")
local results = require("results")
local call_observer = require("call_observer")

--: Screens_list = { does = "screens.Screens.list", on = screens.Screens, result = Optional(results.Result(List(screens.Screen))) }
--: Screens_arrange = { does = "screens.Screens.arrange", on = screens.Screens, given = List(screens.Placement), result = Optional(results.Result(results.NoValue)) }
--: Screens_check = { does = "screens.Screens.check", on = screens.Screens, given = List(screens.Placement), result = Optional(results.Result(results.NoValue)) }
--: Screens_follow = { does = "screens.Screens.follow", on = screens.Screens, heard = Optional(call_observer.SubscriptionEvent(List(screens.Screen))) }
--: Screens_change_whether_asleep = { does = "screens.Screens.change_whether_asleep", on = screens.Screens, given = Boolean, result = Optional(results.Result(results.NoValue)) }
--: Trial_keep = { does = "screens.Trial.keep", on = screens.Trial, result = Optional(results.Result(results.NoValue)) }
--: Trial_put_back = { does = "screens.Trial.put_back", on = screens.Trial, result = Optional(results.Result(results.NoValue)) }
--: Call = OneOf(Screens_list, Screens_arrange, Screens_check, Screens_follow, Screens_change_whether_asleep, Trial_keep, Trial_put_back)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Screens = Optional(Function({ screens.Screens }, {})), Trial = Optional(Function({ screens.Trial }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Screens_originals = weak_map() --: is(Screens_originals, Map(screens.Screens, screens.Screens))
local Trial_originals = weak_map() --: is(Trial_originals, Map(screens.Trial, screens.Trial))

function kinds.Turn(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.Turn, screens.Turn))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Turn(value)
	--: is(value, screens.Turn)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Mode(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.Mode, screens.Mode))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Mode(value)
	--: is(value, screens.Mode)
	--: returns(String)
	return call_observer.format_record("Mode", call_observer.format_field("width_pixels", call_observer.text_from_number(value.width_pixels)) .. call_observer.format_field("height_pixels", call_observer.text_from_number(value.height_pixels)) .. call_observer.format_field("refreshes_per_second", call_observer.text_from_number(value.refreshes_per_second)))
end

function kinds.Shown(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.Shown, screens.Shown))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Shown(value)
	--: is(value, screens.Shown)
	--: returns(String)
	return call_observer.format_record("Shown", call_observer.format_field("mode", texts.Mode(value.mode)) .. call_observer.format_field("x", call_observer.text_from_number(value.x)) .. call_observer.format_field("y", call_observer.text_from_number(value.y)) .. call_observer.format_field("scale", call_observer.text_from_number(value.scale)) .. call_observer.format_field("turned", texts.Turn(value.turned)) .. call_observer.format_field("is_mirrored", call_observer.text_from_boolean(value.is_mirrored)))
end

function kinds.Screen(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.Screen, screens.Screen))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Screen(value)
	--: is(value, screens.Screen)
	--: returns(String)
	return call_observer.format_record("Screen", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("model", call_observer.create_optional_formatter(call_observer.quote_text)(value.model)) .. call_observer.format_field("width_mm", call_observer.create_optional_formatter(call_observer.text_from_number)(value.width_mm)) .. call_observer.format_field("height_mm", call_observer.create_optional_formatter(call_observer.text_from_number)(value.height_mm)) .. call_observer.format_field("modes", call_observer.create_list_formatter(texts.Mode)(value.modes)) .. call_observer.format_field("shown", call_observer.create_optional_formatter(texts.Shown)(value.shown)) .. call_observer.format_field("is_asleep", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_asleep)))
end

function kinds.Placement(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(screens.Placement, screens.Placement))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Placement(value)
	--: is(value, screens.Placement)
	--: returns(String)
	return call_observer.format_record("Placement", call_observer.format_field("screen", texts.Screen(value.screen)) .. call_observer.format_field("shown", call_observer.create_optional_formatter(texts.Shown)(value.shown)))
end

function kinds.Screens(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screens.Screens, screens.Screens))
	local function unwrap(value)
		--: is(value, screens.Screens)
		--: returns(screens.Screens)
		return Screens_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screens.Screens)
		--: returns(screens.Screens)
		local own_list = value.list
		local own_arrange = value.arrange
		local own_check = value.check
		local own_follow = value.follow
		local own_change_whether_asleep = value.change_whether_asleep
		local kept = {} --: is(kept, List(screens.Screens))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.Screen(watcher)), watcher.began, function(result)
				local call = { does = "screens.Screens.list", on = on(), result = result } --: is(call, Screens_list)
				return call
			end),
			arrange = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.Placement(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_arrange(call_observer.create_list_wrapper(kinds.Placement(watcher)).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.Screens.arrange", on = on(), given = given_noted, result = result } --: is(call, Screens_arrange)
				return call
			end)(told)
		end,
			check = own_check and function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.Placement(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_check(call_observer.create_list_wrapper(kinds.Placement(watcher)).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.Screens.check", on = on(), given = given_noted, result = result } --: is(call, Screens_check)
				return call
			end)(told)
		end or nil,
			follow = own_follow and call_observer.observe_subscription(own_follow, call_observer.create_list_wrapper(kinds.Screen(watcher)), watcher.began, function(heard)
				local call = { does = "screens.Screens.follow", on = on(), heard = heard } --: is(call, Screens_follow)
				return call
			end) or nil,
			change_whether_asleep = own_change_whether_asleep and function(given, told)
			local given_noted = call_observer.boolean_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change_whether_asleep(call_observer.boolean_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.Screens.change_whether_asleep", on = on(), given = given_noted, result = result } --: is(call, Screens_change_whether_asleep)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, screens.Screens)
		kept[1] = wrapped
		Screens_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Screens(_)
	--: is(_, screens.Screens)
	--: returns(String)
	return "Screens"
end
function walks.Screens(value, visitor)
	--: is(value, screens.Screens)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Screens
	if take then take(value) end
end

function kinds.Trial(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screens.Trial, screens.Trial))
	local function unwrap(value)
		--: is(value, screens.Trial)
		--: returns(screens.Trial)
		return Trial_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screens.Trial)
		--: returns(screens.Trial)
		local own_keep = value.keep
		local own_put_back = value.put_back
		local kept = {} --: is(kept, List(screens.Trial))
		local function on() return kept[1] or value end
		local wrapped = {
			keep = call_observer.wrap_async_function(own_keep, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.Trial.keep", on = on(), result = result } --: is(call, Trial_keep)
				return call
			end),
			put_back = call_observer.wrap_async_function(own_put_back, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screens.Trial.put_back", on = on(), result = result } --: is(call, Trial_put_back)
				return call
			end),
		} --: is(wrapped, screens.Trial)
		kept[1] = wrapped
		Trial_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Trial(_)
	--: is(_, screens.Trial)
	--: returns(String)
	return "Trial"
end
function walks.Trial(value, visitor)
	--: is(value, screens.Trial)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Trial
	if take then take(value) end
end

function M.Screens(value, watcher)
	--: is(value, screens.Screens)
	--: is(watcher, Watcher)
	--: returns(screens.Screens)
	return kinds.Screens(watcher).wrap(value)
end

function M.Trial(value, watcher)
	--: is(value, screens.Trial)
	--: is(watcher, Watcher)
	--: returns(screens.Trial)
	return kinds.Trial(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "screens.Screens.list" then
		walks.Screens(call.on, visitor)
	elseif call.does == "screens.Screens.arrange" then
		walks.Screens(call.on, visitor)
	elseif call.does == "screens.Screens.check" then
		walks.Screens(call.on, visitor)
	elseif call.does == "screens.Screens.follow" then
		walks.Screens(call.on, visitor)
	elseif call.does == "screens.Screens.change_whether_asleep" then
		walks.Screens(call.on, visitor)
	elseif call.does == "screens.Trial.keep" then
		walks.Trial(call.on, visitor)
	else
		walks.Trial(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "screens.Screens.list" then
		return texts.Screens(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Screen))(call.result)
	elseif call.does == "screens.Screens.arrange" then
		return texts.Screens(call.on) .. ": arrange(" .. call_observer.create_list_formatter(texts.Placement)(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screens.Screens.check" then
		return texts.Screens(call.on) .. ": check(" .. call_observer.create_list_formatter(texts.Placement)(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screens.Screens.follow" then
		return texts.Screens(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(call_observer.create_list_formatter(texts.Screen))(call.heard)
	elseif call.does == "screens.Screens.change_whether_asleep" then
		return texts.Screens(call.on) .. ": change_whether_asleep(" .. call_observer.text_from_boolean(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screens.Trial.keep" then
		return texts.Trial(call.on) .. ": keep()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	else
		return texts.Trial(call.on) .. ": put_back()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
