-- Something that was dropped on another program, such as the shell that draws the desktop, which hands it to this one by "bin/everything drop=-".
--
--   handed_over.read(text, later) -> { given, spot }, or nil and why. later(fn): calls fn afterwards
-- text: JSON with these fields:
--   data: an object with what was dropped, by MIME type, each in base64. All types that the source offers can be there; the best one is used, and what the others say about it, as with a drop on a window
--   screen, x, y: the name of its output, and where on it, in logical pixels. All three or none
local hash = require("web.hash")
local json = require("web.json")
local presentations = require("everything.presentation")
local selections = require("window.selections")
local values = require("web.values")

local M = {}

--: Dropped = { given = selections.Given, spot = Optional(presentations.Spot) }

function M.read(text, later)
	--: is(text, String); is(later, Function({ Function({}, {}) }, {}))
	local read, why = json.read(text)
	if read == nil then return nil, why or "it isn't JSON" end
	local fields = attempt(function() return values.fields(read) end)
	local data = fields and attempt(function() return values.fields(fields.data) end)
	if not fields or not data then return nil, "it has no object “data” with what was dropped by type" end
	local types, known = {}, {} --: is(types, List(String)); is(known, Map(String, String))
	for mime, one in pairs(data) do
		local bytes = type(one) == "string" and hash.from_base64(one)
		if not bytes then return nil, "“" .. mime .. "” isn't base64" end
		-- Browsers offer types for which they then have nothing.
		if bytes ~= "" then types[#types + 1], known[mime] = mime, bytes end
	end
	table.sort(types)
	local spot, screen, x, y = nil, fields.screen, fields.x, fields.y --: is(spot, Optional(presentations.Spot))
	if type(screen) == "string" and type(x) == "number" and type(y) == "number" then spot = { screen = screen, x = x, y = y } end
	return { given = selections.from_here({ types = types, write = function(mime, give) give(known[mime]) end }, later), spot = spot }
end
--: is_function(M.read, { String, Function({ Function({}, {}) }, {}) }, { Optional(Dropped), Optional(String) })

return M
