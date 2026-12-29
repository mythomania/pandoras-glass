-- The letters of a page of a PDF file (pdf.pdf) as text: where they are, which ones a pointer is at, and what is written there.
--
--   letters.text(own, from, to) -> what the letters after `from` up to `to` say, for the clipboard: a word that is divided at the end of a line is whole
--   letters.searchable(own) -> text, of: the same as words() of a page after letters.plain. of[byte]: the letter that this byte of the text is from
--   letters.plain(text) -> the text as it's searched, with single spaces, also where there are line ends
--   letters.written(text) -> a text of words() for the clipboard, as text() would have it
--   letters.at(own, x, y) -> how many letters are before this place, and whether it's right on one. All places are parts of the size of the page. wide: how much wider than high the page is
--   letters.word(own, at), letters.line(own, at) -> from, to
--   letters.rects(own, from, to) -> the rectangles that these letters cover, one per line or column
local pdfs = require("pdf.pdf")
local utf8 = require("unicode.utf8")

local M = {}

local huge, max, min = math.huge, math.max, math.min

--: Rect = { left = Number, top = Number, right = Number, bottom = Number }
--: local Letters = pdfs.Letters

local function is_space(code) return code == 32 or code == 9 or code == 10 or code == 13 or code == 0xA0 end
--: is_function(is_space, { Number }, { Boolean })
-- What PDFium has where a hyphen divides a word at the end of a line.
local HYPHENS = { [2] = true, [0xAD] = true, [0xFFFE] = true, [0xFFFD] = true, [0x2D] = true } --: is(HYPHENS, Set(Number))

-- Calls add(text, letter) for all that is written there.
local function each(own, from, to, add)
	--: is(own, Letters); is(from, Number); is(to, Number); is(add, Function({ String, Number }, {}))
	local i = from + 1
	while i <= to do
		local code = own.codes[i] or 0
		if own.is_soft[i] and HYPHENS[code] then
			-- Also without the line end after it.
			while i < to and is_space(own.codes[i + 1] or 0) do i = i + 1 end
		elseif code == 13 then
			if own.codes[i + 1] ~= 10 then add("\n", i) end
		else add(utf8.char(code), i) end
		i = i + 1
	end
end
--: is_function(each, { Letters, Number, Number, Function({ String, Number }, {}) }, {})

function M.text(own, from, to)
	--: is(own, Letters); is(from, Number); is(to, Number)
	local out = {} --: is(out, List(String))
	each(own, from, to, function(text) out[#out + 1] = text end)
	return table.concat(out)
end
--: is_function(M.text, { Letters, Number, Number }, { String })

function M.plain(text)
	--: is(text, String)
	-- The same hyphens as above, as words() has them.
	return (text:gsub("[\2\r]", ""):gsub("\239\191\190%s*", ""):gsub("\194\160", " "):gsub("%s+", " "))
end
--: is_function(M.plain, { String }, { String })

function M.written(text)
	--: is(text, String)
	return (text:gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("\2\n?", ""):gsub("\239\191\190%s*", ""))
end
--: is_function(M.written, { String }, { String })

function M.searchable(own)
	--: is(own, Letters)
	local out, of, size, is_after_space = {}, {}, 0, false --: is(out, List(String)); is(of, List(Number)); is(is_after_space, Boolean); is(size, Number)
	each(own, 0, #own.codes, function(text, letter)
		if is_space(own.codes[letter] or 0) then text = " " end
		if text == " " and is_after_space then return end
		is_after_space = text == " "
		out[#out + 1] = text
		for i = 1, #text do of[size + i] = letter end
		size = size + #text
	end)
	return table.concat(out), of
end
--: is_function(M.searchable, { Letters }, { String, List(Number) })

function M.at(own, x, y, wide)
	--: is(own, Letters); is(x, Number); is(y, Number); is(wide, Number)
	local best, nearest, boxes = 0, huge, own.boxes
	for i = 1, #own.codes do
		local left, top, right, bottom = boxes:get(i * 4 - 4), boxes:get(i * 4 - 3), boxes:get(i * 4 - 2), boxes:get(i * 4 - 1)
		if right > left and bottom > top then
			-- What is beside a line belongs to it rather than to the next one above or below.
			local far = max(left - x, x - right, 0) * wide + max(top - y, y - bottom, 0) * 8
			if far < nearest then best, nearest = x > (left + right) / 2 and i or i - 1, far end
		end
	end
	return best, nearest == 0
end
--: is_function(M.at, { Letters, Number, Number, Number }, { Number, Boolean })

local function kind(code)
	--: is(code, Number)
	if is_space(code) then return "space" end
	if code >= 48 and code <= 57 or code >= 65 and code <= 90 or code >= 97 and code <= 122 or code == 95 or code >= 0xC0 and not (code >= 0x2000 and code < 0x2070 or code >= 0x3000 and code < 0x3003) then return "word" end
	return "other"
end
--: is_function(kind, { Number }, { String })

local function around(own, at, is_same)
	--: is(own, Letters); is(at, Number); is(is_same, Function({ Number }, { Boolean }))
	local from, to = at, at
	while from > 0 and is_same(from) do from = from - 1 end
	while to < #own.codes and is_same(to + 1) do to = to + 1 end
	return from, to
end
--: is_function(around, { Letters, Number, Function({ Number }, { Boolean }) }, { Number, Number })

function M.word(own, at)
	--: is(own, Letters); is(at, Number)
	local codes = own.codes
	local after = kind(codes[at + 1] or 32)
	local wanted = after ~= "space" and after or kind(codes[at] or 32)
	return around(own, at, function(i) return kind(codes[i] or 32) == wanted and not (codes[i] == 10 or codes[i] == 13) end)
end
--: is_function(M.word, { Letters, Number }, { Number, Number })

function M.line(own, at)
	--: is(own, Letters); is(at, Number)
	return around(own, at, function(i) return own.codes[i] ~= 10 and own.codes[i] ~= 13 end)
end
--: is_function(M.line, { Letters, Number }, { Number, Number })

function M.rects(own, from, to)
	--: is(own, Letters); is(from, Number); is(to, Number)
	local out, last, boxes = {}, nil, own.boxes --: is(out, List(Rect)); is(last, Optional(Rect))
	for i = from + 1, min(to, #own.codes) do
		local left, top, right, bottom = boxes:get(i * 4 - 4), boxes:get(i * 4 - 3), boxes:get(i * 4 - 2), boxes:get(i * 4 - 1)
		if right > left and bottom > top then
			local now, high = last, bottom - top
			-- On the same line if half of its height is, and it isn't far from the one before.
			if now and min(now.bottom, bottom) - max(now.top, top) > min(high, now.bottom - now.top) / 2 and left < now.right + high * 3 and right > now.left - high * 3 then
				now.left, now.top, now.right, now.bottom = min(now.left, left), min(now.top, top), max(now.right, right), max(now.bottom, bottom)
			else
				local new = { left = left, top = top, right = right, bottom = bottom } --: is(new, Rect)
				local place = #out + 1
				out[place] = new
				last = out[place]
			end
		end
	end
	return out
end
--: is_function(M.rects, { Letters, Number, Number }, { List(Rect) })

return M
