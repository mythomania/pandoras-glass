-- From lua/screens/screen_light.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local screen_light = require("screens.screen_light")
local results = require("results")
local call_observer = require("call_observer")

--: Contrast_find_share = { does = "screen_light.Contrast.find_share", on = screen_light.Contrast, result = Optional(results.Result(Number)) }
--: Contrast_change = { does = "screen_light.Contrast.change", on = screen_light.Contrast, given = Number, result = Optional(results.Result(results.NoValue)) }
--: ScreenLight_find_brightness = { does = "screen_light.ScreenLight.find_brightness", on = screen_light.ScreenLight, result = Optional(results.Result(Number)) }
--: ScreenLight_change_brightness = { does = "screen_light.ScreenLight.change_brightness", on = screen_light.ScreenLight, given = Number, result = Optional(results.Result(results.NoValue)) }
--: ScreenLight_follow = { does = "screen_light.ScreenLight.follow", on = screen_light.ScreenLight, heard = Optional(call_observer.SubscriptionEvent(Number)) }
--: ScreenLights_list = { does = "screen_light.ScreenLights.list", on = screen_light.ScreenLights, result = Optional(results.Result(List(screen_light.ScreenLight))) }
--: Call = OneOf(Contrast_find_share, Contrast_change, ScreenLight_find_brightness, ScreenLight_change_brightness, ScreenLight_follow, ScreenLights_list)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Contrast = Optional(Function({ screen_light.Contrast }, {})), ScreenLight = Optional(Function({ screen_light.ScreenLight }, {})), ScreenLights = Optional(Function({ screen_light.ScreenLights }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Contrast_originals = weak_map() --: is(Contrast_originals, Map(screen_light.Contrast, screen_light.Contrast))
local ScreenLight_originals = weak_map() --: is(ScreenLight_originals, Map(screen_light.ScreenLight, screen_light.ScreenLight))
local ScreenLights_originals = weak_map() --: is(ScreenLights_originals, Map(screen_light.ScreenLights, screen_light.ScreenLights))

function kinds.Contrast(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screen_light.Contrast, screen_light.Contrast))
	local function unwrap(value)
		--: is(value, screen_light.Contrast)
		--: returns(screen_light.Contrast)
		return Contrast_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screen_light.Contrast)
		--: returns(screen_light.Contrast)
		local own_find_share = value.find_share
		local own_change = value.change
		local kept = {} --: is(kept, List(screen_light.Contrast))
		local function on() return kept[1] or value end
		local wrapped = {
			find_share = call_observer.wrap_async_function(own_find_share, call_observer.number_wrapper, watcher.began, function(result)
				local call = { does = "screen_light.Contrast.find_share", on = on(), result = result } --: is(call, Contrast_find_share)
				return call
			end),
			change = function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screen_light.Contrast.change", on = on(), given = given_noted, result = result } --: is(call, Contrast_change)
				return call
			end)(told)
		end,
		} --: is(wrapped, screen_light.Contrast)
		kept[1] = wrapped
		Contrast_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Contrast(_)
	--: is(_, screen_light.Contrast)
	--: returns(String)
	return "Contrast"
end
function walks.Contrast(value, visitor)
	--: is(value, screen_light.Contrast)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Contrast
	if take then take(value) end
end

function kinds.ScreenLight(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screen_light.ScreenLight, screen_light.ScreenLight))
	local function unwrap(value)
		--: is(value, screen_light.ScreenLight)
		--: returns(screen_light.ScreenLight)
		return ScreenLight_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screen_light.ScreenLight)
		--: returns(screen_light.ScreenLight)
		local own_find_brightness = value.find_brightness
		local own_change_brightness = value.change_brightness
		local own_follow = value.follow
		local kept = {} --: is(kept, List(screen_light.ScreenLight))
		local function on() return kept[1] or value end
		local wrapped = {
			screen_name = value.screen_name,
			plug_name = value.plug_name,
			find_brightness = call_observer.wrap_async_function(own_find_brightness, call_observer.number_wrapper, watcher.began, function(result)
				local call = { does = "screen_light.ScreenLight.find_brightness", on = on(), result = result } --: is(call, ScreenLight_find_brightness)
				return call
			end),
			change_brightness = function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change_brightness(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screen_light.ScreenLight.change_brightness", on = on(), given = given_noted, result = result } --: is(call, ScreenLight_change_brightness)
				return call
			end)(told)
		end,
			contrast = call_observer.create_optional_wrapper(kinds.Contrast(watcher)).wrap(value.contrast),
			follow = own_follow and call_observer.observe_subscription(own_follow, call_observer.number_wrapper, watcher.began, function(heard)
				local call = { does = "screen_light.ScreenLight.follow", on = on(), heard = heard } --: is(call, ScreenLight_follow)
				return call
			end) or nil,
		} --: is(wrapped, screen_light.ScreenLight)
		kept[1] = wrapped
		ScreenLight_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ScreenLight(value)
	--: is(value, screen_light.ScreenLight)
	--: returns(String)
	return call_observer.format_record("ScreenLight", call_observer.format_field("screen_name", call_observer.quote_text(value.screen_name)) .. call_observer.format_field("plug_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.plug_name)) .. call_observer.format_field("contrast", call_observer.create_optional_formatter(texts.Contrast)(value.contrast)))
end
function walks.ScreenLight(value, visitor)
	--: is(value, screen_light.ScreenLight)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ScreenLight
	if take then take(value) end
	call_observer.walk_optional(walks.Contrast)(value.contrast, visitor)
end

function kinds.ScreenLights(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screen_light.ScreenLights, screen_light.ScreenLights))
	local function unwrap(value)
		--: is(value, screen_light.ScreenLights)
		--: returns(screen_light.ScreenLights)
		return ScreenLights_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screen_light.ScreenLights)
		--: returns(screen_light.ScreenLights)
		local own_list = value.list
		local kept = {} --: is(kept, List(screen_light.ScreenLights))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.ScreenLight(watcher)), watcher.began, function(result)
				local call = { does = "screen_light.ScreenLights.list", on = on(), result = result } --: is(call, ScreenLights_list)
				return call
			end),
		} --: is(wrapped, screen_light.ScreenLights)
		kept[1] = wrapped
		ScreenLights_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ScreenLights(_)
	--: is(_, screen_light.ScreenLights)
	--: returns(String)
	return "ScreenLights"
end
function walks.ScreenLights(value, visitor)
	--: is(value, screen_light.ScreenLights)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ScreenLights
	if take then take(value) end
end

function M.Contrast(value, watcher)
	--: is(value, screen_light.Contrast)
	--: is(watcher, Watcher)
	--: returns(screen_light.Contrast)
	return kinds.Contrast(watcher).wrap(value)
end

function M.ScreenLight(value, watcher)
	--: is(value, screen_light.ScreenLight)
	--: is(watcher, Watcher)
	--: returns(screen_light.ScreenLight)
	return kinds.ScreenLight(watcher).wrap(value)
end

function M.ScreenLights(value, watcher)
	--: is(value, screen_light.ScreenLights)
	--: is(watcher, Watcher)
	--: returns(screen_light.ScreenLights)
	return kinds.ScreenLights(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "screen_light.Contrast.find_share" then
		walks.Contrast(call.on, visitor)
	elseif call.does == "screen_light.Contrast.change" then
		walks.Contrast(call.on, visitor)
	elseif call.does == "screen_light.ScreenLight.find_brightness" then
		walks.ScreenLight(call.on, visitor)
	elseif call.does == "screen_light.ScreenLight.change_brightness" then
		walks.ScreenLight(call.on, visitor)
	elseif call.does == "screen_light.ScreenLight.follow" then
		walks.ScreenLight(call.on, visitor)
	else
		walks.ScreenLights(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.ScreenLight))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "screen_light.Contrast.find_share" then
		return texts.Contrast(call.on) .. ": find_share()" .. call_observer.create_result_formatter(call_observer.text_from_number)(call.result)
	elseif call.does == "screen_light.Contrast.change" then
		return texts.Contrast(call.on) .. ": change(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screen_light.ScreenLight.find_brightness" then
		return texts.ScreenLight(call.on) .. ": find_brightness()" .. call_observer.create_result_formatter(call_observer.text_from_number)(call.result)
	elseif call.does == "screen_light.ScreenLight.change_brightness" then
		return texts.ScreenLight(call.on) .. ": change_brightness(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screen_light.ScreenLight.follow" then
		return texts.ScreenLight(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(call_observer.text_from_number)(call.heard)
	else
		return texts.ScreenLights(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.ScreenLight))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
