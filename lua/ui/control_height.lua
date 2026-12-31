-- The height of the controls in a toolbar. It's the same for all, so that they are aligned whether they contain icons, text or sliders. In
-- logical pixels.
local M = { HEIGHT = 30 }

-- The space above and below the content. MIN_PADDING_PX: in a control with the usual height. TALL_CONTROL_PADDING_PX: in a higher one.
local MIN_PADDING_PX, TALL_CONTROL_PADDING_PX = 2, 5

-- Returns the height of a control, and how far below its top the content starts so that it's centered. Only content that is higher than a
-- line of text makes the control higher.
function M.get_height_and_content_top(content_height)
	--: is(content_height, Number)
	--: returns(Number, Number)
	if content_height + 2 * MIN_PADDING_PX <= M.HEIGHT then return M.HEIGHT, (M.HEIGHT - content_height) / 2 end
	return content_height + 2 * TALL_CONTROL_PADDING_PX, TALL_CONTROL_PADDING_PX
end

return M
