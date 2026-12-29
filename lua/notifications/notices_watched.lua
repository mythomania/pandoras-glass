-- From lua/notifications/notices.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local notices = require("notifications.notices")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Notice.text", "Notice.title")
--: Notice = { sender_name = Optional(String), title = watching.Content, text = watching.Content, urgency = notices.Urgency, answers = List(String), sent_at_unix_seconds = Number, choose = Optional(Function({ Number, results.Told(results.Nothing) }, { results.Running })), dismiss = Optional(Function({ results.Told(results.Nothing) }, { results.Running })), is_same_as = Function({ notices.Notice }, { Boolean }) }
--: Came = { is = "came", notice = Notice }
--: ChangedNotice = { is = "changed", notice = Notice }
--: TakenBack = { is = "taken back", notice = Notice }
--: SeenElsewhere = { is = "seen elsewhere", notice = Notice }
--: Happening = OneOf(Came, ChangedNotice, TakenBack, SeenElsewhere)
--: Notice_choose = { does = "notices.Notice.choose", on = Notice, given = Number, result = Optional(results.Result(results.Nothing)) }
--: Notice_dismiss = { does = "notices.Notice.dismiss", on = Notice, result = Optional(results.Result(results.Nothing)) }
--: Notices_follow = { does = "notices.Notices.follow", on = notices.Notices, heard = Optional(watching.Heard(Happening)) }
--: Call = OneOf(Notice_choose, Notice_dismiss, Notices_follow)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Notice = Optional(Function({ Notice }, {})), Notices = Optional(Function({ notices.Notices }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Notice_originals = weak_map() --: is(Notice_originals, Map(notices.Notice, notices.Notice))
local Notices_originals = weak_map() --: is(Notices_originals, Map(notices.Notices, notices.Notices))
local Notice_whole = weak_map() --: is(Notice_whole, Map(Notice, notices.Notice))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Urgency(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Urgency, { Watcher }, { watching.Kind(notices.Urgency, notices.Urgency) })
function texts.Urgency(value)
	--: is(value, notices.Urgency)
	return watching.quoted(value)
end

function kinds.Notice(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notices.Notice)
		local own = { sender_name = value.sender_name, title = watching.content(keeps(watcher, "Notice.title")).note(value.title), text = watching.content(keeps(watcher, "Notice.text")).note(value.text), urgency = value.urgency, answers = value.answers, sent_at_unix_seconds = value.sent_at_unix_seconds, choose = value.choose, dismiss = value.dismiss, is_same_as = value.is_same_as } --: is(own, Notice)
		if keeps(watcher, "Notice.text") and keeps(watcher, "Notice.title") then Notice_whole[own] = value end
		return own
	end
	--: is_function(note, { notices.Notice }, { Notice })
	local function unwrap(value)
		--: is(value, notices.Notice)
		return Notice_originals[value] or value
	end
	--: is_function(unwrap, { notices.Notice }, { notices.Notice })
	local function wrap(value)
		--: is(value, notices.Notice)
		local own_choose = value.choose
		local own_dismiss = value.dismiss
		local kept = {} --: is(kept, List(notices.Notice))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			sender_name = value.sender_name,
			title = value.title,
			text = value.text,
			urgency = value.urgency,
			answers = value.answers,
			sent_at_unix_seconds = value.sent_at_unix_seconds,
			choose = own_choose and function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_choose(watching.number.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "notices.Notice.choose", on = on(), given = given_noted, result = result } --: is(call, Notice_choose)
				return call
			end)(told)
		end or nil,
			dismiss = own_dismiss and watching.called(own_dismiss, watching.nothing, watcher.began, function(result)
				local call = { does = "notices.Notice.dismiss", on = on(), result = result } --: is(call, Notice_dismiss)
				return call
			end) or nil,
			is_same_as = watching.compared(value.is_same_as, kinds.Notice(watcher)),
		} --: is(wrapped, notices.Notice)
		kept[1] = wrapped
		Notice_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { notices.Notice }, { notices.Notice })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Notice, { Watcher }, { watching.Kind(notices.Notice, Notice) })
function texts.Notice(value)
	--: is(value, Notice)
	return watching.fields("Notice", watching.field("sender_name", watching.optional_text(watching.quoted)(value.sender_name)) .. watching.field("title", watching.content_text(value.title)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("urgency", texts.Urgency(value.urgency)) .. watching.field("answers", watching.list_text(watching.quoted)(value.answers)) .. watching.field("sent_at_unix_seconds", watching.number_text(value.sent_at_unix_seconds)))
end
function walks.Notice(value, visitor)
	--: is(value, Notice)
	--: is(visitor, Visitor)
	local take = visitor.Notice
	if take then take(value) end
end

function kinds.Came(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notices.Came)
		local own = { is = "came", notice = kinds.Notice(watcher).note(value.notice) } --: is(own, Came)
		return own
	end
	--: is_function(note, { notices.Came }, { Came })
	local function unwrap(value)
		--: is(value, notices.Came)
		return { is = "came", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end
	--: is_function(unwrap, { notices.Came }, { notices.Came })
	local function wrap(value)
		--: is(value, notices.Came)
		return {
			is = "came",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end
	--: is_function(wrap, { notices.Came }, { notices.Came })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Came, { Watcher }, { watching.Kind(notices.Came, Came) })
function texts.Came(value)
	--: is(value, Came)
	return watching.fields("Came", watching.field("notice", texts.Notice(value.notice)))
end
function walks.Came(value, visitor)
	--: is(value, Came)
	--: is(visitor, Visitor)
	walks.Notice(value.notice, visitor)
end

function kinds.ChangedNotice(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notices.ChangedNotice)
		local own = { is = "changed", notice = kinds.Notice(watcher).note(value.notice) } --: is(own, ChangedNotice)
		return own
	end
	--: is_function(note, { notices.ChangedNotice }, { ChangedNotice })
	local function unwrap(value)
		--: is(value, notices.ChangedNotice)
		return { is = "changed", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end
	--: is_function(unwrap, { notices.ChangedNotice }, { notices.ChangedNotice })
	local function wrap(value)
		--: is(value, notices.ChangedNotice)
		return {
			is = "changed",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end
	--: is_function(wrap, { notices.ChangedNotice }, { notices.ChangedNotice })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.ChangedNotice, { Watcher }, { watching.Kind(notices.ChangedNotice, ChangedNotice) })
function texts.ChangedNotice(value)
	--: is(value, ChangedNotice)
	return watching.fields("ChangedNotice", watching.field("notice", texts.Notice(value.notice)))
end
function walks.ChangedNotice(value, visitor)
	--: is(value, ChangedNotice)
	--: is(visitor, Visitor)
	walks.Notice(value.notice, visitor)
end

function kinds.TakenBack(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notices.TakenBack)
		local own = { is = "taken back", notice = kinds.Notice(watcher).note(value.notice) } --: is(own, TakenBack)
		return own
	end
	--: is_function(note, { notices.TakenBack }, { TakenBack })
	local function unwrap(value)
		--: is(value, notices.TakenBack)
		return { is = "taken back", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end
	--: is_function(unwrap, { notices.TakenBack }, { notices.TakenBack })
	local function wrap(value)
		--: is(value, notices.TakenBack)
		return {
			is = "taken back",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end
	--: is_function(wrap, { notices.TakenBack }, { notices.TakenBack })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TakenBack, { Watcher }, { watching.Kind(notices.TakenBack, TakenBack) })
function texts.TakenBack(value)
	--: is(value, TakenBack)
	return watching.fields("TakenBack", watching.field("notice", texts.Notice(value.notice)))
end
function walks.TakenBack(value, visitor)
	--: is(value, TakenBack)
	--: is(visitor, Visitor)
	walks.Notice(value.notice, visitor)
end

function kinds.SeenElsewhere(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notices.SeenElsewhere)
		local own = { is = "seen elsewhere", notice = kinds.Notice(watcher).note(value.notice) } --: is(own, SeenElsewhere)
		return own
	end
	--: is_function(note, { notices.SeenElsewhere }, { SeenElsewhere })
	local function unwrap(value)
		--: is(value, notices.SeenElsewhere)
		return { is = "seen elsewhere", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end
	--: is_function(unwrap, { notices.SeenElsewhere }, { notices.SeenElsewhere })
	local function wrap(value)
		--: is(value, notices.SeenElsewhere)
		return {
			is = "seen elsewhere",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end
	--: is_function(wrap, { notices.SeenElsewhere }, { notices.SeenElsewhere })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.SeenElsewhere, { Watcher }, { watching.Kind(notices.SeenElsewhere, SeenElsewhere) })
function texts.SeenElsewhere(value)
	--: is(value, SeenElsewhere)
	return watching.fields("SeenElsewhere", watching.field("notice", texts.Notice(value.notice)))
end
function walks.SeenElsewhere(value, visitor)
	--: is(value, SeenElsewhere)
	--: is(visitor, Visitor)
	walks.Notice(value.notice, visitor)
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notices.Happening)
		if value.is == "came" then return kinds.Came(watcher).note(value)
		elseif value.is == "changed" then return kinds.ChangedNotice(watcher).note(value)
		elseif value.is == "taken back" then return kinds.TakenBack(watcher).note(value)
		else return kinds.SeenElsewhere(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, notices.Happening)
		if value.is == "came" then return kinds.Came(watcher).unwrap(value)
		elseif value.is == "changed" then return kinds.ChangedNotice(watcher).unwrap(value)
		elseif value.is == "taken back" then return kinds.TakenBack(watcher).unwrap(value)
		else return kinds.SeenElsewhere(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notices.Happening)
		if value.is == "came" then return kinds.Came(watcher).wrap(value)
		elseif value.is == "changed" then return kinds.ChangedNotice(watcher).wrap(value)
		elseif value.is == "taken back" then return kinds.TakenBack(watcher).wrap(value)
		else return kinds.SeenElsewhere(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(notices.Happening, Happening) })
function texts.Happening(value)
	--: is(value, Happening)
		if value.is == "came" then return texts.Came(value)
		elseif value.is == "changed" then return texts.ChangedNotice(value)
		elseif value.is == "taken back" then return texts.TakenBack(value)
		else return texts.SeenElsewhere(value) end
end
function walks.Happening(value, visitor)
	--: is(value, Happening)
	--: is(visitor, Visitor)
		if value.is == "came" then walks.Came(value, visitor)
		elseif value.is == "changed" then walks.ChangedNotice(value, visitor)
		elseif value.is == "taken back" then walks.TakenBack(value, visitor)
		else walks.SeenElsewhere(value, visitor) end
end

function kinds.Notices(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, notices.Notices)
		return Notices_originals[value] or value
	end
	--: is_function(unwrap, { notices.Notices }, { notices.Notices })
	local function wrap(value)
		--: is(value, notices.Notices)
		local own_follow = value.follow
		local kept = {} --: is(kept, List(notices.Notices))
		local function on() return kept[1] or value end
		local wrapped = {
			follow = watching.followed(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "notices.Notices.follow", on = on(), heard = heard } --: is(call, Notices_follow)
				return call
			end),
		} --: is(wrapped, notices.Notices)
		kept[1] = wrapped
		Notices_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { notices.Notices }, { notices.Notices })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Notices, { Watcher }, { watching.Kind(notices.Notices, notices.Notices) })
function texts.Notices(_)
	--: is(_, notices.Notices)
	return "Notices"
end
function walks.Notices(value, visitor)
	--: is(value, notices.Notices)
	--: is(visitor, Visitor)
	local take = visitor.Notices
	if take then take(value) end
end

function M.Notice(value, watcher)
	--: is(value, notices.Notice)
	--: is(watcher, Watcher)
	return kinds.Notice(watcher).wrap(value)
end
--: is_function(M.Notice, { notices.Notice, Watcher }, { notices.Notice })

function M.Notices(value, watcher)
	--: is(value, notices.Notices)
	--: is(watcher, Watcher)
	return kinds.Notices(watcher).wrap(value)
end
--: is_function(M.Notices, { notices.Notices, Watcher }, { notices.Notices })

function M.whole_Notice(value)
	--: is(value, Notice)
	return Notice_whole[value]
end
--: is_function(M.whole_Notice, { Notice }, { Optional(notices.Notice) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "notices.Notice.choose" then
		walks.Notice(call.on, visitor)
	elseif call.does == "notices.Notice.dismiss" then
		walks.Notice(call.on, visitor)
	else
		walks.Notices(call.on, visitor)
		watching.walk_heard(walks.Happening)(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "notices.Notice.choose" then
		return texts.Notice(call.on) .. ": choose(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "notices.Notice.dismiss" then
		return texts.Notice(call.on) .. ": dismiss()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.Notices(call.on) .. ": follow()" .. watching.heard_text(texts.Happening)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
