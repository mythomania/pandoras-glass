-- Computes the SHA-256 (FIPS 180-4) of data that arrives in chunks, in native memory, for files of any size. web.hash does it for strings.
local bit = require("bit")
local memories = require("bind.memory")

local band, bor, bxor, ror, rshift, bswap, tobit = bit.band, bit.bor, bit.bxor, bit.ror, bit.rshift, bit.bswap, bit.tobit

-- INITIAL_HASH: the first 32 bits of the fractional parts of the square roots of the first 8 primes.
-- ROUND_CONSTANTS: the same of the cube roots of the first 64 primes.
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

-- add_memory_bytes(bytes, count): Adds the first `count` bytes. count has to be a multiple of 64, except in the last call.
-- finish_hash(): Returns the 32 bytes of the hash. The digest can't be used afterwards.
--: MemorySha256Digest = { add_memory_bytes = Function({ memories.Bytes, Number }, {}), finish_hash = Function({}, { String }) }

return function(memory)
	--: is(memory, memories.Memory)
	--: returns(MemorySha256Digest)
	local round_constants, message_schedule, hash_state = memory.Int32s(64), memory.Int32s(64), memory.Int32s(8)
	for i, n in ipairs(ROUND_CONSTANTS) do round_constants:set(i - 1, n) end
	for i, n in ipairs(INITIAL_HASH) do hash_state:set(i - 1, n) end
	local total_byte_count, last_blocks = 0, memory.Bytes(128)

	local function process_blocks(bytes, count)
		--: is(bytes, memories.Bytes)
		--: is(count, Number)
		--: returns()
		local schedule_bytes = message_schedule:bytes()
		for block_start = 0, count - 64, 64 do
			schedule_bytes:copy(0, bytes, block_start, 64)
			for i = 0, 15 do message_schedule:set(i, bswap(message_schedule:get(i))) end
			for i = 16, 63 do
				local x, y = message_schedule:get(i - 15), message_schedule:get(i - 2)
				message_schedule:set(i, tobit(message_schedule:get(i - 16) + message_schedule:get(i - 7) + bxor(ror(x, 7), ror(x, 18), rshift(x, 3)) + bxor(ror(y, 17), ror(y, 19), rshift(y, 10))))
			end
			local a, b, c, d = hash_state:get(0), hash_state:get(1), hash_state:get(2), hash_state:get(3)
			local e, f, g, k = hash_state:get(4), hash_state:get(5), hash_state:get(6), hash_state:get(7)
			for i = 0, 63 do
				local temporary_1 = tobit(k + bxor(ror(e, 6), ror(e, 11), ror(e, 25)) + bxor(g, band(e, bxor(f, g))) + round_constants:get(i) + message_schedule:get(i))
				local temporary_2 = tobit(bxor(ror(a, 2), ror(a, 13), ror(a, 22)) + bor(band(a, b), band(c, bor(a, b))))
				k, g, f, e, d, c, b, a = g, f, e, tobit(d + temporary_1), c, b, a, tobit(temporary_1 + temporary_2)
			end
			hash_state:set(0, tobit(hash_state:get(0) + a)) hash_state:set(1, tobit(hash_state:get(1) + b))
			hash_state:set(2, tobit(hash_state:get(2) + c)) hash_state:set(3, tobit(hash_state:get(3) + d))
			hash_state:set(4, tobit(hash_state:get(4) + e)) hash_state:set(5, tobit(hash_state:get(5) + f))
			hash_state:set(6, tobit(hash_state:get(6) + g)) hash_state:set(7, tobit(hash_state:get(7) + k))
		end
	end

	return {
		add_memory_bytes = function(bytes, count)
			--: is(bytes, memories.Bytes)
			--: is(count, Number)
			local whole_block_bytes = count - count % 64
			process_blocks(bytes, whole_block_bytes)
			total_byte_count = total_byte_count + count
			if whole_block_bytes < count then last_blocks:copy(0, bytes, whole_block_bytes, count - whole_block_bytes) end
		end,
		finish_hash = function()
			local remaining_byte_count = total_byte_count % 64
			local padded_byte_count = remaining_byte_count < 56 and 64 or 128
			last_blocks:set(remaining_byte_count, 128)
			last_blocks:fill(remaining_byte_count + 1, padded_byte_count - remaining_byte_count - 1, 0)
			local bit_count = total_byte_count * 8
			for i = 1, 8 do
				last_blocks:set(padded_byte_count - i, bit_count % 256)
				bit_count = math.floor(bit_count / 256)
			end
			process_blocks(last_blocks, padded_byte_count)
			for i = 0, 7 do hash_state:set(i, bswap(hash_state:get(i))) end
			return hash_state:bytes():text(0, 32)
		end,
	}
end
