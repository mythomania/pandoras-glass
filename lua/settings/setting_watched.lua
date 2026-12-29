-- From lua/settings/setting.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local setting = require("settings.setting")
local results = require("results")
local watching = require("watching")

--: ContentPlace = OneOf("OtherValue.written", "TextValue.text", "TextsValue.texts")
--: TextValue = { is = "text", text = watching.Content }
--: TextsValue = { is = "texts", texts = List(watching.Content) }
--: OtherValue = { is = "other", written = watching.Content }
--: Value = OneOf(setting.YesOrNoValue, setting.NumberValue, TextValue, TextsValue, OtherValue)
--: Place = { name = String, value = Optional(Value), change = Optional(Function({ setting.Value, results.Told(setting.Changed) }, { results.Running })), forget = Optional(Function({ results.Told(setting.Changed) }, { results.Running })) }
--: State = { in_effect = Optional(Value), default = Optional(Value), places = List(Place), comes_from = Optional(Place), waits_for = Optional(setting.Moment) }
--: Place_change = { does = "setting.Place.change", on = Place, given = Value, result = Optional(results.Result(setting.Changed)) }
--: Place_forget = { does = "setting.Place.forget", on = Place, result = Optional(results.Result(setting.Changed)) }
--: Setting_find_state = { does = "setting.Setting.find_state", on = setting.Setting, result = Optional(results.Result(State)) }
--: Setting_change = { does = "setting.Setting.change", on = setting.Setting, given = Value, result = Optional(results.Result(setting.Changed)) }
--: Setting_reset = { does = "setting.Setting.reset", on = setting.Setting, result = Optional(results.Result(setting.Changed)) }
--: Setting_follow = { does = "setting.Setting.follow", on = setting.Setting, heard = Optional(watching.Heard(State)) }
--: Settings_list = { does = "setting.Settings.list", on = setting.Settings, part = Number, result = Optional(results.Result(watching.SomeOf(setting.Setting))) }
--: Call = OneOf(Place_change, Place_forget, Setting_find_state, Setting_change, Setting_reset, Setting_follow, Settings_list)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ ContentPlace }, { Boolean })) }
--: Visitor = { Place = Optional(Function({ Place }, {})), Setting = Optional(Function({ setting.Setting }, {})), Settings = Optional(Function({ setting.Settings }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Place_originals = weak_map() --: is(Place_originals, Map(setting.Place, setting.Place))
local Setting_originals = weak_map() --: is(Setting_originals, Map(setting.Setting, setting.Setting))
local Settings_originals = weak_map() --: is(Settings_originals, Map(setting.Settings, setting.Settings))
local Place_whole = weak_map() --: is(Place_whole, Map(Place, setting.Place))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, ContentPlace)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.YesOrNoValue(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.YesOrNoValue, { Watcher }, { watching.Kind(setting.YesOrNoValue, setting.YesOrNoValue) })
function texts.YesOrNoValue(value)
	--: is(value, setting.YesOrNoValue)
	return watching.fields("YesOrNoValue", watching.field("yes", watching.boolean_text(value.yes)))
end

function kinds.NumberValue(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NumberValue, { Watcher }, { watching.Kind(setting.NumberValue, setting.NumberValue) })
function texts.NumberValue(value)
	--: is(value, setting.NumberValue)
	return watching.fields("NumberValue", watching.field("number", watching.number_text(value.number)))
end

function kinds.TextValue(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, setting.TextValue)
		local own = { is = "text", text = watching.content(keeps(watcher, "TextValue.text")).note(value.text) } --: is(own, TextValue)
		return own
	end
	--: is_function(note, { setting.TextValue }, { TextValue })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextValue, { Watcher }, { watching.Kind(setting.TextValue, TextValue) })
function texts.TextValue(value)
	--: is(value, TextValue)
	return watching.fields("TextValue", watching.field("text", watching.content_text(value.text)))
end

function kinds.TextsValue(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, setting.TextsValue)
		local own = { is = "texts", texts = watching.list(watching.content(keeps(watcher, "TextsValue.texts"))).note(value.texts) } --: is(own, TextsValue)
		return own
	end
	--: is_function(note, { setting.TextsValue }, { TextsValue })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextsValue, { Watcher }, { watching.Kind(setting.TextsValue, TextsValue) })
function texts.TextsValue(value)
	--: is(value, TextsValue)
	return watching.fields("TextsValue", watching.field("texts", watching.list_text(watching.content_text)(value.texts)))
end

function kinds.OtherValue(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, setting.OtherValue)
		local own = { is = "other", written = watching.content(keeps(watcher, "OtherValue.written")).note(value.written) } --: is(own, OtherValue)
		return own
	end
	--: is_function(note, { setting.OtherValue }, { OtherValue })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.OtherValue, { Watcher }, { watching.Kind(setting.OtherValue, OtherValue) })
function texts.OtherValue(value)
	--: is(value, OtherValue)
	return watching.fields("OtherValue", watching.field("written", watching.content_text(value.written)))
end

function kinds.Value(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, setting.Value)
		if value.is == "yes or no" then return kinds.YesOrNoValue(watcher).note(value)
		elseif value.is == "number" then return kinds.NumberValue(watcher).note(value)
		elseif value.is == "text" then return kinds.TextValue(watcher).note(value)
		elseif value.is == "texts" then return kinds.TextsValue(watcher).note(value)
		else return kinds.OtherValue(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Value, { Watcher }, { watching.Kind(setting.Value, Value) })
function texts.Value(value)
	--: is(value, Value)
		if value.is == "yes or no" then return texts.YesOrNoValue(value)
		elseif value.is == "number" then return texts.NumberValue(value)
		elseif value.is == "text" then return texts.TextValue(value)
		elseif value.is == "texts" then return texts.TextsValue(value)
		else return texts.OtherValue(value) end
end

function kinds.AllowedYesOrNo(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.AllowedYesOrNo, { Watcher }, { watching.Kind(setting.AllowedYesOrNo, setting.AllowedYesOrNo) })
function texts.AllowedYesOrNo(_)
	--: is(_, setting.AllowedYesOrNo)
	return "AllowedYesOrNo"
end

function kinds.AllowedNumber(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.AllowedNumber, { Watcher }, { watching.Kind(setting.AllowedNumber, setting.AllowedNumber) })
function texts.AllowedNumber(value)
	--: is(value, setting.AllowedNumber)
	return watching.fields("AllowedNumber", watching.field("least", watching.optional_text(watching.number_text)(value.least)) .. watching.field("most", watching.optional_text(watching.number_text)(value.most)) .. watching.field("is_whole", watching.boolean_text(value.is_whole)))
end

function kinds.AllowedChoice(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.AllowedChoice, { Watcher }, { watching.Kind(setting.AllowedChoice, setting.AllowedChoice) })
function texts.AllowedChoice(value)
	--: is(value, setting.AllowedChoice)
	return watching.fields("AllowedChoice", watching.field("choices", watching.list_text(watching.quoted)(value.choices)))
end

function kinds.AllowedText(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.AllowedText, { Watcher }, { watching.Kind(setting.AllowedText, setting.AllowedText) })
function texts.AllowedText(_)
	--: is(_, setting.AllowedText)
	return "AllowedText"
end

function kinds.AllowedTexts(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.AllowedTexts, { Watcher }, { watching.Kind(setting.AllowedTexts, setting.AllowedTexts) })
function texts.AllowedTexts(value)
	--: is(value, setting.AllowedTexts)
	return watching.fields("AllowedTexts", watching.field("choices", watching.optional_text(watching.list_text(watching.quoted))(value.choices)))
end

function kinds.AllowedAnything(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.AllowedAnything, { Watcher }, { watching.Kind(setting.AllowedAnything, setting.AllowedAnything) })
function texts.AllowedAnything(_)
	--: is(_, setting.AllowedAnything)
	return "AllowedAnything"
end

function kinds.Allowed(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Allowed, { Watcher }, { watching.Kind(setting.Allowed, setting.Allowed) })
function texts.Allowed(value)
	--: is(value, setting.Allowed)
		if value.is == "yes or no" then return texts.AllowedYesOrNo(value)
		elseif value.is == "number" then return texts.AllowedNumber(value)
		elseif value.is == "choice" then return texts.AllowedChoice(value)
		elseif value.is == "text" then return texts.AllowedText(value)
		elseif value.is == "texts" then return texts.AllowedTexts(value)
		else return texts.AllowedAnything(value) end
end

function kinds.Moment(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Moment, { Watcher }, { watching.Kind(setting.Moment, setting.Moment) })
function texts.Moment(value)
	--: is(value, setting.Moment)
	return watching.quoted(value)
end

function kinds.Changed(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Changed, { Watcher }, { watching.Kind(setting.Changed, setting.Changed) })
function texts.Changed(value)
	--: is(value, setting.Changed)
	return watching.fields("Changed", watching.field("takes_effect", texts.Moment(value.takes_effect)) .. watching.field("is_overruled", watching.boolean_text(value.is_overruled)))
end

function kinds.Place(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, setting.Place)
		local own = { name = value.name, value = watching.optional(kinds.Value(watcher)).note(value.value), change = value.change, forget = value.forget } --: is(own, Place)
		if keeps(watcher, "OtherValue.written") and keeps(watcher, "TextValue.text") and keeps(watcher, "TextsValue.texts") then Place_whole[own] = value end
		return own
	end
	--: is_function(note, { setting.Place }, { Place })
	local function unwrap(value)
		--: is(value, setting.Place)
		return Place_originals[value] or value
	end
	--: is_function(unwrap, { setting.Place }, { setting.Place })
	local function wrap(value)
		--: is(value, setting.Place)
		local own_change = value.change
		local own_forget = value.forget
		local kept = {} --: is(kept, List(setting.Place))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			name = value.name,
			value = value.value,
			change = own_change and function(given, told)
			local given_noted = kinds.Value(watcher).note(given)
			return watching.called(function(own_told) return own_change(kinds.Value(watcher).unwrap(given), own_told) end, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "setting.Place.change", on = on(), given = given_noted, result = result } --: is(call, Place_change)
				return call
			end)(told)
		end or nil,
			forget = own_forget and watching.called(own_forget, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "setting.Place.forget", on = on(), result = result } --: is(call, Place_forget)
				return call
			end) or nil,
		} --: is(wrapped, setting.Place)
		kept[1] = wrapped
		Place_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { setting.Place }, { setting.Place })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Place, { Watcher }, { watching.Kind(setting.Place, Place) })
function texts.Place(value)
	--: is(value, Place)
	return watching.fields("Place", watching.field("name", watching.quoted(value.name)) .. watching.field("value", watching.optional_text(texts.Value)(value.value)))
end
function walks.Place(value, visitor)
	--: is(value, Place)
	--: is(visitor, Visitor)
	local take = visitor.Place
	if take then take(value) end
end

function kinds.State(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, setting.State)
		local own = { in_effect = watching.optional(kinds.Value(watcher)).note(value.in_effect), default = watching.optional(kinds.Value(watcher)).note(value.default), places = watching.list(kinds.Place(watcher)).note(value.places), comes_from = watching.optional(kinds.Place(watcher)).note(value.comes_from), waits_for = value.waits_for } --: is(own, State)
		return own
	end
	--: is_function(note, { setting.State }, { State })
	local function unwrap(value)
		--: is(value, setting.State)
		return { in_effect = value.in_effect, default = value.default, places = watching.list(kinds.Place(watcher)).unwrap(value.places), comes_from = watching.optional(kinds.Place(watcher)).unwrap(value.comes_from), waits_for = value.waits_for }
	end
	--: is_function(unwrap, { setting.State }, { setting.State })
	local function wrap(value)
		--: is(value, setting.State)
		return {
			in_effect = value.in_effect,
			default = value.default,
			places = watching.list(kinds.Place(watcher)).wrap(value.places),
			comes_from = watching.optional(kinds.Place(watcher)).wrap(value.comes_from),
			waits_for = value.waits_for,
		}
	end
	--: is_function(wrap, { setting.State }, { setting.State })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.State, { Watcher }, { watching.Kind(setting.State, State) })
function texts.State(value)
	--: is(value, State)
	return watching.fields("State", watching.field("in_effect", watching.optional_text(texts.Value)(value.in_effect)) .. watching.field("default", watching.optional_text(texts.Value)(value.default)) .. watching.field("places", watching.list_text(texts.Place)(value.places)) .. watching.field("comes_from", watching.optional_text(texts.Place)(value.comes_from)) .. watching.field("waits_for", watching.optional_text(texts.Moment)(value.waits_for)))
end
function walks.State(value, visitor)
	--: is(value, State)
	--: is(visitor, Visitor)
	watching.walk_list(walks.Place)(value.places, visitor)
	watching.walk_optional(walks.Place)(value.comes_from, visitor)
end

function kinds.Setting(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, setting.Setting)
		return Setting_originals[value] or value
	end
	--: is_function(unwrap, { setting.Setting }, { setting.Setting })
	local function wrap(value)
		--: is(value, setting.Setting)
		local own_find_state = value.find_state
		local own_change = value.change
		local own_reset = value.reset
		local own_follow = value.follow
		local kept = {} --: is(kept, List(setting.Setting))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			about = value.about,
			allowed = value.allowed,
			find_state = watching.called(own_find_state, kinds.State(watcher), watcher.began, function(result)
				local call = { does = "setting.Setting.find_state", on = on(), result = result } --: is(call, Setting_find_state)
				return call
			end),
			change = function(given, told)
			local given_noted = kinds.Value(watcher).note(given)
			return watching.called(function(own_told) return own_change(kinds.Value(watcher).unwrap(given), own_told) end, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "setting.Setting.change", on = on(), given = given_noted, result = result } --: is(call, Setting_change)
				return call
			end)(told)
		end,
			reset = watching.called(own_reset, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "setting.Setting.reset", on = on(), result = result } --: is(call, Setting_reset)
				return call
			end),
			follow = own_follow and watching.followed(own_follow, kinds.State(watcher), watcher.began, function(heard)
				local call = { does = "setting.Setting.follow", on = on(), heard = heard } --: is(call, Setting_follow)
				return call
			end) or nil,
		} --: is(wrapped, setting.Setting)
		kept[1] = wrapped
		Setting_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { setting.Setting }, { setting.Setting })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Setting, { Watcher }, { watching.Kind(setting.Setting, setting.Setting) })
function texts.Setting(value)
	--: is(value, setting.Setting)
	return watching.fields("Setting", watching.field("name", watching.quoted(value.name)) .. watching.field("about", watching.optional_text(watching.quoted)(value.about)) .. watching.field("allowed", texts.Allowed(value.allowed)))
end
function walks.Setting(value, visitor)
	--: is(value, setting.Setting)
	--: is(visitor, Visitor)
	local take = visitor.Setting
	if take then take(value) end
end

function kinds.Settings(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, setting.Settings)
		return Settings_originals[value] or value
	end
	--: is_function(unwrap, { setting.Settings }, { setting.Settings })
	local function wrap(value)
		--: is(value, setting.Settings)
		local own_list = value.list
		local kept = {} --: is(kept, List(setting.Settings))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.listed(own_list, kinds.Setting(watcher), watcher.began, function(part, result)
				local call = { does = "setting.Settings.list", on = on(), part = part, result = result } --: is(call, Settings_list)
				return call
			end, 1),
		} --: is(wrapped, setting.Settings)
		kept[1] = wrapped
		Settings_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { setting.Settings }, { setting.Settings })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Settings, { Watcher }, { watching.Kind(setting.Settings, setting.Settings) })
function texts.Settings(_)
	--: is(_, setting.Settings)
	return "Settings"
end
function walks.Settings(value, visitor)
	--: is(value, setting.Settings)
	--: is(visitor, Visitor)
	local take = visitor.Settings
	if take then take(value) end
end

function M.Place(value, watcher)
	--: is(value, setting.Place)
	--: is(watcher, Watcher)
	return kinds.Place(watcher).wrap(value)
end
--: is_function(M.Place, { setting.Place, Watcher }, { setting.Place })

function M.Setting(value, watcher)
	--: is(value, setting.Setting)
	--: is(watcher, Watcher)
	return kinds.Setting(watcher).wrap(value)
end
--: is_function(M.Setting, { setting.Setting, Watcher }, { setting.Setting })

function M.Settings(value, watcher)
	--: is(value, setting.Settings)
	--: is(watcher, Watcher)
	return kinds.Settings(watcher).wrap(value)
end
--: is_function(M.Settings, { setting.Settings, Watcher }, { setting.Settings })

function M.whole_Place(value)
	--: is(value, Place)
	return Place_whole[value]
end
--: is_function(M.whole_Place, { Place }, { Optional(setting.Place) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "setting.Place.change" then
		walks.Place(call.on, visitor)
	elseif call.does == "setting.Place.forget" then
		walks.Place(call.on, visitor)
	elseif call.does == "setting.Setting.find_state" then
		walks.Setting(call.on, visitor)
		watching.walk_result(walks.State)(call.result, visitor)
	elseif call.does == "setting.Setting.change" then
		walks.Setting(call.on, visitor)
	elseif call.does == "setting.Setting.reset" then
		walks.Setting(call.on, visitor)
	elseif call.does == "setting.Setting.follow" then
		walks.Setting(call.on, visitor)
		watching.walk_heard(walks.State)(call.heard, visitor)
	else
		walks.Settings(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Setting))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "setting.Place.change" then
		return texts.Place(call.on) .. ": change(" .. texts.Value(call.given) .. ")" .. watching.result_text(texts.Changed)(call.result)
	elseif call.does == "setting.Place.forget" then
		return texts.Place(call.on) .. ": forget()" .. watching.result_text(texts.Changed)(call.result)
	elseif call.does == "setting.Setting.find_state" then
		return texts.Setting(call.on) .. ": find_state()" .. watching.result_text(texts.State)(call.result)
	elseif call.does == "setting.Setting.change" then
		return texts.Setting(call.on) .. ": change(" .. texts.Value(call.given) .. ")" .. watching.result_text(texts.Changed)(call.result)
	elseif call.does == "setting.Setting.reset" then
		return texts.Setting(call.on) .. ": reset()" .. watching.result_text(texts.Changed)(call.result)
	elseif call.does == "setting.Setting.follow" then
		return texts.Setting(call.on) .. ": follow()" .. watching.heard_text(texts.State)(call.heard)
	else
		return texts.Settings(call.on) .. ": list(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Setting))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
