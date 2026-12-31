-- Draws the program's icon, data/built_from_source/windows/pdog.ico for Windows, data/built_from_source/pdog.png for desktops on Linux, and data/built_from_source/tray.ico with darker edges for trays (pdog.icon_file): three cards of clear glass, fanned out, the right one in front. A card hides what is behind it, so that no two are seen through each other. Whatever else is
-- put into pdog.ico is used as well, after lua/built_from_source/luajit.lua.
--
--   bin/luajit lua/windows/packaged/icon.lua
local root = arg[0]:match("^(.*)/lua/windows/packaged/[^/]*$") or "."
local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/platform.lua")({ root = root, log = print })

-- Lengths are in 64ths of the icon's width.
local HALF_WIDTH, HALF_HEIGHT, ROUND, BEVEL = 12, 21, 5.5, 2.6
local PIVOT_X, PIVOT_Y, PIVOT_BELOW = 32, 56, 27 -- the point the cards turn around, and how far it is below their centers
local TURN = math.rad(23)
local CARDS = { TURN, 0, -TURN } -- from the front to the back
local DARKER = 0.07 -- each card than the one in front of it
-- How dark the line around the cards is, and a card beside the one in front of it, 0 to 1. In a tray the icon is small and often on a light bar.
local USUAL_EDGES, TRAY_EDGES = { outline = 0.4, beside_front = 0.38 }, { outline = 0.9, beside_front = 0.75 }
local DARK = { 34, 40, 52 }

local exp, sqrt, max, min = math.exp, math.sqrt, math.max, math.min
local COS, SIN = {}, {}
for i, turn in ipairs(CARDS) do COS[i], SIN[i] = math.cos(turn), math.sin(turn) end

local function part(value) return max(0, min(1, value)) end
-- From 0 at `from` to 1 at `to`, which may be the smaller one.
local function step(from, to, value)
	value = part((value - from) / (to - from))
	return value * value * (3 - 2 * value)
end
-- A point as seen from the center of a card.
local function on_card(i, x, y)
	x, y = x - PIVOT_X, y - PIVOT_Y
	return x * COS[i] + y * SIN[i], y * COS[i] - x * SIN[i] + PIVOT_BELOW
end
-- How far a point is from the edge of a card, less than 0 inside.
local function distance(i, x, y)
	local across, down = on_card(i, x, y)
	across, down = math.abs(across) - HALF_WIDTH + ROUND, math.abs(down) - HALF_HEIGHT + ROUND
	return sqrt(max(across, 0) ^ 2 + max(down, 0) ^ 2) + min(max(across, down), 0) - ROUND
end

-- How much white light and how much dark there is on a point of a card, 0 to 1. `inside` is how far the point is from the card's edge, `front` how far from the nearest card in front of it.
local function glass(edges, i, x, y, inside, front, outline_width)
	local e = 0.05
	local slope_x, slope_y = (distance(i, x + e, y) - distance(i, x - e, y)) / (2 * e), (distance(i, x, y + e) - distance(i, x, y - e)) / (2 * e)
	local steep = 1 - part(inside / BEVEL)
	local nx, ny, nz = slope_x * steep, slope_y * steep, sqrt(1 - steep * steep)
	local across, down = on_card(i, x, y)
	local to_light = -0.6 * slope_x - 0.8 * slope_y -- the light is at the top left
	local dark = 0.10 + 0.42 * steep ^ 2.2 * (1 - 0.5 * part(to_light)) + 0.05 * part(down / HALF_HEIGHT + 0.3)
	if front then dark = dark + edges.beside_front * exp(-max(front, 0) / 1.6) end
	local light = 0.10 + 0.16 * step(HALF_HEIGHT, -HALF_HEIGHT, down)
	-- Two slanted streaks, which bend at the edge
	local along = across * 0.8 + down * 0.6 + (nx * 0.8 + ny * 0.6) * 5
	light = light + 0.50 * step(-9.5, -7.5, along) * step(-1.5, -3.5, along) + 0.28 * step(0, 1, along) * step(3, 2, along)
	-- The rim, where the light comes in and where it goes out
	light = light + step(0, 0.25, inside) * step(1.5, 0.45, inside) * (0.95 * part(to_light) ^ 1.5 + 0.7 * part(-to_light) ^ 2.5 + 0.12)
	light = light + 0.9 * part(-0.42 * nx - 0.56 * ny + 0.71 * nz) ^ 40 * step(0, 0.5, steep)
	light = light + 0.22 * part(-to_light) ^ 2 * step(BEVEL * 2, BEVEL * 0.6, inside) * step(0.4, 1.4, inside)
	local behind = DARKER * (i - 1)
	dark, light = dark + (1 - dark) * behind, light * (1 - behind)
	local line = edges.outline * step(0.55 * outline_width, 0.1 * outline_width, inside)
	return part(light * (1 - 0.9 * line)), part(dark + (1 - dark) * line * 0.8)
end
local function shadow(edges, x, y, outline_width)
	local below, near = math.huge, math.huge
	for i = 1, #CARDS do below, near = min(below, distance(i, x, y - 1.2)), min(near, distance(i, x, y)) end
	local dark = 0.22 * exp(-max(below, 0) / 1.1)
	return 0, part(dark + (1 - dark) * edges.outline * 0.75 * exp(-max(near, 0) / (0.45 * outline_width)))
end
local function light_and_dark(edges, x, y, outline_width)
	local front
	for i = 1, #CARDS do
		local away = distance(i, x, y)
		if away < 0 then return glass(edges, i, x, y, -away, front, outline_width) end
		front = min(front or away, away)
	end
	return shadow(edges, x, y, outline_width)
end

-- Red, green, blue and alpha of a pixel, 0 to 255, not multiplied.
local function pixel(edges, size, px, py)
	local each = size > 48 and 4 or 16 -- points of a pixel along each side that are looked at
	local outline_width = size >= 48 and 1 or size > 16 and 1.8 or 3 -- wider where it would be lost
	local sum, alpha = { 0, 0, 0 }, 0
	for i = 0, each * each - 1 do
		local light, dark = light_and_dark(edges, (px + (i % each + 0.5) / each) * 64 / size, (py + (math.floor(i / each) + 0.5) / each) * 64 / size, outline_width)
		dark = dark * (1 - light)
		for c = 1, 3 do sum[c] = sum[c] + 255 * light + DARK[c] * dark end
		alpha = alpha + light + dark
	end
	local a = math.floor(alpha / (each * each) * 255 + 0.5)
	if a == 0 then return 0, 0, 0, 0 end
	for c = 1, 3 do sum[c] = math.floor(sum[c] / alpha + 0.5) end
	return sum[1], sum[2], sum[3], a
end

local function number(value, bytes)
	local out = {}
	for i = 1, bytes do out[i], value = string.char(value % 256), math.floor(value / 256) end
	return table.concat(out)
end

-- https://learn.microsoft.com/en-us/windows/win32/menurc/resources-in-ico-files: a bitmap from the bottom up, and a mask that nobody needs with an alpha
local function bitmap(edges, size)
	local rows = { number(40, 4), number(size, 4), number(size * 2, 4), number(1, 2), number(32, 2), ("\0"):rep(24) }
	for y = size - 1, 0, -1 do
		for x = 0, size - 1 do
			local r, g, b, a = pixel(edges, size, x, y)
			rows[#rows + 1] = string.char(b, g, r, a)
		end
	end
	return table.concat(rows) .. ("\0"):rep(math.ceil(size / 32) * 4 * size)
end
local function picture(size)
	local px = sys.memory.UInt32s(size * size)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local r, g, b, a = pixel(USUAL_EDGES, size, x, y)
			local function by(value) return math.floor(value * a / 255 + 0.5) end
			px:set(y * size + x, a * 2 ^ 24 + by(r) * 65536 + by(g) * 256 + by(b))
		end
	end
	return modules.require("draw.png_encoder")(sys.memory).encode_image({ pixels = px, width = size, height = size }, {})
end

local function write(name, bytes)
	local file = assert(io.open(root .. "/data/built_from_source/" .. name, "wb"))
	file:write(bytes)
	file:close()
end
local function icon_file(edges, sizes)
	local head, bodies, at = { number(0, 2), number(1, 2), number(#sizes, 2) }, {}, 6 + 16 * #sizes
	for i, size in ipairs(sizes) do
		bodies[i] = size < 256 and bitmap(edges, size) or picture(size)
		head[#head + 1] = number(size % 256, 1):rep(2) .. "\0\0" .. number(1, 2) .. number(32, 2) .. number(#bodies[i], 4) .. number(at, 4)
		at = at + #bodies[i]
	end
	return table.concat(head) .. table.concat(bodies)
end

write("windows/pdog.ico", icon_file(USUAL_EDGES, { 16, 20, 24, 32, 48, 256 }))
-- Those of usual bars, at densities of 1, 1.5 and 2
write("tray.ico", icon_file(TRAY_EDGES, { 16, 22, 24, 32, 48 }))
write("pdog.png", picture(256))
