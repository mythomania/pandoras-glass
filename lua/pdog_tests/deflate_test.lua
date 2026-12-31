-- What lua/deflate.lua packs, unpacked by lua/inflate.lua, which is tested with data of zlib's own.
local handed = require("pdog_tests.handed")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local eq = support.eq
local deflate, inflate = require("deflate")(support.memory), require("inflate")(support.memory)

local T = {}

-- As math.random(most), always the same numbers for the same seed.
local function random_from(seed)
	--: is(seed, Number)
	--: returns(Function({ Number }, { Number }))
	return function(most)
		--: is(most, Number)
		seed = seed * 16807 % 2147483647
		return seed % most + 1
	end
end

local function holds(data, what)
	--: is(data, String); is(what, String)
	--: returns(Number)
	local packed = deflate.gzip(data)
	local back, why = inflate.decompress(packed, 2 ^ 24)
	if back ~= data then error(what .. ": " .. (why or "it's something else"), 0) end
	return #packed
end

function T.texts_are_packed_and_unpacked()
	eq(holds("", "nothing") < 40, true)
	holds("a", "a byte")
	holds("ab", "two bytes")
	eq(holds(("a"):rep(100000), "one byte many times") < 200, true)
	local text = assert(support.read(support.root .. "/lua/ui/element_tree.lua"))
	-- zlib's best takes a third as well.
	eq(holds(text, "a text") < 0.4 * #text, true, "it's small")
	local bytes = {}
	--: is(bytes, List(String))
	for i = 0, 255 do bytes[#bytes + 1] = string.char(i) end
	holds(table.concat(bytes), "each byte once")
end

function T.parts_make_a_whole()
	local text = assert(support.read(support.root .. "/lua/ui/element_tree.lua")):sub(1, 40000)
	for _, size in ipairs({ 1, 7, 9999, 20000, 40000 }) do
		local whole = size == 1 and text:sub(1, 300) or size == 7 and text:sub(1, 1000) or text
		local parts = { "\31\139\8\0\0\0\0\0\0\255" }
		--: is(parts, List(String))
		for at = 1, #whole, size do parts[#parts + 1] = deflate.deflate_chunk(whole:sub(at, at + size - 1), at + size > #whole) end
		-- The end is the same as when it's packed at once.
		parts[#parts + 1] = deflate.gzip(whole):sub(-8)
		eq(inflate.decompress(table.concat(parts), #whole) == whole, true, size .. " at once")
	end
end

function T.a_match_reaches_as_far_as_it_may()
	for _, gap in ipairs({ 1, 2, 3, 4, 5, 255, 256, 257, 258, 384, 385, 512, 513, 24576, 24577, 32765, 32766, 32767, 32768, 32769, 32770 }) do
		for _, length in ipairs({ 3, 10, 11, 257, 258, 259 }) do
			local some = ("0123456789abcdefghijklmnopqrstuvwxyz"):rep(8):sub(1, length)
			-- "-" isn't in it, so the next place with the same is exactly that far.
			holds(some .. ("-"):rep(math.max(0, gap - length)) .. some, ("%d bytes %d further"):format(length, gap))
		end
	end
end

-- Counts like those of Fibonacci need the longest codes there are.
function T.no_code_is_too_long()
	local parts, a, b = {}, 1, 1
	--: is(parts, List(String))
	for i = 1, 24 do
		for _ = 1, a do parts[#parts + 1] = string.char(i * 7) end
		a, b = b, a + b
	end
	local random = random_from(1)
	for i = #parts, 2, -1 do
		local k = random(i)
		parts[i], parts[k] = parts[k] or "", parts[i] or ""
	end
	holds(table.concat(parts), "counts of Fibonacci")
end

function T.anything_is_the_same_again()
	local seed = support.setting("SEED", 1)
	local random = random_from(seed)
	for round = 1, 150 do
		local parts, kinds, size = {}, random(256), 0
		--: is(parts, List(String))
		for _ = 1, random(400) do
			local part = ""
			if #parts > 0 and random(3) == 1 then
				part = parts[random(#parts)] or ""
			else
				for _ = 1, random(40) do part = part .. string.char(random(kinds) - 1) end
			end
			if random(50) == 1 then part = part:rep(random(300)) end
			size = size + #part
			if size > 200000 then break end
			parts[#parts + 1] = part
		end
		holds(table.concat(parts), ("seed %d, round %d"):format(seed, round))
	end
end

return T
