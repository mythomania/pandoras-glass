-- A map that doesn't keep its keys alive. In a page, page/web/weak_map.js replaces this file.
local M = {}

--: function WeakTable(K, V) return { get = Function({ K }, { Optional(V) }), set = Function({ K, V }, {}) } end

function M.create()
	--: returns(WeakTable(K, V))
	local entries = weak_map() --: is(entries, Map(K, V))
	local function get(key)
		if key == nil then return nil end
		return entries[key]
	end
	local function set(key, value)
		if key ~= nil then entries[key] = value end
	end
	return { get = get, set = set }
end

return M
