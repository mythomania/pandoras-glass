-- Texts in other encodings than UTF-8: which one it is, read into UTF-8, and written again as the same bytes. As https://encoding.spec.whatwg.org/ has them, but for what doesn't fit: there it's replaced, here it's kept.
--
--   encodings.all: List({ id, label }): those there are, with what people call them, in the order in which to list them. encodings.label(id)
--   encodings.found(begins) -> id, mark: what the first bytes say by a byte order mark, or nil, ""
--   encodings.guessed(bytes, language) -> id (unicode.encoding_guess). bytes: at most some KB of it count. language: the person's, as in "ja", "zh-TW" or "zh_TW.UTF-8", which decides where the bytes don't; nil: unknown
--   encodings.decoder(id) -> { push, own }: push(bytes, is_last) -> text. own: what the encoder has to know of it once all is read
--   encodings.encoder(own) -> { push }: push(text, is_last) -> bytes; or nil and the character that can't be written. text begins and ends between characters
--   encodings.new(id) -> an Own for a text that wasn't read from anywhere
--   encodings.decoded(bytes, id) -> text, own; encodings.encoded(text, own) -> bytes, or nil and the character: all at once
--
-- Bytes that mean nothing in an encoding are U+F780 to U+F7FF in the text, one each, as in the standard's x-user-defined, and are the same bytes again when it's written. In UTF-16, halves of pairs that are alone
-- are U+10D800 to U+10DFFF, and a last byte without another U+10E000 to U+10E0FF. If the text itself has these characters, what they consist of is read so, too.
-- What is typed next to such a byte can mean something together with it, so whoever writes compares what decoded(encoded(text)) gives.
local charsets = require("pages.charsets")
local guessing = require("unicode.encoding_guess")
local utf8 = require("unicode.utf8")

local M = {}

local byte, char, floor = string.byte, string.char, math.floor

--: Encoding = { id = String, label = String }
-- codes: for characters that have several codes, the one this text uses. broken: how many bytes didn't fit.
--: Own = { id = String, codes = Map(String, String), broken = Number }
--: Decoder = { push = Function({ String, Boolean }, { String }), own = Own }
--: Encoder = { push = Function({ String, Boolean }, { Optional(String), Optional(String) }) }
-- of: the character of a code; back: the code of a character; several: characters that have more than one code, or one that only this program reads
--: Pairs = { of = Map(String, String), back = Map(String, String), several = Set(String) }

M.all = {
	{ id = "utf-8", label = "Unicode (UTF-8)" }, { id = "utf-16le", label = "Unicode (UTF-16 LE)" }, { id = "utf-16be", label = "Unicode (UTF-16 BE)" },
	{ id = "windows-1252", label = "Western (Windows-1252)" }, { id = "iso-8859-15", label = "Western (ISO-8859-15)" }, { id = "macintosh", label = "Western (Mac Roman)" },
	{ id = "windows-1250", label = "Central European (Windows-1250)" }, { id = "iso-8859-2", label = "Central European (ISO-8859-2)" }, { id = "iso-8859-16", label = "Romanian (ISO-8859-16)" },
	{ id = "windows-1251", label = "Cyrillic (Windows-1251)" }, { id = "koi8-r", label = "Cyrillic (KOI8-R)" }, { id = "koi8-u", label = "Cyrillic (KOI8-U)" }, { id = "ibm866", label = "Cyrillic (DOS 866)" },
	{ id = "iso-8859-5", label = "Cyrillic (ISO-8859-5)" }, { id = "x-mac-cyrillic", label = "Cyrillic (Mac)" },
	{ id = "windows-1253", label = "Greek (Windows-1253)" }, { id = "iso-8859-7", label = "Greek (ISO-8859-7)" }, { id = "windows-1254", label = "Turkish (Windows-1254)" },
	{ id = "windows-1255", label = "Hebrew (Windows-1255)" }, { id = "iso-8859-8", label = "Hebrew (ISO-8859-8)" }, { id = "windows-1256", label = "Arabic (Windows-1256)" }, { id = "iso-8859-6", label = "Arabic (ISO-8859-6)" },
	{ id = "windows-1257", label = "Baltic (Windows-1257)" }, { id = "iso-8859-13", label = "Baltic (ISO-8859-13)" }, { id = "iso-8859-4", label = "Baltic (ISO-8859-4)" }, { id = "iso-8859-10", label = "Nordic (ISO-8859-10)" },
	{ id = "iso-8859-14", label = "Celtic (ISO-8859-14)" }, { id = "iso-8859-3", label = "Maltese (ISO-8859-3)" }, { id = "windows-1258", label = "Vietnamese (Windows-1258)" }, { id = "windows-874", label = "Thai (Windows-874)" },
	{ id = "shift_jis", label = "Japanese (Shift-JIS)" }, { id = "euc-jp", label = "Japanese (EUC-JP)" }, { id = "gb18030", label = "Simplified Chinese (GB18030)" },
	{ id = "big5", label = "Traditional Chinese (Big5)" }, { id = "euc-kr", label = "Korean (EUC-KR)" },
} --: is(M.all, List(Encoding))

local LABELS = {} --: is(LABELS, Map(String, String))
for _, one in ipairs(M.all) do LABELS[one.id] = one.label end
function M.label(id)
	--: is(id, String)
	return LABELS[id] or id
end
--: is_function(M.label, { String }, { String })

local MARKS = { ["utf-8"] = "\239\187\191", ["utf-16le"] = "\255\254", ["utf-16be"] = "\254\255" } --: is(MARKS, Map(String, String))
function M.found(begins)
	--: is(begins, String)
	for id, mark in pairs(MARKS) do if begins:sub(1, #mark) == mark then return id, mark end end
	return nil, ""
end
--: is_function(M.found, { String }, { Optional(String), String })

local function new_own(id)
	--: is(id, String)
	local own = { id = id, codes = {}, broken = 0 } --: is(own, Own)
	return own
end
--: is_function(new_own, { String }, { Own })
M.new = new_own

local RAW_AT, HALF, ODD = 0xF700, 0x100000, 0x10E000
local raw = {} --: is(raw, Map(String, String))
local raw_back = {} --: is(raw_back, Map(String, String))
for b = 128, 255 do
	local letter = utf8.char(RAW_AT + b)
	raw[char(b)], raw_back[letter] = letter, char(b)
end

local function code_point(letter)
	--: is(letter, String)
	local a, b, c, d = byte(letter, 1, 4)
	if not a then return 0 end
	if not b then return a end
	if not c then return (a - 0xC0) * 64 + b - 128 end
	if not d then return ((a - 0xE0) * 64 + b - 128) * 64 + c - 128 end
	return (((a - 0xF0) * 64 + b - 128) * 64 + c - 128) * 64 + d - 128
end
--: is_function(code_point, { String }, { Number })

-- For encodings where a character can be cut off at the end of what was pushed.
local function decoder_of(own, whole)
	--: is(own, Own); is(whole, Function({ String }, { String }))
	-- Only a byte below 0x30 is always a character of its own.
	local waits = ""
	return { own = own, push = function(bytes, is_last)
		--: is(bytes, String); is(is_last, Boolean)
		local all = waits .. bytes
		waits = ""
		if not is_last then
			-- Not with a pattern, which would look at each byte of a long word as often as there are bytes before it.
			local at = #all
			while at > 0 and (byte(all, at) or 0) >= 0x30 do at = at - 1 end
			all, waits = all:sub(1, at), all:sub(at + 1)
		end
		return whole(all)
	end }
end
--: is_function(decoder_of, { Own, Function({ String }, { String }) }, { Decoder })

-- UTF-8 with bytes that aren't ----------------------------------------------------------------------------------

local function utf8_whole(own)
	--: is(own, Own)
	return function(bytes)
		--: is(bytes, String)
		local out, from, at = {}, 1, bytes:find("[\128-\255]")
		--: is(out, List(String))
		while at do
			local b = byte(bytes, at) or 0
			local more, low, high = 0, 0x80, 0xBF
			if b >= 0xC2 and b <= 0xDF then more = 1
			elseif b >= 0xE0 and b <= 0xEF then more, low, high = 2, b == 0xE0 and 0xA0 or 0x80, b == 0xED and 0x9F or 0xBF
			elseif b >= 0xF0 and b <= 0xF4 then more, low, high = 3, b == 0xF0 and 0x90 or 0x80, b == 0xF4 and 0x8F or 0xBF end
			local good = more > 0
			for k = 1, more do
				local c = byte(bytes, at + k)
				if not c or c < low or c > high then
					good = false
					break
				end
				low, high = 0x80, 0xBF
			end
			local is_raw = good and more == 2 and bytes:find("^\239[\158\159][\128-\191]", at) ~= nil
			if good and not is_raw then at = at + more + 1
			else
				local count = is_raw and 3 or 1
				out[#out + 1] = bytes:sub(from, at - 1)
				for k = at, at + count - 1 do out[#out + 1] = raw[bytes:sub(k, k)] or "" end
				own.broken = own.broken + count
				at = at + count
				from = at
			end
			at = bytes:find("[\128-\255]", at)
		end
		if from == 1 then return bytes end
		out[#out + 1] = bytes:sub(from)
		return table.concat(out)
	end
end
--: is_function(utf8_whole, { Own }, { Function({ String }, { String }) })

-- UTF-16 ----------------------------------------------------------------------------------------------------------

local units = {} --: is(units, Map(String, Map(String, String)))
local unit_codes = {} --: is(unit_codes, Map(String, Map(String, String)))
local function utf16_unit(id, pair)
	--: is(id, String); is(pair, String)
	local a, b = byte(pair, 1, 2)
	if not a or not b then return pair end
	local unit = id == "utf-16be" and a * 256 + b or b * 256 + a
	-- Halves are written as if they were characters, for the pairs to be found.
	if unit < 0x800 then return utf8.char(unit) end
	return char(0xE0 + floor(unit / 4096), 0x80 + floor(unit / 64) % 64, 0x80 + unit % 64)
end
--: is_function(utf16_unit, { String, String }, { String })
local function utf16_letter(id, code)
	--: is(id, String); is(code, Number)
	local function unit(n)
		--: is(n, Number)
		if id == "utf-16be" then return char(floor(n / 256), n % 256) end
		return char(n % 256, floor(n / 256))
	end
	--: is_function(unit, { Number }, { String })
	if code >= HALF + 0xD800 and code <= HALF + 0xDFFF then return unit(code - HALF) end
	if code < 0x10000 then return unit(code) end
	code = code - 0x10000
	return unit(0xD800 + floor(code / 1024)) .. unit(0xDC00 + code % 1024)
end
--: is_function(utf16_letter, { String, Number }, { String })

local function utf16_decoder(own)
	--: is(own, Own)
	local id, waits = own.id, ""
	local known = units[id]
	if not known then
		known = {}
		units[id] = known
	end
	local of = known
	return { own = own, push = function(bytes, is_last)
		--: is(bytes, String); is(is_last, Boolean)
		local all, odd = waits .. bytes, ""
		waits = ""
		if #all % 2 == 1 then all, odd = all:sub(1, -2), all:sub(-1) end
		if is_last and odd ~= "" then
			own.broken = own.broken + 1
			odd = utf8.char(ODD + (byte(odd) or 0))
		elseif not is_last then
			local high = byte(all, id == "utf-16be" and #all - 1 or #all) or 0
			if high >= 0xD8 and high <= 0xDB then all, odd = all:sub(1, -3), all:sub(-2) .. odd end
			waits, odd = odd, ""
		end
		local text = all:gsub("..", function(pair)
			--: is(pair, String)
			local letter = of[pair]
			if not letter then
				letter = utf16_unit(id, pair)
				of[pair] = letter
			end
			return letter
		end)
		if text:find("\237[\160-\191]") then
			text = text:gsub("(\237[\160-\175][\128-\191])(\237[\176-\191][\128-\191])", function(high, low)
				--: is(high, String); is(low, String)
				local a, b = code_point(high), code_point(low)
				local point = 0x10000 + (a - 0xD800) * 1024 + b - 0xDC00
				if point < HALF + 0xD800 or point > ODD + 255 then return utf8.char(point) end
				-- These characters stand for something else here.
				own.broken = own.broken + 2
				return utf8.char(HALF + a) .. utf8.char(HALF + b)
			end):gsub("\237[\160-\191][\128-\191]", function(half)
				--: is(half, String)
				own.broken = own.broken + 1
				return utf8.char(HALF + code_point(half))
			end)
		end
		return text .. odd
	end }
end
--: is_function(utf16_decoder, { Own }, { Decoder })

local function utf16_encoder(own)
	--: is(own, Own)
	local id = own.id
	local known = unit_codes[id]
	if not known then
		known = {}
		unit_codes[id] = known
	end
	local of = known
	return { push = function(text, is_last)
		--: is(text, String); is(is_last, Boolean)
		local wrong, last = nil, "" --: is(wrong, Optional(String))
		local odd = is_last and text:match("\244\142[\128-\131][\128-\191]$")
		if odd then text, last = text:sub(1, -5), char(code_point(odd) - ODD) end
		local bytes = text:gsub("[%z\1-\127\192-\255][\128-\191]*", function(letter)
			--: is(letter, String)
			local code = of[letter]
			if code then return code end
			local point = code_point(letter)
			if point >= ODD and point < ODD + 256 then
				wrong = wrong or letter
				return ""
			end
			code = utf16_letter(id, point)
			of[letter] = code
			return code
		end)
		if wrong then return nil, wrong end
		return bytes .. last, nil
	end }
end
--: is_function(utf16_encoder, { Own }, { Encoder })

-- A byte a letter -------------------------------------------------------------------------------------------------

local singles = {} --: is(singles, Map(String, Pairs))
local function single_of(id)
	--: is(id, String)
	local known = singles[id]
	if known then return known end
	local new, b = { of = {}, back = {}, several = {} }, 128 --: is(new, Pairs)
	for letter in (charsets.bytes[id] or ""):gmatch("[%z\1-\127\192-\255][\128-\191]*") do
		local code = char(b)
		if letter == "\239\191\189" then new.of[code] = raw[code] else new.of[code], new.back[letter] = letter, code end
		b = b + 1
	end
	singles[id] = new
	return new
end
--: is_function(single_of, { String }, { Pairs })

-- Two bytes a letter ----------------------------------------------------------------------------------------------

-- The bytes of a pointer; "" if it has none in this encoding.
local function shift_jis_code(at)
	--: is(at, Number)
	local lead, trail = floor(at / 188), at % 188
	return char(lead + (lead < 0x1F and 0x81 or 0xC1), trail + (trail < 0x3F and 0x40 or 0x41))
end
--: is_function(shift_jis_code, { Number }, { String })
local function euc_jp_code(at)
	--: is(at, Number)
	return at < 94 * 94 and char(floor(at / 94) + 0xA1, at % 94 + 0xA1) or ""
end
--: is_function(euc_jp_code, { Number }, { String })
local function gb18030_code(at)
	--: is(at, Number)
	local trail = at % 190
	return char(floor(at / 190) + 0x81, trail + (trail < 0x3F and 0x40 or 0x41))
end
--: is_function(gb18030_code, { Number }, { String })
local function big5_code(at)
	--: is(at, Number)
	local trail = at % 157
	return char(floor(at / 157) + 0x81, trail + (trail < 0x3F and 0x40 or 0x62))
end
--: is_function(big5_code, { Number }, { String })
local function euc_kr_code(at)
	--: is(at, Number)
	return char(floor(at / 190) + 0x81, at % 190 + 0x41)
end
--: is_function(euc_kr_code, { Number }, { String })

-- Of several pointers of a character the first is written, but for these: https://encoding.spec.whatwg.org/#index-big5-pointer
local BIG5_LAST = { [0x2550] = true, [0x255E] = true, [0x2561] = true, [0x256A] = true, [0x5341] = true, [0x5345] = true } --: is(BIG5_LAST, Set(Number))
-- Those before it, from Hong Kong, are only read, as other programs that read Big5 don't know them.
local BIG5_FROM = (0xA1 - 0x81) * 157
-- NEC's copies of IBM's characters: https://encoding.spec.whatwg.org/#index-shift_jis-pointer. Characters of one's own: https://encoding.spec.whatwg.org/#shift_jis-decoder
local NEC_FROM, NEC_TO, OWN_FROM, OWN_TO = 8272, 8835, 8836, 10715

local function digits(text)
	--: is(text, String)
	local at = 1
	local function digit()
		local b = byte(text, at)
		if not b then return nil end
		at = at + 1
		return b > 92 and b - 36 or b - 35
	end
	--: is_function(digit, {}, { Optional(Number) })
	local function number()
		local first = digit()
		if not first or first < 30 then return first end
		if first < 40 then return 30 + (first - 30) * 90 + (digit() or 0) end
		local second = digit() or 0
		return 930 + ((first - 40) * 90 + second) * 90 + (digit() or 0)
	end
	--: is_function(number, {}, { Optional(Number) })
	-- Whether it's followed by a number of pointers without a character.
	return number, function()
		if byte(text, at) ~= 33 then return false end
		at = at + 1
		return true
	end
end
--: is_function(digits, { String }, { Function({}, { Optional(Number) }), Function({}, { Boolean }) })

local doubles = {} --: is(doubles, Map(String, Pairs))
local function double_of(id)
	--: is(id, String)
	local known = doubles[id]
	if known then return known end
	local data = require("unicode.encodings_data")
	local new = { of = {}, back = {}, several = {} } --: is(new, Pairs)
	local of, back, several = new.of, new.back, new.several
	local index, code_of = data.jis0208, shift_jis_code --: is(code_of, Function({ Number }, { String }))
	if id == "euc-jp" then code_of = euc_jp_code
	elseif id == "gb18030" then index, code_of = data.gb18030, gb18030_code
	elseif id == "big5" then index, code_of = data.big5, big5_code
	elseif id == "euc-kr" then index, code_of = data.euc_kr, euc_kr_code end
	local number, is_gap = digits(index)
	local at, last = 0, 0
	while true do
		if is_gap() then at = at + (number() or 0) end
		local d = number()
		if not d then break end
		last = last + (d % 2 == 0 and d / 2 or -(d + 1) / 2)
		local code, letter = code_of(at), utf8.char(last)
		if code ~= "" and not raw_back[letter] then
			of[code] = letter
			local is_only_read = id == "big5" and at < BIG5_FROM or id == "shift_jis" and at >= NEC_FROM and at <= NEC_TO
			if is_only_read or back[letter] then several[letter] = true end
			if not is_only_read and (not back[letter] or id == "big5" and BIG5_LAST[last]) then back[letter] = code end
		end
		at = at + 1
	end
	if id == "shift_jis" then
		for i = OWN_FROM, OWN_TO do
			local code, letter = shift_jis_code(i), utf8.char(0xE000 + i - OWN_FROM)
			of[code], back[letter] = letter, code
		end
	end
	-- Katakana of half the width
	if id == "shift_jis" or id == "euc-jp" then
		for b = 0xA1, 0xDF do
			local code, letter = (id == "euc-jp" and "\142" or "") .. char(b), utf8.char(0xFF61 + b - 0xA1)
			of[code], back[letter] = letter, code
		end
	end
	doubles[id] = new
	return new
end
--: is_function(double_of, { String }, { Pairs })

-- The four bytes of GB18030, as a pointer: https://encoding.spec.whatwg.org/#index-gb18030-ranges-code-point
local PLANES = 189000
local function range_of(list, value)
	--: is(list, List(Number)); is(value, Number)
	local low, high = 1, #list
	while low < high do
		local middle = math.ceil((low + high) / 2)
		if (list[middle] or 0) <= value then low = middle else high = middle - 1 end
	end
	return low
end
--: is_function(range_of, { List(Number), Number }, { Number })
local function gb18030_letter(code)
	--: is(code, String)
	local data = require("unicode.encodings_data")
	local a, b, c, d = byte(code, 1, 4)
	if not a or not b or not c or not d then return nil end
	local at = (((a - 0x81) * 10 + b - 0x30) * 126 + c - 0x81) * 10 + d - 0x30
	if at >= PLANES then
		local point = 0x10000 + at - PLANES
		return point <= 0x10FFFF and utf8.char(point) or nil
	end
	if at > 39419 then return nil end
	if at == 7457 then return "\238\159\135" end
	local i = range_of(data.gb18030_from, at)
	local letter = utf8.char((data.gb18030_to[i] or 0) + at - (data.gb18030_from[i] or 0))
	return not raw_back[letter] and letter or nil
end
--: is_function(gb18030_letter, { String }, { Optional(String) })
local function gb18030_four(letter)
	--: is(letter, String)
	local data, point = require("unicode.encodings_data"), code_point(letter)
	local at = 7457 --: is(at, Number)
	if point >= 0x10000 then at = PLANES + point - 0x10000
	elseif point ~= 0xE7C7 then
		local i = range_of(data.gb18030_to, point)
		at = (data.gb18030_from[i] or 0) + point - (data.gb18030_to[i] or 0)
	end
	local rest = floor(at / 10)
	local high = floor(rest / 126)
	return char(0x81 + floor(high / 10), 0x30 + high % 10, 0x81 + rest % 126, 0x30 + at % 10)
end
--: is_function(gb18030_four, { String }, { String })

local function double_decoder(own)
	--: is(own, Own)
	local id, codes = own.id, own.codes
	local pairs_ = double_of(id)
	local of, back, several = pairs_.of, pairs_.back, pairs_.several
	-- "": it has several codes, and this text uses another one.
	local function letter_of(code)
		--: is(code, String)
		local letter = of[code]
		if not letter or not several[letter] then return letter end
		local used = codes[letter]
		if not used then
			codes[letter] = code
			return letter
		end
		return used == code and letter or nil
	end
	--: is_function(letter_of, { String }, { Optional(String) })
	local function run(bytes)
		--: is(bytes, String)
		local out, at, n = {}, 1, #bytes
		--: is(out, List(String))
		while at <= n do
			local b = byte(bytes, at) or 0
			if b < 128 then
				local stop = bytes:find("[\128-\255]", at) or n + 1
				out[#out + 1] = bytes:sub(at, stop - 1)
				at = stop
			else
				local size, letter = 2, nil
				--: is(letter, Optional(String))
				if id == "shift_jis" and b >= 0xA1 and b <= 0xDF then size, letter = 1, of[bytes:sub(at, at)]
				elseif id == "gb18030" and bytes:find("^[\129-\254][0-9][\129-\254][0-9]", at) then
					size = 4
					letter = gb18030_letter(bytes:sub(at, at + 3))
					if letter and back[letter] then letter = nil end
				else letter = letter_of(bytes:sub(at, at + 1)) end
				if not letter then
					own.broken = own.broken + 1
					size, letter = 1, raw[bytes:sub(at, at)] or ""
				end
				out[#out + 1] = letter
				at = at + size
			end
		end
		return table.concat(out)
	end
	--: is_function(run, { String }, { String })
	-- A second byte is never below 0x30, so nothing is cut off at the end of a run.
	return decoder_of(own, function(bytes) return (bytes:gsub("[\128-\255][\48-\255]*", run)) end)
end
--: is_function(double_decoder, { Own }, { Decoder })

-- All -------------------------------------------------------------------------------------------------------------

local function decoder(id)
	--: is(id, String)
	local own = new_own(id)
	if id == "utf-8" then return decoder_of(own, utf8_whole(own)) end
	if id == "utf-16le" or id == "utf-16be" then return utf16_decoder(own) end
	if not charsets.bytes[id] then return double_decoder(own) end
	local of = single_of(id).of
	return { own = own, push = function(bytes)
		--: is(bytes, String)
		local text = bytes:gsub("[\128-\255]", of)
		if text:find("\239[\158\159]") then
			local _, count = text:gsub("\239[\158\159][\128-\191]", "")
			own.broken = own.broken + count
		end
		return text
	end }
end
--: is_function(decoder, { String }, { Decoder })
M.decoder = decoder

local function encoder(own)
	--: is(own, Own)
	local id = own.id
	if id == "utf-16le" or id == "utf-16be" then return utf16_encoder(own) end
	-- Characters of UTF-8 are their own code there. More than one bit is set in the first byte of one that isn't ASCII.
	if id == "utf-8" then
		return { push = function(text)
			--: is(text, String)
			return own.broken > 0 and text:gsub("\239[\158\159][\128-\191]", raw_back) or text, nil
		end }
	end
	local pairs_ = charsets.bytes[id] and single_of(id) or double_of(id)
	local back = pairs_.back
	return { push = function(text)
		--: is(text, String)
		local wrong = nil --: is(wrong, Optional(String))
		local bytes = text:gsub("[\192-\255][\128-\191]*", function(letter)
			--: is(letter, String)
			local code = own.codes[letter] or back[letter] or raw_back[letter]
			if code then return code end
			if id == "gb18030" then return gb18030_four(letter) end
			wrong = wrong or letter
			return ""
		end)
		if wrong then return nil, wrong end
		return bytes, nil
	end }
end
--: is_function(encoder, { Own }, { Encoder })
M.encoder = encoder

local function decoded(bytes, id)
	--: is(bytes, String); is(id, String)
	local one = decoder(id)
	return one.push(bytes, true), one.own
end
--: is_function(decoded, { String, String }, { String, Own })
M.decoded = decoded
function M.encoded(text, own)
	--: is(text, String); is(own, Own)
	return encoder(own).push(text, true)
end
--: is_function(M.encoded, { String, Own }, { Optional(String), Optional(String) })

-- Whether decoded(encoded(text)) is this text for certain, which is far faster than trying: a byte is a letter there whatever is beside it, and the text has none that stands for a byte
-- without a meaning, all of which begin with this one.
function M.is_exact(text, id)
	--: is(text, String); is(id, String)
	return charsets.bytes[id] ~= nil and not text:find("\239", 1, true)
end
--: is_function(M.is_exact, { String, String }, { Boolean })

local guess = guessing(function(bytes, id) return (decoded(bytes, id)) end, function(id, code) return double_of(id).of[code] end)
function M.guessed(bytes, language)
	--: is(bytes, String); is(language, Optional(String))
	return guess(bytes, language)
end
--: is_function(M.guessed, { String, Optional(String) }, { String })

return M
