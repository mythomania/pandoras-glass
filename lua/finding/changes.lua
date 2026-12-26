-- What has changed in a place since somebody looked at it last, without reading again what is as it was. For whoever follows a place or files what is in it; it's no part of the interfaces of calendars, notes and so on.
--
--   Known: what was seen last. token: what the place said then. list_stamps(keys, told): for each the stamp that it had, "" if it wasn't seen
--   Changes(T): token: for the next time. changed: all that are new or others now, with a stamp each: another one once the thing is another; "": nobody can say, so it comes again the next time. thing: nil: it's
--       something else than what is asked for here
--     is_all: what is neither in `same` nor in `changed` isn't there any more. Else only what is in `gone` isn't, and of all others nothing is said
--     unknown_below: of what has a key that begins so nothing is known, as it couldn't be looked at. losses: that, and what couldn't be read or understood
--     list_more: the next part, for places with many; is_all is about all parts together
--   changes.none(is_all): a Changes without anything. changes.nothing(tools): a Known. changes.remembered(tools, token, stamps): one for what is in a Map from keys to stamps
--   changes.stamp(file, unix_seconds) -> the stamp of a files.file's File
--   changes.compare(known, listed, fail, next_): listed: { key, stamp } of each that there is now. next_(same, others): the keys, and those of `listed` that weren't so
--   changes.of_all(things, known, told): tells the Changes: things: a Changed(T) of each that there is now, for a place that can only tell all
--   changes.changed(new, make) -> the same Changes with make(thing) for each: a thing, or nil if it's something else
local files = require("files.file")
local results = require("results")

local M = {}

--: Known = { token = String, list_stamps = Function({ List(String), results.Told(List(String)) }, { results.Running }) }
--: Listed = { key = String, stamp = String }
--: function Changed(T) return { key = String, stamp = String, thing = Optional(T) } end
--: function Changes(T) return { token = String, is_all = Boolean, same = List(String), changed = List(Changed(T)), gone = List(String), unknown_below = List(String), losses = List(results.Loss), list_more = Optional(Function({ results.Told(Changes(T)) }, { results.Running })) } end

function M.none(is_all) return { token = "", is_all = is_all, same = {}, changed = {}, gone = {}, unknown_below = {}, losses = {}, list_more = nil } end
--: is_function(M.none, { Boolean }, { Changes(T) })

function M.remembered(tools, token, stamps)
	--: is(tools, results.Tools); is(token, String); is(stamps, Map(String, String))
	return { token = token, list_stamps = function(keys, told)
		local all = {}
		--: is(all, List(String))
		for i, key in ipairs(keys) do all[i] = stamps[key] or "" end
		return results.later(tools, told, results.done(all))
	end }
end
--: is_function(M.remembered, { results.Tools, String, Map(String, String) }, { Known })
function M.nothing(tools) return M.remembered(tools, "", {}) end
--: is_function(M.nothing, { results.Tools }, { Known })

-- The time of a file can stay the same if it's changed again this soon.
local TOO_NEW_SECONDS = 2

function M.stamp(file, unix_seconds)
	--: is(file, files.File); is(unix_seconds, Number)
	local at, size = file.changed_at_unix_seconds, file.size_bytes
	return at and size and unix_seconds - at > TOO_NEW_SECONDS and ("%.9f %.0f %s"):format(at, size, file.version or "") or ""
end
--: is_function(M.stamp, { files.File, Number }, { String })

function M.compare(known, listed, fail, next_)
	--: is(known, Known); is(listed, List(Listed)); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ List(String), List(Listed) }, {}))
	local keys = {}
	--: is(keys, List(String))
	for i, one in ipairs(listed) do keys[i] = one.key end
	return known.list_stamps(keys, function(stamps)
		if stamps.is ~= "done" then return fail(stamps) end
		local same, others = {}, {}
		--: is(same, List(String)); is(others, List(Listed))
		for i, one in ipairs(listed) do
			if one.stamp ~= "" and stamps.value[i] == one.stamp then same[#same + 1] = one.key else others[#others + 1] = one end
		end
		next_(same, others)
	end)
end
--: is_function(M.compare, { Known, List(Listed), Function({ results.Trouble }, {}), Function({ List(String), List(Listed) }, {}) }, { results.Running })

function M.of_all(things, known, told)
	--: is(things, List(Changed(T))); is(known, Known); is(told, results.Told(Changes(T)))
	local listed, by_key = {}, {}
	--: is(listed, List(Listed)); is(by_key, Map(String, Changed(T)))
	for i, one in ipairs(things) do listed[i], by_key[one.key] = { key = one.key, stamp = one.stamp }, one end
	return M.compare(known, listed, told, function(same, others)
		local own = M.none(true) --: is(own, Changes(T))
		own.same = same
		for _, one in ipairs(others) do own.changed[#own.changed + 1] = by_key[one.key] end
		told(results.done(own))
	end)
end
--: is_function(M.of_all, { List(Changed(T)), Known, results.Told(Changes(T)) }, { results.Running })

function M.changed(new, make)
	--: is(new, Changes(T)); is(make, Function({ T }, { Optional(U) }))
	local all, more = {}, new.list_more
	--: is(all, List(Changed(U)))
	for i, one in ipairs(new.changed) do
		local thing, made = one.thing, nil
		--: is(made, Optional(U))
		if thing ~= nil then made = make(thing) end
		all[i] = { key = one.key, stamp = one.stamp, thing = made }
	end
	local own = { token = new.token, is_all = new.is_all, same = new.same, changed = all, gone = new.gone, unknown_below = new.unknown_below, losses = new.losses, list_more = nil } --: is(own, Changes(U))
	if more then own.list_more = function(told) return more(function(next_part) if next_part.is == "done" then told(results.done(M.changed(next_part.value, make))) else told(next_part) end end) end end
	return own
end
--: is_function(M.changed, { Changes(T), Function({ T }, { Optional(U) }) }, { Changes(U) })

return M
