-- Hashes, for what a browser and a WebSocket need: SHA-1 (only for the handshake, RFC 6455, section 4.2.2) and SHA-256
-- (FIPS 180-4), of short texts. MD5 (RFC 1321) only for names that others make with it too, as it protects nothing.
--
--   hash.sha256_in_pieces() -> { add(text), finish() -> the same as sha256 of all that was added }. finish is the last
--
--   hash.sha1(s), hash.sha256(s), hash.md5(s) -> their bytes; hash.hex(s); hash.base64(s); hash.from_base64(s)
local bit = require("bit")

local M = {}

local band, bnot, bor, bxor, rol, ror, rshift, tobit = bit.band, bit.bnot, bit.bor, bit.bxor, bit.rol, bit.ror, bit.rshift, bit.tobit
local byte, char, floor = string.byte, string.char, math.floor

local function be(n) return char(band(rshift(n, 24), 255), band(rshift(n, 16), 255), band(rshift(n, 8), 255), band(n, 255)) end

-- What comes behind so many bytes, to the end of the last block.
local function ending(count)
	--: is(count, Number)
	--: returns(String)
	return "\128" .. ("\0"):rep((55 - count) % 64) .. be(floor(count * 8 / 2 ^ 32)) .. be(tobit(count * 8 % 2 ^ 32))
end
-- Each block of 64 bytes as its 16 words. All of them are whole.
local function blocks(s)
	--: is(s, String)
	--: returns(List(Map(Number, Number)))
	local all = {}
	--: is(all, List(Map(Number, Number)))
	for at = 1, #s, 64 do
		local words = {}
		--: is(words, Map(Number, Number))
		for i = 0, 15 do
			local p = at + 4 * i
			words[i] = tobit((byte(s, p) or 0) * 2 ^ 24 + (byte(s, p + 1) or 0) * 65536 + (byte(s, p + 2) or 0) * 256 + (byte(s, p + 3) or 0))
		end
		all[#all + 1] = words
	end
	return all
end

function M.sha1(s)
	--: is(s, String)
	--: returns(String)
	local h0, h1, h2, h3, h4 = 0x67452301, tobit(0xEFCDAB89), tobit(0x98BADCFE), 0x10325476, tobit(0xC3D2E1F0)
	for _, w in ipairs(blocks(s .. ending(#s))) do
		for i = 16, 79 do w[i] = rol(bxor(w[i - 3] or 0, w[i - 8] or 0, w[i - 14] or 0, w[i - 16] or 0), 1) end
		local a, b, c, d, e = h0, h1, h2, h3, h4
		for i = 0, 79 do
			local f, k = bxor(b, c, d), 0xCA62C1D6
			if i < 20 then f, k = bor(band(b, c), band(bnot(b), d)), 0x5A827999
			elseif i < 40 then k = 0x6ED9EBA1
			elseif i < 60 then f, k = bor(band(b, c), band(b, d), band(c, d)), 0x8F1BBCDC end
			a, b, c, d, e = tobit(rol(a, 5) + f + e + k + (w[i] or 0)), a, rol(b, 30), c, d
		end
		h0, h1, h2, h3, h4 = tobit(h0 + a), tobit(h1 + b), tobit(h2 + c), tobit(h3 + d), tobit(h4 + e)
	end
	return be(h0) .. be(h1) .. be(h2) .. be(h3) .. be(h4)
end

-- RFC 1321, section 3.4: how far each step of a round turns, and the sines of 1 to 64.
local TURNS, SINES = { { 7, 12, 17, 22 }, { 5, 9, 14, 20 }, { 4, 11, 16, 23 }, { 6, 10, 15, 21 } }, {}
--: is(TURNS, List(List(Number)))
--: is(SINES, List(Number))
for i = 1, 64 do SINES[i] = tobit(floor(math.abs(math.sin(i)) * 2 ^ 32)) end

function M.md5(s)
	--: is(s, String)
	--: returns(String)
	-- Its words begin with the lowest byte, unlike those of the SHAs, and so does the count of bits at the end.
	local count = #s
	local text = s .. "\128" .. ("\0"):rep((55 - count) % 64)
	local bits = count * 8
	for _ = 1, 8 do
		text = text .. char(bits % 256)
		bits = floor(bits / 256)
	end
	local h0, h1, h2, h3 = 0x67452301, tobit(0xEFCDAB89), tobit(0x98BADCFE), 0x10325476
	for _, w in ipairs(blocks(text)) do
		local a, b, c, d = h0, h1, h2, h3
		for i = 0, 63 do
			local round = floor(i / 16)
			local f, k = bxor(c, bor(b, bnot(d))), 7 * i % 16
			if round == 0 then f, k = bor(band(b, c), band(bnot(b), d)), i
			elseif round == 1 then f, k = bor(band(d, b), band(bnot(d), c)), (5 * i + 1) % 16
			elseif round == 2 then f, k = bxor(b, c, d), (3 * i + 5) % 16 end
			local turns = TURNS[round + 1]
			local sum = tobit(tobit(a + f) + (SINES[i + 1] or 0) + bit.bswap(w[k] or 0))
			a, d, c, b = d, c, b, tobit(b + rol(sum, turns and turns[i % 4 + 1] or 0))
		end
		h0, h1, h2, h3 = tobit(h0 + a), tobit(h1 + b), tobit(h2 + c), tobit(h3 + d)
	end
	local out = ""
	for _, h in ipairs({ h0, h1, h2, h3 }) do out = out .. be(bit.bswap(h)) end
	return out
end

-- The first 32 bits of the fractions of the square roots of the first 8 primes and of the cube roots of the first 64. A
-- double has 53 bits, of which at most 3 are before the point.
local START, ROUND = {}, {}
--: is(START, List(Number))
--: is(ROUND, List(Number))
local candidate = 2
while #ROUND < 64 do
	local is_prime = true
	for d = 2, floor(candidate ^ 0.5) do
		if candidate % d == 0 then is_prime = false end
	end
	if is_prime then
		if #START < 8 then START[#START + 1] = tobit(floor(candidate ^ 0.5 % 1 * 2 ^ 32)) end
		ROUND[#ROUND + 1] = tobit(floor(candidate ^ (1 / 3) % 1 * 2 ^ 32))
	end
	candidate = candidate + 1
end

-- The words of a block, for one block at a time.
local WORDS = {} --: is(WORDS, List(Number))
for i = 1, 64 do WORDS[i] = 0 end
-- h: what came of the blocks before, which is changed. Its values are in locals meanwhile, as this runs for each thing that is shown.
local function add_blocks(h, s)
	--: is(h, List(Number))
	--: is(s, String)
	--: returns()
	local w = WORDS
	local h1, h2, h3, h4, h5, h6, h7, h8 = h[1] or 0, h[2] or 0, h[3] or 0, h[4] or 0, h[5] or 0, h[6] or 0, h[7] or 0, h[8] or 0
	for from = 1, #s - 63, 64 do
		for i = 1, 16 do
			local at = from + 4 * i - 4
			local p, q, r, t = byte(s, at, at + 3)
			w[i] = tobit((p or 0) * 16777216 + (q or 0) * 65536 + (r or 0) * 256 + (t or 0))
		end
		for i = 17, 64 do
			local x, y = w[i - 15] or 0, w[i - 2] or 0
			w[i] = tobit((w[i - 16] or 0) + bxor(ror(x, 7), ror(x, 18), rshift(x, 3)) + (w[i - 7] or 0) + bxor(ror(y, 17), ror(y, 19), rshift(y, 10)))
		end
		local a, b, c, d, e, f, g, last = h1, h2, h3, h4, h5, h6, h7, h8
		for i = 1, 64 do
			local one = last + bxor(ror(e, 6), ror(e, 11), ror(e, 25)) + bxor(band(e, f), band(bnot(e), g)) + (ROUND[i] or 0) + (w[i] or 0)
			local two = bxor(ror(a, 2), ror(a, 13), ror(a, 22)) + bxor(band(a, b), band(a, c), band(b, c))
			a, b, c, d, e, f, g, last = tobit(one + two), a, b, c, tobit(d + one), e, f, g
		end
		h1, h2, h3, h4 = tobit(h1 + a), tobit(h2 + b), tobit(h3 + c), tobit(h4 + d)
		h5, h6, h7, h8 = tobit(h5 + e), tobit(h6 + f), tobit(h7 + g), tobit(h8 + last)
	end
	h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8] = h1, h2, h3, h4, h5, h6, h7, h8
end

function M.sha256_in_pieces()
	local h, rest, count = {}, "", 0
	--: is(h, List(Number))
	for i, n in ipairs(START) do h[i] = n end
	local function add(text)
		--: is(text, String)
		--: returns()
		count = count + #text
		text = rest .. text
		local whole = #text - #text % 64
		add_blocks(h, text:sub(1, whole))
		rest = text:sub(whole + 1)
	end
	return { add = add, finish = function()
		add_blocks(h, rest .. ending(count))
		local out = {}
		--: is(out, List(String))
		for i, n in ipairs(h) do out[i] = be(n) end
		return table.concat(out)
	end }
end
function M.sha256(s)
	--: is(s, String)
	local all = M.sha256_in_pieces()
	all.add(s)
	return all.finish()
end

function M.hex(s)
	--: is(s, String)
	--: returns(String)
	return (s:gsub(".", function(c)
		--: is(c, String)
		return ("%02x"):format(byte(c) or 0)
	end))
end

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- The two letters for each 12 bits, as pictures are large.
local TWO = {}
--: is(TWO, Map(Number, String))
for i = 0, 4095 do TWO[i] = LETTERS:sub(floor(i / 64) + 1, floor(i / 64) + 1) .. LETTERS:sub(i % 64 + 1, i % 64 + 1) end

function M.base64(s)
	--: is(s, String)
	--: returns(String)
	local out, whole = {}, #s - #s % 3
	--: is(out, List(String))
	for at = 1, whole, 3 do
		local a, b, c = byte(s, at, at + 2)
		local n = (a or 0) * 65536 + (b or 0) * 256 + (c or 0)
		out[#out + 1] = TWO[floor(n / 4096)] or ""
		out[#out + 1] = TWO[n % 4096] or ""
	end
	for at = whole + 1, #s, 3 do
		local a, b, c = byte(s, at) or 0, byte(s, at + 1), byte(s, at + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		for k = 3, 0, -1 do
			local i = floor(n / 64 ^ k) % 64 + 1
			out[#out + 1] = (k == 1 and not b or k == 0 and not c) and "=" or LETTERS:sub(i, i)
		end
	end
	return table.concat(out)
end

local NUMBERS = {}
--: is(NUMBERS, Map(Number, Number))
for i = 0, 255 do NUMBERS[i] = 0 end
for i = 1, #LETTERS do NUMBERS[byte(LETTERS, i) or 0] = i - 1 end

-- The bytes that a text in Base64 stands for. What isn't one of its letters is passed over, and the end is where "=" is.
function M.from_base64(s)
	--: is(s, String)
	--: returns(String)
	if s:find("[^%w+/=]") then s = s:gsub("[^%w+/=]", "") end
	s = s:sub(1, (s:find("=", 1, true) or #s + 1) - 1)
	local out, whole = {}, #s - #s % 16
	--: is(out, List(String))
	local function three(a, b, c, d)
		--: is(a, Optional(Number)); is(b, Optional(Number)); is(c, Optional(Number)); is(d, Optional(Number))
		--: returns(Number)
		return (NUMBERS[a or 0] or 0) * 262144 + (NUMBERS[b or 0] or 0) * 4096 + (NUMBERS[c or 0] or 0) * 64 + (NUMBERS[d or 0] or 0)
	end
	for at = 1, whole, 16 do
		local a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p = byte(s, at, at + 15)
		local w, x, y, z = three(a, b, c, d), three(e, f, g, h), three(i, j, k, l), three(m, n, o, p)
		out[#out + 1] = string.char(floor(w / 65536), floor(w / 256) % 256, w % 256, floor(x / 65536), floor(x / 256) % 256, x % 256, floor(y / 65536), floor(y / 256) % 256, y % 256,
			floor(z / 65536), floor(z / 256) % 256, z % 256)
	end
	for at = whole + 1, #s, 4 do
		local b, c, d = byte(s, at + 1), byte(s, at + 2), byte(s, at + 3)
		if not b then break end
		local n = (NUMBERS[byte(s, at) or 0] or 0) * 262144 + (NUMBERS[b] or 0) * 4096 + (NUMBERS[c or 0] or 0) * 64 + (NUMBERS[d or 0] or 0)
		out[#out + 1] = string.char(floor(n / 65536), floor(n / 256) % 256, n % 256):sub(1, d and 3 or c and 2 or 1)
	end
	return table.concat(out)
end

return M
