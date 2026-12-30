-- A path together with the right to read or write there. A program gets paths as text and can use them with all rights of the user, so
-- whatever is passed to one has to be a PathCapability. Only the owner of an issuer can create one for any path. From an existing
-- capability, only paths inside it can be derived.
--
-- path_capabilities(): Returns a new issuer.
--   issue_capability(path, access): Returns a PathCapability. path: absolute, otherwise an error is raised. access: "write" includes
--     reading.
--   is_issued_capability(path_capability): Returns whether this issuer created it, or it was derived from one that it created.
-- PathCapability: { path, root_path, access }. A sandboxed program can access everything in root_path, which contains path.
--   create_child(name): Returns the capability for a path inside this one, or nil if the name leads out of it. The path needn't exist.
--     root_path stays the same, because a program can need the files next to the one that it opens.
--   create_restricted_child(name, access): Like create_child, but root_path is the new path, so a sandboxed program can't access the
--     files next to it. The path has to exist when the program starts. Returns nil if access is "write" and this capability is read-only.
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
