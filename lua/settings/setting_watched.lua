-- From lua/settings/setting.lua. Made by tools/watched/write.lua: don't change it here.
local setting = require("settings.setting")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Place_originals = weak_map() --: is(Place_originals, Map(setting.Place, setting.Place))
local Setting_originals = weak_map() --: is(Setting_originals, Map(setting.Setting, setting.Setting))
local Settings_originals = weak_map() --: is(Settings_originals, Map(setting.Settings, setting.Settings))

function kinds.YesOrNoValue(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.YesOrNoValue)
		return "YesOrNoValue { yes = " .. watching.boolean.describe(value.yes) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.YesOrNoValue, { Watcher }, { watching.Kind(setting.YesOrNoValue) })

function kinds.NumberValue(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.NumberValue)
		return "NumberValue { number = " .. watching.number.describe(value.number) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.NumberValue, { Watcher }, { watching.Kind(setting.NumberValue) })

function kinds.TextValue(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.TextValue)
		return "TextValue { text = " .. watching.text(watcher, "TextValue.text").describe(value.text) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.TextValue, { Watcher }, { watching.Kind(setting.TextValue) })

function kinds.TextsValue(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.TextsValue)
		return "TextsValue { texts = " .. watching.list(watching.text(watcher, "TextsValue.texts")).describe(value.texts) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.TextsValue, { Watcher }, { watching.Kind(setting.TextsValue) })

function kinds.OtherValue(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.OtherValue)
		return "OtherValue { written = " .. watching.text(watcher, "OtherValue.written").describe(value.written) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.OtherValue, { Watcher }, { watching.Kind(setting.OtherValue) })

function kinds.Value(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, setting.Value)
		if value.is == "yes or no" then return kinds.YesOrNoValue(watcher).describe(value)
		elseif value.is == "number" then return kinds.NumberValue(watcher).describe(value)
		elseif value.is == "text" then return kinds.TextValue(watcher).describe(value)
		elseif value.is == "texts" then return kinds.TextsValue(watcher).describe(value)
		else return kinds.OtherValue(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, setting.Value)
		if value.is == "yes or no" then return kinds.YesOrNoValue(watcher).wrap(value)
		elseif value.is == "number" then return kinds.NumberValue(watcher).wrap(value)
		elseif value.is == "text" then return kinds.TextValue(watcher).wrap(value)
		elseif value.is == "texts" then return kinds.TextsValue(watcher).wrap(value)
		else return kinds.OtherValue(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, setting.Value)
		if value.is == "yes or no" then return kinds.YesOrNoValue(watcher).unwrap(value)
		elseif value.is == "number" then return kinds.NumberValue(watcher).unwrap(value)
		elseif value.is == "text" then return kinds.TextValue(watcher).unwrap(value)
		elseif value.is == "texts" then return kinds.TextsValue(watcher).unwrap(value)
		else return kinds.OtherValue(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Value, { Watcher }, { watching.Kind(setting.Value) })

function kinds.AllowedYesOrNo(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "AllowedYesOrNo"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.AllowedYesOrNo, { Watcher }, { watching.Kind(setting.AllowedYesOrNo) })

function kinds.AllowedNumber(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.AllowedNumber)
		return "AllowedNumber { least = " .. watching.optional(watching.number).describe(value.least) .. ", most = " .. watching.optional(watching.number).describe(value.most) .. ", is_whole = " .. watching.boolean.describe(value.is_whole) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.AllowedNumber, { Watcher }, { watching.Kind(setting.AllowedNumber) })

function kinds.AllowedChoice(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.AllowedChoice)
		return "AllowedChoice { choices = " .. watching.list(watching.text(watcher, "AllowedChoice.choices")).describe(value.choices) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.AllowedChoice, { Watcher }, { watching.Kind(setting.AllowedChoice) })

function kinds.AllowedText(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "AllowedText"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.AllowedText, { Watcher }, { watching.Kind(setting.AllowedText) })

function kinds.AllowedTexts(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.AllowedTexts)
		return "AllowedTexts { choices = " .. watching.optional(watching.list(watching.text(watcher, "AllowedTexts.choices"))).describe(value.choices) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.AllowedTexts, { Watcher }, { watching.Kind(setting.AllowedTexts) })

function kinds.AllowedAnything(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "AllowedAnything"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.AllowedAnything, { Watcher }, { watching.Kind(setting.AllowedAnything) })

function kinds.Allowed(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, setting.Allowed)
		if value.is == "yes or no" then return kinds.AllowedYesOrNo(watcher).describe(value)
		elseif value.is == "number" then return kinds.AllowedNumber(watcher).describe(value)
		elseif value.is == "choice" then return kinds.AllowedChoice(watcher).describe(value)
		elseif value.is == "text" then return kinds.AllowedText(watcher).describe(value)
		elseif value.is == "texts" then return kinds.AllowedTexts(watcher).describe(value)
		else return kinds.AllowedAnything(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, setting.Allowed)
		if value.is == "yes or no" then return kinds.AllowedYesOrNo(watcher).wrap(value)
		elseif value.is == "number" then return kinds.AllowedNumber(watcher).wrap(value)
		elseif value.is == "choice" then return kinds.AllowedChoice(watcher).wrap(value)
		elseif value.is == "text" then return kinds.AllowedText(watcher).wrap(value)
		elseif value.is == "texts" then return kinds.AllowedTexts(watcher).wrap(value)
		else return kinds.AllowedAnything(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, setting.Allowed)
		if value.is == "yes or no" then return kinds.AllowedYesOrNo(watcher).unwrap(value)
		elseif value.is == "number" then return kinds.AllowedNumber(watcher).unwrap(value)
		elseif value.is == "choice" then return kinds.AllowedChoice(watcher).unwrap(value)
		elseif value.is == "text" then return kinds.AllowedText(watcher).unwrap(value)
		elseif value.is == "texts" then return kinds.AllowedTexts(watcher).unwrap(value)
		else return kinds.AllowedAnything(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Allowed, { Watcher }, { watching.Kind(setting.Allowed) })

function kinds.Moment(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, setting.Moment)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, setting.Moment)
		return value
	end, unwrap = function(value)
		--: is(value, setting.Moment)
		return value
	end }
end
--: is_function(kinds.Moment, { Watcher }, { watching.Kind(setting.Moment) })

function kinds.Changed(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.Changed)
		return "Changed { takes_effect = " .. kinds.Moment(watcher).describe(value.takes_effect) .. ", is_overruled = " .. watching.boolean.describe(value.is_overruled) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Changed, { Watcher }, { watching.Kind(setting.Changed) })

function kinds.Place(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.Place)
		return "Place { name = " .. watching.text(watcher, "Place.name").describe(value.name) .. ", value = " .. watching.optional(kinds.Value(watcher)).describe(value.value) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, setting.Place)
		return Place_originals[value] or value
	end, wrap = function(value)
		--: is(value, setting.Place)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			value = value.value,
			change = value.change and watching.called_with(watcher, on, "change", value.change, kinds.Value(watcher), kinds.Changed(watcher)) or nil,
			forget = value.forget and watching.called(watcher, on, "forget", value.forget, kinds.Changed(watcher)) or nil,
		} --: is(wrapped, setting.Place)
		Place_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Place, { Watcher }, { watching.Kind(setting.Place) })

function kinds.State(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.State)
		return "State { in_effect = " .. watching.optional(kinds.Value(watcher)).describe(value.in_effect) .. ", default = " .. watching.optional(kinds.Value(watcher)).describe(value.default) .. ", places = " .. watching.list(kinds.Place(watcher)).describe(value.places) .. ", comes_from = " .. watching.optional(kinds.Place(watcher)).describe(value.comes_from) .. ", waits_for = " .. watching.optional(kinds.Moment(watcher)).describe(value.waits_for) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, setting.State)
		return { in_effect = value.in_effect, default = value.default, places = watching.list(kinds.Place(watcher)).unwrap(value.places), comes_from = watching.optional(kinds.Place(watcher)).unwrap(value.comes_from), waits_for = value.waits_for }
	end, wrap = function(value)
		--: is(value, setting.State)
		return {
			in_effect = value.in_effect,
			default = value.default,
			places = watching.list(kinds.Place(watcher)).wrap(value.places),
			comes_from = watching.optional(kinds.Place(watcher)).wrap(value.comes_from),
			waits_for = value.waits_for,
		}
	end }
end
--: is_function(kinds.State, { Watcher }, { watching.Kind(setting.State) })

function kinds.Setting(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, setting.Setting)
		return "Setting { name = " .. watching.text(watcher, "Setting.name").describe(value.name) .. ", about = " .. watching.optional(watching.text(watcher, "Setting.about")).describe(value.about) .. ", allowed = " .. kinds.Allowed(watcher).describe(value.allowed) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, setting.Setting)
		return Setting_originals[value] or value
	end, wrap = function(value)
		--: is(value, setting.Setting)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			about = value.about,
			allowed = value.allowed,
			find_state = watching.called(watcher, on, "find_state", value.find_state, kinds.State(watcher)),
			change = watching.called_with(watcher, on, "change", value.change, kinds.Value(watcher), kinds.Changed(watcher)),
			reset = watching.called(watcher, on, "reset", value.reset, kinds.Changed(watcher)),
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, kinds.State(watcher)) or nil,
		} --: is(wrapped, setting.Setting)
		Setting_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Setting, { Watcher }, { watching.Kind(setting.Setting) })

function kinds.Settings(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Settings"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, setting.Settings)
		return Settings_originals[value] or value
	end, wrap = function(value)
		--: is(value, setting.Settings)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.part(watcher, on, "list's list_more", kinds.Setting(watcher))),
		} --: is(wrapped, setting.Settings)
		Settings_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Settings, { Watcher }, { watching.Kind(setting.Settings) })

function M.Settings(value, watcher)
	--: is(value, setting.Settings)
	--: is(watcher, Watcher)
	return kinds.Settings(watcher).wrap(value)
end
--: is_function(M.Settings, { setting.Settings, Watcher }, { setting.Settings })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
