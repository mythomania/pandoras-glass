-- From lua/notifications/notifier.lua. Made by tools/watched/write.lua: don't change it here.
local notifier = require("notifications.notifier")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local HandedOn_originals = weak_map() --: is(HandedOn_originals, Map(notifier.HandedOn, notifier.HandedOn))
local Notifier_originals = weak_map() --: is(Notifier_originals, Map(notifier.Notifier, notifier.Notifier))

function kinds.Urgency(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, notifier.Urgency)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, notifier.Urgency)
		return value
	end, unwrap = function(value)
		--: is(value, notifier.Urgency)
		return value
	end }
end
--: is_function(kinds.Urgency, { Watcher }, { watching.Kind(notifier.Urgency) })

function kinds.Notification(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, notifier.Notification)
		return "Notification { title = " .. watching.text(watcher, "Notification.title").describe(value.title) .. ", text = " .. watching.text(watcher, "Notification.text").describe(value.text) .. ", urgency = " .. kinds.Urgency(watcher).describe(value.urgency) .. ", answers = " .. watching.list(watching.text(watcher, "Notification.answers")).describe(value.answers) .. ", shown_ms = " .. watching.optional(watching.number).describe(value.shown_ms) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Notification, { Watcher }, { watching.Kind(notifier.Notification) })

function kinds.Chosen(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, notifier.Chosen)
		return "Chosen { answer = " .. watching.number.describe(value.answer) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Chosen, { Watcher }, { watching.Kind(notifier.Chosen) })

function kinds.Opened(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Opened"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Opened, { Watcher }, { watching.Kind(notifier.Opened) })

function kinds.Dismissed(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Dismissed"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Dismissed, { Watcher }, { watching.Kind(notifier.Dismissed) })

function kinds.Expired(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Expired"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Expired, { Watcher }, { watching.Kind(notifier.Expired) })

function kinds.HandedOn(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "HandedOn"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, notifier.HandedOn)
		return HandedOn_originals[value] or value
	end, wrap = function(value)
		--: is(value, notifier.HandedOn)
		local function on() return describe() end
		local wrapped = {
			is = "handed on",
			take_back = watching.called(watcher, on, "take_back", value.take_back, watching.nothing),
		} --: is(wrapped, notifier.HandedOn)
		HandedOn_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.HandedOn, { Watcher }, { watching.Kind(notifier.HandedOn) })

function kinds.Reaction(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, notifier.Reaction)
		if value.is == "chosen" then return kinds.Chosen(watcher).describe(value)
		elseif value.is == "opened" then return kinds.Opened(watcher).describe(value)
		elseif value.is == "dismissed" then return kinds.Dismissed(watcher).describe(value)
		elseif value.is == "expired" then return kinds.Expired(watcher).describe(value)
		else return kinds.HandedOn(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, notifier.Reaction)
		if value.is == "chosen" then return kinds.Chosen(watcher).wrap(value)
		elseif value.is == "opened" then return kinds.Opened(watcher).wrap(value)
		elseif value.is == "dismissed" then return kinds.Dismissed(watcher).wrap(value)
		elseif value.is == "expired" then return kinds.Expired(watcher).wrap(value)
		else return kinds.HandedOn(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, notifier.Reaction)
		if value.is == "chosen" then return kinds.Chosen(watcher).unwrap(value)
		elseif value.is == "opened" then return kinds.Opened(watcher).unwrap(value)
		elseif value.is == "dismissed" then return kinds.Dismissed(watcher).unwrap(value)
		elseif value.is == "expired" then return kinds.Expired(watcher).unwrap(value)
		else return kinds.HandedOn(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Reaction, { Watcher }, { watching.Kind(notifier.Reaction) })

function kinds.Abilities(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, notifier.Abilities)
		return "Abilities { has_answers = " .. watching.boolean.describe(value.has_answers) .. ", says_what_became_of_it = " .. watching.boolean.describe(value.says_what_became_of_it) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Abilities, { Watcher }, { watching.Kind(notifier.Abilities) })

function kinds.Notifier(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Notifier"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, notifier.Notifier)
		return Notifier_originals[value] or value
	end, wrap = function(value)
		--: is(value, notifier.Notifier)
		local function on() return describe() end
		local wrapped = {
			find_abilities = watching.called(watcher, on, "find_abilities", value.find_abilities, kinds.Abilities(watcher)),
			show = watching.called_with(watcher, on, "show", value.show, kinds.Notification(watcher), kinds.Reaction(watcher)),
		} --: is(wrapped, notifier.Notifier)
		Notifier_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Notifier, { Watcher }, { watching.Kind(notifier.Notifier) })

function M.Notifier(value, watcher)
	--: is(value, notifier.Notifier)
	--: is(watcher, Watcher)
	return kinds.Notifier(watcher).wrap(value)
end
--: is_function(M.Notifier, { notifier.Notifier, Watcher }, { notifier.Notifier })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
