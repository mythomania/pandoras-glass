-- Draws the contents of a display list into another one at an offset. Boxes are still aligned to whole pixels.
--
--   shifted(into, list, x, y). Nothing can be added to `list` afterwards.
local display = require("draw.display_list")

return function(into, list, x, y)
	--: is(into, display.DisplayList)
	--: is(list, display.DisplayList)
	--: is(x, Number)
	--: is(y, Number)
	into:group(list, { translation_x = x, translation_y = y })
end
