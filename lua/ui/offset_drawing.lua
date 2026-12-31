-- Draws the contents of a display list into another one at an offset. Boxes are still aligned to whole pixels.
--
--   shifted(into, list, x, y). Nothing can be added to `list` afterwards.
local display = require("draw.display_list")

local M = {}

function M.draw_with_offset(target_list, drawn_list, offset_x, offset_y)
	--: is(target_list, display.DisplayList)
	--: is(drawn_list, display.DisplayList)
	--: is(offset_x, Number)
	--: is(offset_y, Number)
	--: returns()
	target_list:group(drawn_list, { translation_x = offset_x, translation_y = offset_y })
end

return M
