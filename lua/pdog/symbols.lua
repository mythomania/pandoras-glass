-- What a text defines as a list for the command palette (finder's Listed), to go to one of them.
--
--   symbols.listed(field, go) -> the list; nil if the text has none. go(place): shows this place of the text (ui.text_field)
local colorers = require("writing.syntax_highlighter")
local fields = require("ui.text_field")
local finders = require("pdog.command_palette")
local outlines = require("writing.outlines")
local palettes = require("ui.palette")


local M = {}

-- That many are listed at once; typing finds the others.
local MOST = 500
-- The rest of a longer name isn't shown (bytes).
local LONGEST = 200

function M.create_symbol_list(field, go)
	--: is(field, fields.Field); is(go, Function({ fields.QuotedTextRange }, {}))
	--: returns(Optional(finders.SearchableList))
	local outline = field.read_outline
	if not outline then return nil end
	local known, is_asked, waits = nil, false, nil
	--: is(known, Optional(List(palettes.PaletteItem))); is(is_asked, Boolean); is(waits, Optional(Function({}, {})))
	local function read()
		--: returns()
		is_asked = true
		outline(function(marks)
			--: is(marks, List(colorers.HighlightedRange))
			local all, spots = {}, field:list_mark_locations(marks, LONGEST) --: is(all, List(palettes.PaletteItem))
			for i, one in ipairs(marks) do
				local spot = spots[i]
				if spot then
					local place = spot.text_range
					all[#all + 1] = { key = "symbol " .. i, label = (place.text:gsub("%s+", " ")), secondary_text = ("%s · Line %d"):format(outlines.get_definition_type_label(one.highlight_name), spot.line_number), run = function() go(place) end }
				end
			end
			known = all
			if waits then waits() end
		end)
	end
	return { title = "Go to symbol", help = "Function, class or heading", nothing = function(words) return not known and "Reading…" or words == "" and "No symbols" or "No symbols with “" .. words .. "”" end, ask = function(words, add)
		--: is(words, String); is(add, Function({ List(palettes.PaletteItem) }, {}))
		waits = function()
			local out = {} --: is(out, List(palettes.PaletteItem))
			for _, one in ipairs(known or {}) do
				if #out == MOST then break end
				if finders.matches(one.label .. " " .. (one.secondary_text or ""), words) then out[#out + 1] = one end
			end
			add(out)
		end
		if known then waits() elseif not is_asked then read() end
		return nil
	end }
end

return M
