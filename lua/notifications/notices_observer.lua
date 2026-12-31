-- From lua/notifications/notices.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local notices = require("notifications.notices")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Notice.text", "Notice.title")
--: Notice = { sender_name = Optional(String), title = call_observer.ObservedContent, text = call_observer.ObservedContent, urgency = notices.Urgency, answers = List(String), sent_at_unix_seconds = Number, choose = Optional(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation })), dismiss = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), is_same_as = Function({ notices.Notice }, { Boolean }) }
--: Came = { discriminator = "came", notice = Notice }
--: ChangedNotice = { discriminator = "changed", notice = Notice }
--: TakenBack = { discriminator = "taken back", notice = Notice }
--: SeenElsewhere = { discriminator = "seen elsewhere", notice = Notice }
--: Happening = OneOf(Came, ChangedNotice, TakenBack, SeenElsewhere)
--: Notice_choose = { does = "notices.Notice.choose", on = Notice, given = Number, result = Optional(results.Result(results.NoValue)) }
--: Notice_dismiss = { does = "notices.Notice.dismiss", on = Notice, result = Optional(results.Result(results.NoValue)) }
--: Notices_follow = { does = "notices.Notices.follow", on = notices.Notices, heard = Optional(call_observer.SubscriptionEvent(Happening)) }
--: Call = OneOf(Notice_choose, Notice_dismiss, Notices_follow)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Notice = Optional(Function({ Notice }, {})), Notices = Optional(Function({ notices.Notices }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Notice_originals = weak_map() --: is(Notice_originals, Map(notices.Notice, notices.Notice))
local Notices_originals = weak_map() --: is(Notices_originals, Map(notices.Notices, notices.Notices))
local Notice_whole = weak_map() --: is(Notice_whole, Map(Notice, notices.Notice))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Urgency(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(notices.Urgency, notices.Urgency))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Urgency(value)
	--: is(value, notices.Urgency)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Notice(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notices.Notice, Notice))
	local function create_observed_value(value)
		--: is(value, notices.Notice)
		--: returns(Notice)
		local own = { sender_name = value.sender_name, title = call_observer.create_content_wrapper(keeps(watcher, "Notice.title")).create_observed_value(value.title), text = call_observer.create_content_wrapper(keeps(watcher, "Notice.text")).create_observed_value(value.text), urgency = value.urgency, answers = value.answers, sent_at_unix_seconds = value.sent_at_unix_seconds, choose = value.choose, dismiss = value.dismiss, is_same_as = value.is_same_as } --: is(own, Notice)
		if keeps(watcher, "Notice.text") and keeps(watcher, "Notice.title") then Notice_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, notices.Notice)
		--: returns(notices.Notice)
		return Notice_originals[value] or value
	end
	local function wrap(value)
		--: is(value, notices.Notice)
		--: returns(notices.Notice)
		local own_choose = value.choose
		local own_dismiss = value.dismiss
		local kept = {} --: is(kept, List(notices.Notice))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			sender_name = value.sender_name,
			title = value.title,
			text = value.text,
			urgency = value.urgency,
			answers = value.answers,
			sent_at_unix_seconds = value.sent_at_unix_seconds,
			choose = own_choose and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_choose(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "notices.Notice.choose", on = on(), given = given_noted, result = result } --: is(call, Notice_choose)
				return call
			end)(told)
		end or nil,
			dismiss = own_dismiss and call_observer.wrap_async_function(own_dismiss, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "notices.Notice.dismiss", on = on(), result = result } --: is(call, Notice_dismiss)
				return call
			end) or nil,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Notice(watcher)),
		} --: is(wrapped, notices.Notice)
		kept[1] = wrapped
		Notice_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Notice(value)
	--: is(value, Notice)
	--: returns(String)
	return call_observer.format_record("Notice", call_observer.format_field("sender_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.sender_name)) .. call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("urgency", texts.Urgency(value.urgency)) .. call_observer.format_field("answers", call_observer.create_list_formatter(call_observer.quote_text)(value.answers)) .. call_observer.format_field("sent_at_unix_seconds", call_observer.text_from_number(value.sent_at_unix_seconds)))
end
function walks.Notice(value, visitor)
	--: is(value, Notice)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Notice
	if take then take(value) end
end

function kinds.Came(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notices.Came, Came))
	local function create_observed_value(value)
		--: is(value, notices.Came)
		--: returns(Came)
		local own = { discriminator = "came", notice = kinds.Notice(watcher).create_observed_value(value.notice) } --: is(own, Came)
		return own
	end
	local function unwrap(value)
		--: is(value, notices.Came)
		--: returns(notices.Came)
		return { discriminator = "came", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end
	local function wrap(value)
		--: is(value, notices.Came)
		--: returns(notices.Came)
		return {
			discriminator = "came",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Came(value)
	--: is(value, Came)
	--: returns(String)
	return call_observer.format_record("Came", call_observer.format_field("notice", texts.Notice(value.notice)))
end
function walks.Came(value, visitor)
	--: is(value, Came)
	--: is(visitor, Visitor)
	--: returns()
	walks.Notice(value.notice, visitor)
end

function kinds.ChangedNotice(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notices.ChangedNotice, ChangedNotice))
	local function create_observed_value(value)
		--: is(value, notices.ChangedNotice)
		--: returns(ChangedNotice)
		local own = { discriminator = "changed", notice = kinds.Notice(watcher).create_observed_value(value.notice) } --: is(own, ChangedNotice)
		return own
	end
	local function unwrap(value)
		--: is(value, notices.ChangedNotice)
		--: returns(notices.ChangedNotice)
		return { discriminator = "changed", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end
	local function wrap(value)
		--: is(value, notices.ChangedNotice)
		--: returns(notices.ChangedNotice)
		return {
			discriminator = "changed",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.ChangedNotice(value)
	--: is(value, ChangedNotice)
	--: returns(String)
	return call_observer.format_record("ChangedNotice", call_observer.format_field("notice", texts.Notice(value.notice)))
end
function walks.ChangedNotice(value, visitor)
	--: is(value, ChangedNotice)
	--: is(visitor, Visitor)
	--: returns()
	walks.Notice(value.notice, visitor)
end

function kinds.TakenBack(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notices.TakenBack, TakenBack))
	local function create_observed_value(value)
		--: is(value, notices.TakenBack)
		--: returns(TakenBack)
		local own = { discriminator = "taken back", notice = kinds.Notice(watcher).create_observed_value(value.notice) } --: is(own, TakenBack)
		return own
	end
	local function unwrap(value)
		--: is(value, notices.TakenBack)
		--: returns(notices.TakenBack)
		return { discriminator = "taken back", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end
	local function wrap(value)
		--: is(value, notices.TakenBack)
		--: returns(notices.TakenBack)
		return {
			discriminator = "taken back",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TakenBack(value)
	--: is(value, TakenBack)
	--: returns(String)
	return call_observer.format_record("TakenBack", call_observer.format_field("notice", texts.Notice(value.notice)))
end
function walks.TakenBack(value, visitor)
	--: is(value, TakenBack)
	--: is(visitor, Visitor)
	--: returns()
	walks.Notice(value.notice, visitor)
end

function kinds.SeenElsewhere(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notices.SeenElsewhere, SeenElsewhere))
	local function create_observed_value(value)
		--: is(value, notices.SeenElsewhere)
		--: returns(SeenElsewhere)
		local own = { discriminator = "seen elsewhere", notice = kinds.Notice(watcher).create_observed_value(value.notice) } --: is(own, SeenElsewhere)
		return own
	end
	local function unwrap(value)
		--: is(value, notices.SeenElsewhere)
		--: returns(notices.SeenElsewhere)
		return { discriminator = "seen elsewhere", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end
	local function wrap(value)
		--: is(value, notices.SeenElsewhere)
		--: returns(notices.SeenElsewhere)
		return {
			discriminator = "seen elsewhere",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.SeenElsewhere(value)
	--: is(value, SeenElsewhere)
	--: returns(String)
	return call_observer.format_record("SeenElsewhere", call_observer.format_field("notice", texts.Notice(value.notice)))
end
function walks.SeenElsewhere(value, visitor)
	--: is(value, SeenElsewhere)
	--: is(visitor, Visitor)
	--: returns()
	walks.Notice(value.notice, visitor)
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notices.Happening, Happening))
	local function create_observed_value(value)
		--: is(value, notices.Happening)
		--: returns(Happening)
		if value.discriminator == "came" then return kinds.Came(watcher).create_observed_value(value)
		elseif value.discriminator == "changed" then return kinds.ChangedNotice(watcher).create_observed_value(value)
		elseif value.discriminator == "taken back" then return kinds.TakenBack(watcher).create_observed_value(value)
		else return kinds.SeenElsewhere(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, notices.Happening)
		--: returns(notices.Happening)
		if value.discriminator == "came" then return kinds.Came(watcher).unwrap(value)
		elseif value.discriminator == "changed" then return kinds.ChangedNotice(watcher).unwrap(value)
		elseif value.discriminator == "taken back" then return kinds.TakenBack(watcher).unwrap(value)
		else return kinds.SeenElsewhere(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notices.Happening)
		--: returns(notices.Happening)
		if value.discriminator == "came" then return kinds.Came(watcher).wrap(value)
		elseif value.discriminator == "changed" then return kinds.ChangedNotice(watcher).wrap(value)
		elseif value.discriminator == "taken back" then return kinds.TakenBack(watcher).wrap(value)
		else return kinds.SeenElsewhere(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Happening(value)
	--: is(value, Happening)
	--: returns(String)
		if value.discriminator == "came" then return texts.Came(value)
		elseif value.discriminator == "changed" then return texts.ChangedNotice(value)
		elseif value.discriminator == "taken back" then return texts.TakenBack(value)
		else return texts.SeenElsewhere(value) end
end
function walks.Happening(value, visitor)
	--: is(value, Happening)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "came" then walks.Came(value, visitor)
		elseif value.discriminator == "changed" then walks.ChangedNotice(value, visitor)
		elseif value.discriminator == "taken back" then walks.TakenBack(value, visitor)
		else walks.SeenElsewhere(value, visitor) end
end

function kinds.Notices(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notices.Notices, notices.Notices))
	local function unwrap(value)
		--: is(value, notices.Notices)
		--: returns(notices.Notices)
		return Notices_originals[value] or value
	end
	local function wrap(value)
		--: is(value, notices.Notices)
		--: returns(notices.Notices)
		local own_follow = value.follow
		local kept = {} --: is(kept, List(notices.Notices))
		local function on() return kept[1] or value end
		local wrapped = {
			follow = call_observer.observe_subscription(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "notices.Notices.follow", on = on(), heard = heard } --: is(call, Notices_follow)
				return call
			end),
		} --: is(wrapped, notices.Notices)
		kept[1] = wrapped
		Notices_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Notices(_)
	--: is(_, notices.Notices)
	--: returns(String)
	return "Notices"
end
function walks.Notices(value, visitor)
	--: is(value, notices.Notices)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Notices
	if take then take(value) end
end

function M.Notice(value, watcher)
	--: is(value, notices.Notice)
	--: is(watcher, Watcher)
	--: returns(notices.Notice)
	return kinds.Notice(watcher).wrap(value)
end

function M.Notices(value, watcher)
	--: is(value, notices.Notices)
	--: is(watcher, Watcher)
	--: returns(notices.Notices)
	return kinds.Notices(watcher).wrap(value)
end

function M.whole_Notice(value)
	--: is(value, Notice)
	--: returns(Optional(notices.Notice))
	return Notice_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "notices.Notice.choose" then
		walks.Notice(call.on, visitor)
	elseif call.does == "notices.Notice.dismiss" then
		walks.Notice(call.on, visitor)
	else
		walks.Notices(call.on, visitor)
		call_observer.walk_subscription_event(walks.Happening)(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "notices.Notice.choose" then
		return texts.Notice(call.on) .. ": choose(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "notices.Notice.dismiss" then
		return texts.Notice(call.on) .. ": dismiss()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	else
		return texts.Notices(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.Happening)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
