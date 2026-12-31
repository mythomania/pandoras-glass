-- Something that was dropped on another program, such as the shell that draws the desktop, which hands it to this one by "bin/pdog drop=-".
--
--   handed_over.read(text, later) -> { given, spot }, or nil and why. later(fn): calls fn afterwards
-- text: JSON with these fields:
--   data: an object with what was dropped, by MIME type, each in base64. All types that the source offers can be there; the best one is used, and what the others say about it, as with a drop on a window
--   screen, x, y: the name of its output, and where on it, in logical pixels. All three or none
local hash = require("web.hash")
local json = require("web.json")
local presentations = require("pdog.presentation")
local selections = require("window.data_exchange")
local values = require("web.json_validation")

local M = {}

--: Dropped = { given = selections.DataOffer, spot = Optional(presentations.Spot) }

function M.read(text, later)
	--: is(text, String); is(later, Function({ Function({}, {}) }, {}))
	--: returns(Optional(Dropped), Optional(String))
	local read, why = json.parse(text)
	if read == nil then return nil, why or "it isn't JSON" end
	local worked, fields = pcall(function()
		local own = values.expect_fields(read)
		return { data = values.expect_fields(own.data), screen = own.screen, x = own.x, y = own.y }
	end)
	if not worked then return nil, "it has no object “data” with what was dropped by type" end
	local types, known = {}, {} --: is(types, List(String)); is(known, Map(String, String))
	for mime, one in pairs(fields.data) do
		local bytes = type(one) == "string" and hash.bytes_from_base64(one)
		if not bytes then return nil, "“" .. mime .. "” isn't base64" end
		-- Browsers offer types for which they then have nothing.
		if bytes ~= "" then types[#types + 1], known[mime] = mime, bytes end
	end
	table.sort(types)
	local spot, screen, x, y = nil, fields.screen, fields.x, fields.y --: is(spot, Optional(presentations.Spot))
	if type(screen) == "string" and type(x) == "number" and type(y) == "number" then spot = { monitor_connector_name = screen, x = x, y = y } end
	return { given = selections.create_local_offer({ media_types = types, provide_data = function(mime, give) give(known[mime]) end }, later), spot = spot }
end

return M
