-- Creates keys (results.Key) for items whose source has none, or has duplicates.
local hash = require("web.hash")

local M = {}

-- Returns a function that returns the key unchanged the first time, then "KEY 2" and so on. Use it for one listing, in the order of the
-- source, so that adding items at the end doesn't change existing keys.
function M.create_deduplicator()
	--: returns(Function({ String }, { String }))
	local counts, used_keys = {}, {}
	--: is(counts, Map(String, Number)); is(used_keys, Set(String))
	return function(key)
		local unique_key = key
		while used_keys[unique_key] do
			counts[key] = (counts[key] or 1) + 1
			unique_key = ("%s %d"):format(key, counts[key] or 0)
		end
		used_keys[unique_key] = true
		return unique_key
	end
end

-- 128 bits, so accidental collisions are practically impossible.
local KEY_DIGITS = 32

-- Returns a key for an item without any other identifier. It changes whenever the content does.
function M.key_from_content(texts)
	--: is(texts, List(String))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i, text in ipairs(texts) do parts[i] = #text .. " " .. text end
	return hash.hex_from_bytes(hash.sha256(table.concat(parts))):sub(1, KEY_DIGITS)
end

return M
