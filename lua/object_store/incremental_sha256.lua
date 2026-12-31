-- SHA-256 (FIPS 180-4) of what comes in pieces, for files of any size. web.hash has it for short texts.
--
--   digest(memory) -> { add, finish }; memory: bind.memory
--     add(bytes, count): the next bytes; count: a multiple of 64, but for the last ones
--     finish() -> the 32 bytes, as a String
local bit = require("bit")
local memories = require("bind.memory")

local band, bor, bxor, ror, rshift, bswap, tobit = bit.band, bit.bor, bit.bxor, bit.ror, bit.rshift, bit.bswap, bit.tobit

-- The first 32 bits of the fractions of the square roots of the first 8 primes and of the cube roots of the first 64.
local INITIAL_HASH, ROUND_CONSTANTS = {}, {}
--: is(INITIAL_HASH, List(Number))
--: is(ROUND_CONSTANTS, List(Number))
local candidate = 2
while #ROUND_CONSTANTS < 64 do
	local is_prime = true
	for d = 2, math.floor(candidate ^ 0.5) do if candidate % d == 0 then is_prime = false end end
	if is_prime then
		if #INITIAL_HASH < 8 then INITIAL_HASH[#INITIAL_HASH + 1] = tobit(math.floor(candidate ^ 0.5 % 1 * 2 ^ 32)) end
		ROUND_CONSTANTS[#ROUND_CONSTANTS + 1] = tobit(math.floor(candidate ^ (1 / 3) % 1 * 2 ^ 32))
	end
	candidate = candidate + 1
end

return function(memory)
	--: is(memory, memories.Memory)
	local round, w, h = memory.Int32s(64), memory.Int32s(64), memory.Int32s(8)
	for i, n in ipairs(ROUND_CONSTANTS) do round:set(i - 1, n) end
	for i, n in ipairs(INITIAL_HASH) do h:set(i - 1, n) end
	local total, last = 0, memory.Bytes(128)

	local function process_blocks(bytes, count)
		--: is(bytes, memories.Bytes)
		--: is(count, Number)
		--: returns()
		local into = w:bytes()
		for at = 0, count - 64, 64 do
			into:copy(0, bytes, at, 64)
			for i = 0, 15 do w:set(i, bswap(w:get(i))) end
			for i = 16, 63 do
				local x, y = w:get(i - 15), w:get(i - 2)
				w:set(i, tobit(w:get(i - 16) + w:get(i - 7) + bxor(ror(x, 7), ror(x, 18), rshift(x, 3)) + bxor(ror(y, 17), ror(y, 19), rshift(y, 10))))
			end
			local a, b, c, d = h:get(0), h:get(1), h:get(2), h:get(3)
			local e, f, g, k = h:get(4), h:get(5), h:get(6), h:get(7)
			for i = 0, 63 do
				local one = tobit(k + bxor(ror(e, 6), ror(e, 11), ror(e, 25)) + bxor(g, band(e, bxor(f, g))) + round:get(i) + w:get(i))
				local two = tobit(bxor(ror(a, 2), ror(a, 13), ror(a, 22)) + bor(band(a, b), band(c, bor(a, b))))
				k, g, f, e, d, c, b, a = g, f, e, tobit(d + one), c, b, a, tobit(one + two)
			end
			h:set(0, tobit(h:get(0) + a)) h:set(1, tobit(h:get(1) + b))
			h:set(2, tobit(h:get(2) + c)) h:set(3, tobit(h:get(3) + d))
			h:set(4, tobit(h:get(4) + e)) h:set(5, tobit(h:get(5) + f))
			h:set(6, tobit(h:get(6) + g)) h:set(7, tobit(h:get(7) + k))
		end
	end

	return {
		add = function(bytes, count)
			--: is(bytes, memories.Bytes)
			--: is(count, Number)
			local whole = count - count % 64
			process_blocks(bytes, whole)
			total = total + count
			if whole < count then last:copy(0, bytes, whole, count - whole) end
		end,
		finish = function()
			local rest = total % 64
			local size = rest < 56 and 64 or 128
			last:set(rest, 128)
			last:fill(rest + 1, size - rest - 1, 0)
			local bits = total * 8
			for i = 1, 8 do
				last:set(size - i, bits % 256)
				bits = math.floor(bits / 256)
			end
			process_blocks(last, size)
			for i = 0, 7 do h:set(i, bswap(h:get(i))) end
			return h:bytes():text(0, 32)
		end,
	}
end
