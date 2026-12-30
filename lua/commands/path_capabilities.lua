-- Files and directories that somebody was handed. A program gets a path as text, and with it whatever the user may do there. So
-- a path that is to be given to one is a Place: only who holds places() can make one, and a place only leads further down.
--
--   places() -> { give, is_given }
--   give(path, access) -> a Place; path: absolute, access: "read" or "write", which includes reading
--   is_given(place) -> whether give or a child made it, and nobody else
--   Place: { path, root, access }; root: what was given, which path is in
--     child(name) -> the Place of that name in it, which doesn't have to exist, or nil if the name leads out. A program that is shut in and given this gets all of root, as it can need what is
--       beside it
--     only(name, access) -> the same, but it's a root of its own: such a program gets nothing beside it. It has to exist by then. access: "read", or "write" if this one has that; otherwise nil
local path = require("path")

--: Access = OneOf("read", "write")

local PathCapability = {}
PathCapability.__index = PathCapability

function PathCapability:create_child(name)
	--: is(name, String)
	--: returns(Optional(PathCapability))
	if name == "" or name:find("\0", 1, true) or path.is_absolute(name) then return nil end
	for part in name:gmatch("[^/]+") do
		if part == ".." then return nil end
	end
	local child = setmetatable({ path = path.join(self.path, name), root_path = self.root_path, access = self.access, issued_capabilities = self.issued_capabilities }, PathCapability)
	self.issued_capabilities[child] = true
	return child
end

function PathCapability:create_restricted_child(name, access)
	--: is(name, String)
	--: is(access, Access)
	--: returns(Optional(PathCapability))
	local child = self:create_child(name)
	if not child or access == "write" and self.access ~= "write" then return nil end
	local restricted_child = setmetatable({ path = child.path, root_path = child.path, access = access, issued_capabilities = self.issued_capabilities }, PathCapability)
	self.issued_capabilities[restricted_child] = true
	return restricted_child
end

return function()
	local issued_capabilities = weak_map() --: is(issued_capabilities, Map(PathCapability, Boolean))
	local M = {}
	function M.issue_capability(absolute_path, access)
		--: is(absolute_path, String)
		--: is(access, Access)
		--: returns(PathCapability)
		if not path.is_absolute(absolute_path) or absolute_path:find("\0", 1, true) then error("a place needs an absolute path", 0) end
		absolute_path = path.normalize(absolute_path)
		local path_capability = setmetatable({ path = absolute_path, root_path = absolute_path, access = access, issued_capabilities = issued_capabilities }, PathCapability)
		issued_capabilities[path_capability] = true
		return path_capability
	end
	function M.is_issued_capability(path_capability)
		--: is(path_capability, PathCapability)
		--: returns(Boolean)
		return issued_capabilities[path_capability] == true
	end
	return M
end
