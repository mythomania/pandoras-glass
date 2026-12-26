-- Strings that aren't closed on their line, in languages in which they have to be. Some grammars read on to the next quote then, and all below loses its colors, with each quote that is typed. So the process that
-- colors gets another text of the same length, in which the line's last character is the missing quote.
--
--   unclosed.find(text, marks, quotes) -> a Patch for the first such string among the marks, or nil. quotes: writing.languages' short_strings
--   unclosed.loose(text, marks, quotes, from, to) -> one for the first unclosed quote in this part that isn't in any mark, or nil: some grammars see no string at all then
--   unclosed.widen(marks, patches, to) -> the marks, with such a string up to the end of its line, although its last character was replaced. to: where the part ends that the marks are of
local colorers = require("writing.colorer")

local M = {}

-- at: of the first byte that is another one (0 is the first). was, is: what is there in the text, and what the process gets; equally long. from, to: of the string, up to the end of its line.
--: Patch = { at = Number, was = String, is = String, from = Number, to = Number }

-- The first line break after this byte (from 1 on) that isn't escaped, or nil if the string is closed before.
local function line_end(text, at, to, quote)
	--: is(text, String); is(at, Number); is(to, Number); is(quote, String)
	while at <= to do
		local byte = text:byte(at)
		if byte == quote:byte() then return nil
		elseif byte == 92 then
			-- An escaped "\r\n" is one break.
			at = at + (text:byte(at + 1) == 13 and text:byte(at + 2) == 10 and 3 or 2)
		elseif byte == 10 or byte == 13 then return at
		else at = at + 1 end
	end
	return nil
end
--: is_function(line_end, { String, Number, Number, String }, { Optional(Number) })

-- first: where the string's quote is, and ends: where its line ends, both from 1 on.
local function patch_of(text, first, ends, quote)
	--: is(text, String); is(first, Number); is(ends, Number); is(quote, String)
	local last = ends - 1
	-- The whole last character, and not one that is escaped: the backslash would be before the quote.
	while last > first and (text:byte(last) or 0) >= 128 and (text:byte(last) or 0) < 192 do last = last - 1 end
	local slashes = 0
	while last - slashes - 1 > first and text:byte(last - slashes - 1) == 92 do slashes = slashes + 1 end
	if slashes % 2 == 1 then last = last - 1 end
	local was = text:sub(last, ends - 1)
	-- A quote alone becomes a number, so that what it's in is still complete.
	local is = (last > first and quote or "0") .. (" "):rep(#was - 1)
	return { at = last - 1, was = was, is = is, from = first - 1, to = ends - 1 }
end
--: is_function(patch_of, { String, Number, Number, String }, { Patch })

function M.loose(text, marks, quotes, from, to)
	--: is(text, String); is(marks, List(colorers.Mark)); is(quotes, String); is(from, Number); is(to, Number)
	if quotes == "" then return nil end
	local i, at = 1, from + 1
	to = math.min(to, #text)
	while true do
		local first = text:find("[" .. quotes .. "]", at)
		if not first or first > to then return nil end
		local one = marks[i]
		while one and one.to_byte < first do i, one = i + 1, marks[i + 1] end
		if one and one.from_byte < first then at = one.to_byte + 1
		else
			local quote = text:sub(first, first)
			local ends = line_end(text, first + 1, #text, quote)
			if ends then return patch_of(text, first, ends, quote) end
			-- Closed on this line, or the text ends with it.
			at = (text:find("[\r\n]", first) or #text) + 1
		end
	end
end
--: is_function(M.loose, { String, List(colorers.Mark), String, Number, Number }, { Optional(Patch) })

function M.find(text, marks, quotes)
	--: is(text, String); is(marks, List(colorers.Mark)); is(quotes, String)
	for i, one in ipairs(marks) do
		local first = one.from_byte + 1
		local quote = text:sub(first, first)
		if quote ~= "" and quotes:find(quote, 1, true) and text:sub(first, first + 2) ~= quote:rep(3) then
			-- Escapes in it are marks of their own.
			local to, j = one.to_byte, i + 1 --: is(to, Number); is(j, Number)
			local next_ = marks[j]
			while next_ and next_.from_byte == to and next_.name:find("^string") do to, j, next_ = next_.to_byte, j + 1, marks[j + 1] end
			local ends = line_end(text, first + 1, to, quote)
			-- What ends with the break is a string whose grammar knows it.
			if ends and ends < to then return patch_of(text, first, ends, quote) end
		end
	end
	return nil
end
--: is_function(M.find, { String, List(colorers.Mark), String }, { Optional(Patch) })

function M.widen(marks, patches, to)
	--: is(marks, List(colorers.Mark)); is(patches, List(Patch)); is(to, Number)
	if #patches == 0 then return marks end
	local out, all, i = {}, {}, 1 --: is(out, List(colorers.Mark)); is(all, List(Patch)); is(i, Number)
	for j, one in ipairs(patches) do all[j] = one end
	table.sort(all, function(a, b) return a.from < b.from end)
	for _, one in ipairs(marks) do
		local patch = all[i]
		while patch and patch.to <= one.from_byte do i, patch = i + 1, all[i + 1] end
		if patch and one.from_byte >= patch.from and one.to_byte > patch.at and one.to_byte <= patch.to then
			out[#out + 1] = { from_byte = one.from_byte, to_byte = math.min(to, patch.to), name = patch.at == patch.from and "string" or one.name }
		else out[#out + 1] = one end
	end
	return out
end
--: is_function(M.widen, { List(colorers.Mark), List(Patch), Number }, { List(colorers.Mark) })

return M
