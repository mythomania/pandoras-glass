-- What is copied or dragged from a page: the files are on another computer, so other programs get no paths, but the names, and what they can download when it's dropped there.
--
--   offering.offer(things, verb, download) -> an Offered of window.data_exchange, as pdog.handed.offer gives it. download: what offering.DOWNLOAD is to have, or nil
local json = require("web.json")
local handed = require("pdog.item_transfer")
local selections = require("window.data_exchange")
local thing = require("pdog.resource")

local M = {}

--: local Json = json.Json

-- A type of Chromium's, for one file.
M.DOWNLOAD = "DownloadURL"

function M.offer(all, verb, download)
	--: is(all, List(thing.Resource)); is(verb, String); is(download, Optional(String))
	--: returns(selections.DataSource)
	local names, at, types = {}, {}, { handed.OWN } --: is(names, List(String)); is(at, List(Json)); is(types, List(String))
	for _, one in ipairs(all) do names[#names + 1], at[#at + 1] = one.name, one.versioned_address end
	local text, own = selections.create_text_source(table.concat(names, "\n")), json.serialize_surrogateescape({ discriminator = "object", fields = { verb = verb, at = { discriminator = "list", items = at } } })
	if download then types[#types + 1] = M.DOWNLOAD end
	for _, mime in ipairs(text.media_types) do types[#types + 1] = mime end
	return { media_types = types, provide_data = function(mime, give)
		if mime == handed.OWN then give(own) elseif mime == M.DOWNLOAD then give(download) else text.provide_data(mime, give) end
	end }
end

return M
