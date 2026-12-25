-- C's integers of 64 bits, for the constants in headers. A Number has only 53, and the values of a wrong constant look
-- like any other, so nothing here rounds.
--
-- An integer is two halves, `hi` and `lo`, each from 0 to 2^32 - 1, in two's complement. Results are such a pair.
local bit = require("bit")
local band, bor, bxor, lshift, rshift = bit.band, bit.bor, bit.bxor, bit.lshift, bit.rshift

local HALF, SIGN = 2 ^ 32, 2 ^ 31
-- The largest integer up to which a Number tells each from the next.
local EXACT = 2 ^ 53 - 1

local integers = {}

-- What `bit` gives has a sign.
local function half(number)
	return number % HALF
end

function integers.add(ahi, alo, bhi, blo)
	local lo = alo + blo
	return (ahi + bhi + (lo >= HALF and 1 or 0)) % HALF, lo % HALF
end

function integers.negate(hi, lo)
	if lo == 0 then
		return (HALF - hi) % HALF, 0
	end
	return HALF - 1 - hi, HALF - lo
end

function integers.complement(hi, lo)
	return HALF - 1 - hi, HALF - 1 - lo
end

function integers.multiply(ahi, alo, bhi, blo)
	-- Products of 16 bits by 32 fit a Number.
	local a0, a1 = alo % 65536, math.floor(alo / 65536)
	local low = a0 * blo
	local middle = a1 * blo + math.floor(low / 65536)
	local lo = (middle % 65536) * 65536 + low % 65536
	local carry = math.floor(middle / 65536)
	local function low_half(a, b)
		return ((a % 65536) * b + (math.floor(a / 65536) * b % 65536) * 65536) % HALF
	end
	return (carry + low_half(ahi, blo) + low_half(alo, bhi)) % HALF, lo
end

function integers.is_less(ahi, alo, bhi, blo, unsigned)
	if ahi ~= bhi then
		if unsigned or (ahi >= SIGN) == (bhi >= SIGN) then
			return ahi < bhi
		end
		return ahi >= SIGN
	end
	return alo < blo
end

-- count: from 0 to 63
function integers.shift_left(hi, lo, count)
	if count == 0 then
		return hi, lo
	elseif count >= 32 then
		return half(lshift(lo, count - 32)), 0
	end
	return half(bor(lshift(hi, count), rshift(lo, 32 - count))), half(lshift(lo, count))
end

function integers.shift_right(hi, lo, count, unsigned)
	local fill = (unsigned or hi < SIGN) and 0 or HALF - 1
	if count == 0 then
		return hi, lo
	elseif count == 32 then
		return fill, hi
	elseif count > 32 then
		return fill, half(bor(rshift(hi, count - 32), lshift(fill, 64 - count)))
	end
	return half(bor(rshift(hi, count), lshift(fill, 32 - count))), half(bor(rshift(lo, count), lshift(hi, 32 - count)))
end

function integers.both(ahi, alo, bhi, blo)
	return half(band(ahi, bhi)), half(band(alo, blo))
end

function integers.either(ahi, alo, bhi, blo)
	return half(bor(ahi, bhi)), half(bor(alo, blo))
end

function integers.differ(ahi, alo, bhi, blo)
	return half(bxor(ahi, bhi)), half(bxor(alo, blo))
end

-- The quotient and the rest of two unsigned integers, of which the second isn't 0.
function integers.divide_unsigned(ahi, alo, bhi, blo)
	local qhi, qlo, rhi, rlo = 0, 0, 0, 0
	for index = 63, 0, -1 do
		local _, digit = integers.shift_right(ahi, alo, index, true)
		local is_wide = rhi >= SIGN
		rhi, rlo = integers.shift_left(rhi, rlo, 1)
		rlo = rlo + digit % 2
		qhi, qlo = integers.shift_left(qhi, qlo, 1)
		if is_wide or not integers.is_less(rhi, rlo, bhi, blo, true) then
			local nhi, nlo = integers.negate(bhi, blo)
			rhi, rlo = integers.add(rhi, rlo, nhi, nlo)
			qlo = qlo + 1
		end
	end
	return qhi, qlo, rhi, rlo
end

-- The same for two with a sign: towards zero, as in C.
function integers.divide_signed(ahi, alo, bhi, blo)
	local a_negative, b_negative = ahi >= SIGN, bhi >= SIGN
	if a_negative then
		ahi, alo = integers.negate(ahi, alo)
	end
	if b_negative then
		bhi, blo = integers.negate(bhi, blo)
	end
	local qhi, qlo, rhi, rlo = integers.divide_unsigned(ahi, alo, bhi, blo)
	if a_negative ~= b_negative then
		qhi, qlo = integers.negate(qhi, qlo)
	end
	if a_negative then
		rhi, rlo = integers.negate(rhi, rlo)
	end
	return qhi, qlo, rhi, rlo
end

-- An integer as a Number, or nil if a Number can't tell it from its neighbors. The smallest one is itself all the same: raw.exact
-- gives it for no other.
function integers.to_number(hi, lo, unsigned)
	local negative = not unsigned and hi >= SIGN
	if negative then
		hi, lo = integers.negate(hi, lo)
	end
	local number = hi * HALF + lo
	if number > EXACT and not (negative and hi == SIGN and lo == 0) then
		return nil
	end
	return negative and -number or number
end

-- number: a whole one, from -2^53 to 2^53
function integers.from_number(number)
	local positive = math.abs(number)
	local hi, lo = math.floor(positive / HALF), positive % HALF
	if number < 0 then
		return integers.negate(hi, lo)
	end
	return hi, lo
end

return integers
