-- Keys (results.Key) for things whose source has none, or has the same one twice.
--
--   keys.new() -> distinct(key) -> the same, but for the second time "KEY 2" and so on. For one listing, in the order of the source: what is added after others doesn't change theirs
--   keys.of_content(texts) -> a short key of what it says, for what has nothing else: it's another one once anything of it is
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

-- 128 bits: two of the same don't come up by chance.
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
