-- How high a control in a bar is: one height for all, so that those side by side line up whatever is in them, a sign, text or a slider.
--
--   control_height.HEIGHT: logical pixels
--   control_height.around(content_height) -> how high the control is, and how far below its top its content begins, which is in the middle. Only what is higher than a line of text makes it higher
local M = { HEIGHT = 30 }

-- Above and below the content: at least LEAST in a control of the usual height, and SPACE in a higher one.
local MIN_PADDING_PX, TALL_CONTROL_PADDING_PX = 2, 5

function M.get_height_and_content_top(content_height)
	--: is(content_height, Number)
	--: returns(Number, Number)
	if content_height + 2 * MIN_PADDING_PX <= M.HEIGHT then return M.HEIGHT, (M.HEIGHT - content_height) / 2 end
	return content_height + 2 * TALL_CONTROL_PADDING_PX, TALL_CONTROL_PADDING_PX
end

return M
