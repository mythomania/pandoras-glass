-- Downloads a file that the person asked for, with the name that it gets.
--
--   downloads(options) -> download(address, told) -> a Running: told({ name, content, properties }), or told(nil, why); not called after stop(). options: as of net.downloading
local addresses = require("net.urls")
local downloading = require("net.downloading")
local naming = require("data_transfer.suggested_file_names")
local origins = require("pdog.download_origin")
local pasting = require("pdog.clipboard_actions")

return function(o)
	--: is(o, downloading.DownloaderOptions)
	local fetch = downloading.create_downloader(o)
	return function(address, told)
		--: is(address, String); is(told, Function({ Optional(pasting.Downloaded), Optional(String) }, {}))
		return fetch(address, function(got, why)
			if not got then return told(nil, why) end
			local at = addresses.serialize_url(got.url)
			local kind = (got.content_type:match("^%s*([^;%s]+)") or ""):lower()
			local name = naming.of_bytes(nil, at, kind) or got.url.host
			if kind == "text/html" and not name:lower():find("%.x?html?$") then name = name .. ".html" end
			told({ name = name, content = got.content, properties = origins.properties(at, false) }, nil)
		end)
	end
end
