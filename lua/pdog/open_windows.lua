-- The open windows as a list for the command palette (finder's Listed), to switch to one of them.
--
--   open_windows.listed(windows, title, small) -> the list. windows: in the order in which they're listed; small(at): the picture of a thing
local finders = require("pdog.command_palette")
local palettes = require("ui.palette")

local M = {}

-- folder: where the thing is, as people read it. type: the id of the Way that shows it, which can be typed, too.
--: Window = { id = Number, at = String, name = String, folder = String, type = String, is_unsaved = Boolean, go_to = Function({}, {}) }
--: is_data_type(Window)

function M.create_window_list(windows, title, small)
	--: is(windows, List(Window)); is(title, String)
	--: is(small, Function({ String }, { Optional(palettes.ItemThumbnail) }))
	--: returns(finders.SearchableList)
	return { title = title, help = "Name, folder or type", nothing = function(words) return words == "" and "No other windows are open" or "No windows with “" .. words .. "”" end, ask = function(words, add)
		local out = {} --: is(out, List(palettes.PaletteItem))
		for _, one in ipairs(windows) do
			if finders.matches(one.name .. " " .. one.folder .. " " .. one.type, words) then
				out[#out + 1] = { key = "window " .. one.id, label = one.name, secondary_text = one.folder .. (one.is_unsaved and " · Unsaved changes" or ""), shortcut_text = nil, get_thumbnail = function() return small(one.at) end, run = one.go_to }
			end
		end
		add(out)
		return nil
	end }
end

return M
