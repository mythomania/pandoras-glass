-- From lua/notifications/notices.lua. Made by tools/watched/write.lua: don't change it here.
local notices = require("notifications.notices")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Notice_originals = weak_map() --: is(Notice_originals, Map(notices.Notice, notices.Notice))
local Notices_originals = weak_map() --: is(Notices_originals, Map(notices.Notices, notices.Notices))

function kinds.Urgency(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, notices.Urgency)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, notices.Urgency)
		return value
	end, unwrap = function(value)
		--: is(value, notices.Urgency)
		return value
	end }
end
--: is_function(kinds.Urgency, { Watcher }, { watching.Kind(notices.Urgency) })

function kinds.Notice(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, notices.Notice)
		return "Notice { sender_name = " .. watching.optional(watching.text(watcher, "Notice.sender_name")).describe(value.sender_name) .. ", title = " .. watching.text(watcher, "Notice.title").describe(value.title) .. ", text = " .. watching.text(watcher, "Notice.text").describe(value.text) .. ", urgency = " .. kinds.Urgency(watcher).describe(value.urgency) .. ", answers = " .. watching.list(watching.text(watcher, "Notice.answers")).describe(value.answers) .. ", sent_at_unix_seconds = " .. watching.number.describe(value.sent_at_unix_seconds) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, notices.Notice)
		return Notice_originals[value] or value
	end, wrap = function(value)
		--: is(value, notices.Notice)
		local function on() return describe(value) end
		local wrapped = {
			sender_name = value.sender_name,
			title = value.title,
			text = value.text,
			urgency = value.urgency,
			answers = value.answers,
			sent_at_unix_seconds = value.sent_at_unix_seconds,
			choose = value.choose and watching.called_with(watcher, on, "choose", value.choose, watching.number, watching.nothing) or nil,
			dismiss = value.dismiss and watching.called(watcher, on, "dismiss", value.dismiss, watching.nothing) or nil,
			is_same_as = watching.same(value.is_same_as, kinds.Notice(watcher)),
		} --: is(wrapped, notices.Notice)
		Notice_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Notice, { Watcher }, { watching.Kind(notices.Notice) })

function kinds.Came(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, notices.Came)
		return "Came { notice = " .. kinds.Notice(watcher).describe(value.notice) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, notices.Came)
		return { is = "came", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end, wrap = function(value)
		--: is(value, notices.Came)
		return {
			is = "came",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end }
end
--: is_function(kinds.Came, { Watcher }, { watching.Kind(notices.Came) })

function kinds.ChangedNotice(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, notices.ChangedNotice)
		return "ChangedNotice { notice = " .. kinds.Notice(watcher).describe(value.notice) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, notices.ChangedNotice)
		return { is = "changed", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end, wrap = function(value)
		--: is(value, notices.ChangedNotice)
		return {
			is = "changed",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end }
end
--: is_function(kinds.ChangedNotice, { Watcher }, { watching.Kind(notices.ChangedNotice) })

function kinds.TakenBack(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, notices.TakenBack)
		return "TakenBack { notice = " .. kinds.Notice(watcher).describe(value.notice) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, notices.TakenBack)
		return { is = "taken back", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end, wrap = function(value)
		--: is(value, notices.TakenBack)
		return {
			is = "taken back",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end }
end
--: is_function(kinds.TakenBack, { Watcher }, { watching.Kind(notices.TakenBack) })

function kinds.SeenElsewhere(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, notices.SeenElsewhere)
		return "SeenElsewhere { notice = " .. kinds.Notice(watcher).describe(value.notice) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, notices.SeenElsewhere)
		return { is = "seen elsewhere", notice = kinds.Notice(watcher).unwrap(value.notice) }
	end, wrap = function(value)
		--: is(value, notices.SeenElsewhere)
		return {
			is = "seen elsewhere",
			notice = kinds.Notice(watcher).wrap(value.notice),
		}
	end }
end
--: is_function(kinds.SeenElsewhere, { Watcher }, { watching.Kind(notices.SeenElsewhere) })

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, notices.Happening)
		if value.is == "came" then return kinds.Came(watcher).describe(value)
		elseif value.is == "changed" then return kinds.ChangedNotice(watcher).describe(value)
		elseif value.is == "taken back" then return kinds.TakenBack(watcher).describe(value)
		else return kinds.SeenElsewhere(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, notices.Happening)
		if value.is == "came" then return kinds.Came(watcher).wrap(value)
		elseif value.is == "changed" then return kinds.ChangedNotice(watcher).wrap(value)
		elseif value.is == "taken back" then return kinds.TakenBack(watcher).wrap(value)
		else return kinds.SeenElsewhere(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, notices.Happening)
		if value.is == "came" then return kinds.Came(watcher).unwrap(value)
		elseif value.is == "changed" then return kinds.ChangedNotice(watcher).unwrap(value)
		elseif value.is == "taken back" then return kinds.TakenBack(watcher).unwrap(value)
		else return kinds.SeenElsewhere(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(notices.Happening) })

function kinds.Notices(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Notices"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, notices.Notices)
		return Notices_originals[value] or value
	end, wrap = function(value)
		--: is(value, notices.Notices)
		local function on() return describe() end
		local wrapped = {
			follow = watching.following(watcher, on, "follow", value.follow, kinds.Happening(watcher)),
		} --: is(wrapped, notices.Notices)
		Notices_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Notices, { Watcher }, { watching.Kind(notices.Notices) })

function M.Notices(value, watcher)
	--: is(value, notices.Notices)
	--: is(watcher, Watcher)
	return kinds.Notices(watcher).wrap(value)
end
--: is_function(M.Notices, { notices.Notices, Watcher }, { notices.Notices })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
