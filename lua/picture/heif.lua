-- What a HEIC or AVIF file says of a picture beside its bytes, and FFmpeg 9.1 leaves out: it forgets the colors and the cut of
-- a picture made of tiles (mov_read_colr and mov_read_clap in libavformat/mov.c only know tracks), prefers the colors in the
-- bytes, and doesn't keep the order of turning and mirroring.
--
--   heif(read) -> properties_of, or nil if the file has no such pictures, or is a film, too. read(offset, count) -> String,
--     which may be shorter
--   properties_of(id) -> what is said of the item with this number, or nil if nothing is
--
-- By ISO/IEC 14496-12 (boxes, `colr`, `clap`) and 23008-12 (`ipco`, `ipma`, `irot`, `imir`).

-- The most bytes of the box with everything about the pictures.
local MOST = 2 ^ 24

-- left, top, right, bottom: how much of it isn't shown, as it's stored. way: how it's turned, as EXIF counts it: from 1 to 8.
-- colors: the primaries, the curve and the matrix by the numbers of ITU-T H.273. is_full: black is 0, and not 16 of 255
--: Colors = { primaries = Number, trc = Number, matrix = Number, is_full = Boolean }
--: Properties = { left = Number, top = Number, right = Number, bottom = Number, way = Number, colors = Optional(Colors) }
--: Box = { kind = String, from = Number, to = Number }
--   from, to: its content, as places in the String: the first and the last byte

-- Which edges of the stored picture are left and at the top.
local WAYS = { ["left top"] = 1, ["right top"] = 2, ["right bottom"] = 3, ["left bottom"] = 4, ["top left"] = 5, ["bottom left"] = 6,
	["bottom right"] = 7, ["top right"] = 8 }

-- A whole number of `size` bytes, or 0 where the file ends before.
local function number(s, at, size)
	--: is(s, String)
	--: is(at, Number)
	--: is(size, Number)
	local value = 0
	for i = at, at + size - 1 do value = value * 256 + (s:byte(i) or 0) end
	return value
end
--: is_function(number, { String, Number, Number }, { Number })

local function signed(s, at)
	--: is(s, String)
	--: is(at, Number)
	local value = number(s, at, 4)
	return value >= 2 ^ 31 and value - 2 ^ 32 or value
end
--: is_function(signed, { String, Number }, { Number })

local function boxes(s, from, to)
	--: is(s, String)
	--: is(from, Number)
	--: is(to, Number)
	local list = {}
	--: is(list, List(Box))
	while from + 7 <= to do
		local size, head = number(s, from, 4), 8
		if size == 1 then size, head = number(s, from + 8, 8), 16 end
		if size == 0 then size = to - from + 1 end
		if size < head or from + size - 1 > to then break end
		list[#list + 1] = { kind = s:sub(from + 4, from + 7), from = from + head, to = from + size - 1 }
		from = from + size
	end
	return list
end
--: is_function(boxes, { String, Number, Number }, { List(Box) })

local function find(list, kind)
	--: is(list, List(Box))
	--: is(kind, String)
	for _, box in ipairs(list) do
		if box.kind == kind then return box end
	end
	return nil
end
--: is_function(find, { List(Box), String }, { Optional(Box) })

return function(read)
	--: is(read, Function({ Number, Number }, { String }))
	local at, meta = 0, nil
	--: is(meta, Optional(String))
	-- The boxes of the whole file. There are few, but a broken file can have any number.
	for _ = 1, 1000 do
		local head = read(at, 16)
		if #head < 8 then break end
		local size, length, kind = number(head, 1, 4), 8, head:sub(5, 8)
		if size == 1 then size, length = number(head, 9, 8), 16 end
		if kind == "moov" then return nil end
		if kind == "meta" and not meta then
			if size > MOST then return nil end
			meta = read(at + length, (size == 0 and MOST or size) - length)
		end
		if size < length then break end
		at = at + size
	end
	if not meta then return nil end
	local whole = meta
	--: is(whole, String)
	-- After its version and flags.
	local iprp = find(boxes(whole, 5, #whole), "iprp")
	if not iprp then return nil end
	local parts = boxes(whole, iprp.from, iprp.to)
	local ipco = find(parts, "ipco")
	if not ipco then return nil end
	local all = boxes(whole, ipco.from, ipco.to)

	-- Which properties an item has, in the order in which they are meant.
	local function list_of(id)
		--: is(id, Number)
		local list = {}
		--: is(list, List(Box))
		for _, box in ipairs(parts) do
			if box.kind == "ipma" then
				local id_size, size = number(whole, box.from, 1) < 1 and 2 or 4, number(whole, box.from + 3, 1) % 2 + 1
				local place = box.from + 8
				for _ = 1, number(whole, box.from + 4, 4) do
					if place > box.to then break end
					local own, count = number(whole, place, id_size), number(whole, place + id_size, 1)
					place = place + id_size + 1
					for i = 0, own == id and count - 1 or -1 do
						-- The first bit says whether whoever doesn't know the property has to leave the picture alone.
						local property = all[number(whole, place + i * size, size) % 2 ^ (size * 8 - 1)]
						if property then list[#list + 1] = property end
					end
					place = place + count * size
				end
			end
		end
		return list
	end
	--: is_function(list_of, { Number }, { List(Box) })

	return function(id)
		--: is(id, Number)
		local list = list_of(id)
		if #list == 0 then return nil end
		local own = { left = 0, top = 0, right = 0, bottom = 0, way = 1, colors = nil }
		--: is(own, Properties)
		local w, h = 0, 0
		-- Which edge of the stored picture is now on each side.
		local left, top, right, bottom = "left", "top", "right", "bottom"
		local cut = { left = 0, top = 0, right = 0, bottom = 0 }
		--: is(cut, Map(String, Number))
		for _, box in ipairs(list) do
			local from = box.from
			if box.kind == "ispe" and w == 0 then
				w, h = number(whole, from + 4, 4), number(whole, from + 8, 4)
			elseif box.kind == "irot" then
				-- By a quarter against the clock, up to three times.
				for _ = 1, number(whole, from, 1) % 4 do
					left, top, right, bottom, w, h = top, right, bottom, left, h, w
				end
			elseif box.kind == "imir" then
				if number(whole, from, 1) % 2 == 1 then left, right = right, left else top, bottom = bottom, top end
			elseif box.kind == "clap" then
				local wide, wide_by, high, high_by = signed(whole, from), signed(whole, from + 4), signed(whole, from + 8), signed(whole, from + 12)
				local x, x_by, y, y_by = signed(whole, from + 16), signed(whole, from + 20), signed(whole, from + 24), signed(whole, from + 28)
				if wide > 0 and wide_by > 0 and high > 0 and high_by > 0 and x_by > 0 and y_by > 0 then
					-- x and y: how far the middle of what is shown is from the middle of the picture.
					local a, b = (w - wide / wide_by) / 2 + x / x_by, (h - high / high_by) / 2 + y / y_by
					local c, d = w - wide / wide_by - a, h - high / high_by - b
					-- More than there is isn't cut, as FFmpeg does it, too.
					if a >= 0 and b >= 0 and c >= 0 and d >= 0 then
						a, b, c, d = math.floor(a), math.floor(b), math.floor(c), math.floor(d)
						cut[left], cut[top] = (cut[left] or 0) + a, (cut[top] or 0) + b
						cut[right], cut[bottom] = (cut[right] or 0) + c, (cut[bottom] or 0) + d
						w, h = w - a - c, h - b - d
					end
				end
			elseif box.kind == "colr" and whole:sub(from, from + 3) == "nclx" and box.to - from >= 10 then
				own.colors = { primaries = number(whole, from + 4, 2), trc = number(whole, from + 6, 2), matrix = number(whole, from + 8, 2),
					is_full = number(whole, from + 10, 1) >= 128 }
			end
		end
		own.left, own.top, own.right, own.bottom = cut.left or 0, cut.top or 0, cut.right or 0, cut.bottom or 0
		own.way = WAYS[left .. " " .. top] or 1
		return own
	end
end
