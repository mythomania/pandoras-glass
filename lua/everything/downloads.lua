-- Downloads a file that the person asked for, with the name that it gets.
--
--   downloads(options) -> download(address, told) -> a Running: told({ name, content, properties }), or told(nil, why); not called after stop(). options: as of net.downloading
local addresses = require("net.addresses")
local downloading = require("net.downloading")
local naming = require("loose.naming")
local origins = require("everything.origins")
local pasting = require("everything.pasting")

return function(o)
	--: is(o, downloading.Options)
	local fetch = downloading.new(o)
	return function(address, told)
		--: is(address, String); is(told, Function({ Optional(pasting.Downloaded), Optional(String) }, {}))
		return fetch(address, function(got, why)
			if not got then return told(nil, why) end
			local at = addresses.write(got.address)
			local kind = (got.content_type:match("^%s*([^;%s]+)") or ""):lower()
			local name = naming.of_bytes(nil, at, kind) or got.address.host
			if kind == "text/html" and not name:lower():find("%.x?html?$") then name = name .. ".html" end
			told({ name = name, content = got.content, properties = { { is = "text", name = origins.PROPERTY, text = at } } }, nil)
		end)
	end
end
