-- From lua/notifications/notifier.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local notifier = require("notifications.notifier")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Notification.text", "Notification.title")
--: Notification = { title = call_observer.Content, text = call_observer.Content, urgency = notifier.Urgency, answers = List(String), shown_ms = Optional(Number) }
--: HandedOn_withdraw_notification = { does = "notifier.HandedOn.withdraw_notification", on = notifier.HandedOn, result = Optional(results.Result(results.NoValue)) }
--: Notifier_find_abilities = { does = "notifier.Notifier.find_abilities", on = notifier.Notifier, result = Optional(results.Result(notifier.Abilities)) }
--: Notifier_show_notification = { does = "notifier.Notifier.show_notification", on = notifier.Notifier, given = Notification, result = Optional(results.Result(notifier.Reaction)) }
--: Call = OneOf(HandedOn_withdraw_notification, Notifier_find_abilities, Notifier_show_notification)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { HandedOn = Optional(Function({ notifier.HandedOn }, {})), Notifier = Optional(Function({ notifier.Notifier }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local HandedOn_originals = weak_map() --: is(HandedOn_originals, Map(notifier.HandedOn, notifier.HandedOn))
local Notifier_originals = weak_map() --: is(Notifier_originals, Map(notifier.Notifier, notifier.Notifier))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Urgency(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.Urgency, notifier.Urgency))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Urgency(value)
	--: is(value, notifier.Urgency)
	--: returns(String)
	return call_observer.quoted(value)
end

function kinds.Notification(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.Notification, Notification))
	local function create_observed_value(value)
		--: is(value, notifier.Notification)
		--: returns(Notification)
		local own = { title = call_observer.content(keeps(watcher, "Notification.title")).create_observed_value(value.title), text = call_observer.content(keeps(watcher, "Notification.text")).create_observed_value(value.text), urgency = value.urgency, answers = value.answers, shown_ms = value.shown_ms } --: is(own, Notification)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Notification(value)
	--: is(value, Notification)
	--: returns(String)
	return call_observer.fields("Notification", call_observer.field("title", call_observer.content_text(value.title)) .. call_observer.field("text", call_observer.content_text(value.text)) .. call_observer.field("urgency", texts.Urgency(value.urgency)) .. call_observer.field("answers", call_observer.list_text(call_observer.quoted)(value.answers)) .. call_observer.field("shown_ms", call_observer.optional_text(call_observer.number_text)(value.shown_ms)))
end

function kinds.Chosen(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.Chosen, notifier.Chosen))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Chosen(value)
	--: is(value, notifier.Chosen)
	--: returns(String)
	return call_observer.fields("Chosen", call_observer.field("answer_index", call_observer.number_text(value.answer_index)))
end

function kinds.Opened(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.Opened, notifier.Opened))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Opened(_)
	--: is(_, notifier.Opened)
	--: returns(String)
	return "Opened"
end

function kinds.Dismissed(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.Dismissed, notifier.Dismissed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Dismissed(_)
	--: is(_, notifier.Dismissed)
	--: returns(String)
	return "Dismissed"
end

function kinds.Expired(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.Expired, notifier.Expired))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Expired(_)
	--: is(_, notifier.Expired)
	--: returns(String)
	return "Expired"
end

function kinds.HandedOn(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.HandedOn, notifier.HandedOn))
	local function unwrap(value)
		--: is(value, notifier.HandedOn)
		--: returns(notifier.HandedOn)
		return HandedOn_originals[value] or value
	end
	local function wrap(value)
		--: is(value, notifier.HandedOn)
		--: returns(notifier.HandedOn)
		local own_withdraw_notification = value.withdraw_notification
		local kept = {} --: is(kept, List(notifier.HandedOn))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "handed on",
			withdraw_notification = call_observer.wrap_async_function(own_withdraw_notification, call_observer.no_value, watcher.began, function(result)
				local call = { does = "notifier.HandedOn.withdraw_notification", on = on(), result = result } --: is(call, HandedOn_withdraw_notification)
				return call
			end),
		} --: is(wrapped, notifier.HandedOn)
		kept[1] = wrapped
		HandedOn_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.HandedOn(_)
	--: is(_, notifier.HandedOn)
	--: returns(String)
	return "HandedOn"
end
function walks.HandedOn(value, visitor)
	--: is(value, notifier.HandedOn)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.HandedOn
	if take then take(value) end
end

function kinds.Reaction(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.Reaction, notifier.Reaction))
	local function unwrap(value)
		--: is(value, notifier.Reaction)
		--: returns(notifier.Reaction)
		if value.discriminator == "chosen" then return kinds.Chosen(watcher).unwrap(value)
		elseif value.discriminator == "opened" then return kinds.Opened(watcher).unwrap(value)
		elseif value.discriminator == "dismissed" then return kinds.Dismissed(watcher).unwrap(value)
		elseif value.discriminator == "expired" then return kinds.Expired(watcher).unwrap(value)
		else return kinds.HandedOn(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notifier.Reaction)
		--: returns(notifier.Reaction)
		if value.discriminator == "chosen" then return kinds.Chosen(watcher).wrap(value)
		elseif value.discriminator == "opened" then return kinds.Opened(watcher).wrap(value)
		elseif value.discriminator == "dismissed" then return kinds.Dismissed(watcher).wrap(value)
		elseif value.discriminator == "expired" then return kinds.Expired(watcher).wrap(value)
		else return kinds.HandedOn(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Reaction(value)
	--: is(value, notifier.Reaction)
	--: returns(String)
		if value.discriminator == "chosen" then return texts.Chosen(value)
		elseif value.discriminator == "opened" then return texts.Opened(value)
		elseif value.discriminator == "dismissed" then return texts.Dismissed(value)
		elseif value.discriminator == "expired" then return texts.Expired(value)
		else return texts.HandedOn(value) end
end
function walks.Reaction(value, visitor)
	--: is(value, notifier.Reaction)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "chosen" then return
		elseif value.discriminator == "opened" then return
		elseif value.discriminator == "dismissed" then return
		elseif value.discriminator == "expired" then return
		else walks.HandedOn(value, visitor) end
end

function kinds.Abilities(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.Abilities, notifier.Abilities))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Abilities(value)
	--: is(value, notifier.Abilities)
	--: returns(String)
	return call_observer.fields("Abilities", call_observer.field("has_answers", call_observer.boolean_text(value.has_answers)) .. call_observer.field("says_what_became_of_it", call_observer.boolean_text(value.says_what_became_of_it)))
end

function kinds.Notifier(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notifier.Notifier, notifier.Notifier))
	local function unwrap(value)
		--: is(value, notifier.Notifier)
		--: returns(notifier.Notifier)
		return Notifier_originals[value] or value
	end
	local function wrap(value)
		--: is(value, notifier.Notifier)
		--: returns(notifier.Notifier)
		local own_find_abilities = value.find_abilities
		local own_show_notification = value.show_notification
		local kept = {} --: is(kept, List(notifier.Notifier))
		local function on() return kept[1] or value end
		local wrapped = {
			find_abilities = call_observer.wrap_async_function(own_find_abilities, kinds.Abilities(watcher), watcher.began, function(result)
				local call = { does = "notifier.Notifier.find_abilities", on = on(), result = result } --: is(call, Notifier_find_abilities)
				return call
			end),
			show_notification = function(given, told)
			local given_noted = kinds.Notification(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_show_notification(kinds.Notification(watcher).unwrap(given), own_told) end, kinds.Reaction(watcher), watcher.began, function(result)
				local call = { does = "notifier.Notifier.show_notification", on = on(), given = given_noted, result = result } --: is(call, Notifier_show_notification)
				return call
			end)(told)
		end,
		} --: is(wrapped, notifier.Notifier)
		kept[1] = wrapped
		Notifier_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Notifier(_)
	--: is(_, notifier.Notifier)
	--: returns(String)
	return "Notifier"
end
function walks.Notifier(value, visitor)
	--: is(value, notifier.Notifier)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Notifier
	if take then take(value) end
end

function M.HandedOn(value, watcher)
	--: is(value, notifier.HandedOn)
	--: is(watcher, Watcher)
	--: returns(notifier.HandedOn)
	return kinds.HandedOn(watcher).wrap(value)
end

function M.Notifier(value, watcher)
	--: is(value, notifier.Notifier)
	--: is(watcher, Watcher)
	--: returns(notifier.Notifier)
	return kinds.Notifier(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "notifier.HandedOn.withdraw_notification" then
		walks.HandedOn(call.on, visitor)
	elseif call.does == "notifier.Notifier.find_abilities" then
		walks.Notifier(call.on, visitor)
	else
		walks.Notifier(call.on, visitor)
		call_observer.walk_result(walks.Reaction)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "notifier.HandedOn.withdraw_notification" then
		return texts.HandedOn(call.on) .. ": withdraw_notification()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "notifier.Notifier.find_abilities" then
		return texts.Notifier(call.on) .. ": find_abilities()" .. call_observer.result_text(texts.Abilities)(call.result)
	else
		return texts.Notifier(call.on) .. ": show_notification(" .. texts.Notification(call.given) .. ")" .. call_observer.result_text(texts.Reaction)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
