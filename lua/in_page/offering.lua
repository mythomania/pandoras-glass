-- What is copied or dragged from a page: the files are on another computer, so other programs get no paths, but the names, and what they can download when it's dropped there.
--
--   offering.offer(things, verb, download) -> an Offered of window.selections, as everything.handed.offer gives it. download: what offering.DOWNLOAD is to have, or nil
local json = require("web.json")
local handed = require("everything.handed")
local selections = require("window.selections")
local thing = require("everything.thing")

local M = {}

--: local Json = json.Json

-- A type of Chromium's, for one file.
M.DOWNLOAD = "DownloadURL"

function M.offer(all, verb, download)
	--: is(all, List(thing.Thing)); is(verb, String); is(download, Optional(String))
	local names, at, types = {}, {}, { handed.OWN } --: is(names, List(String)); is(at, List(Json)); is(types, List(String))
	for _, one in ipairs(all) do names[#names + 1], at[#at + 1] = one.name, one.seen end
	local text, own = selections.text(table.concat(names, "\n")), json.write_any({ is = "object", fields = { verb = verb, at = { is = "list", items = at } } })
	if download then types[#types + 1] = M.DOWNLOAD end
	for _, mime in ipairs(text.types) do types[#types + 1] = mime end
	return { types = types, write = function(mime, give)
		if mime == handed.OWN then give(own) elseif mime == M.DOWNLOAD then give(download) else text.write(mime, give) end
	end }
end
--: is_function(M.offer, { List(thing.Thing), String, Optional(String) }, { selections.Offered })

return M
