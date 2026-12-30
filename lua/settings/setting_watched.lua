-- From lua/settings/setting.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local setting = require("settings.setting")
local results = require("results")
local watching = require("watching")

--: ContentPlace = OneOf("OtherValue.written", "TextValue.text", "TextsValue.texts")
--: TextValue = { discriminator = "text", text = watching.Content }
--: TextsValue = { discriminator = "texts", texts = List(watching.Content) }
--: OtherValue = { discriminator = "other", written = watching.Content }
--: Value = OneOf(setting.YesOrNoValue, setting.NumberValue, TextValue, TextsValue, OtherValue)
--: Place = { name = String, value = Optional(Value), change = Optional(Function({ setting.Value, results.ResultCallback(setting.Changed) }, { results.Operation })), forget = Optional(Function({ results.ResultCallback(setting.Changed) }, { results.Operation })) }
--: State = { in_effect = Optional(Value), default = Optional(Value), places = List(Place), comes_from = Optional(Place), waits_for = Optional(setting.Moment) }
--: Place_change = { does = "setting.Place.change", on = Place, given = Value, result = Optional(results.Result(setting.Changed)) }
--: Place_forget = { does = "setting.Place.forget", on = Place, result = Optional(results.Result(setting.Changed)) }
--: Setting_find_state = { does = "setting.Setting.find_state", on = setting.Setting, result = Optional(results.Result(State)) }
--: Setting_change = { does = "setting.Setting.change", on = setting.Setting, given = Value, result = Optional(results.Result(setting.Changed)) }
--: Setting_reset = { does = "setting.Setting.reset", on = setting.Setting, result = Optional(results.Result(setting.Changed)) }
--: Setting_follow = { does = "setting.Setting.follow", on = setting.Setting, heard = Optional(watching.SubscriptionEvent(State)) }
--: Settings_list = { does = "setting.Settings.list", on = setting.Settings, part = Number, result = Optional(results.Result(watching.ObservedListPage(setting.Setting))) }
--: Call = OneOf(Place_change, Place_forget, Setting_find_state, Setting_change, Setting_reset, Setting_follow, Settings_list)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ ContentPlace }, { Boolean })) }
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
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.YesOrNoValue(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.YesOrNoValue, setting.YesOrNoValue))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.YesOrNoValue(value)
	--: is(value, setting.YesOrNoValue)
	--: returns(String)
	return watching.fields("YesOrNoValue", watching.field("yes", watching.boolean_text(value.yes)))
end

function kinds.NumberValue(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.NumberValue, setting.NumberValue))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NumberValue(value)
	--: is(value, setting.NumberValue)
	--: returns(String)
	return watching.fields("NumberValue", watching.field("number", watching.number_text(value.number)))
end

function kinds.TextValue(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(setting.TextValue, TextValue))
	local function create_observed_value(value)
		--: is(value, setting.TextValue)
		--: returns(TextValue)
		local own = { discriminator = "text", text = watching.content(keeps(watcher, "TextValue.text")).create_observed_value(value.text) } --: is(own, TextValue)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextValue(value)
	--: is(value, TextValue)
	--: returns(String)
	return watching.fields("TextValue", watching.field("text", watching.content_text(value.text)))
end

function kinds.TextsValue(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(setting.TextsValue, TextsValue))
	local function create_observed_value(value)
		--: is(value, setting.TextsValue)
		--: returns(TextsValue)
		local own = { discriminator = "texts", texts = watching.list(watching.content(keeps(watcher, "TextsValue.texts"))).create_observed_value(value.texts) } --: is(own, TextsValue)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextsValue(value)
	--: is(value, TextsValue)
	--: returns(String)
	return watching.fields("TextsValue", watching.field("texts", watching.list_text(watching.content_text)(value.texts)))
end

function kinds.OtherValue(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(setting.OtherValue, OtherValue))
	local function create_observed_value(value)
		--: is(value, setting.OtherValue)
		--: returns(OtherValue)
		local own = { discriminator = "other", written = watching.content(keeps(watcher, "OtherValue.written")).create_observed_value(value.written) } --: is(own, OtherValue)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.OtherValue(value)
	--: is(value, OtherValue)
	--: returns(String)
	return watching.fields("OtherValue", watching.field("written", watching.content_text(value.written)))
end

function kinds.Value(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(setting.Value, Value))
	local function create_observed_value(value)
		--: is(value, setting.Value)
		--: returns(Value)
		if value.discriminator == "yes or no" then return kinds.YesOrNoValue(watcher).create_observed_value(value)
		elseif value.discriminator == "number" then return kinds.NumberValue(watcher).create_observed_value(value)
		elseif value.discriminator == "text" then return kinds.TextValue(watcher).create_observed_value(value)
		elseif value.discriminator == "texts" then return kinds.TextsValue(watcher).create_observed_value(value)
		else return kinds.OtherValue(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Value(value)
	--: is(value, Value)
	--: returns(String)
		if value.discriminator == "yes or no" then return texts.YesOrNoValue(value)
		elseif value.discriminator == "number" then return texts.NumberValue(value)
		elseif value.discriminator == "text" then return texts.TextValue(value)
		elseif value.discriminator == "texts" then return texts.TextsValue(value)
		else return texts.OtherValue(value) end
end

function kinds.AllowedYesOrNo(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.AllowedYesOrNo, setting.AllowedYesOrNo))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AllowedYesOrNo(_)
	--: is(_, setting.AllowedYesOrNo)
	--: returns(String)
	return "AllowedYesOrNo"
end

function kinds.AllowedNumber(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.AllowedNumber, setting.AllowedNumber))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AllowedNumber(value)
	--: is(value, setting.AllowedNumber)
	--: returns(String)
	return watching.fields("AllowedNumber", watching.field("least", watching.optional_text(watching.number_text)(value.least)) .. watching.field("most", watching.optional_text(watching.number_text)(value.most)) .. watching.field("is_whole", watching.boolean_text(value.is_whole)))
end

function kinds.AllowedChoice(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.AllowedChoice, setting.AllowedChoice))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AllowedChoice(value)
	--: is(value, setting.AllowedChoice)
	--: returns(String)
	return watching.fields("AllowedChoice", watching.field("choices", watching.list_text(watching.quoted)(value.choices)))
end

function kinds.AllowedText(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.AllowedText, setting.AllowedText))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AllowedText(_)
	--: is(_, setting.AllowedText)
	--: returns(String)
	return "AllowedText"
end

function kinds.AllowedTexts(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.AllowedTexts, setting.AllowedTexts))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AllowedTexts(value)
	--: is(value, setting.AllowedTexts)
	--: returns(String)
	return watching.fields("AllowedTexts", watching.field("choices", watching.optional_text(watching.list_text(watching.quoted))(value.choices)))
end

function kinds.AllowedAnything(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.AllowedAnything, setting.AllowedAnything))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AllowedAnything(_)
	--: is(_, setting.AllowedAnything)
	--: returns(String)
	return "AllowedAnything"
end

function kinds.Allowed(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.Allowed, setting.Allowed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Allowed(value)
	--: is(value, setting.Allowed)
	--: returns(String)
		if value.discriminator == "yes or no" then return texts.AllowedYesOrNo(value)
		elseif value.discriminator == "number" then return texts.AllowedNumber(value)
		elseif value.discriminator == "choice" then return texts.AllowedChoice(value)
		elseif value.discriminator == "text" then return texts.AllowedText(value)
		elseif value.discriminator == "texts" then return texts.AllowedTexts(value)
		else return texts.AllowedAnything(value) end
end

function kinds.Moment(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.Moment, setting.Moment))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Moment(value)
	--: is(value, setting.Moment)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Changed(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(setting.Changed, setting.Changed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Changed(value)
	--: is(value, setting.Changed)
	--: returns(String)
	return watching.fields("Changed", watching.field("takes_effect", texts.Moment(value.takes_effect)) .. watching.field("is_overruled", watching.boolean_text(value.is_overruled)))
end

function kinds.Place(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(setting.Place, Place))
	local function create_observed_value(value)
		--: is(value, setting.Place)
		--: returns(Place)
		local own = { name = value.name, value = watching.optional(kinds.Value(watcher)).create_observed_value(value.value), change = value.change, forget = value.forget } --: is(own, Place)
		if keeps(watcher, "OtherValue.written") and keeps(watcher, "TextValue.text") and keeps(watcher, "TextsValue.texts") then Place_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, setting.Place)
		--: returns(setting.Place)
		return Place_originals[value] or value
	end
	local function wrap(value)
		--: is(value, setting.Place)
		--: returns(setting.Place)
		local own_change = value.change
		local own_forget = value.forget
		local kept = {} --: is(kept, List(setting.Place))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			name = value.name,
			value = value.value,
			change = own_change and function(given, told)
			local given_noted = kinds.Value(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_change(kinds.Value(watcher).unwrap(given), own_told) end, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "setting.Place.change", on = on(), given = given_noted, result = result } --: is(call, Place_change)
				return call
			end)(told)
		end or nil,
			forget = own_forget and watching.wrap_async_function(own_forget, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "setting.Place.forget", on = on(), result = result } --: is(call, Place_forget)
				return call
			end) or nil,
		} --: is(wrapped, setting.Place)
		kept[1] = wrapped
		Place_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Place(value)
	--: is(value, Place)
	--: returns(String)
	return watching.fields("Place", watching.field("name", watching.quoted(value.name)) .. watching.field("value", watching.optional_text(texts.Value)(value.value)))
end
function walks.Place(value, visitor)
	--: is(value, Place)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Place
	if take then take(value) end
end

function kinds.State(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(setting.State, State))
	local function create_observed_value(value)
		--: is(value, setting.State)
		--: returns(State)
		local own = { in_effect = watching.optional(kinds.Value(watcher)).create_observed_value(value.in_effect), default = watching.optional(kinds.Value(watcher)).create_observed_value(value.default), places = watching.list(kinds.Place(watcher)).create_observed_value(value.places), comes_from = watching.optional(kinds.Place(watcher)).create_observed_value(value.comes_from), waits_for = value.waits_for } --: is(own, State)
		return own
	end
	local function unwrap(value)
		--: is(value, setting.State)
		--: returns(setting.State)
		return { in_effect = value.in_effect, default = value.default, places = watching.list(kinds.Place(watcher)).unwrap(value.places), comes_from = watching.optional(kinds.Place(watcher)).unwrap(value.comes_from), waits_for = value.waits_for }
	end
	local function wrap(value)
		--: is(value, setting.State)
		--: returns(setting.State)
		return {
			in_effect = value.in_effect,
			default = value.default,
			places = watching.list(kinds.Place(watcher)).wrap(value.places),
			comes_from = watching.optional(kinds.Place(watcher)).wrap(value.comes_from),
			waits_for = value.waits_for,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.State(value)
	--: is(value, State)
	--: returns(String)
	return watching.fields("State", watching.field("in_effect", watching.optional_text(texts.Value)(value.in_effect)) .. watching.field("default", watching.optional_text(texts.Value)(value.default)) .. watching.field("places", watching.list_text(texts.Place)(value.places)) .. watching.field("comes_from", watching.optional_text(texts.Place)(value.comes_from)) .. watching.field("waits_for", watching.optional_text(texts.Moment)(value.waits_for)))
end
function walks.State(value, visitor)
	--: is(value, State)
	--: is(visitor, Visitor)
	--: returns()
	watching.walk_list(walks.Place)(value.places, visitor)
	watching.walk_optional(walks.Place)(value.comes_from, visitor)
end

function kinds.Setting(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(setting.Setting, setting.Setting))
	local function unwrap(value)
		--: is(value, setting.Setting)
		--: returns(setting.Setting)
		return Setting_originals[value] or value
	end
	local function wrap(value)
		--: is(value, setting.Setting)
		--: returns(setting.Setting)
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
			find_state = watching.wrap_async_function(own_find_state, kinds.State(watcher), watcher.began, function(result)
				local call = { does = "setting.Setting.find_state", on = on(), result = result } --: is(call, Setting_find_state)
				return call
			end),
			change = function(given, told)
			local given_noted = kinds.Value(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_change(kinds.Value(watcher).unwrap(given), own_told) end, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "setting.Setting.change", on = on(), given = given_noted, result = result } --: is(call, Setting_change)
				return call
			end)(told)
		end,
			reset = watching.wrap_async_function(own_reset, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "setting.Setting.reset", on = on(), result = result } --: is(call, Setting_reset)
				return call
			end),
			follow = own_follow and watching.observe_subscription(own_follow, kinds.State(watcher), watcher.began, function(heard)
				local call = { does = "setting.Setting.follow", on = on(), heard = heard } --: is(call, Setting_follow)
				return call
			end) or nil,
		} --: is(wrapped, setting.Setting)
		kept[1] = wrapped
		Setting_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Setting(value)
	--: is(value, setting.Setting)
	--: returns(String)
	return watching.fields("Setting", watching.field("name", watching.quoted(value.name)) .. watching.field("about", watching.optional_text(watching.quoted)(value.about)) .. watching.field("allowed", texts.Allowed(value.allowed)))
end
function walks.Setting(value, visitor)
	--: is(value, setting.Setting)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Setting
	if take then take(value) end
end

function kinds.Settings(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(setting.Settings, setting.Settings))
	local function unwrap(value)
		--: is(value, setting.Settings)
		--: returns(setting.Settings)
		return Settings_originals[value] or value
	end
	local function wrap(value)
		--: is(value, setting.Settings)
		--: returns(setting.Settings)
		local own_list = value.list
		local kept = {} --: is(kept, List(setting.Settings))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.wrap_list_function(own_list, kinds.Setting(watcher), watcher.began, function(part, result)
				local call = { does = "setting.Settings.list", on = on(), part = part, result = result } --: is(call, Settings_list)
				return call
			end, 1),
		} --: is(wrapped, setting.Settings)
		kept[1] = wrapped
		Settings_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Settings(_)
	--: is(_, setting.Settings)
	--: returns(String)
	return "Settings"
end
function walks.Settings(value, visitor)
	--: is(value, setting.Settings)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Settings
	if take then take(value) end
end

function M.Place(value, watcher)
	--: is(value, setting.Place)
	--: is(watcher, Watcher)
	--: returns(setting.Place)
	return kinds.Place(watcher).wrap(value)
end

function M.Setting(value, watcher)
	--: is(value, setting.Setting)
	--: is(watcher, Watcher)
	--: returns(setting.Setting)
	return kinds.Setting(watcher).wrap(value)
end

function M.Settings(value, watcher)
	--: is(value, setting.Settings)
	--: is(watcher, Watcher)
	--: returns(setting.Settings)
	return kinds.Settings(watcher).wrap(value)
end

function M.whole_Place(value)
	--: is(value, Place)
	--: returns(Optional(setting.Place))
	return Place_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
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
	--: returns(String)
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

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
