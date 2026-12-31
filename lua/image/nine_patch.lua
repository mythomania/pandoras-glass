-- Reads the marks of Android's nine-patch images, whose names end with .9.png. Their outermost pixels aren't part of the image. Black ones
-- at the top and on the left mark the columns and rows that are stretched. Those on the right and at the bottom mark the content area,
-- which isn't read here. https://developer.android.com/develop/ui/views/graphics/drawables#nine-patch
local M = {}

function M.is_nine_patch_file_name(name)
	--: is(name, String)
	--: returns(Boolean)
	return name:find("%.9%.[pP][nN][gG]$") ~= nil
end

-- find_stretch_insets(is_marked_pixel, w, h): Returns the widths of the top, right, bottom and left edges that aren't stretched, or nil if
-- there are no marks. The widths don't include the outermost pixels. Several stretched ranges count as one from the first to the last.
--   is_marked_pixel(x, y): Returns whether this pixel is opaque and black.
--   w, h: Size of the image including the outermost pixels.
function M.find_stretch_insets(is_marked_pixel, w, h)
	--: is(is_marked_pixel, Function({ Number, Number }, { Boolean })); is(w, Number); is(h, Number)
	--: returns(Optional(List(Number)))
	if w < 3 or h < 3 then return nil end
	local function find_marked_range(size, is_marked)
		--: is(size, Number); is(is_marked, Function({ Number }, { Boolean }))
		--: returns(Optional(Number), Number)
		local first, last = nil, nil --: is(first, Optional(Number)); is(last, Optional(Number))
		for i = 1, size - 2 do
			if is_marked(i) then
				first = first or i
				last = i
			end
		end
		if not first or not last then return nil, 0 end
		return first - 1, size - 2 - last
	end
	local left, right = find_marked_range(w, function(i) return is_marked_pixel(i, 0) end)
	local top, bottom = find_marked_range(h, function(i) return is_marked_pixel(0, i) end)
	if not left or not top then return nil end
	return { top, right, bottom, left }
end

return M
