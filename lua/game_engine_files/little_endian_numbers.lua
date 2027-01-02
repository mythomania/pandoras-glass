-- Decodes numbers in binary files that have their least significant byte first.
local M = {}

local byte, floor = string.byte, math.floor

-- byte_index: Of the first byte of the number, from 1. Bytes after the end of the text count as 0.
function M.decode_little_endian_uint32(bytes, byte_index)
	--: is(bytes, String); is(byte_index, Number)
	--: returns(Number)
	local b0, b1, b2, b3 = byte(bytes, byte_index, byte_index + 3)
	return (b0 or 0) + (b1 or 0) * 256 + (b2 or 0) * 65536 + (b3 or 0) * 16777216
end
local decode_uint32 = M.decode_little_endian_uint32

-- Can be infinite or not a number.
function M.decode_little_endian_float32(bytes, byte_index)
	--: is(bytes, String); is(byte_index, Number)
	--: returns(Number)
	local word = decode_uint32(bytes, byte_index)
	local sign, exponent, mantissa = word >= 2 ^ 31 and -1 or 1, floor(word / 2 ^ 23) % 256, word % 2 ^ 23
	if exponent == 255 then return mantissa == 0 and sign * math.huge or 0 / 0 end
	if exponent == 0 then return sign * math.ldexp(mantissa, -149) end
	return sign * math.ldexp(mantissa + 2 ^ 23, exponent - 150)
end
function M.decode_little_endian_float64(bytes, byte_index)
	--: is(bytes, String); is(byte_index, Number)
	--: returns(Number)
	local low_word, high_word = decode_uint32(bytes, byte_index), decode_uint32(bytes, byte_index + 4)
	local sign, exponent, mantissa = high_word >= 2 ^ 31 and -1 or 1, floor(high_word / 2 ^ 20) % 2048, high_word % 2 ^ 20 * 2 ^ 32 + low_word
	if exponent == 2047 then return mantissa == 0 and sign * math.huge or 0 / 0 end
	if exponent == 0 then return sign * math.ldexp(mantissa, -1074) end
	return sign * math.ldexp(mantissa + 2 ^ 52, exponent - 1075)
end

-- Returns the decimal digits of a 64-bit integer, with "-" in front of a negative one, as a Number can't hold all of them exactly.
function M.decode_little_endian_int64_digits(bytes, byte_index, is_signed)
	--: is(bytes, String); is(byte_index, Number); is(is_signed, Boolean)
	--: returns(String)
	local low_word, high_word, sign = decode_uint32(bytes, byte_index), decode_uint32(bytes, byte_index + 4), ""
	if is_signed and high_word >= 2 ^ 31 then
		sign, low_word, high_word = "-", 2 ^ 32 - low_word, 2 ^ 32 - 1 - high_word
		if low_word == 2 ^ 32 then low_word, high_word = 0, high_word + 1 end
	end
	-- Long division by 10^6, with which the product in remaining_value is below 2^53 and so exact.
	local high_quotient = floor(high_word / 10 ^ 6)
	local remaining_value = (high_word - high_quotient * 10 ^ 6) * 2 ^ 32 + low_word
	local low_quotient = floor(remaining_value / 10 ^ 6)
	local quotient, last_digits = high_quotient * 2 ^ 32 + low_quotient, remaining_value - low_quotient * 10 ^ 6
	return sign .. (quotient > 0 and ("%.0f%06.0f"):format(quotient, last_digits) or ("%.0f"):format(last_digits))
end

return M
