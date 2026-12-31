-- From lua/screens/screen_light.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local screen_light = require("screens.screen_light")
local results = require("results")
local call_observer = require("call_observer")

--: ContrastControl_read_contrast = { does = "screen_light.ContrastControl.read_contrast", on = screen_light.ContrastControl, result = Optional(results.Result(Number)) }
--: ContrastControl_change_contrast = { does = "screen_light.ContrastControl.change_contrast", on = screen_light.ContrastControl, given = Number, result = Optional(results.Result(results.NoValue)) }
--: BrightnessControl_read_brightness = { does = "screen_light.BrightnessControl.read_brightness", on = screen_light.BrightnessControl, result = Optional(results.Result(Number)) }
--: BrightnessControl_change_brightness = { does = "screen_light.BrightnessControl.change_brightness", on = screen_light.BrightnessControl, given = Number, result = Optional(results.Result(results.NoValue)) }
--: BrightnessControl_subscribe_to_changes = { does = "screen_light.BrightnessControl.subscribe_to_changes", on = screen_light.BrightnessControl, heard = Optional(call_observer.SubscriptionEvent(Number)) }
--: BrightnessControls_list = { does = "screen_light.BrightnessControls.list", on = screen_light.BrightnessControls, result = Optional(results.Result(List(screen_light.BrightnessControl))) }
--: Call = OneOf(ContrastControl_read_contrast, ContrastControl_change_contrast, BrightnessControl_read_brightness, BrightnessControl_change_brightness, BrightnessControl_subscribe_to_changes, BrightnessControls_list)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { ContrastControl = Optional(Function({ screen_light.ContrastControl }, {})), BrightnessControl = Optional(Function({ screen_light.BrightnessControl }, {})), BrightnessControls = Optional(Function({ screen_light.BrightnessControls }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local ContrastControl_originals = weak_map() --: is(ContrastControl_originals, Map(screen_light.ContrastControl, screen_light.ContrastControl))
local BrightnessControl_originals = weak_map() --: is(BrightnessControl_originals, Map(screen_light.BrightnessControl, screen_light.BrightnessControl))
local BrightnessControls_originals = weak_map() --: is(BrightnessControls_originals, Map(screen_light.BrightnessControls, screen_light.BrightnessControls))

function kinds.ContrastControl(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screen_light.ContrastControl, screen_light.ContrastControl))
	local function unwrap(value)
		--: is(value, screen_light.ContrastControl)
		--: returns(screen_light.ContrastControl)
		return ContrastControl_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screen_light.ContrastControl)
		--: returns(screen_light.ContrastControl)
		local own_read_contrast = value.read_contrast
		local own_change_contrast = value.change_contrast
		local kept = {} --: is(kept, List(screen_light.ContrastControl))
		local function on() return kept[1] or value end
		local wrapped = {
			read_contrast = call_observer.wrap_async_function(own_read_contrast, call_observer.number_wrapper, watcher.began, function(result)
				local call = { does = "screen_light.ContrastControl.read_contrast", on = on(), result = result } --: is(call, ContrastControl_read_contrast)
				return call
			end),
			change_contrast = function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change_contrast(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screen_light.ContrastControl.change_contrast", on = on(), given = given_noted, result = result } --: is(call, ContrastControl_change_contrast)
				return call
			end)(told)
		end,
		} --: is(wrapped, screen_light.ContrastControl)
		kept[1] = wrapped
		ContrastControl_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ContrastControl(_)
	--: is(_, screen_light.ContrastControl)
	--: returns(String)
	return "ContrastControl"
end
function walks.ContrastControl(value, visitor)
	--: is(value, screen_light.ContrastControl)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ContrastControl
	if take then take(value) end
end

function kinds.BrightnessControl(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screen_light.BrightnessControl, screen_light.BrightnessControl))
	local function unwrap(value)
		--: is(value, screen_light.BrightnessControl)
		--: returns(screen_light.BrightnessControl)
		return BrightnessControl_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screen_light.BrightnessControl)
		--: returns(screen_light.BrightnessControl)
		local own_read_brightness = value.read_brightness
		local own_change_brightness = value.change_brightness
		local own_subscribe_to_changes = value.subscribe_to_changes
		local kept = {} --: is(kept, List(screen_light.BrightnessControl))
		local function on() return kept[1] or value end
		local wrapped = {
			screen_name = value.screen_name,
			plug_name = value.plug_name,
			read_brightness = call_observer.wrap_async_function(own_read_brightness, call_observer.number_wrapper, watcher.began, function(result)
				local call = { does = "screen_light.BrightnessControl.read_brightness", on = on(), result = result } --: is(call, BrightnessControl_read_brightness)
				return call
			end),
			change_brightness = function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change_brightness(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "screen_light.BrightnessControl.change_brightness", on = on(), given = given_noted, result = result } --: is(call, BrightnessControl_change_brightness)
				return call
			end)(told)
		end,
			contrast_control = call_observer.create_optional_wrapper(kinds.ContrastControl(watcher)).wrap(value.contrast_control),
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, call_observer.number_wrapper, watcher.began, function(heard)
				local call = { does = "screen_light.BrightnessControl.subscribe_to_changes", on = on(), heard = heard } --: is(call, BrightnessControl_subscribe_to_changes)
				return call
			end) or nil,
		} --: is(wrapped, screen_light.BrightnessControl)
		kept[1] = wrapped
		BrightnessControl_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.BrightnessControl(value)
	--: is(value, screen_light.BrightnessControl)
	--: returns(String)
	return call_observer.format_record("BrightnessControl", call_observer.format_field("screen_name", call_observer.quote_text(value.screen_name)) .. call_observer.format_field("plug_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.plug_name)) .. call_observer.format_field("contrast_control", call_observer.create_optional_formatter(texts.ContrastControl)(value.contrast_control)))
end
function walks.BrightnessControl(value, visitor)
	--: is(value, screen_light.BrightnessControl)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.BrightnessControl
	if take then take(value) end
	call_observer.walk_optional(walks.ContrastControl)(value.contrast_control, visitor)
end

function kinds.BrightnessControls(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(screen_light.BrightnessControls, screen_light.BrightnessControls))
	local function unwrap(value)
		--: is(value, screen_light.BrightnessControls)
		--: returns(screen_light.BrightnessControls)
		return BrightnessControls_originals[value] or value
	end
	local function wrap(value)
		--: is(value, screen_light.BrightnessControls)
		--: returns(screen_light.BrightnessControls)
		local own_list = value.list
		local kept = {} --: is(kept, List(screen_light.BrightnessControls))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.BrightnessControl(watcher)), watcher.began, function(result)
				local call = { does = "screen_light.BrightnessControls.list", on = on(), result = result } --: is(call, BrightnessControls_list)
				return call
			end),
		} --: is(wrapped, screen_light.BrightnessControls)
		kept[1] = wrapped
		BrightnessControls_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.BrightnessControls(_)
	--: is(_, screen_light.BrightnessControls)
	--: returns(String)
	return "BrightnessControls"
end
function walks.BrightnessControls(value, visitor)
	--: is(value, screen_light.BrightnessControls)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.BrightnessControls
	if take then take(value) end
end

function M.ContrastControl(value, watcher)
	--: is(value, screen_light.ContrastControl)
	--: is(watcher, Watcher)
	--: returns(screen_light.ContrastControl)
	return kinds.ContrastControl(watcher).wrap(value)
end

function M.BrightnessControl(value, watcher)
	--: is(value, screen_light.BrightnessControl)
	--: is(watcher, Watcher)
	--: returns(screen_light.BrightnessControl)
	return kinds.BrightnessControl(watcher).wrap(value)
end

function M.BrightnessControls(value, watcher)
	--: is(value, screen_light.BrightnessControls)
	--: is(watcher, Watcher)
	--: returns(screen_light.BrightnessControls)
	return kinds.BrightnessControls(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "screen_light.ContrastControl.read_contrast" then
		walks.ContrastControl(call.on, visitor)
	elseif call.does == "screen_light.ContrastControl.change_contrast" then
		walks.ContrastControl(call.on, visitor)
	elseif call.does == "screen_light.BrightnessControl.read_brightness" then
		walks.BrightnessControl(call.on, visitor)
	elseif call.does == "screen_light.BrightnessControl.change_brightness" then
		walks.BrightnessControl(call.on, visitor)
	elseif call.does == "screen_light.BrightnessControl.subscribe_to_changes" then
		walks.BrightnessControl(call.on, visitor)
	else
		walks.BrightnessControls(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.BrightnessControl))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "screen_light.ContrastControl.read_contrast" then
		return texts.ContrastControl(call.on) .. ": read_contrast()" .. call_observer.create_result_formatter(call_observer.text_from_number)(call.result)
	elseif call.does == "screen_light.ContrastControl.change_contrast" then
		return texts.ContrastControl(call.on) .. ": change_contrast(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screen_light.BrightnessControl.read_brightness" then
		return texts.BrightnessControl(call.on) .. ": read_brightness()" .. call_observer.create_result_formatter(call_observer.text_from_number)(call.result)
	elseif call.does == "screen_light.BrightnessControl.change_brightness" then
		return texts.BrightnessControl(call.on) .. ": change_brightness(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "screen_light.BrightnessControl.subscribe_to_changes" then
		return texts.BrightnessControl(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(call_observer.text_from_number)(call.heard)
	else
		return texts.BrightnessControls(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.BrightnessControl))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
