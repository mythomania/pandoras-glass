-- Creates keys (results.Key) for things whose source has none, or has duplicates.
--
--   keys.new() -> distinct(key) -> the same key, or "KEY 2" for its second occurrence, and so on. Use it for one listing, in the order of the source, so that adding things at the end doesn't change existing keys
--   keys.of_content(texts) -> a short key derived from the content, for things without any other identifier. It changes whenever the content does
local hash = require("web.hash")

local M = {}

function M.new()
	local counts, taken = {}, {}
	--: is(counts, Map(String, Number)); is(taken, Set(String))
	return function(key)
		local own = key
		while taken[own] do
			counts[key] = (counts[key] or 1) + 1
			own = ("%s %d"):format(key, counts[key] or 0)
		end
		taken[own] = true
		return own
	end
end
--: is_function(M.new, {}, { Function({ String }, { String }) })

-- 128 bits, so accidental collisions are practically impossible.
local DIGITS = 32

function M.of_content(texts)
	--: is(texts, List(String))
	local all = {}
	--: is(all, List(String))
	for i, one in ipairs(texts) do all[i] = #one .. " " .. one end
	return hash.hex(hash.sha256(table.concat(all))):sub(1, DIGITS)
end
--: is_function(M.of_content, { List(String) }, { String })

return M
