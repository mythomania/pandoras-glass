-- What changed in a place since the last time, without reading unchanged things again. For following a place or indexing its content; it isn't part of the interfaces of calendars, notes and so on.
--
--   Known: the state from the last time. token: as returned by the place then. list_stamps(keys, told): the stamp of each at that time, "" if it's new
--   Changes(T): token: for the next time. changed: all that are new or have changed, with their stamps. A stamp changes whenever the thing does; "": unknown, so the thing is returned again the next time. thing: nil: it isn't
--       of the requested type
--     is_all: whether everything that is neither in `same` nor in `changed` has been removed. If not, only what is in `gone` was removed, and nothing is known about the rest
--     unknown_below: prefixes of keys whose things couldn't be examined, so their state is unknown. losses: these, and whatever couldn't be read or parsed
--     list_more: the next part, for large places; is_all refers to all parts together
--   changes.none(is_all): empty Changes. changes.nothing(tools): a Known for the first time. changes.remembered(tools, token, stamps): a Known from a Map of keys to stamps
--   changes.stamp(file, unix_seconds) -> the stamp of a files.file's File. changes.stamp_of(changed_at_unix_seconds, size_bytes, version, unix_seconds) -> the same, from the File's fields
--   changes.compare(known, listed, fail, next_): listed: { key, stamp } of everything that exists now. next_(same, others): the unchanged keys, and the entries of `listed` that are new or changed
--   changes.of_all(things, known, told): returns the Changes for a place that can only list everything. things: a Changed(T) for each
--   changes.changed(new, make) -> the same Changes with make(thing) for each: a thing, or nil if it's of another type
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

-- If a file is changed again within this time, its timestamp can stay the same.
local TOO_NEW_SECONDS = 2

function M.stamp_of(at, size, version, unix_seconds)
	--: is(at, Optional(Number)); is(size, Optional(Number)); is(version, Optional(String)); is(unix_seconds, Number)
	return at and size and unix_seconds - at > TOO_NEW_SECONDS and ("%.9f %.0f %s"):format(at, size, version or "") or ""
end
--: is_function(M.stamp_of, { Optional(Number), Optional(Number), Optional(String), Number }, { String })

function M.stamp(file, unix_seconds)
	--: is(file, files.File); is(unix_seconds, Number)
	return M.stamp_of(file.changed_at_unix_seconds, file.size_bytes, file.version, unix_seconds)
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
