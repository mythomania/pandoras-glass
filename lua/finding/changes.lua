-- What has changed in a place since somebody looked at it last, without reading again what is as it was. For whoever follows a place or files what is in it; it's no part of the interfaces of calendars, notes and so on.
--
--   Known: what was seen last. token: what the place said then. stamp_of(key): the stamp that this thing had, or nil if it wasn't seen
--   Changes(T): token: for the next time. changed: all that are new or others now, with a stamp each: another one once the thing is another; "": nobody can say, so it comes again the next time
--     is_all: what is neither in `same` nor in `changed` isn't there any more. Else only what is in `gone` isn't, and of all others nothing is said
--     losses: what is there, and couldn't be read or understood
--   changes.NOTHING: a Known. changes.stamp(file, unix_seconds) -> the stamp of a files.file's File
--   changes.of_all(things, known) -> Changes: things: a Changed(T) of each that there is now, for a place that can only tell all
local files = require("files.file")
local results = require("results")

local M = {}

--: Known = { token = String, stamp_of = Function({ String }, { Optional(String) }) }
--: function Changed(T) return { key = String, stamp = String, thing = T } end
--: function Changes(T) return { token = String, is_all = Boolean, same = List(String), changed = List(Changed(T)), gone = List(String), losses = List(results.Loss) } end

M.NOTHING = { token = "", stamp_of = function() return nil end } --: is(M.NOTHING, Known)

-- The time of a file can stay the same if it's changed again this soon.
local TOO_NEW_SECONDS = 2

function M.stamp(file, unix_seconds)
	--: is(file, files.File); is(unix_seconds, Number)
	local at, size = file.changed_at_unix_seconds, file.size_bytes
	return at and size and unix_seconds - at > TOO_NEW_SECONDS and ("%.9f %.0f"):format(at, size) or ""
end
--: is_function(M.stamp, { files.File, Number }, { String })

function M.of_all(things, known)
	--: is(things, List(Changed(T))); is(known, Known)
	local own = { token = "", is_all = true, same = {}, changed = {}, gone = {}, losses = {} } --: is(own, Changes(T))
	for _, one in ipairs(things) do
		if one.stamp ~= "" and known.stamp_of(one.key) == one.stamp then own.same[#own.same + 1] = one.key else own.changed[#own.changed + 1] = one end
	end
	return own
end
--: is_function(M.of_all, { List(Changed(T)), Known }, { Changes(T) })

return M
