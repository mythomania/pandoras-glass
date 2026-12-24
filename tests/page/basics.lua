-- What the page has by hand: unicode/texts and the order of texts, remainders and patterns, on random values, as text.
-- check/javascript/tests runs it in LuaJIT and in a page, where it has to say the same.
local texts = require("unicode.texts")

local M = {}

local PARTS = { "a", "B", "Z", "z", "@", "[", "Ä", "ä", "ß", "İ", "日", "😀", "！", "\u{E000}", "\u{D7FF}", "\u{10FFFF}", " ", "\n", "-", "0", "7", "" }

function M.run(seed, count, line)
	--: is(seed, Number)
	--: is(count, Number)
	--: is(line, Function({ String }, {}))
	local state = seed
	-- A whole number from 1 to n.
	local function pick(n)
		--: is(n, Number)
		state = state * 16807 % 2147483647
		return state % n + 1
	end
	local function text(length)
		--: is(length, Number)
		local made = ""
		for _ = 1, pick(length) do
			made = made .. (PARTS[pick(#PARTS)] or "")
		end
		return made
	end
	for step = 1, count do
		local kind = pick(6)
		if kind == 1 then
			local beginning = text(2)
			local whole = pick(2) == 1 and beginning .. text(3) or text(4)
			line(step .. " starts " .. tostring(texts.starts(whole, beginning)))
		elseif kind == 2 then
			line(step .. " fold " .. texts.fold(text(8)))
		elseif kind == 3 then
			local part = text(2)
			line(step .. " repeats " .. tostring(texts.repeats(pick(2) == 1 and part .. part .. part or text(3), part)))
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
