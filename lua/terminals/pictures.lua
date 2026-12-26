-- Pictures in a terminal, by Kitty's protocol (https://sw.kovidgoyal.net/kitty/graphics-protocol/): what comes with the sequences themselves, as PNG or as
-- pixels. A file that a program names isn't read, as the name can come from anybody. Neither are animations, places given by characters, and places
-- relative to others: they are refused in the way of the protocol.
--
--   pictures.new({ decompress, most_bytes }) -> Pictures. decompress(data) -> bytes or nil, for zlib, whose result is no longer than most_bytes, or nil: refused
--   Pictures: read(content) -> a Done: what is to be done, and the answer, if the program wants one
--     get(number) -> a Picture that is there, or nil
--     let_go(is_used): forgets those that is_used says nobody shows, the oldest first, until there's room
--   Picture: kind: "png": bytes are the file, whose size is read from it but which nobody has decoded; "rgb", "rgba": 8 bits each
local hash = require("web.hash")
local terminal = require("terminals.terminal")

local M = {}

local byte, floor, min = string.byte, math.floor, math.min

--: Kind = OneOf("png", "rgb", "rgba")
--: Picture = { number = Number, kind = Kind, width = Number, height = Number, bytes = String }
-- columns, rows: 0 for as many as it takes. part: of the picture, 0 for up to its edge. moves: whether the cursor goes behind it
--: Place = { picture = Picture, name = Number, columns = Number, rows = Number, x = Number, y = Number, width = Number, height = Number, shift_x = Number, shift_y = Number, order = Number, moves = Boolean }
-- which: "all", those of one picture, or those that a cell shows. forgets: the picture, too
--: Removal = { which = OneOf("all", "picture", "here"), number = Number, name = Number, forgets = Boolean }
--: Done = { place = Optional(Place), removal = Optional(Removal), answer = Optional(String) }
--: Options = { decompress = Function({ String }, { Optional(String) }), most_bytes = Number }

local LARGEST = 10000
local SIGNATURE = "\137PNG\r\n\26\n"

local Pictures = {}
Pictures.__index = Pictures

function M.new(options)
	--: is(options, Options)
	local self = setmetatable({ options = options, all = {}, order = {}, by_name = {}, last = 0, bytes = 0, keys = nil, parts = {}, size = 0 }, Pictures)
	--: is(self.all, Map(Number, Picture)); is(self.order, List(Number)); is(self.by_name, Map(Number, Number))
	--: is(self.keys, Optional(Map(String, String))); is(self.parts, List(String))
	return self
end

function Pictures:get(number)
	--: is(number, Number)
	return self.all[number]
end

function Pictures:forget(number)
	--: is(number, Number)
	local one = self.all[number]
	if not one then return end
	self.bytes = self.bytes - #one.bytes
	self.all[number] = nil
	for i, own in ipairs(self.order) do
		if own == number then
			table.remove(self.order, i)
			break
		end
	end
	for name, own in pairs(self.by_name) do if own == number then self.by_name[name] = nil end end
end

function Pictures:let_go(is_used)
	--: is(is_used, Function({ Number }, { Boolean }))
	local at = 1
	while self.bytes > self.options.most_bytes do
		local number = self.order[at]
		-- The newest one stays, whatever its size: it was let in.
		if not number or at >= #self.order then return end
		if is_used(number) then at = at + 1 else self:forget(number) end
	end
end

local function u32(bytes, at)
	--: is(bytes, String)
	--: is(at, Number)
	return (byte(bytes, at) or 0) * 16777216 + (byte(bytes, at + 1) or 0) * 65536 + (byte(bytes, at + 2) or 0) * 256 + (byte(bytes, at + 3) or 0)
end

-- What the keys and the bytes are as a Picture, or nil and why not, in the words of the protocol.
local function made(self, keys, bytes)
	--: is(self, Pictures)
	--: is(keys, Map(String, String))
	--: is(bytes, String)
	if (keys.t or "d") ~= "d" then return nil, "EINVAL:only what is sent here is shown" end
	if keys.o == "z" then
		local unpacked = self.options.decompress(bytes)
		if not unpacked then return nil, "EINVAL:cannot be unpacked" end
		bytes = unpacked
	end
	if #bytes > self.options.most_bytes then return nil, "ENOSPC:too large" end
	local format = tonumber(keys.f or "32") or 0
	local width, height = tonumber(keys.s or "0") or 0, tonumber(keys.v or "0") or 0
	local kind = "png" --: is(kind, Kind)
	if format == 100 then
		if bytes:sub(1, 8) ~= SIGNATURE or bytes:sub(13, 16) ~= "IHDR" then return nil, "EBADPNG:not a PNG" end
		width, height = u32(bytes, 17), u32(bytes, 21)
	elseif format == 24 or format == 32 then
		kind = format == 24 and "rgb" or "rgba"
		if #bytes < width * height * format / 8 then return nil, "ENODATA:too few bytes" end
	else
		return nil, "EINVAL:unknown format"
	end
	if width < 1 or height < 1 or width > LARGEST or height > LARGEST then return nil, "EINVAL:bad size" end
	return { number = 0, kind = kind, width = width, height = height, bytes = bytes }, nil
end
--: is_function(made, { Pictures, Map(String, String), String }, { Optional(Picture), Optional(String) })

function Pictures:read(content)
	--: is(content, String)
	local head, payload = content:match("^([^;]*);?(.*)$")
	local keys = {} --: is(keys, Map(String, String))
	for key, value in (head or ""):gmatch("(%a)=([%w%-]+)") do keys[key] = value end
	local begun = self.keys
	if begun then
		-- Only `m` and `q` count in what goes on.
		self.size = self.size + #(payload or "")
		if self.size <= self.options.most_bytes * 2 then self.parts[#self.parts + 1] = payload or "" end
		if keys.m == "1" then return {} end
		payload = self.size <= self.options.most_bytes * 2 and table.concat(self.parts) or ""
		keys, self.keys, self.parts, self.size = begun, nil, {}, 0
	elseif keys.m == "1" then
		self.keys, self.parts, self.size = keys, { payload or "" }, #(payload or "")
		return {}
	end
	-- Only numbers go into an answer, so nobody can have it type anything.
	local function number(key)
		--: is(key, String)
		local n = tonumber((keys[key] or "0"):match("^%-?%d+$") or "0") or 0
		return n >= -2147483648 and n <= 4294967295 and n or 0
	end
	--: is_function(number, { String }, { Number })
	local id, named, action, quiet = number("i"), number("I"), keys.a or "t", number("q")
	-- Who gives no number wants no answer, and the one that the picture gets here is nobody's business.
	local asked = id
	local function answer(text)
		--: is(text, String)
		if asked == 0 and named == 0 or quiet == 2 or quiet == 1 and text == "OK" then return nil end
		local place = number("p")
		return "\27_G" .. (asked ~= 0 and ("i=%d"):format(asked) or "") .. (named ~= 0 and (asked ~= 0 and "," or "") .. ("I=%d"):format(named) or "") .. (place ~= 0 and (",p=%d"):format(place) or "")
			.. ";" .. text .. "\27\\"
	end
	--: is_function(answer, { String }, { Optional(String) })
	local function place_of(picture)
		--: is(picture, Picture)
		return { picture = picture, name = number("p"), columns = min(1000, math.max(0, number("c"))), rows = min(1000, math.max(0, number("r"))), x = math.max(0, number("x")), y = math.max(0, number("y")),
			width = math.max(0, number("w")), height = math.max(0, number("h")), shift_x = math.max(0, number("X")), shift_y = math.max(0, number("Y")), order = number("z"), moves = keys.C ~= "1" }
	end
	--: is_function(place_of, { Picture }, { Place })
	if keys.U == "1" or keys.P then return { answer = answer("ENOTSUP:places given by others") } end
	if action == "t" or action == "T" or action == "q" then
		local picture, why = made(self, keys, hash.from_base64(payload or ""))
		if not picture then return { answer = answer(why or "EINVAL") } end
		if action == "q" then return { answer = answer("OK") } end
		if id == 0 then
			-- One that the program can't ask for again by a number of its own.
			self.last = self.last + 1
			id = 4294967296 + self.last
			if named ~= 0 then self.by_name[named] = id end
		end
		self:forget(id)
		picture.number = id
		self.all[id] = picture
		self.order[#self.order + 1] = id
		self.bytes = self.bytes + #picture.bytes
		if named ~= 0 then self.by_name[named] = id end
		local text = answer("OK")
		if number("i") == 0 and named ~= 0 then text = nil end
		return { place = action == "T" and place_of(picture) or nil, answer = text }
	elseif action == "p" then
		local picture = self.all[id ~= 0 and id or self.by_name[named] or 0]
		if not picture then return { answer = answer("ENOENT:no such picture") } end
		return { place = place_of(picture), answer = answer("OK") }
	elseif action == "d" then
		local what = keys.d or "a"
		local forgets = what:upper() == what
		what = what:lower()
		if what == "a" then return { removal = { which = "all", number = 0, name = 0, forgets = forgets } } end
		if what == "i" or what == "n" then
			return { removal = { which = "picture", number = what == "i" and id or self.by_name[named] or 0, name = number("p"), forgets = forgets } }
		end
		if what == "c" then return { removal = { which = "here", number = 0, name = 0, forgets = forgets } } end
		return {}
	end
	return { answer = answer("ENOTSUP:unknown action") }
end
--: is_function(Pictures.read, { Pictures, String }, { Done })

-- How many cells a Place takes, of so many pixels each, and the part of the picture that is seen.
function M.cells(place, cell_width, cell_height)
	--: is(place, Place)
	--: is(cell_width, Number)
	--: is(cell_height, Number)
	local picture = place.picture
	local x, y = min(place.x, picture.width), min(place.y, picture.height)
	local width = place.width > 0 and min(place.width, picture.width - x) or picture.width - x
	local height = place.height > 0 and min(place.height, picture.height - y) or picture.height - y
	local columns, rows = place.columns, place.rows
	if columns == 0 and rows > 0 then columns = math.ceil(rows * cell_height * width / math.max(1, height) / cell_width) end
	if columns == 0 then columns = math.ceil((width + place.shift_x) / cell_width) end
	if rows == 0 and place.columns > 0 then rows = math.ceil(columns * cell_width * height / math.max(1, width) / cell_height) end
	if rows == 0 then rows = math.ceil((height + place.shift_y) / cell_height) end
	return math.max(1, floor(columns)), math.max(1, floor(rows)), { x = x, y = y, width = width, height = height }
end
--: is_function(M.cells, { Place, Number, Number }, { Number, Number, terminal.Part })

return M
