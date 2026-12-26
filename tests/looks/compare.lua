-- Compares what draw.list draws with what browsers do; tests/looks/all runs it.
--
--   compare.lua page DIR SCALE: writes DIR/index.html, DIR/zoomed.html for browsers without a scale, and their
--     pictures
--   compare.lua ours DIR SCALE: draws the same into DIR/ours.png
--   compare.lua order DIR SCALE: writes the same down for the graphics card, as DIR/order; tests/looks/card.lua makes DIR/answer of it, and
--   compare.lua card DIR SCALE: DIR/card.png of that
--   compare.lua diff DIR A B: how far DIR/A.png is from DIR/B.png, case by case
--   compare.lua side DIR A B NAME: DIR/side.png, A, B and ten times their difference beside each other for the
--     cases whose name contains NAME
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../.."
dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/").install()
local bit = require("bit")
local sys = dofile(root .. "/lua/computer.lua")({ root = root, app_id = "org.example.Looks", log = print })
local display = require("draw.list")
local on_card = require("draw.on_card")
local on_processor = require("draw.on_processor")
local raster = require("draw.raster")
local layout = require("text.layout")
local memory = sys.memory
local band, bor, bxor, rshift, lshift = bit.band, bit.bor, bit.bxor, bit.rshift, bit.lshift
local FONT = root .. "/data/fonts/MPLUS1p-Regular.ttf"
local CELL, ACROSS = 160, 8

-- PNG of straight 0xAARRGGBB pixels, uncompressed.
local crcs = {}
for n = 0, 255 do
	local c = n
	for _ = 1, 8 do c = band(c, 1) == 1 and bxor(0xedb88320, rshift(c, 1)) or rshift(c, 1) end
	crcs[n] = c
end
local function be(v) return string.char(band(rshift(v, 24), 255), band(rshift(v, 16), 255), band(rshift(v, 8), 255), band(v, 255)) end
local function chunk(kind, data)
	local s, c = kind .. data, 0xffffffff
	for i = 1, #s do c = bxor(crcs[band(bxor(c, s:byte(i)), 255)], rshift(c, 8)) end
	return be(#data) .. s .. be(bxor(c, 0xffffffff))
end
local function write_png(path, w, h, get)
	local rows = {}
	for y = 0, h - 1 do
		local row = { "\0" }
		for x = 0, w - 1 do
			local c = get(x, y)
			row[#row + 1] = string.char(band(rshift(c, 16), 255), band(rshift(c, 8), 255), band(c, 255), rshift(c, 24))
		end
		rows[#rows + 1] = table.concat(row)
	end
	local raw, out, a, b = table.concat(rows), { "\120\1" }, 1, 0
	for i = 1, #raw, 65535 do
		local part = raw:sub(i, i + 65534)
		out[#out + 1] = (i + 65535 > #raw and "\1" or "\0") .. string.char(band(#part, 255), rshift(#part, 8), band(-1 - #part, 255),
			band(rshift(-1 - #part, 8), 255)) .. part
	end
	for i = 1, #raw do
		a = (a + raw:byte(i)) % 65521
		b = (b + a) % 65521
	end
	out[#out + 1] = be(b * 65536 + a)
	local f = assert(io.open(path, "wb"))
	f:write("\137PNG\r\n\26\n", chunk("IHDR", be(w) .. be(h) .. "\8\6\0\0\0"), chunk("IDAT", table.concat(out)), chunk("IEND", ""))
	f:close()
end

local function picture(w, h, get)
	local p = { px = memory.UInt32s(w * h), w = w, h = h, get = get }
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local c = get(x, y)
			local a = rshift(c, 24)
			local function k(shift) return lshift(math.floor(band(rshift(c, shift), 255) * a / 255 + 0.5), shift) end
			p.px:set(y * w + x, bor(lshift(a, 24), k(16), k(8), k(0)))
		end
	end
	return p
end
local function rgb(r, g, b) return 0xff000000 + math.floor(r) * 65536 + math.floor(g) * 256 + math.floor(b) end
local pictures = {
	photo = picture(60, 40, function(x, y)
		local ring = (x - 20) ^ 2 + (y - 18) ^ 2
		if ring < 90 then return rgb(250, 220 - ring, 60) end
		if (x + 2 * y) % 13 < 2 then return rgb(30, 60, 40) end
		return rgb(60 + x * 3, 120 + y * 2, 220 - x * 2 - y)
	end),
	tile = picture(16, 16, function(x, y)
		return (x - 7.5) ^ 2 + (y - 7.5) ^ 2 < 30 and 0xffd03020 or (x + y) % 16 == 0 and 0xff20242b or 0x00000000
	end),
	frame = picture(30, 30, function(x, y)
		local d = math.min(x, y, 29 - x, 29 - y)
		if d >= 10 then return 0xfff4ecd0 end
		if d < 3 then return 0xff5a3010 end
		return (x + y) % 5 < 2 and 0xffc08030 or 0xffa06020
	end),
}
local cases = dofile(root .. "/tests/looks/cases.lua")(display, pictures, function(string, size)
	return layout.new(string, { fonts = sys.fonts.list({ assert(sys.fonts.face(FONT)) }), size = size })
end)
local W, H = CELL * ACROSS, CELL * math.ceil(#cases / ACROSS)

local function read(path)
	local f = assert(io.open(path, "rb"))
	local data = f:read("*a")
	f:close()
	return assert(sys.decode_png(data))
end
-- The largest difference of a channel, how many pixels differ by more than 1, and the mean.
local function differ(a, b, i, scale)
	local most, more, sum = 0, 0, 0
	local cx, cy = ((i - 1) % ACROSS) * CELL * scale, math.floor((i - 1) / ACROSS) * CELL * scale
	for y = cy, cy + CELL * scale - 1 do
		for x = cx, cx + CELL * scale - 1 do
			local p, q, d = a.px:get(y * a.w + x), b.px:get(y * b.w + x), 0
			for s = 0, 16, 8 do d = math.max(d, math.abs(band(rshift(p, s), 255) - band(rshift(q, s), 255))) end
			most, sum = math.max(most, d), sum + d
			if d > 1 then more = more + 1 end
		end
	end
	return most, more, sum / (CELL * scale) ^ 2
end

local function draw(on, scale)
	on:fill(0, 0, W * scale, H * scale, 0xffffffff)
	for i, c in ipairs(cases) do
		local l = display.new()
		c.draw(l)
		local x, y = ((i - 1) % ACROSS) * CELL, math.floor((i - 1) / ACROSS) * CELL
		on:clip(x * scale, y * scale, (x + CELL) * scale, (y + CELL) * scale)
		l:draw(on, x, y, scale, sys.glyphs)
	end
end

local what, dir = arg[1], arg[2]
if what == "page" then
	local from, to = assert(io.open(FONT, "rb")), assert(io.open(dir .. "/font.ttf", "wb"))
	to:write(from:read("*a"))
	from:close()
	to:close()
	for name, p in pairs(pictures) do write_png(dir .. "/" .. name .. ".png", p.w, p.h, p.get) end
	local out = { "<!doctype html><meta charset=utf-8><title>looks</title><style>@font-face{font-family:T;src:url(font.ttf)}",
		"body{margin:0;background:#fff}",
		".c{position:absolute;width:160px;height:160px;overflow:hidden;isolation:isolate;background:#fff}</style>\n" }
	for i, c in ipairs(cases) do
		out[#out + 1] = ('<div class=c style="left:%dpx;top:%dpx">%s</div><!-- %s -->\n'):format(((i - 1) % ACROSS) * CELL,
			math.floor((i - 1) / ACROSS) * CELL, c.html, c.name)
	end
	-- Firefox doesn't heed its own setting for the scale when it takes a picture without a window.
	for name, zoom in pairs({ index = 1, zoomed = tonumber(arg[3]) }) do
		local f = assert(io.open(dir .. "/" .. name .. ".html", "wb"))
		f:write((table.concat(out):gsub("body{", "body{zoom:" .. zoom .. ";")))
		f:close()
	end
	print(W, H)
elseif what == "ours" then
	local scale = tonumber(arg[3])
	local s = raster.new(memory, W * scale, H * scale)
	draw(on_processor(s), scale)
	write_png(dir .. "/ours.png", s.w, s.h, function(x, y) return s.px:get(y * s.stride + x) end)
elseif what == "order" then
	local scale, cards = tonumber(arg[3]), on_card.new(memory)
	cards:picture(1, W * scale, H * scale)
	draw(cards:start(1, W * scale, 0, 0, W * scale, H * scale), scale)
	cards:read(1, 0, 0, W * scale, H * scale, 0)
	local order = cards:finish()
	local f = assert(io.open(dir .. "/order", "wb"))
	for _, part in ipairs(order) do f:write(part:text(0, part:size())) end
	f:close()
elseif what == "card" then
	local w, h = W * tonumber(arg[3]), H * tonumber(arg[3])
	local f = assert(io.open(dir .. "/answer", "rb"))
	local px = memory.words(f:read("*a"))
	f:close()
	write_png(dir .. "/card.png", w, h, function(x, y) return px:get(y * w + x) end)
elseif what == "diff" then
	-- One that is no further from the nearest browser than those are from each other is as good as another
	-- browser would be. Up to 3 come from rounding: colors are kept in 8 bits, and are
	-- mixed two or three times.
	local names = { select(3, unpack(arg)) }
	local shots = {}
	for i, n in ipairs(names) do shots[i] = read(dir .. "/" .. n .. ".png") end
	local scale = shots[1].w / W
	local head = ("%-62s"):format("largest difference/pixels off by more than 1")
	for i = 1, #names do for j = i + 1, #names do head = head .. ("%22s"):format(names[i] .. "-" .. names[j]) end end
	print(head)
	for i, c in ipairs(cases) do
		local line = ("%-62s"):format(c.name:sub(1, 61))
		local near, far = 255, 3
		for p = 1, #names do
			for q = p + 1, #names do 				local most, more = differ(shots[p], shots[q], i, scale)
				if p > 1 then far = math.max(far, most) else near = math.min(near, most) end
				line = line .. ("%22s"):format(("%d/%d"):format(most, more))
			end
		end
		print(line .. (near > far and "  FURTHER" or ""))
	end
elseif what == "side" then
	local a, b, name = read(dir .. "/" .. arg[3] .. ".png"), read(dir .. "/" .. arg[4] .. ".png"), arg[5]
	local scale = a.w / W
	local wanted, size, zoom = {}, CELL * scale, tonumber(arg[6] or 1)
	for i, c in ipairs(cases) do if c.name:find(name, 1, true) then wanted[#wanted + 1] = i end end
	write_png(dir .. "/side.png", size * 3 * zoom, size * #wanted * zoom, function(x, y)
		x, y = math.floor(x / zoom), math.floor(y / zoom)
		local i = wanted[math.floor(y / size) + 1]
		local cx, cy = ((i - 1) % ACROSS) * size + x % size, math.floor((i - 1) / ACROSS) * size + y % size
		local p, q = a.px:get(cy * a.w + cx), b.px:get(cy * b.w + cx)
		if x < size then return bor(p, 0xff000000) elseif x < 2 * size then return bor(q, 0xff000000) end
		local out = 0xff000000
		for s = 0, 16, 8 do
			out = out + math.min(255, 10 * math.abs(band(rshift(p, s), 255) - band(rshift(q, s), 255))) * 2 ^ s
		end
		return out
	end)
end
