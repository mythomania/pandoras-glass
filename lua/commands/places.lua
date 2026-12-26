-- Files and directories that somebody was handed. A program gets a path as text, and with it whatever the user may do there. So
-- a path that is to be given to one is a Place: only who holds places() can make one, and a place only leads further down.
--
--   places() -> { give, is_given }
--   give(path, access) -> a Place; path: absolute, access: "read" or "write", which includes reading
--   is_given(place) -> whether give or a child made it, and nobody else
--   Place: { path, root, access }; root: what was given, which path is in
--     child(name) -> the Place of that name in it, which doesn't have to exist, or nil if the name leads out
local path = require("path")

--: Access = OneOf("read", "write")

local Place = {}
Place.__index = Place

function Place:child(name)
	--: is(name, String)
	if name == "" or name:find("\0", 1, true) or path.is_abs(name) then return nil end
	for part in name:gmatch("[^/]+") do
		if part == ".." then return nil end
	end
	local child = setmetatable({ path = path.join(self.path, name), root = self.root, access = self.access, given = self.given }, Place)
	self.given[child] = true
	return child
end

return function()
	local given = weak_map() --: is(given, Map(Place, Boolean))
	local M = {}
	function M.give(where, access)
		--: is(where, String)
		--: is(access, Access)
		if not path.is_abs(where) or where:find("\0", 1, true) then error("a place needs an absolute path", 0) end
		where = path.normalize(where)
		local place = setmetatable({ path = where, root = where, access = access, given = given }, Place)
		given[place] = true
		return place
	end
	function M.is_given(place)
		--: is(place, Place)
		return given[place] == true
	end
	return M
end
