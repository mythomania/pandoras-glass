-- What the page has by hand: unicode/texts and the order of texts, remainders and patterns, on random values, as text.
-- lua/annotated_lua/javascript/tests runs it in LuaJIT and in a page, where it has to say the same.
local changes = require("object_store.change_tracking")
local texts = require("unicode.text_operations")

local M = {}

--: Part = { next = Optional(Part), is_on = Boolean, side = OneOf("left", "right"), name = String }

-- What a function that is called changes, and TypeScript doesn't see.
local function change(part, n)
	--: is(part, Part)
	--: is(n, Number)
	--: returns()
	if n % 2 == 0 then part.next = { next = nil, is_on = true, side = "left", name = "next " .. ("%d"):format(n) } end
	if n % 3 == 0 then part.is_on = true end
	if n % 5 < 3 then part.side = "right" end
end
local function each(n, visit)
	--: is(n, Number)
	--: is(visit, Function({ Number }, {}))
	--: returns()
	for i = 1, n do visit(i) end
end
local function changed(n)
	--: is(n, Number)
	--: returns(String)
	local part = { next = nil, is_on = false, side = "left", name = "part" }
	--: is(part, Part)
	local said, found, is_good = {}, nil, false
	--: is(said, List(String))
	--: is(found, Optional(Part))
	--: is(is_good, Boolean)
	for i = n, n + 3 do
		part.next = nil
		part.is_on = false
		part.side = "left"
		change(part, i)
		if part.next then said[#said + 1] = part.next.name end
		if part.is_on == true and part.side == "right" then said[#said + 1] = "on the right" end
		if part.next == nil then
			change(part, i + 1)
			if not part.next then return "nothing" end
			said[#said + 1] = "then " .. part.next.name
		end
		found = nil
		is_good = false
		each(i, function(k)
			if k % 7 == 6 then found = part.next end
			is_good = k % 4 == 1
		end)
		if found then
			said[#said + 1] = "found " .. found.name
			each(i, function() found = nil end)
			if found then said[#said + 1] = found.name end
		end
		if is_good == true then said[#said + 1] = "good" end
	end
	return table.concat(said, ", ")
end

-- What another function gives through one that only says that it's something, TypeScript has to know of, too.
local function through(n)
	--: is(n, Number)
	--: returns(String)
	local function make()
		--: returns(Part)
		local part = { next = nil, is_on = false, side = "right", name = "through " .. ("%d"):format(n) }
		--: is(part, Part)
		return part
	end
	local part = changes.run_untracked(make)
	change(part, n)
	return part.side .. " " .. part.name
end

local PARTS = { "a", "B", "Z", "z", "@", "[", "Ä", "ä", "ß", "İ", "日", "😀", "！", "\u{E000}", "\u{D7FF}", "\u{10FFFF}", " ", "\n", "-", "0", "7", "" }

function M.run(seed, count, line)
	--: is(seed, Number)
	--: is(count, Number)
	--: is(line, Function({ String }, {}))
	--: returns()
	local state = seed
	-- A whole number from 1 to n.
	local function pick(n)
		--: is(n, Number)
		--: returns(Number)
		state = state * 16807 % 2147483647
		return state % n + 1
	end
	local function text(length)
		--: is(length, Number)
		--: returns(String)
		local made = ""
		for _ = 1, pick(length) do
			made = made .. (PARTS[pick(#PARTS)] or "")
		end
		return made
	end
	for step = 1, count do
		local kind = pick(7)
		if kind == 1 then
			local beginning = text(2)
			local whole = pick(2) == 1 and beginning .. text(3) or text(4)
			line(step .. " starts " .. tostring(texts.starts_with(whole, beginning)))
		elseif kind == 2 then
			line(step .. " fold " .. texts.lowercase_ascii(text(8)))
		elseif kind == 3 then
			local part = text(2)
			line(step .. " repeats " .. tostring(texts.is_repetition_of(pick(2) == 1 and part .. part .. part or text(3), part)))
		elseif kind == 4 then
			local list = {}
			for index = 1, pick(6) do
				list[index] = text(3)
			end
			table.sort(list)
			line(step .. " sorted " .. table.concat(list, "|"))
			line(step .. " before " .. tostring(text(2) < text(2)) .. tostring(text(1) <= text(1)))
		elseif kind == 5 then
			local a, b = pick(2000) - 1000, pick(20) / 4 - 2.625
			-- In eighths, so that they are whole.
			line(step .. (" remainder %d %d"):format(a % b * 8, a / 8 % 3 * 8))
		elseif kind == 6 then
			line(step .. " changed " .. changed(pick(40)))
			line(step .. " " .. through(pick(40)))
		else
			local found = {}
			for word, digits in text(12):gmatch("([%a@]+)([%d%-]*)") do
				found[#found + 1] = word .. "=" .. digits
			end
			line(step .. " found " .. table.concat(found, ","))
			line(step .. " replaced " .. text(6):gsub("%s+", "$1"))
		end
	end
end

return M
