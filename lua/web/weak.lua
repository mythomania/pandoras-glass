-- What belongs to a thing, without keeping the thing. In a page, page/web/weak.js stands for this.
--
--   weak.create() -> a Weak: get(key), set(key, value)
local M = {}

--: function Weak(K, V) return { get = Function({ K }, { Optional(V) }), set = Function({ K, V }, {}) } end

function M.create()
	local all = weak_map() --: is(all, Map(K, V))
	local function get(key)
		if key == nil then return nil end
		return all[key]
	end
	local function set(key, value)
		if key ~= nil then all[key] = value end
	end
	return { get = get, set = set }
end
--: is_function(M.create, {}, { Weak(K, V) })

return M
