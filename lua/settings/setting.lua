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

--: local Running = results.Running
--: YesOrNoValue = { is = "yes or no", yes = Boolean }
--: NumberValue = { is = "number", number = Number }
--: TextValue = { is = "text", text = results.Content(String) }
--: TextsValue = { is = "texts", texts = List(results.Content(String)) }
--: OtherValue = { is = "other", written = results.Content(String) }
--: Value = OneOf(YesOrNoValue, NumberValue, TextValue, TextsValue, OtherValue)
--: AllowedYesOrNo = { is = "yes or no" }
--: AllowedNumber = { is = "number", least = Optional(Number), most = Optional(Number), is_whole = Boolean }
--: AllowedChoice = { is = "choice", choices = List(String) }
--: AllowedText = { is = "text" }
--: AllowedTexts = { is = "texts", choices = Optional(List(String)) }
--: AllowedAnything = { is = "anything" }
--: Allowed = OneOf(AllowedYesOrNo, AllowedNumber, AllowedChoice, AllowedText, AllowedTexts, AllowedAnything)
--: Moment = OneOf("now", "when the program starts again", "after the next login", "after the next start of the computer", "nobody knows")
--: Changed = { takes_effect = Moment, is_overruled = Boolean }
--: Place = { name = String, value = Optional(Value), change = Optional(results.Idempotent(Function({ Value, results.Told(Changed) }, { Running }))), forget = Optional(results.Idempotent(Function({ results.Told(Changed) }, { Running }))) }
--: State = { in_effect = Optional(Value), default = Optional(Value), places = List(Place), comes_from = Optional(Place), waits_for = Optional(Moment) }
--: Setting = { name = results.Key(String), about = Optional(String), allowed = Allowed, find_state = results.ReadOnly(Function({ results.Told(State) }, { Running })), change = results.Idempotent(Function({ Value, results.Told(Changed) }, { Running })), reset = results.Idempotent(Function({ results.Told(Changed) }, { Running })), follow = Optional(results.ReadOnly(Function({ results.Follower(State) }, { Running }))) }
--: Settings = { list = results.ReadOnly(Function({ results.Told(results.Part(Setting)) }, { Running })) }
--: function Typed(T) return { setting = Setting, find_value = Function({ results.Told(Optional(T)) }, { Running }), change = Function({ T, results.Told(Changed) }, { Running }) } end

function M.same(a, b)
	--: is(a, Value)
	--: is(b, Value)
	if a.is == "yes or no" then return b.is == "yes or no" and a.yes == b.yes
	elseif a.is == "number" then return b.is == "number" and a.number == b.number
	elseif a.is == "text" then return b.is == "text" and a.text == b.text
	elseif a.is == "other" then return b.is == "other" and a.written == b.written end
	if b.is ~= "texts" or #a.texts ~= #b.texts then return false end
	for i, one in ipairs(a.texts) do if b.texts[i] ~= one then return false end end
	return true
end
--: is_function(M.same, { Value, Value }, { Boolean })

function M.changed(takes_effect, is_overruled)
	--: is(takes_effect, Moment)
	--: is(is_overruled, Boolean)
	local changed = { takes_effect = takes_effect, is_overruled = is_overruled } --: is(changed, Changed)
	return results.done(changed)
end
--: is_function(M.changed, { Moment, Boolean }, { results.Done(Changed) })

local function has(list, text)
	--: is(list, List(String))
	--: is(text, String)
	for _, one in ipairs(list) do if one == text then return true end end
	return false
end

function M.problem_of(value, allowed)
	--: is(value, Value)
	--: is(allowed, Allowed)
	if allowed.is == "anything" or value.is == "other" then return nil end
	if allowed.is == "yes or no" then
		if value.is ~= "yes or no" then return "it can only be yes or no" end
	elseif allowed.is == "number" then
		if value.is ~= "number" then return "it has to be a number" end
		local number, least, most = value.number, allowed.least, allowed.most
		if number ~= number then return "it has to be a number" end
		if allowed.is_whole and number % 1 ~= 0 then return "it has to be a whole number" end
		if least and number < least then return ("it can't be less than %s"):format(least) end
		if most and number > most then return ("it can't be more than %s"):format(most) end
	elseif allowed.is == "text" then
		if value.is ~= "text" then return "it has to be a text" end
	elseif allowed.is == "choice" then
		if value.is ~= "text" then return "it has to be one of the choices" end
		if not has(allowed.choices, value.text) then return "there is no such choice: " .. value.text end
	else
		if value.is ~= "texts" then return "it has to be a list of texts" end
		local choices = allowed.choices
		for _, one in ipairs(value.texts) do
			if choices and not has(choices, one) then return "there is no such choice: " .. one end
		end
	end
	return nil
end
--: is_function(M.problem_of, { Value, Allowed }, { Optional(String) })

function M.find(list, name, told)
	--: is(list, Settings)
	--: is(name, String)
	--: is(told, results.Told(Setting))
	return results.list_all(list.list, function(result)
		--: is(result, results.Result(List(Setting)))
		if result.is ~= "done" then return told(result) end
		for _, one in ipairs(result.value) do if one.name == name then return told(results.done(one)) end end
		told(results.failed("there is no such setting: " .. name))
	end)
end
--: is_function(M.find, { Settings, String, results.Told(Setting) }, { Running })

local function typed(setting, read, write)
	--: is(setting, Setting)
	--: is(read, Function({ Value }, { Optional(T) }))
	--: is(write, Function({ T }, { Value }))
	return { setting = setting, find_value = function(told)
		--: is(told, results.Told(Optional(T)))
		return setting.find_state(function(result)
			--: is(result, results.Result(State))
			if result.is ~= "done" then return told(result) end
			local state = result.value
			local from = state.comes_from
			local value = state.in_effect or from and from.value or state.default
			if not value then return told(results.done(nil)) end
			told(results.done(read(value)))
		end)
	end, change = function(value, told) return setting.change(write(value), told) end }
end
--: is_function(typed, { Setting, Function({ Value }, { Optional(T) }), Function({ T }, { Value }) }, { Typed(T) })

function M.as_yes_or_no(setting)
	--: is(setting, Setting)
	if setting.allowed.is ~= "yes or no" then return nil end
	return typed(setting, function(value)
		--: is(value, Value)
		if value.is == "yes or no" then return value.yes end
		return nil
	end, function(yes) return { is = "yes or no", yes = yes } end)
end
--: is_function(M.as_yes_or_no, { Setting }, { Optional(Typed(Boolean)) })
function M.as_number(setting)
	--: is(setting, Setting)
	if setting.allowed.is ~= "number" then return nil end
	return typed(setting, function(value)
		--: is(value, Value)
		if value.is == "number" then return value.number end
		return nil
	end, function(number) return { is = "number", number = number } end)
end
--: is_function(M.as_number, { Setting }, { Optional(Typed(Number)) })
function M.as_text(setting)
	--: is(setting, Setting)
	if setting.allowed.is ~= "text" and setting.allowed.is ~= "choice" then return nil end
	return typed(setting, function(value)
		--: is(value, Value)
		if value.is == "text" then return value.text end
		return nil
	end, function(text) return { is = "text", text = text } end)
end
--: is_function(M.as_text, { Setting }, { Optional(Typed(String)) })
function M.as_texts(setting)
	--: is(setting, Setting)
	if setting.allowed.is ~= "texts" then return nil end
	return typed(setting, function(value)
		--: is(value, Value)
		if value.is == "texts" then return value.texts end
		return nil
	end, function(texts) return { is = "texts", texts = texts } end)
end
--: is_function(M.as_texts, { Setting }, { Optional(Typed(List(String))) })

return M
