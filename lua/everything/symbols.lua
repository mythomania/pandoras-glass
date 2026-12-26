-- What a text defines as a list for the command palette (finder's Listed), to go to one of them.
--
--   symbols.listed(field, go) -> the list; nil if the text has none. go(place): shows this place of the text (ui.field)
local colorers = require("writing.colorer")
local fields = require("ui.field")
local finders = require("everything.finder")
local outlines = require("writing.outlines")
local palettes = require("ui.palette")
local pieces = require("text.pieces")

local M = {}

-- That many are listed at once; typing finds the others.
local MOST = 500
-- The rest of a longer name isn't shown (bytes).
local LONGEST = 200

function M.listed(field, go)
	--: is(field, fields.Field); is(go, Function({ fields.Place }, {}))
	local outline = field.outline
	if not outline then return nil end
	local known, is_asked, waits = nil, false, nil
	--: is(known, Optional(List(palettes.Item))); is(is_asked, Boolean); is(waits, Optional(Function({}, {})))
	local function read()
		is_asked = true
		local content = field:version()
		outline(function(marks)
			--: is(marks, List(colorers.Mark))
			local all = {} --: is(all, List(palettes.Item))
			for i, one in ipairs(marks) do
				local text = pieces.between(content, one.from_byte, math.min(one.to_byte, one.from_byte + LONGEST)):gsub("%s+$", "")
				local place = { from_byte = one.from_byte, to_byte = one.from_byte + #text, text = text } --: is(place, fields.Place)
				local line = (pieces.before(content, one.from_byte, pieces.lines)[1] or 0) + 1
				all[i] = { key = "symbol " .. i, label = (text:gsub("%s+", " ")), note = ("%s · Line %d"):format(outlines.label(one.name), line), run = function() go(place) end }
			end
			known = all
			if waits then waits() end
		end)
	end
	--: is_function(read, {}, {})
	return { title = "Go to symbol", help = "Function, class or heading", nothing = function(words) return not known and "Reading…" or words == "" and "No symbols" or "No symbols with “" .. words .. "”" end, ask = function(words, add)
		--: is(words, String); is(add, Function({ List(palettes.Item) }, {}))
		waits = function()
			local out = {} --: is(out, List(palettes.Item))
			for _, one in ipairs(known or {}) do
				if #out == MOST then break end
				if finders.matches(one.label .. " " .. (one.note or ""), words) then out[#out + 1] = one end
			end
			add(out)
		end
		if known then waits() elseif not is_asked then read() end
		return nil
	end }
end
--: is_function(M.listed, { fields.Field, Function({ fields.Place }, {}) }, { Optional(finders.Listed) })

return M
