-- The open windows as a list for the command palette (finder's Listed), to switch to one of them.
--
--   open_windows.listed(windows, title, small) -> the list. windows: in the order in which they're listed; small(at): the picture of a thing
local finders = require("everything.finder")
local palettes = require("ui.palette")

local M = {}

-- folder: where the thing is, as people read it. type: the id of the Way that shows it, which can be typed, too.
--: Window = { id = Number, at = String, name = String, folder = String, type = String, is_unsaved = Boolean, go_to = Function({}, {}) }

function M.listed(windows, title, small)
	--: is(windows, List(Window)); is(title, String)
	--: is(small, Function({ String }, { Optional(palettes.Small) }))
	return { title = title, help = "Name, folder or type", nothing = function(words) return words == "" and "No other windows are open" or "No windows with “" .. words .. "”" end, ask = function(words, add)
		local out = {} --: is(out, List(palettes.Item))
		for _, one in ipairs(windows) do
			if finders.matches(one.name .. " " .. one.folder .. " " .. one.type, words) then
				out[#out + 1] = { key = "window " .. one.id, label = one.name, note = one.folder .. (one.is_unsaved and " · Unsaved changes" or ""), hint = nil, small = function() return small(one.at) end, run = one.go_to }
			end
		end
		add(out)
		return nil
	end }
end
--: is_function(M.listed, { List(Window), String, Function({ String }, { Optional(palettes.Small) }) }, { finders.Listed })

return M
