-- From lua/screens/screen_light.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local screen_light = require("screens.screen_light")
local results = require("results")
local watching = require("watching")

--: Contrast_find_share = { does = "screen_light.Contrast.find_share", on = screen_light.Contrast, result = Optional(results.Result(Number)) }
--: Contrast_change = { does = "screen_light.Contrast.change", on = screen_light.Contrast, given = Number, result = Optional(results.Result(results.Nothing)) }
--: ScreenLight_find_brightness = { does = "screen_light.ScreenLight.find_brightness", on = screen_light.ScreenLight, result = Optional(results.Result(Number)) }
--: ScreenLight_change_brightness = { does = "screen_light.ScreenLight.change_brightness", on = screen_light.ScreenLight, given = Number, result = Optional(results.Result(results.Nothing)) }
--: ScreenLight_follow = { does = "screen_light.ScreenLight.follow", on = screen_light.ScreenLight, heard = Optional(watching.Heard(Number)) }
--: ScreenLights_list = { does = "screen_light.ScreenLights.list", on = screen_light.ScreenLights, result = Optional(results.Result(List(screen_light.ScreenLight))) }
--: Call = OneOf(Contrast_find_share, Contrast_change, ScreenLight_find_brightness, ScreenLight_change_brightness, ScreenLight_follow, ScreenLights_list)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Contrast = Optional(Function({ screen_light.Contrast }, {})), ScreenLight = Optional(Function({ screen_light.ScreenLight }, {})), ScreenLights = Optional(Function({ screen_light.ScreenLights }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Contrast_originals = weak_map() --: is(Contrast_originals, Map(screen_light.Contrast, screen_light.Contrast))
local ScreenLight_originals = weak_map() --: is(ScreenLight_originals, Map(screen_light.ScreenLight, screen_light.ScreenLight))
local ScreenLights_originals = weak_map() --: is(ScreenLights_originals, Map(screen_light.ScreenLights, screen_light.ScreenLights))

function kinds.Contrast(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, screen_light.Contrast)
		return Contrast_originals[value] or value
	end
	--: is_function(unwrap, { screen_light.Contrast }, { screen_light.Contrast })
	local function wrap(value)
		--: is(value, screen_light.Contrast)
		local own_find_share = value.find_share
		local own_change = value.change
		local kept = {} --: is(kept, List(screen_light.Contrast))
		local function on() return kept[1] or value end
		local wrapped = {
			find_share = watching.called(own_find_share, watching.number, watcher.began, function(result)
				local call = { does = "screen_light.Contrast.find_share", on = on(), result = result } --: is(call, Contrast_find_share)
				return call
			end),
			change = function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_change(watching.number.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "screen_light.Contrast.change", on = on(), given = given_noted, result = result } --: is(call, Contrast_change)
				return call
			end)(told)
		end,
		} --: is(wrapped, screen_light.Contrast)
		kept[1] = wrapped
		Contrast_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { screen_light.Contrast }, { screen_light.Contrast })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Contrast, { Watcher }, { watching.Kind(screen_light.Contrast, screen_light.Contrast) })
function texts.Contrast(_)
	--: is(_, screen_light.Contrast)
	return "Contrast"
end
function walks.Contrast(value, visitor)
	--: is(value, screen_light.Contrast)
	--: is(visitor, Visitor)
	local take = visitor.Contrast
	if take then take(value) end
end

function kinds.ScreenLight(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, screen_light.ScreenLight)
		return ScreenLight_originals[value] or value
	end
	--: is_function(unwrap, { screen_light.ScreenLight }, { screen_light.ScreenLight })
	local function wrap(value)
		--: is(value, screen_light.ScreenLight)
		local own_find_brightness = value.find_brightness
		local own_change_brightness = value.change_brightness
		local own_follow = value.follow
		local kept = {} --: is(kept, List(screen_light.ScreenLight))
		local function on() return kept[1] or value end
		local wrapped = {
			screen_name = value.screen_name,
			plug_name = value.plug_name,
			find_brightness = watching.called(own_find_brightness, watching.number, watcher.began, function(result)
				local call = { does = "screen_light.ScreenLight.find_brightness", on = on(), result = result } --: is(call, ScreenLight_find_brightness)
				return call
			end),
			change_brightness = function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_change_brightness(watching.number.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "screen_light.ScreenLight.change_brightness", on = on(), given = given_noted, result = result } --: is(call, ScreenLight_change_brightness)
				return call
			end)(told)
		end,
			contrast = watching.optional(kinds.Contrast(watcher)).wrap(value.contrast),
			follow = own_follow and watching.followed(own_follow, watching.number, watcher.began, function(heard)
				local call = { does = "screen_light.ScreenLight.follow", on = on(), heard = heard } --: is(call, ScreenLight_follow)
				return call
			end) or nil,
		} --: is(wrapped, screen_light.ScreenLight)
		kept[1] = wrapped
		ScreenLight_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { screen_light.ScreenLight }, { screen_light.ScreenLight })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.ScreenLight, { Watcher }, { watching.Kind(screen_light.ScreenLight, screen_light.ScreenLight) })
function texts.ScreenLight(value)
	--: is(value, screen_light.ScreenLight)
	return watching.fields("ScreenLight", watching.field("screen_name", watching.quoted(value.screen_name)) .. watching.field("plug_name", watching.optional_text(watching.quoted)(value.plug_name)) .. watching.field("contrast", watching.optional_text(texts.Contrast)(value.contrast)))
end
function walks.ScreenLight(value, visitor)
	--: is(value, screen_light.ScreenLight)
	--: is(visitor, Visitor)
	local take = visitor.ScreenLight
	if take then take(value) end
	watching.walk_optional(walks.Contrast)(value.contrast, visitor)
end

function kinds.ScreenLights(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, screen_light.ScreenLights)
		return ScreenLights_originals[value] or value
	end
	--: is_function(unwrap, { screen_light.ScreenLights }, { screen_light.ScreenLights })
	local function wrap(value)
		--: is(value, screen_light.ScreenLights)
		local own_list = value.list
		local kept = {} --: is(kept, List(screen_light.ScreenLights))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.called(own_list, watching.list(kinds.ScreenLight(watcher)), watcher.began, function(result)
				local call = { does = "screen_light.ScreenLights.list", on = on(), result = result } --: is(call, ScreenLights_list)
				return call
			end),
		} --: is(wrapped, screen_light.ScreenLights)
		kept[1] = wrapped
		ScreenLights_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { screen_light.ScreenLights }, { screen_light.ScreenLights })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.ScreenLights, { Watcher }, { watching.Kind(screen_light.ScreenLights, screen_light.ScreenLights) })
function texts.ScreenLights(_)
	--: is(_, screen_light.ScreenLights)
	return "ScreenLights"
end
function walks.ScreenLights(value, visitor)
	--: is(value, screen_light.ScreenLights)
	--: is(visitor, Visitor)
	local take = visitor.ScreenLights
	if take then take(value) end
end

function M.Contrast(value, watcher)
	--: is(value, screen_light.Contrast)
	--: is(watcher, Watcher)
	return kinds.Contrast(watcher).wrap(value)
end
--: is_function(M.Contrast, { screen_light.Contrast, Watcher }, { screen_light.Contrast })

function M.ScreenLight(value, watcher)
	--: is(value, screen_light.ScreenLight)
	--: is(watcher, Watcher)
	return kinds.ScreenLight(watcher).wrap(value)
end
--: is_function(M.ScreenLight, { screen_light.ScreenLight, Watcher }, { screen_light.ScreenLight })

function M.ScreenLights(value, watcher)
	--: is(value, screen_light.ScreenLights)
	--: is(watcher, Watcher)
	return kinds.ScreenLights(watcher).wrap(value)
end
--: is_function(M.ScreenLights, { screen_light.ScreenLights, Watcher }, { screen_light.ScreenLights })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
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
		watching.walk_result(watching.walk_list(walks.ScreenLight))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "screen_light.Contrast.find_share" then
		return texts.Contrast(call.on) .. ": find_share()" .. watching.result_text(watching.number_text)(call.result)
	elseif call.does == "screen_light.Contrast.change" then
		return texts.Contrast(call.on) .. ": change(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "screen_light.ScreenLight.find_brightness" then
		return texts.ScreenLight(call.on) .. ": find_brightness()" .. watching.result_text(watching.number_text)(call.result)
	elseif call.does == "screen_light.ScreenLight.change_brightness" then
		return texts.ScreenLight(call.on) .. ": change_brightness(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "screen_light.ScreenLight.follow" then
		return texts.ScreenLight(call.on) .. ": follow()" .. watching.heard_text(watching.number_text)(call.heard)
	else
		return texts.ScreenLights(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.ScreenLight))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
