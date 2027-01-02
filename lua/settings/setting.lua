-- The settings of a program or of the system.
--
--   Settings:
--     list(told): all that are known
--   Setting:
--     name: as its program calls it. about: what it does, for people, nil if nobody says so
--     allowed: what it can be
--     find_state(told): what it is now, and why
--     change(value, told): for whoever uses this, in the place where the person's own choice goes. If it isn't allowed, it fails and nothing is changed
--     reset(told): takes the person's own choice away, so that what is below counts, in the end the default. done if there was none
--     follow(follower): each new State. nil if it can only be looked at again
--   State: three things that needn't agree:
--     in_effect: what the program goes by now. nil if nobody can say, as when it can't be asked. default: nil if nobody knows it
--     places: where it can be set, the one that counts most first, with what is there
--     comes_from: the one of them that decides, nil if it's the default or if nobody knows
--     waits_for: what has to happen until what is set is in effect, nil if it is already or if nobody knows
--   Place: name: for people, such as "for everybody on this computer". change and forget: nil if whoever uses this may not. What is set here is only in effect if
--     none that counts more has a value
--   Changed: takes_effect: when. is_overruled: whether a place that counts more has another value, so that this changes nothing for now
--   Value: "other": something that has no place here, as its program writes it. It can be shown and set as it was
--   Allowed: "number": least, most: nil without a limit. "choice": its values are "text". "anything": nobody says what is possible: it's only found out by trying
--
--   settings.find(list, name, told) -> a Running: the Setting of that name, or it fails
--   settings.problem_of(value, allowed) -> why that isn't allowed, or nil. For impls
--   settings.same(a, b) -> whether two values are the same
--   settings.changed(takes_effect, is_overruled) -> a Done. For impls
--   settings.as_yes_or_no(setting), as_number, as_text, as_texts -> the setting for code that knows what it is: change takes a Boolean and so on, and
--     find_value tells it: what is in effect, or else what is set. nil if the setting is of another kind
local results = require("results")

local M = {}

--: local Running = results.Operation
--: YesOrNoValue = { discriminator = "yes or no", yes = Boolean }
--: NumberValue = { discriminator = "number", number = Number }
--: TextValue = { discriminator = "text", text = results.Content(String) }
--: TextsValue = { discriminator = "texts", texts = List(results.Content(String)) }
--: OtherValue = { discriminator = "other", written = results.Content(String) }
--: Value = OneOf(YesOrNoValue, NumberValue, TextValue, TextsValue, OtherValue)
--: AllowedYesOrNo = { discriminator = "yes or no" }
--: AllowedNumber = { discriminator = "number", least = Optional(Number), most = Optional(Number), is_whole = Boolean }
--: AllowedChoice = { discriminator = "choice", choices = List(String) }
--: AllowedText = { discriminator = "text" }
--: AllowedTexts = { discriminator = "texts", choices = Optional(List(String)) }
--: AllowedAnything = { discriminator = "anything" }
--: Allowed = OneOf(AllowedYesOrNo, AllowedNumber, AllowedChoice, AllowedText, AllowedTexts, AllowedAnything)
--: Moment = OneOf("now", "when the program starts again", "after the next login", "after the next start of the computer", "nobody knows")
--: Changed = { takes_effect = Moment, is_overruled = Boolean }
local Place = {} --: is_interface(Place)
Place.name = {} --: is_interface_field(Place.name, String)
Place.value = {} --: is_interface_field(Place.value, Optional(Value))
Place.change = {} --: is_interface_field(Place.change, Optional(Function({ Value, results.ResultCallback(Changed) }, { Running })))
Place.forget = {} --: is_interface_field(Place.forget, Optional(Function({ results.ResultCallback(Changed) }, { Running })))
--: State = { in_effect = Optional(Value), default = Optional(Value), places = List(Place), comes_from = Optional(Place), waits_for = Optional(Moment) }
local Setting = {} --: is_interface(Setting)
Setting.name = {} --: is_interface_field(Setting.name, results.Key(String))
Setting.about = {} --: is_interface_field(Setting.about, Optional(String))
Setting.allowed = {} --: is_interface_field(Setting.allowed, Allowed)
function Setting.find_state(on_setting_find_state_result)
	--: is(on_setting_find_state_result, results.ResultCallback(State))
	--: returns(Running)
end
function Setting.change(new_setting_value, on_setting_change_result)
	--: is(new_setting_value, Value)
	--: is(on_setting_change_result, results.ResultCallback(Changed))
	--: returns(Running)
end
function Setting.reset(on_setting_reset_result)
	--: is(on_setting_reset_result, results.ResultCallback(Changed))
	--: returns(Running)
end
Setting.follow = {} --: is_interface_field(Setting.follow, Optional(Function({ results.EventListener(State) }, { Running })))
local Settings = {} --: is_interface(Settings)
function Settings.list(on_settings_list_result)
	--: is(on_settings_list_result, results.ResultCallback(results.ListPage(Setting)))
	--: returns(Running)
end
--: function Typed(T) return { setting = Setting, find_value = Function({ results.ResultCallback(Optional(T)) }, { Running }), change = Function({ T, results.ResultCallback(Changed) }, { Running }) } end

function M.is_same_value(a, b)
	--: is(a, Value)
	--: is(b, Value)
	--: returns(Boolean)
	if a.discriminator == "yes or no" then return b.discriminator == "yes or no" and a.yes == b.yes
	elseif a.discriminator == "number" then return b.discriminator == "number" and a.number == b.number
	elseif a.discriminator == "text" then return b.discriminator == "text" and a.text == b.text
	elseif a.discriminator == "other" then return b.discriminator == "other" and a.written == b.written end
	if b.discriminator ~= "texts" or #a.texts ~= #b.texts then return false end
	for i, one in ipairs(a.texts) do if b.texts[i] ~= one then return false end end
	return true
end

function M.create_change_result(takes_effect, is_overruled)
	--: is(takes_effect, Moment)
	--: is(is_overruled, Boolean)
	--: returns(results.Success(Changed))
	local changed = { takes_effect = takes_effect, is_overruled = is_overruled } --: is(changed, Changed)
	return results.success(changed)
end

local function has(list, text)
	--: is(list, List(String))
	--: is(text, String)
	--: returns(Boolean)
	for _, one in ipairs(list) do if one == text then return true end end
	return false
end

function M.problem_of(value, allowed)
	--: is(value, Value)
	--: is(allowed, Allowed)
	--: returns(Optional(String))
	if allowed.discriminator == "anything" or value.discriminator == "other" then return nil end
	if allowed.discriminator == "yes or no" then
		if value.discriminator ~= "yes or no" then return "it can only be yes or no" end
	elseif allowed.discriminator == "number" then
		if value.discriminator ~= "number" then return "it has to be a number" end
		local number, least, most = value.number, allowed.least, allowed.most
		if number ~= number then return "it has to be a number" end
		if allowed.is_whole and number % 1 ~= 0 then return "it has to be a whole number" end
		if least and number < least then return ("it can't be less than %s"):format(least) end
		if most and number > most then return ("it can't be more than %s"):format(most) end
	elseif allowed.discriminator == "text" then
		if value.discriminator ~= "text" then return "it has to be a text" end
	elseif allowed.discriminator == "choice" then
		if value.discriminator ~= "text" then return "it has to be one of the choices" end
		if not has(allowed.choices, value.text) then return "there is no such choice: " .. value.text end
	else
		if value.discriminator ~= "texts" then return "it has to be a list of texts" end
		local choices = allowed.choices
		for _, one in ipairs(value.texts) do
			if choices and not has(choices, one) then return "there is no such choice: " .. one end
		end
	end
	return nil
end

function M.get_setting(list, name, told)
	--: is(list, Settings)
	--: is(name, String)
	--: is(told, results.ResultCallback(Setting))
	--: returns(Running)
	return results.list_all_ignoring_data_losses(list.list, function(result)
		--: is(result, results.Result(List(Setting)))
		if result.discriminator ~= "done" then return told(result) end
		for _, one in ipairs(result.value) do if one.name == name then return told(results.success(one)) end end
		told(results.failed("there is no such setting: " .. name))
	end)
end

local function typed(setting, read, write)
	--: is(setting, Setting)
	--: is(read, Function({ Value }, { Optional(T) }))
	--: is(write, Function({ T }, { Value }))
	--: returns(Typed(T))
	return { setting = setting, find_value = function(told)
		--: is(told, results.ResultCallback(Optional(T)))
		return setting.find_state(function(result)
			--: is(result, results.Result(State))
			if result.discriminator ~= "done" then return told(result) end
			local state = result.value
			local from = state.comes_from
			local value = state.in_effect or from and from.value or state.default
			if not value then return told(results.success(nil)) end
			told(results.success(read(value)))
		end)
	end, change = function(value, told) return setting.change(write(value), told) end }
end

function M.as_yes_or_no(setting)
	--: is(setting, Setting)
	--: returns(Optional(Typed(Boolean)))
	if setting.allowed.discriminator ~= "yes or no" then return nil end
	return typed(setting, function(value)
		--: is(value, Value)
		if value.discriminator == "yes or no" then return value.yes end
		return nil
	end, function(yes) return { discriminator = "yes or no", yes = yes } end)
end
function M.as_number(setting)
	--: is(setting, Setting)
	--: returns(Optional(Typed(Number)))
	if setting.allowed.discriminator ~= "number" then return nil end
	return typed(setting, function(value)
		--: is(value, Value)
		if value.discriminator == "number" then return value.number end
		return nil
	end, function(number) return { discriminator = "number", number = number } end)
end
function M.as_text(setting)
	--: is(setting, Setting)
	--: returns(Optional(Typed(String)))
	if setting.allowed.discriminator ~= "text" and setting.allowed.discriminator ~= "choice" then return nil end
	return typed(setting, function(value)
		--: is(value, Value)
		if value.discriminator == "text" then return value.text end
		return nil
	end, function(text) return { discriminator = "text", text = text } end)
end
function M.as_texts(setting)
	--: is(setting, Setting)
	--: returns(Optional(Typed(List(String))))
	if setting.allowed.discriminator ~= "texts" then return nil end
	return typed(setting, function(value)
		--: is(value, Value)
		if value.discriminator == "texts" then return value.texts end
		return nil
	end, function(texts) return { discriminator = "texts", texts = texts } end)
end

M.Place, M.Setting, M.Settings = Place, Setting, Settings
M.setting_interface_function_effects = {
	[Place.change] = { is_safe_to_repeat = true },
	[Place.forget] = { is_safe_to_repeat = true },
	[Setting.find_state] = { changes_nothing_observable = true },
	[Setting.change] = { is_safe_to_repeat = true },
	[Setting.reset] = { is_safe_to_repeat = true },
	[Setting.follow] = { changes_nothing_observable = true },
	[Settings.list] = { changes_nothing_observable = true },
}
--: is(M.setting_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
