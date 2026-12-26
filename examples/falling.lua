-- Balls that fall, and are heard when they hit something: louder the faster,
-- and lower the larger they are. A click adds one, Escape ends it. It is
-- started by examples/run.lua, which calls what this returns with linux.lua's
-- sys and Box2D.
local box2d = require("c.box2d")
local display_list = require("draw.list")
local images = require("text.glyphs")
local memories = require("bind.memory")
local outputs = require("sound.output")
local sound_outputs = require("sounds.sound_output")
local raster = require("draw.raster")
local windows = require("window.window")

-- In logical pixels, a meter, and the bar with which a window without the
-- compositor's own can be moved and closed.
local METER, BAR = 60, 32
-- Meters. Each size has its color and its tone (Hz), a pentatonic scale.
local SIZES = { { 0.7, 0xffc678dd, 220 }, { 0.6, 0xff61afef, 261.63 }, { 0.5, 0xff56b6c2, 329.63 }, { 0.42, 0xff98c379, 392 },
	{ 0.35, 0xffe5c07b, 523.25 }, { 0.28, 0xffd19a66, 659.26 }, { 0.22, 0xffe06c75, 880 } }
local BACKGROUND, LINE = 0xff1e2127, 0xff282c34
local FIRST, MOST = 12, 80
-- Of the calculation, seconds. A pause longer than LONGEST isn't caught up.
local STEP, LONGEST = 1 / 120, 0.05
-- Meters a second: what is heard at all, and what is as loud as it gets.
local QUIET, LOUD = 0.7, 14
local RATE = 48000

--: Wanted = { title = String, width = Number, height = Number, min_width = Optional(Number), min_height = Optional(Number) }
--: System = { now_ms = Function({}, { Number }), glyphs = images.M, memory = memories.Memory, sound = sound_outputs.SoundOutput, open_window = Function({ Wanted }, { Optional(windows.Window), Optional(String) }) }
--: Ball = { body = box2d.b2BodyId, radius = Number, color = Number }

-- A struck bar: a tone and two higher ones that end sooner.
local function struck(memory, hertz)
	--: is(memory, memories.Memory)
	local count = math.floor(RATE * 0.6)
	local samples = memory.Floats(count)
	for i = 0, count - 1 do
		local t = i / RATE
		local turn = 2 * math.pi * hertz * t
		local v = math.sin(turn) * math.exp(-9 * t) + 0.35 * math.sin(2.76 * turn) * math.exp(-22 * t) + 0.15 * math.sin(5.4 * turn) * math.exp(-45 * t)
		-- It begins within 1 ms and ends at nothing, as a jump would click.
		samples:set(i, v / 1.5 * math.min(1, t * 1000) * math.min(1, (count - i) / 480))
	end
	return outputs.ready(samples, RATE, 1)
end

local function run(sys, b2, log)
	--: is(sys, System)
	--: is(b2, box2d.Library)
	--: is(log, Function({ String }, {}))
	local opened, why = sys.open_window({ title = "Falling", width = 720, height = 560, min_width = 240, min_height = 240 })
	if not opened then return log(why or "there is no window") end
	local win = opened
	--: is(win, windows.Window)

	local tones = {}
	--: is(tones, Map(Number, sound_outputs.Sound))
	for i, size in ipairs(SIZES) do tones[i] = struck(sys.memory, size[3]) end

	local def = b2.new.b2WorldDef(1)
	-- As on the screen, y grows downward.
	def:set_gravity_y(0, 9.8)
	def:set_hitEventThreshold(0, QUIET)
	local world = assert(b2.b2CreateWorld(def))
	local balls = {}
	--: is(balls, List(Ball))
	local walls = nil
	--: is(walls, Optional(box2d.b2BodyId))

	local function shape_def()
		local shape = b2.new.b2ShapeDef(1)
		shape:set_enableHitEvents(0, true)
		shape:set_material_restitution(0, 0.6)
		return shape
	end

	local function size() return win.w / win.scale / METER, win.h / win.scale / METER end

	local function build_walls()
		if walls then b2.b2DestroyBody(walls) end
		local body = assert(b2.b2CreateBody(world, b2.new.b2BodyDef(1)))
		local w, h = size()
		-- Without a lid, but with walls that reach far above.
		for _, line in ipairs({ { 0, -50, 0, h }, { 0, h, w, h }, { w, h, w, -50 } }) do
			local segment = b2.new.b2Segment(1)
			segment:set_point1_x(0, line[1])
			segment:set_point1_y(0, line[2])
			segment:set_point2_x(0, line[3])
			segment:set_point2_y(0, line[4])
			b2.b2CreateSegmentShape(body, shape_def(), segment)
		end
		walls = body
		-- A narrower window pushes them inside.
		for _, ball in ipairs(balls) do
			local at = b2.b2Body_GetPosition(ball.body)
			at:set_x(0, math.max(ball.radius, math.min(at:get_x(0), w - ball.radius)))
			at:set_y(0, math.min(at:get_y(0), h - ball.radius))
			b2.b2Body_SetTransform(ball.body, at, b2.b2Body_GetRotation(ball.body))
			b2.b2Body_SetAwake(ball.body, true)
		end
	end

	-- Park and Miller's numbers: the same balls each time.
	local seed = 1
	local function random()
		seed = seed * 16807 % 2147483647
		return seed / 2147483647
	end

	local function add(x, y)
		local oldest = #balls >= MOST and table.remove(balls, 1)
		if oldest then b2.b2DestroyBody(oldest.body) end
		local kind = SIZES[math.floor(random() * #SIZES) + 1] or SIZES[1]
		local radius = kind[1]
		local w = size()
		local body_def = b2.new.b2BodyDef(1)
		body_def:set_type(0, b2.b2_dynamicBody)
		body_def:set_position_x(0, math.max(radius, math.min(x, w - radius)))
		body_def:set_position_y(0, y)
		body_def:set_angularVelocity(0, random() * 6 - 3)
		local body = assert(b2.b2CreateBody(world, body_def))
		local circle = b2.new.b2Circle(1)
		circle:set_radius(0, radius)
		b2.b2CreateCircleShape(body, shape_def(), circle)
		balls[#balls + 1] = { body = body, radius = radius, color = kind[2] }
	end

	-- What a shape sounds like; nil for a wall.
	local function tone(shape)
		--: is(shape, Optional(box2d.b2ShapeId))
		if not shape or b2.b2Shape_GetType(shape) ~= b2.b2_circleShape then return nil end
		local radius = b2.b2Shape_GetCircle(shape):get_radius(0)
		for i, one in ipairs(SIZES) do
			if math.abs(one[1] - radius) < 0.01 then return tones[i] end
		end
		return nil
	end

	local function calculate()
		b2.b2World_Step(world, STEP, 4)
		local events = b2.b2World_GetContactEvents(world)
		local hits, count = events:get_hitEvents(0), events:get_hitCount(0)
		if not hits then return end
		for i = 0, count - 1 do
			local volume = math.min(1, hits:get_approachSpeed(i) / LOUD) * 0.4
			for _, shape in ipairs({ hits:get_shapeIdA(i) or false, hits:get_shapeIdB(i) or false }) do
				local heard = shape and tone(shape)
				if heard then sys.sound:play(heard, { volume = volume }) end
			end
		end
	end

	local function draw(surface)
		--: is(surface, raster.Surface)
		local list = display_list.new()
		local w, h = win.w / win.scale, win.h / win.scale
		list:fill(0, 0, w, h, BACKGROUND)
		for _, ball in ipairs(balls) do
			local at, turn, r = b2.b2Body_GetPosition(ball.body), b2.b2Body_GetRotation(ball.body), ball.radius * METER
			local x, y = at:get_x(0) * METER, at:get_y(0) * METER
			list:round_rect(x - r, y - r, 2 * r, 2 * r, r, ball.color)
			list:stroke({ x, y, x + turn:get_c(0) * r * 0.8, y + turn:get_s(0) * r * 0.8 }, 3, BACKGROUND)
		end
		if win.csd then
			list:fill(0, 0, w, BAR, LINE)
			list:stroke({ w - 22, 10, w - 10, 22 }, 2, 0xffe6e6e6)
			list:stroke({ w - 10, 10, w - 22, 22 }, 2, 0xffe6e6e6)
		end
		list:replay(surface, 0, 0, win.scale, sys.glyphs)
		win:present({ { 0, 0, win.w, win.h } })
	end

	local is_open, is_dirty = true, true
	local function handle(e)
		--: is(e, windows.Event)
		if e.type == "close" or e.type == "key" and e.key == "escape" then
			is_open = false
		elseif e.type == "resize" or e.type == "decoration" then
			build_walls()
			is_dirty = true
		elseif e.type == "pointer_button" and e.down then
			local x, y = e.x / win.scale, e.y / win.scale
			if win.csd and y < BAR then
				if x >= win.w / win.scale - BAR then is_open = false else win:begin_move() end
			else
				add(x / METER, y / METER)
			end
		else
			-- Nothing else is of use here.
		end
	end

	build_walls()
	local width = size()
	for i = 1, FIRST do add(random() * width, -i) end
	local last, left = sys.now_ms(), 0
	while is_open do
		-- When all have come to rest, nothing is calculated or drawn until something happens.
		local moves = b2.b2World_GetAwakeBodyCount(world) > 0
		if (moves or is_dirty) and win:ready() then
			local now = sys.now_ms()
			left, last = left + math.min((now - last) / 1000, LONGEST), now
			while left >= STEP do
				calculate()
				left = left - STEP
			end
			local surface = win:buffer()
			if surface then
				draw(surface)
				is_dirty = false
			end
		end
		for _, e in ipairs(win:poll(-1)) do handle(e) end
	end
	b2.b2DestroyWorld(world)
	win:close()
	local dead = win.dead
	if dead and dead ~= "closed" then log(dead) end
	if sys.sound.problem then log("nothing was heard: " .. sys.sound.problem) end
	sys.sound:close()
end

return run
