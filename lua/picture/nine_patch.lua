-- The marks of Android's nine-patch pictures, whose names end with .9.png. The outermost pixels aren't part of the picture: black ones at the top and on the left say which columns and rows are stretched,
-- those on the right and at the bottom where the content goes, which isn't needed here. https://developer.android.com/develop/ui/views/graphics/drawables#nine-patch
--
--   nine_patch.is_named(name): whether a file of this name is one
--   nine_patch.insets(is_mark, w, h) -> the widths of the edges (top, right, bottom, left) of the picture without its outermost pixels, or nil if there are no marks. is_mark(x, y): whether that pixel is opaque and black.
--     w, h: with the outermost pixels. Several parts that are stretched count as one from the first to the last
local M = {}

function M.is_named(name)
	--: is(name, String)
	return name:find("%.9%.[pP][nN][gG]$") ~= nil
end
--: is_function(M.is_named, { String }, { Boolean })

function M.insets(is_mark, w, h)
	--: is(is_mark, Function({ Number, Number }, { Boolean })); is(w, Number); is(h, Number)
	if w < 3 or h < 3 then return nil end
	local function along(size, is_marked)
		--: is(size, Number); is(is_marked, Function({ Number }, { Boolean }))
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
	--: is_function(along, { Number, Function({ Number }, { Boolean }) }, { Optional(Number), Number })
	local left, right = along(w, function(i) return is_mark(i, 0) end)
	local top, bottom = along(h, function(i) return is_mark(0, i) end)
	if not left or not top then return nil end
	return { top, right, bottom, left }
end
--: is_function(M.insets, { Function({ Number, Number }, { Boolean }), Number, Number }, { Optional(List(Number)) })

return M
