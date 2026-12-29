-- From lua/screens/screens.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local screens = require("screens.screens")
local results = require("results")
local watching = require("watching")

--: Screens_list = { does = "screens.Screens.list", on = screens.Screens, result = Optional(results.Result(List(screens.Screen))) }
--: Screens_arrange = { does = "screens.Screens.arrange", on = screens.Screens, given = List(screens.Placement), result = Optional(results.Result(results.Nothing)) }
--: Screens_check = { does = "screens.Screens.check", on = screens.Screens, given = List(screens.Placement), result = Optional(results.Result(results.Nothing)) }
--: Screens_follow = { does = "screens.Screens.follow", on = screens.Screens, heard = Optional(watching.Heard(List(screens.Screen))) }
--: Screens_change_whether_asleep = { does = "screens.Screens.change_whether_asleep", on = screens.Screens, given = Boolean, result = Optional(results.Result(results.Nothing)) }
--: Trial_keep = { does = "screens.Trial.keep", on = screens.Trial, result = Optional(results.Result(results.Nothing)) }
--: Trial_put_back = { does = "screens.Trial.put_back", on = screens.Trial, result = Optional(results.Result(results.Nothing)) }
--: Call = OneOf(Screens_list, Screens_arrange, Screens_check, Screens_follow, Screens_change_whether_asleep, Trial_keep, Trial_put_back)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Screens = Optional(Function({ screens.Screens }, {})), Trial = Optional(Function({ screens.Trial }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Screens_originals = weak_map() --: is(Screens_originals, Map(screens.Screens, screens.Screens))
local Trial_originals = weak_map() --: is(Trial_originals, Map(screens.Trial, screens.Trial))

function kinds.Turn(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Turn, { Watcher }, { watching.Kind(screens.Turn, screens.Turn) })
function texts.Turn(value)
	--: is(value, screens.Turn)
	return watching.quoted(value)
end

function kinds.Mode(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Mode, { Watcher }, { watching.Kind(screens.Mode, screens.Mode) })
function texts.Mode(value)
	--: is(value, screens.Mode)
	return watching.fields("Mode", watching.field("width_pixels", watching.number_text(value.width_pixels)) .. watching.field("height_pixels", watching.number_text(value.height_pixels)) .. watching.field("refreshes_per_second", watching.number_text(value.refreshes_per_second)))
end

function kinds.Shown(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Shown, { Watcher }, { watching.Kind(screens.Shown, screens.Shown) })
function texts.Shown(value)
	--: is(value, screens.Shown)
	return watching.fields("Shown", watching.field("mode", texts.Mode(value.mode)) .. watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("scale", watching.number_text(value.scale)) .. watching.field("turned", texts.Turn(value.turned)) .. watching.field("is_mirrored", watching.boolean_text(value.is_mirrored)))
end

function kinds.Screen(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Screen, { Watcher }, { watching.Kind(screens.Screen, screens.Screen) })
function texts.Screen(value)
	--: is(value, screens.Screen)
	return watching.fields("Screen", watching.field("name", watching.quoted(value.name)) .. watching.field("model", watching.optional_text(watching.quoted)(value.model)) .. watching.field("width_mm", watching.optional_text(watching.number_text)(value.width_mm)) .. watching.field("height_mm", watching.optional_text(watching.number_text)(value.height_mm)) .. watching.field("modes", watching.list_text(texts.Mode)(value.modes)) .. watching.field("shown", watching.optional_text(texts.Shown)(value.shown)) .. watching.field("is_asleep", watching.optional_text(watching.boolean_text)(value.is_asleep)))
end

function kinds.Placement(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Placement, { Watcher }, { watching.Kind(screens.Placement, screens.Placement) })
function texts.Placement(value)
	--: is(value, screens.Placement)
	return watching.fields("Placement", watching.field("screen", texts.Screen(value.screen)) .. watching.field("shown", watching.optional_text(texts.Shown)(value.shown)))
end

function kinds.Screens(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, screens.Screens)
		return Screens_originals[value] or value
	end
	--: is_function(unwrap, { screens.Screens }, { screens.Screens })
	local function wrap(value)
		--: is(value, screens.Screens)
		local own_list = value.list
		local own_arrange = value.arrange
		local own_check = value.check
		local own_follow = value.follow
		local own_change_whether_asleep = value.change_whether_asleep
		local kept = {} --: is(kept, List(screens.Screens))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.called(own_list, watching.list(kinds.Screen(watcher)), watcher.began, function(result)
				local call = { does = "screens.Screens.list", on = on(), result = result } --: is(call, Screens_list)
				return call
			end),
			arrange = function(given, told)
			local given_noted = watching.list(kinds.Placement(watcher)).note(given)
			return watching.called(function(own_told) return own_arrange(watching.list(kinds.Placement(watcher)).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "screens.Screens.arrange", on = on(), given = given_noted, result = result } --: is(call, Screens_arrange)
				return call
			end)(told)
		end,
			check = own_check and function(given, told)
			local given_noted = watching.list(kinds.Placement(watcher)).note(given)
			return watching.called(function(own_told) return own_check(watching.list(kinds.Placement(watcher)).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "screens.Screens.check", on = on(), given = given_noted, result = result } --: is(call, Screens_check)
				return call
			end)(told)
		end or nil,
			follow = own_follow and watching.followed(own_follow, watching.list(kinds.Screen(watcher)), watcher.began, function(heard)
				local call = { does = "screens.Screens.follow", on = on(), heard = heard } --: is(call, Screens_follow)
				return call
			end) or nil,
			change_whether_asleep = own_change_whether_asleep and function(given, told)
			local given_noted = watching.boolean.note(given)
			return watching.called(function(own_told) return own_change_whether_asleep(watching.boolean.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "screens.Screens.change_whether_asleep", on = on(), given = given_noted, result = result } --: is(call, Screens_change_whether_asleep)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, screens.Screens)
		kept[1] = wrapped
		Screens_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { screens.Screens }, { screens.Screens })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Screens, { Watcher }, { watching.Kind(screens.Screens, screens.Screens) })
function texts.Screens(_)
	--: is(_, screens.Screens)
	return "Screens"
end
function walks.Screens(value, visitor)
	--: is(value, screens.Screens)
	--: is(visitor, Visitor)
	local take = visitor.Screens
	if take then take(value) end
end

function kinds.Trial(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, screens.Trial)
		return Trial_originals[value] or value
	end
	--: is_function(unwrap, { screens.Trial }, { screens.Trial })
	local function wrap(value)
		--: is(value, screens.Trial)
		local own_keep = value.keep
		local own_put_back = value.put_back
		local kept = {} --: is(kept, List(screens.Trial))
		local function on() return kept[1] or value end
		local wrapped = {
			keep = watching.called(own_keep, watching.nothing, watcher.began, function(result)
				local call = { does = "screens.Trial.keep", on = on(), result = result } --: is(call, Trial_keep)
				return call
			end),
			put_back = watching.called(own_put_back, watching.nothing, watcher.began, function(result)
				local call = { does = "screens.Trial.put_back", on = on(), result = result } --: is(call, Trial_put_back)
				return call
			end),
		} --: is(wrapped, screens.Trial)
		kept[1] = wrapped
		Trial_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { screens.Trial }, { screens.Trial })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Trial, { Watcher }, { watching.Kind(screens.Trial, screens.Trial) })
function texts.Trial(_)
	--: is(_, screens.Trial)
	return "Trial"
end
function walks.Trial(value, visitor)
	--: is(value, screens.Trial)
	--: is(visitor, Visitor)
	local take = visitor.Trial
	if take then take(value) end
end

function M.Screens(value, watcher)
	--: is(value, screens.Screens)
	--: is(watcher, Watcher)
	return kinds.Screens(watcher).wrap(value)
end
--: is_function(M.Screens, { screens.Screens, Watcher }, { screens.Screens })

function M.Trial(value, watcher)
	--: is(value, screens.Trial)
	--: is(watcher, Watcher)
	return kinds.Trial(watcher).wrap(value)
end
--: is_function(M.Trial, { screens.Trial, Watcher }, { screens.Trial })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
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
	if call.does == "screens.Screens.list" then
		return texts.Screens(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Screen))(call.result)
	elseif call.does == "screens.Screens.arrange" then
		return texts.Screens(call.on) .. ": arrange(" .. watching.list_text(texts.Placement)(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "screens.Screens.check" then
		return texts.Screens(call.on) .. ": check(" .. watching.list_text(texts.Placement)(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "screens.Screens.follow" then
		return texts.Screens(call.on) .. ": follow()" .. watching.heard_text(watching.list_text(texts.Screen))(call.heard)
	elseif call.does == "screens.Screens.change_whether_asleep" then
		return texts.Screens(call.on) .. ": change_whether_asleep(" .. watching.boolean_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "screens.Trial.keep" then
		return texts.Trial(call.on) .. ": keep()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.Trial(call.on) .. ": put_back()" .. watching.result_text(watching.nothing_text)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
