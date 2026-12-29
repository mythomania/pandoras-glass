-- Draws data/built_from_source/windows/everything.ico, a placeholder until the program has an icon of its own: the six dots of the handle beside each window, which isn't meant as a design. Whatever else is put into that file is used
-- as well, after lua/built_from_source/luajit.lua.
--
--   bin/luajit lua/windows/packaged/icon.lua
local root = arg[0]:match("^(.*)/lua/windows/packaged/[^/]*$") or "."
local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, log = print })

-- In 32 units, as wide as the icon is.
local EDGE, ROUND, DOT = 1, 7, 2.6
local DOTS = { { 11, 8.5 }, { 21, 8.5 }, { 11, 16 }, { 21, 16 }, { 11, 23.5 }, { 21, 23.5 } }
local BACK, FRONT = { 0x2E, 0x34, 0x40 }, { 0xE5, 0xE9, 0xF0 }
local EACH = 8 -- points of a pixel along each side that are looked at

-- Red, green, blue and alpha of a pixel, 0 to 255, not multiplied.
local function pixel(size, px, py)
	local back, front = 0, 0
	for i = 0, EACH * EACH - 1 do
		local x, y = (px + (i % EACH + 0.5) / EACH) * 32 / size, (py + (math.floor(i / EACH) + 0.5) / EACH) * 32 / size
		local dx, dy = math.max(EDGE + ROUND - x, 0, x - (32 - EDGE - ROUND)), math.max(EDGE + ROUND - y, 0, y - (32 - EDGE - ROUND))
		if dx * dx + dy * dy <= ROUND * ROUND then
			back = back + 1
			for _, dot in ipairs(DOTS) do if (x - dot[1]) ^ 2 + (y - dot[2]) ^ 2 <= DOT * DOT then front = front + 1 end end
		end
	end
	if back == 0 then return 0, 0, 0, 0 end
	local part, out = front / back, {}
	for i = 1, 3 do out[i] = math.floor(BACK[i] + (FRONT[i] - BACK[i]) * part + 0.5) end
	return out[1], out[2], out[3], math.floor(back / (EACH * EACH) * 255 + 0.5)
end

local function number(value, bytes)
	local out = {}
	for i = 1, bytes do out[i], value = string.char(value % 256), math.floor(value / 256) end
	return table.concat(out)
end

-- https://learn.microsoft.com/en-us/windows/win32/menurc/resources-in-ico-files: a bitmap from the bottom up, and a mask that nobody needs with an alpha
local function bitmap(size)
	local rows = { number(40, 4), number(size, 4), number(size * 2, 4), number(1, 2), number(32, 2), ("\0"):rep(24) }
	for y = size - 1, 0, -1 do
		for x = 0, size - 1 do
			local r, g, b, a = pixel(size, x, y)
			rows[#rows + 1] = string.char(b, g, r, a)
		end
	end
	return table.concat(rows) .. ("\0"):rep(math.ceil(size / 32) * 4 * size)
end
local function picture(size)
	local px = sys.memory.UInt32s(size * size)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local r, g, b, a = pixel(size, x, y)
			local function by(value) return math.floor(value * a / 255 + 0.5) end
			px:set(y * size + x, a * 2 ^ 24 + by(r) * 65536 + by(g) * 256 + by(b))
		end
	end
	return modules.require("draw.png_file")(sys.memory)({ px = px, w = size, h = size })
end

local SIZES = { 16, 20, 24, 32, 48, 256 }
local head, bodies, at = { number(0, 2), number(1, 2), number(#SIZES, 2) }, {}, 6 + 16 * #SIZES
for i, size in ipairs(SIZES) do
	bodies[i] = size < 256 and bitmap(size) or picture(size)
	head[#head + 1] = number(size % 256, 1):rep(2) .. "\0\0" .. number(1, 2) .. number(32, 2) .. number(#bodies[i], 4) .. number(at, 4)
	at = at + #bodies[i]
end
local file = assert(io.open(root .. "/data/built_from_source/windows/everything.ico", "wb"))
file:write(table.concat(head), table.concat(bodies))
file:close()
