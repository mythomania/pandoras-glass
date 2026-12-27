-- One picture of a scene as pieces of which each costs a known amount at most, so that the orders for a graphics card
-- can be filled up to a limit (model.card_drawer). A piece is a run of a draw's triangles and the rectangle of the
-- picture outside of which nothing of it is drawn (its scissor). What it costs at most is what `cost` says for that
-- many vertices and pixels. Each triangle covers at most the rectangle, and all of them together at most what
-- follows from their areas and perimeters in the mesh and the largest magnification within their box. Boxes and sizes
-- are what scene.check_primitive calculated from the same bytes that are drawn.
--
-- The card calculates where a corner is with 32-bit floats, and this with 64 bits. Far from the origin the card's
-- corners land on a coarse grid, so a triangle that is small here can be large there. So how far a corner can be off
-- on the screen (from the sizes of all that is added up for it) widens each triangle and its rectangle, and where that
-- isn't small, only the rectangle counts.
--
--   pieces.new(draw_of, to_screen, w, h) -> a Walk through one picture of w x h pixels. draw_of(i): the ith of the draws, or nil, in the order in which
--     they're drawn. to_screen: as model.camera's Projection has it
--   walk.fill(cost, limit, work, add) -> goes on, and says why it stopped:
--       "full": nothing more goes into this order. The next call is for the next order
--       "more": it has calculated `work` boxes. The next call goes on with the same order
--       "done": that was all of the picture
--       "stuck": a single triangle on a single pixel costs more than the limit
--     cost(count, pixels) -> what count vertices cost at most whose triangles cover so many pixels in all, with what a draw costs
--       besides. limit: the most that an order's pieces cost together. add(draw, first, count, x, y, w, h, pixels): this
--       piece is in the order: of draw_of(draw), count vertices from vertex `first`, in this rectangle, for which at most so many fragments are calculated
--
--   pieces.check(draw_of, to_screen) -> "fits", or why a card's 32-bit numbers can't hold this picture: "large" if a
--     draw reaches too far in the scene, "small" if all of the scene is too near its origin, "far" if to_screen itself
--     doesn't fit into 32-bit numbers, which no view does that the Way lets one zoom to
--
-- Pieces of one draw come in the order of its triangles. Where a single triangle costs too much on its rectangle,
-- the rectangle is halved and the same run goes once for each half, so what blends still does so in order.
local scenes = require("model.scene")
local solid = require("gpu.solid")

local M = {}

local abs, floor, ceil, max, min, sqrt, huge = math.abs, math.floor, math.ceil, math.max, math.min, math.sqrt, math.huge
local most_pixels = solid.most_pixels

-- count: vertices. matrix: from the mesh's coordinates to the scene's. least, most, boxes, sizes: as a Primitive has them;
-- without them all of the picture is its rectangle.
--: Drawn = { count = Number, matrix = List(Number), least = Optional(List(Number)), most = Optional(List(Number)), boxes = Optional(List(Number)), sizes = Optional(List(Number)) }
--: Task = { draw = Number, first = Number, count = Number, x = Number, y = Number, w = Number, h = Number, pixels = Number }
--: Cost = Function({ Number, Number }, { Number })
--: Add = Function({ Number, Number, Number, Number, Number, Number, Number, Number }, {})
--: Walk = { fill = Function({ Cost, Number, Number, Add }, { OneOf("full", "more", "done", "stuck") }) }

-- A draw that costs less than this part of the limit as a whole isn't looked at box by box, and runs of triangles are
-- joined up to this part.
local PART = 1 / 4
-- Clip space's w below which a corner counts as behind the viewer.
local BEHIND = 1e-6
-- How far off the card's sum of products can be, as a part of the sum of their sizes: the matrices are rounded to 24
-- bits, and so is each of about ten steps from a position to clip space.
local OFF = 2 ^ -20
-- The ends of a 32-bit float's range. Above 2^127 a number is infinity on the card while it's finite here, so a box
-- whose largest possible product is above FAR can be anywhere. Below 2^-126 a card may make a number 0: each
-- coordinate, each entry of the two matrices and each product, which is less than 2^7 such numbers per corner, each
-- of them multiplied by at most the largest of what follows it. NEAR times the largest product covers them.
local FAR, NEAR = 2 ^ 100, 2 ^ -119
-- What the card's rounding to parts of a pixel adds (pixels).
local SNAPS = 1 / 16

function M.check(draw_of, to_screen)
	--: is(draw_of, Function({ Number }, { Optional(Drawn) })); is(to_screen, List(Number))
	-- size: how far from the scene's origin anything is, at most.
	local index, draw, size = 1, draw_of(1), 0
	while draw do
		local reach, turns = 1, 0
		for i = 1, 16 do
			local entry = abs(draw.matrix[i] or 0)
			if not (entry < FAR) then return "large" end
			reach = max(reach, entry)
			if i <= 12 then turns = max(turns, entry) elseif i <= 15 then size = max(size, entry) end
		end
		local least, most = draw.least, draw.most
		if least and most then
			for i = 1, 3 do
				local far = max(abs(least[i] or 0), abs(most[i] or 0))
				if not (far * reach < FAR) then return "large" end
				size = max(size, 3 * far * turns)
			end
		else
			size = huge
		end
		index = index + 1
		draw = draw_of(index)
	end
	for i = 1, 16 do
		if not (abs(to_screen[i] or 0) < 2 ^ 127) then return "far" end
	end
	if size > 0 and size < 1 / FAR then return "small" end
	return "fits"
end
--: is_function(M.check, { Function({ Number }, { Optional(Drawn) }), List(Number) }, { OneOf("fits", "small", "large", "far") })

function M.new(draw_of, to_screen, w, h)
	--: is(draw_of, Function({ Number }, { Optional(Drawn) })); is(to_screen, List(Number)); is(w, Number); is(h, Number)
	-- next: the draw that is walked, from triangle `triangle` once it's entered. by: its matrix to the screen.
	-- reach: the largest entry of the draw's matrix times the largest of to_screen, each at least 1.
	local next, triangle, is_entered, by, sizes_by, reach = 1, 0, false, {}, {}, huge
	--: is(by, List(Number)); is(sizes_by, List(Number))
	local stack = {}
	--: is(stack, List(Task))
	-- is_open: an order is being filled, of which `left` is free.
	local left, is_used, is_open, worked = 0, false, false, 0

	-- The rectangle around a box on the screen: x, y, w, h; w = 0 if nothing of it is in the picture. And how many times
	-- longer than in the mesh a line in it can be on the screen, at most; and how far off a corner can be where the card
	-- puts it (pixels).
	local function rectangle(lx, ly, lz, mx, my, mz)
		--: is(lx, Number); is(ly, Number); is(lz, Number); is(mx, Number); is(my, Number); is(mz, Number)
		worked = worked + 1
		local x0, y0, x1, y1, behind, nearest, farthest = huge, huge, -huge, -huge, 0, huge, -huge
		local ax, ay, az = max(abs(lx), abs(mx)), max(abs(ly), abs(my)), max(abs(lz), abs(mz))
		local far = max(1, ax, ay, az) * reach
		if not (far < FAR) then return 0, 0, w, h, huge, huge end
		local off_x = NEAR * far + OFF * ((sizes_by[1] or 0) * ax + (sizes_by[5] or 0) * ay + (sizes_by[9] or 0) * az + (sizes_by[13] or 0))
		local off_y = NEAR * far + OFF * ((sizes_by[2] or 0) * ax + (sizes_by[6] or 0) * ay + (sizes_by[10] or 0) * az + (sizes_by[14] or 0))
		local off_w = NEAR * far + OFF * ((sizes_by[4] or 0) * ax + (sizes_by[8] or 0) * ay + (sizes_by[12] or 0) * az + (sizes_by[16] or 0))
		for corner = 0, 7 do
			local x, y, z = corner % 2 == 0 and lx or mx, floor(corner / 2) % 2 == 0 and ly or my, corner >= 4 and mz or lz
			local cw = (by[4] or 0) * x + (by[8] or 0) * y + (by[12] or 0) * z + (by[16] or 0)
			if cw > farthest then farthest = cw end
			if cw > BEHIND then
				local sx = ((by[1] or 0) * x + (by[5] or 0) * y + (by[9] or 0) * z + (by[13] or 0)) / cw
				local sy = ((by[2] or 0) * x + (by[6] or 0) * y + (by[10] or 0) * z + (by[14] or 0)) / cw
				if sx < x0 then x0 = sx end
				if sx > x1 then x1 = sx end
				if sy < y0 then y0 = sy end
				if sy > y1 then y1 = sy end
				if cw < nearest then nearest = cw end
			else
				behind = behind + 1
			end
		end
		-- Behind the viewer for the card too.
		if behind == 8 and farthest + off_w < 0 then return 0, 0, 0, 0, 0, 0 end
		-- Where the card's w can be half of this one or less, or isn't a number, the box can be anywhere for it.
		if behind == 8 or not (off_w < nearest / 2 and off_x < huge and off_y < huge) then return 0, 0, w, h, huge, huge end
		-- A box that the viewer's plane goes through can be anywhere on the screen.
		if behind > 0 or x0 ~= x0 or y0 ~= y0 or x1 ~= x1 or y1 ~= y1 then return 0, 0, w, h, huge, huge end
		nearest = nearest - off_w
		local off_across = (off_x + max(abs(x0), abs(x1)) * off_w) / nearest * w / 2
		local off_down = (off_y + max(abs(y0), abs(y1)) * off_w) / nearest * h / 2
		local off = sqrt(off_across * off_across + off_down * off_down) + SNAPS
		if not (off < w + h) then return 0, 0, w, h, huge, huge end
		-- One pixel more on each side, for what rounding does on the card.
		local left_x, top = max(0, floor((x0 * 0.5 + 0.5) * w - off) - 1), max(0, floor((y0 * 0.5 + 0.5) * h - off) - 1)
		local right, bottom = min(w, ceil((x1 * 0.5 + 0.5) * w + off) + 1), min(h, ceil((y1 * 0.5 + 0.5) * h + off) + 1)
		if right <= left_x or bottom <= top then return 0, 0, 0, 0, 0, 0 end
		-- The derivative of x / w is (dx - x / w dw) / w, and the same for y. Its length is convex in x / w, so it's largest at one of the ends.
		local across, down = 0, 0
		for i = 1, 9, 4 do
			local dx, dy, dw = by[i] or 0, by[i + 1] or 0, by[i + 3] or 0
			across, down = across + max((dx - x0 * dw) ^ 2, (dx - x1 * dw) ^ 2), down + max((dy - y0 * dw) ^ 2, (dy - y1 * dw) ^ 2)
		end
		return left_x, top, right - left_x, bottom - top, sqrt(across * w * w + down * h * h) / 2 / nearest, off
	end
	--: is_function(rectangle, { Number, Number, Number, Number, Number, Number }, { Number, Number, Number, Number, Number, Number })

	-- The most fragments of these triangles. area, around: the sums of their areas and perimeters in the mesh. off: how
	-- far each corner can be from where it's calculated here (pixels): a triangle whose corners move by that much
	-- stays within that distance of itself, and each side grows by twice as much at most.
	local function pixels_of(count, wide, high, times, area, around, off)
		--: is(count, Number); is(wide, Number); is(high, Number); is(times, Number); is(area, Number); is(around, Number); is(off, Number)
		local most = most_pixels(count, wide, high)
		-- Also not if one of them isn't a number.
		if not (times * times * area < huge and times * around < huge and off < huge) then return most end
		local on_screen, around_it = area * times * times, around * times
		return min(most, solid.pixels_of(count, on_screen + around_it * off + count / 3 * math.pi * off * off, around_it + count / 3 * 6 * off))
	end
	--: is_function(pixels_of, { Number, Number, Number, Number, Number, Number, Number }, { Number })

	local function box_of(boxes, index)
		--: is(boxes, List(Number)); is(index, Number)
		local at = 6 * index
		return rectangle(boxes[at + 1] or 0, boxes[at + 2] or 0, boxes[at + 3] or 0, boxes[at + 4] or 0, boxes[at + 5] or 0, boxes[at + 6] or 0)
	end
	--: is_function(box_of, { List(Number), Number }, { Number, Number, Number, Number, Number, Number })

	-- Puts what is next of the draws on the stack. Returns false if there is nothing more.
	local function go_on(cost, limit)
		--: is(cost, Cost); is(limit, Number)
		local draw = draw_of(next)
		if not draw then return false end
		local boxes, sizes, triangles = draw.boxes, draw.sizes or {}, draw.count / 3
		if not is_entered then
			is_entered, triangle = true, 0
			local matrix = draw.matrix
			for column = 0, 3 do
				for row = 1, 4 do
					local sum = 0
					for k = 0, 3 do sum = sum + (to_screen[row + 4 * k] or 0) * (matrix[k + 1 + 4 * column] or 0) end
					by[row + 4 * column] = sum
					-- The card first goes to the scene with `matrix` and then to the screen, so what it adds up is as large as this.
					local size = 0
					for k = 0, 3 do size = size + abs(to_screen[row + 4 * k] or 0) * abs(matrix[k + 1 + 4 * column] or 0) end
					sizes_by[row + 4 * column] = size
				end
			end
			local most_matrix, most_screen = 1, 1
			for i = 1, 16 do most_matrix, most_screen = max(most_matrix, abs(matrix[i] or 0)), max(most_screen, abs(to_screen[i] or 0)) end
			reach = most_matrix * most_screen
			-- max leaves out what isn't a number.
			for i = 1, 16 do
				local a, b = matrix[i] or 0, to_screen[i] or 0
				if a ~= a or b ~= b then reach = huge end
			end
			local least, most = draw.least, draw.most
			local x, y, wide, high, times, off = 0, 0, w, h, huge, huge
			if least and most then x, y, wide, high, times, off = rectangle(least[1] or 0, least[2] or 0, least[3] or 0, most[1] or 0, most[2] or 0, most[3] or 0) end
			if wide == 0 or triangles < 1 then
				next, is_entered = next + 1, false
				return true
			end
			local area, around = 0, 0
			for i = 1, #sizes, 2 do area, around = area + (sizes[i] or 0), around + (sizes[i + 1] or 0) end
			local pixels = #sizes == 0 and most_pixels(draw.count, wide, high) or pixels_of(draw.count, wide, high, times, area, around, off)
			if not boxes or cost(draw.count, pixels) <= limit * PART then
				stack[#stack + 1] = { draw = next, first = 0, count = draw.count, x = x, y = y, w = wide, h = high, pixels = pixels }
				next, is_entered = next + 1, false
				return true
			end
		end
		if not boxes or triangle >= triangles then
			next, is_entered = next + 1, false
			return true
		end
		local first = triangle
		-- Of the triangles of one box, in this rectangle.
		local function pixels_in(index, count, wide, high, times, off)
			--: is(index, Number); is(count, Number); is(wide, Number); is(high, Number); is(times, Number); is(off, Number)
			return pixels_of(3 * count, wide, high, times, sizes[2 * index + 1] or huge, sizes[2 * index + 2] or huge, off)
		end
		--: is_function(pixels_in, { Number, Number, Number, Number, Number, Number }, { Number })
		local x, y, wide, high, times, off = box_of(boxes, first / scenes.BOX)
		local count = min(scenes.BOX, triangles - first)
		triangle = first + count
		if wide == 0 then return true end
		local pixels = pixels_in(first / scenes.BOX, count, wide, high, times, off)
		while triangle < triangles do
			local bx, by_y, bw, bh, by_times, by_off = box_of(boxes, triangle / scenes.BOX)
			local more = min(scenes.BOX, triangles - triangle)
			if bw == 0 then
				-- What isn't in the picture ends the run, and isn't drawn.
				triangle = triangle + more
				break
			end
			local x0, y0, x1, y1 = min(x, bx), min(y, by_y), max(x + wide, bx + bw), max(y + high, by_y + bh)
			local joined = pixels + pixels_in(triangle / scenes.BOX, more, bw, bh, by_times, by_off)
			if cost(3 * (count + more), joined) > limit * PART then break end
			x, y, wide, high, count, triangle, pixels = x0, y0, x1 - x0, y1 - y0, count + more, triangle + more, joined
		end
		stack[#stack + 1] = { draw = next, first = 3 * first, count = 3 * count, x = x, y = y, w = wide, h = high, pixels = pixels }
		return true
	end
	--: is_function(go_on, { Cost, Number }, { Boolean })

	local function fill(cost, limit, work, add)
		--: is(cost, Cost); is(limit, Number); is(work, Number); is(add, Add)
		if not is_open then left, is_used, is_open = limit, false, true end
		worked = 0
		while true do
			local task = table.remove(stack)
			if not task then
				if worked >= work then return "more" end
				if not go_on(cost, limit) then
					is_open = false
					return "done"
				end
			else
				local all = cost(task.count, task.pixels)
				if all <= left then
					add(task.draw, task.first, task.count, task.x, task.y, task.w, task.h, task.pixels)
					left, is_used = left - all, true
				else
					-- What is small as a whole waits for the next order. Of what is left, it's only known that each triangle covers at most the rectangle.
					local none, one = cost(0, 0), cost(3, most_pixels(3, task.w, task.h))
					local fits = all > limit * PART and one > none and floor((left - none) / (one - none)) or 0
					local function rest(first, count, x, y, w, h)
						stack[#stack + 1] = { draw = task.draw, first = first, count = count, x = x, y = y, w = w, h = h, pixels = min(task.pixels, most_pixels(count, w, h)) }
					end
					--: is_function(rest, { Number, Number, Number, Number, Number, Number }, {})
					if fits >= 1 and fits * 3 < task.count then
						add(task.draw, task.first, 3 * fits, task.x, task.y, task.w, task.h, most_pixels(3 * fits, task.w, task.h))
						rest(task.first + 3 * fits, task.count - 3 * fits, task.x, task.y, task.w, task.h)
						is_open = false
						return "full"
					elseif is_used then
						stack[#stack + 1] = task
						is_open = false
						return "full"
					elseif task.w * task.h <= 1 then
						return "stuck"
					elseif task.w >= task.h then
						local half = floor(task.w / 2)
						rest(task.first, task.count, task.x + half, task.y, task.w - half, task.h)
						rest(task.first, task.count, task.x, task.y, half, task.h)
					else
						local half = floor(task.h / 2)
						rest(task.first, task.count, task.x, task.y + half, task.w, task.h - half)
						rest(task.first, task.count, task.x, task.y, task.w, half)
					end
				end
			end
		end
	end
	--: is_function(fill, { Cost, Number, Number, Add }, { OneOf("full", "more", "done", "stuck") })

	return { fill = fill }
end
--: is_function(M.new, { Function({ Number }, { Optional(Drawn) }), List(Number), Number, Number }, { Walk })

return M
