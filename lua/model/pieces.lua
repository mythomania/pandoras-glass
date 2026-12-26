-- One picture of a scene as pieces of which each costs a known amount at most, so that the orders for a graphics card
-- can be filled up to a limit (model.card_drawer). A piece is a run of a draw's triangles and the rectangle of the
-- picture outside of which nothing of it is drawn (its scissor). What it costs at most is what `cost` says for that
-- many vertices on that many pixels, whatever the triangles are: the rectangle is the bound, and the boxes that it's
-- calculated from (scene.check_primitive) only make it small. A wrong box cuts the picture and makes nothing longer.
--
--   pieces.new(draw_of, to_screen, w, h) -> a Walk through one picture of w x h pixels. draw_of(i): the ith of the draws, or nil, in the order in which
--     they're drawn. to_screen: as model.camera's Projection has it
--   walk.fill(cost, limit, work, add) -> goes on, and says why it stopped:
--       "full": nothing more goes into this order. The next call is for the next order
--       "more": it has calculated `work` boxes. The next call goes on with the same order
--       "done": that was all of the picture
--       "stuck": a single triangle on a single pixel costs more than the limit
--     cost(count, w, h) -> what count vertices cost at most on a rectangle of w x h pixels, with what a draw costs
--       besides. limit: the most that an order's pieces cost together. add(draw, first, count, x, y, w, h): this
--       piece is in the order: of draw_of(draw), count vertices from vertex `first`, in this rectangle
--
-- Pieces of one draw come in the order of its triangles. Where a single triangle costs too much on its rectangle,
-- the rectangle is halved and the same run goes once for each half, so what blends still does so in order.
local scenes = require("model.scene")

local M = {}

local floor, ceil, max, min, huge = math.floor, math.ceil, math.max, math.min, math.huge

-- count: vertices. matrix: from the mesh's coordinates to the scene's. least, most, boxes: as a Primitive has them;
-- without them all of the picture is its rectangle.
--: Drawn = { count = Number, matrix = List(Number), least = Optional(List(Number)), most = Optional(List(Number)), boxes = Optional(List(Number)) }
--: Task = { draw = Number, first = Number, count = Number, x = Number, y = Number, w = Number, h = Number }
--: Cost = Function({ Number, Number, Number }, { Number })
--: Add = Function({ Number, Number, Number, Number, Number, Number, Number }, {})
--: Walk = { fill = Function({ Cost, Number, Number, Add }, { OneOf("full", "more", "done", "stuck") }) }

-- A draw that costs less than this part of the limit on the rectangle of all of it isn't looked at box by box.
local WHOLE = 1 / 16
-- Runs of triangles are joined while the joined one costs at most this part of the limit, or this many times what
-- they cost apart.
local JOINED, APART = 1 / 64, 1.25
-- Clip space's w below which a corner counts as behind the viewer.
local BEHIND = 1e-6

function M.new(draw_of, to_screen, w, h)
	--: is(draw_of, Function({ Number }, { Optional(Drawn) })); is(to_screen, List(Number)); is(w, Number); is(h, Number)
	-- next: the draw that is walked, from triangle `triangle` once it's entered. by: its matrix to the screen.
	local next, triangle, is_entered, by = 1, 0, false, {}
	--: is(by, List(Number))
	local stack = {}
	--: is(stack, List(Task))
	-- is_open: an order is being filled, of which `left` is free.
	local left, is_used, is_open, worked = 0, false, false, 0

	-- The rectangle around a box on the screen: x, y, w, h; w = 0 if nothing of it is in the picture.
	local function rectangle(lx, ly, lz, mx, my, mz)
		--: is(lx, Number); is(ly, Number); is(lz, Number); is(mx, Number); is(my, Number); is(mz, Number)
		worked = worked + 1
		local x0, y0, x1, y1, behind = huge, huge, -huge, -huge, 0
		for corner = 0, 7 do
			local x, y, z = corner % 2 == 0 and lx or mx, floor(corner / 2) % 2 == 0 and ly or my, corner >= 4 and mz or lz
			local cw = (by[4] or 0) * x + (by[8] or 0) * y + (by[12] or 0) * z + (by[16] or 0)
			if cw > BEHIND then
				local sx = ((by[1] or 0) * x + (by[5] or 0) * y + (by[9] or 0) * z + (by[13] or 0)) / cw
				local sy = ((by[2] or 0) * x + (by[6] or 0) * y + (by[10] or 0) * z + (by[14] or 0)) / cw
				if sx < x0 then x0 = sx end
				if sx > x1 then x1 = sx end
				if sy < y0 then y0 = sy end
				if sy > y1 then y1 = sy end
			else
				behind = behind + 1
			end
		end
		if behind == 8 then return 0, 0, 0, 0 end
		-- A box that the viewer's plane goes through can be anywhere on the screen.
		if behind > 0 or x0 ~= x0 or y0 ~= y0 or x1 ~= x1 or y1 ~= y1 then return 0, 0, w, h end
		-- One pixel more on each side, for what rounding does on the card.
		local left_x, top = max(0, floor((x0 * 0.5 + 0.5) * w) - 1), max(0, floor((y0 * 0.5 + 0.5) * h) - 1)
		local right, bottom = min(w, ceil((x1 * 0.5 + 0.5) * w) + 1), min(h, ceil((y1 * 0.5 + 0.5) * h) + 1)
		if right <= left_x or bottom <= top then return 0, 0, 0, 0 end
		return left_x, top, right - left_x, bottom - top
	end
	--: is_function(rectangle, { Number, Number, Number, Number, Number, Number }, { Number, Number, Number, Number })

	local function box_of(boxes, index)
		--: is(boxes, List(Number)); is(index, Number)
		local at = 6 * index
		return rectangle(boxes[at + 1] or 0, boxes[at + 2] or 0, boxes[at + 3] or 0, boxes[at + 4] or 0, boxes[at + 5] or 0, boxes[at + 6] or 0)
	end
	--: is_function(box_of, { List(Number), Number }, { Number, Number, Number, Number })

	-- Puts what is next of the draws on the stack. Returns false if there is nothing more.
	local function go_on(cost, limit)
		--: is(cost, Cost); is(limit, Number)
		local draw = draw_of(next)
		if not draw then return false end
		local boxes, triangles = draw.boxes, draw.count / 3
		if not is_entered then
			is_entered, triangle = true, 0
			local matrix = draw.matrix
			for column = 0, 3 do
				for row = 1, 4 do
					local sum = 0
					for k = 0, 3 do sum = sum + (to_screen[row + 4 * k] or 0) * (matrix[k + 1 + 4 * column] or 0) end
					by[row + 4 * column] = sum
				end
			end
			local least, most = draw.least, draw.most
			local x, y, wide, high = 0, 0, w, h
			if least and most then x, y, wide, high = rectangle(least[1] or 0, least[2] or 0, least[3] or 0, most[1] or 0, most[2] or 0, most[3] or 0) end
			if wide == 0 or triangles < 1 then
				next, is_entered = next + 1, false
				return true
			end
			if not boxes or cost(draw.count, wide, high) <= limit * WHOLE then
				stack[#stack + 1] = { draw = next, first = 0, count = draw.count, x = x, y = y, w = wide, h = high }
				next, is_entered = next + 1, false
				return true
			end
		end
		if not boxes or triangle >= triangles then
			next, is_entered = next + 1, false
			return true
		end
		local first = triangle
		local x, y, wide, high = box_of(boxes, first / scenes.BOX)
		local count = min(scenes.BOX, triangles - first)
		triangle = first + count
		if wide == 0 then return true end
		local apart = cost(3 * count, wide, high)
		while triangle < triangles do
			local bx, by_y, bw, bh = box_of(boxes, triangle / scenes.BOX)
			local more = min(scenes.BOX, triangles - triangle)
			if bw == 0 then
				-- What isn't in the picture ends the run, and isn't drawn.
				triangle = triangle + more
				break
			end
			local x0, y0, x1, y1 = min(x, bx), min(y, by_y), max(x + wide, bx + bw), max(y + high, by_y + bh)
			local joined = cost(3 * (count + more), x1 - x0, y1 - y0)
			apart = apart + cost(3 * more, bw, bh)
			if joined > limit * JOINED and joined > apart * APART then break end
			x, y, wide, high, count, triangle = x0, y0, x1 - x0, y1 - y0, count + more, triangle + more
		end
		stack[#stack + 1] = { draw = next, first = 3 * first, count = 3 * count, x = x, y = y, w = wide, h = high }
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
				local all = cost(task.count, task.w, task.h)
				if all <= left then
					add(task.draw, task.first, task.count, task.x, task.y, task.w, task.h)
					left, is_used = left - all, true
				else
					local none, one = cost(0, task.w, task.h), cost(3, task.w, task.h)
					local fits = one > none and floor((left - none) / (one - none)) or 0
					if fits >= 1 and fits * 3 < task.count then
						add(task.draw, task.first, 3 * fits, task.x, task.y, task.w, task.h)
						stack[#stack + 1] = { draw = task.draw, first = task.first + 3 * fits, count = task.count - 3 * fits, x = task.x, y = task.y, w = task.w, h = task.h }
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
						stack[#stack + 1] = { draw = task.draw, first = task.first, count = task.count, x = task.x + half, y = task.y, w = task.w - half, h = task.h }
						stack[#stack + 1] = { draw = task.draw, first = task.first, count = task.count, x = task.x, y = task.y, w = half, h = task.h }
					else
						local half = floor(task.h / 2)
						stack[#stack + 1] = { draw = task.draw, first = task.first, count = task.count, x = task.x, y = task.y + half, w = task.w, h = task.h - half }
						stack[#stack + 1] = { draw = task.draw, first = task.first, count = task.count, x = task.x, y = task.y, w = task.w, h = half }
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
