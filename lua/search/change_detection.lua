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

--: PreviousState = { token = String, list_stamps = Function({ List(String), results.ResultCallback(List(String)) }, { results.Operation }) }
--: StampedKey = { key = String, stamp = String }
--: function ChangedItem(T) return { key = String, stamp = String, item = Optional(T) } end
--: function ChangeSet(T) return { token = String, is_complete = Boolean, unchanged_keys = List(String), changed_items = List(ChangedItem(T)), deleted_keys = List(String), unknown_below = List(String), losses = List(results.DataLoss), list_more = Optional(Function({ results.ResultCallback(ChangeSet(T)) }, { results.Operation })) } end

function M.none(is_all)
	--: is(is_all, Boolean)
	--: returns(ChangeSet(T))
	return { token = "", is_complete = is_all, unchanged_keys = {}, changed_items = {}, deleted_keys = {}, unknown_below = {}, losses = {}, list_more = nil }
end

function M.previous_state_from_stamps(tools, token, stamps)
	--: is(tools, results.EventLoop); is(token, String); is(stamps, Map(String, String))
	--: returns(PreviousState)
	return { token = token, list_stamps = function(keys, told)
		local all = {}
		--: is(all, List(String))
		for i, key in ipairs(keys) do all[i] = stamps[key] or "" end
		return results.deliver_later(tools, told, results.success(all))
	end }
end
function M.create_empty_previous_state(tools)
	--: is(tools, results.EventLoop)
	--: returns(PreviousState)
	return M.previous_state_from_stamps(tools, "", {})
end

-- If a file is changed again within this time, its timestamp can stay the same.
local TOO_NEW_SECONDS = 2

function M.stamp_of(at, size, version, unix_seconds)
	--: is(at, Optional(Number)); is(size, Optional(Number)); is(version, Optional(String)); is(unix_seconds, Number)
	--: returns(String)
	return at and size and unix_seconds - at > TOO_NEW_SECONDS and ("%.9f %.0f %s"):format(at, size, version or "") or ""
end

function M.stamp(file, unix_seconds)
	--: is(file, files.File); is(unix_seconds, Number)
	--: returns(String)
	return M.stamp_of(file.changed_at_unix_seconds, file.size_bytes, file.version, unix_seconds)
end

function M.compare(known, listed, fail, next_)
	--: is(known, PreviousState); is(listed, List(StampedKey)); is(fail, Function({ results.ErrorResult }, {})); is(next_, Function({ List(String), List(StampedKey) }, {}))
	--: returns(results.Operation)
	local keys = {}
	--: is(keys, List(String))
	for i, one in ipairs(listed) do keys[i] = one.key end
	return known.list_stamps(keys, function(stamps)
		if stamps.discriminator ~= "done" then return fail(stamps) end
		local same, others = {}, {}
		--: is(same, List(String)); is(others, List(StampedKey))
		for i, one in ipairs(listed) do
			if one.stamp ~= "" and stamps.value[i] == one.stamp then same[#same + 1] = one.key else others[#others + 1] = one end
		end
		next_(same, others)
	end)
end

function M.of_all(things, known, told)
	--: is(things, List(ChangedItem(T))); is(known, PreviousState); is(told, results.ResultCallback(ChangeSet(T)))
	--: returns(results.Operation)
	local listed, by_key = {}, {}
	--: is(listed, List(StampedKey)); is(by_key, Map(String, ChangedItem(T)))
	for i, one in ipairs(things) do listed[i], by_key[one.key] = { key = one.key, stamp = one.stamp }, one end
	return M.compare(known, listed, told, function(same, others)
		local own = M.none(true) --: is(own, ChangeSet(T))
		own.unchanged_keys = same
		for _, one in ipairs(others) do own.changed_items[#own.changed_items + 1] = by_key[one.key] end
		told(results.success(own))
	end)
end

function M.map_items(new, make)
	--: is(new, ChangeSet(T)); is(make, Function({ T }, { Optional(U) }))
	--: returns(ChangeSet(U))
	local all, more = {}, new.list_more
	--: is(all, List(ChangedItem(U)))
	for i, one in ipairs(new.changed_items) do
		local thing, made = one.item, nil
		--: is(made, Optional(U))
		if thing ~= nil then made = make(thing) end
		all[i] = { key = one.key, stamp = one.stamp, item = made }
	end
	local own = { token = new.token, is_complete = new.is_complete, unchanged_keys = new.unchanged_keys, changed_items = all, deleted_keys = new.deleted_keys, unknown_below = new.unknown_below, losses = new.losses, list_more = nil } --: is(own, ChangeSet(U))
	if more then own.list_more = function(told) return more(function(next_part) if next_part.discriminator == "done" then told(results.success(M.map_items(next_part.value, make))) else told(next_part) end end) end end
	return own
end

return M
