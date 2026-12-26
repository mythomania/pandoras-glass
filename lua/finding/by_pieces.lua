-- Texts in memory, found by any part of them without looking at the others: each is filed under every three bytes in a row that it has, and what has the rarest of those that are
-- asked for is looked at.
--
--   by_pieces.new() -> { add(what, texts), find(parts) }
--     find: each, in the order they were added, of which every part is somewhere in one of its texts. All compared as unicode.folding has them. A part of one or two bytes doesn't
--     help to find anything: if there are no others, all texts are looked at
local fold = require("unicode.folding")

local LENGTH = 3

local M = {}

--: function Pieces(T) return { add = Function({ T, List(String) }, {}), find = Function({ List(String) }, { List(T) }) } end

function M.new()
	local all, texts_of, by_piece = {}, {}, {}
	--: is(all, List(T)); is(texts_of, List(List(String))); is(by_piece, Map(String, List(Number)))
	local function has(texts, part)
		--: is(texts, List(String)); is(part, String)
		for _, text in ipairs(texts) do if text:find(part, 1, true) then return true end end
		return false
	end
	--: is_function(has, { List(String), String }, { Boolean })
	return { add = function(what, texts)
		--: is(what, T); is(texts, List(String))
		local number, folded, seen = #all + 1, {}, {}
		--: is(folded, List(String)); is(seen, Set(String))
		for i, text in ipairs(texts) do
			local own = fold(text)
			folded[i] = own
			for at = 1, #own - LENGTH + 1 do
				local piece = own:sub(at, at + LENGTH - 1)
				if not seen[piece] then
					local numbers = by_piece[piece] or {}
					seen[piece], numbers[#numbers + 1], by_piece[piece] = true, number, numbers
				end
			end
		end
		all[number], texts_of[number] = what, folded
	end, find = function(parts)
		--: is(parts, List(String))
		local folded, rarest, found = {}, nil, {}
		--: is(folded, List(String)); is(rarest, Optional(List(Number))); is(found, List(T))
		for i, part in ipairs(parts) do
			local own = fold(part)
			folded[i] = own
			for at = 1, #own - LENGTH + 1 do
				local numbers = by_piece[own:sub(at, at + LENGTH - 1)]
				if not numbers then return {} end
				if not rarest or #numbers < #rarest then rarest = numbers end
			end
		end
		local function look(number)
			--: is(number, Number)
			local what, texts = all[number], texts_of[number] or {}
			for _, part in ipairs(folded) do if not has(texts, part) then return end end
			found[#found + 1] = what
		end
		--: is_function(look, { Number }, {})
		if rarest then for _, number in ipairs(rarest) do look(number) end else for number = 1, #all do look(number) end end
		return found
	end }
end
--: is_function(M.new, {}, { Pieces(T) })

return M
