-- A path together with the right to read or write there. A program gets paths as text and can use them with all rights of the user, so
-- whatever is passed to one has to be a PathCapability. Only the owner of an issuer can create one for any path. From an existing
-- capability, only paths inside it can be derived.
--
-- path_capabilities(): Returns a new issuer.
--   issue_capability(path, access): Returns a PathCapability. path: absolute, otherwise an error is raised. access: "write" includes
--     reading.
--   is_issued_capability(path_capability): Returns whether this issuer created it, or it was derived from one that it
--     created, and its fields are still those that it was issued with.
-- PathCapability: { path, root_path, access }. A sandboxed program can access everything in root_path, which contains path.
--   create_child(name): Returns the capability for a path inside this one, or nil if the name leads out of it. The path needn't exist.
--     root_path stays the same, because a program can need the files next to the one that it opens.
--   create_restricted_child(name, access): Like create_child, but root_path is the new path, so a sandboxed program can't access the
--     files next to it. The path has to exist when the program starts. Returns nil if access is "write" and this capability is read-only.
local path = require("path")

--: Access = OneOf("read", "write")

--: PathCapability = {
--:   path = String,
--:   root_path = String,
--:   access = Access,
--:   create_child = Function({ String }, { Optional(PathCapability) }),
--:   create_restricted_child = Function({ String, Access }, { Optional(PathCapability) }),
--: }
--: PathCapabilityIssuer = { issue_capability = Function({ String, Access }, { PathCapability }), is_issued_capability = Function({ PathCapability }, { Boolean }) }
--: IssuedState = { issued_path = String, issued_root_path = String, issued_access = Access }

return function()
	--: returns(PathCapabilityIssuer)
	-- What was issued, by capability. The fields of a capability are only a copy, which its holder could overwrite, so they decide nothing.
	-- A capability has no metatable, because its holder could change that for all of them.
	local issued_states = weak_map() --: is(issued_states, Map(PathCapability, IssuedState))

	local function issue(issued_path, root_path, access)
		--: is(issued_path, String)
		--: is(root_path, String)
		--: is(access, Access)
		--: returns(PathCapability)
		local function find_child_path(name)
			--: is(name, String)
			--: returns(Optional(String))
			if name == "" or name:find("\0", 1, true) or path.is_absolute(name) then return nil end
			for part in name:gmatch("[^/]+") do
				if part == ".." then return nil end
			end
			return path.join(issued_path, name)
		end
		local path_capability = { path = issued_path, root_path = root_path, access = access, create_child = function(name)
			local child_path = find_child_path(name)
			return child_path and issue(child_path, root_path, access) or nil
		end, create_restricted_child = function(name, child_access)
			local child_path = find_child_path(name)
			if not child_path or child_access ~= "read" and access ~= "write" then return nil end
			return issue(child_path, child_path, child_access)
		end } --: is(path_capability, PathCapability)
		issued_states[path_capability] = { issued_path = issued_path, issued_root_path = root_path, issued_access = access }
		return path_capability
	end

	local function issue_capability(absolute_path, access)
		--: is(absolute_path, String)
		--: is(access, Access)
		--: returns(PathCapability)
		if not path.is_absolute(absolute_path) or absolute_path:find("\0", 1, true) then error("a place needs an absolute path", 0) end
		absolute_path = path.normalize(absolute_path)
		return issue(absolute_path, absolute_path, access)
	end
	local function is_issued_capability(path_capability)
		--: is(path_capability, PathCapability)
		--: returns(Boolean)
		local state = issued_states[path_capability]
		return state ~= nil and path_capability.path == state.issued_path and path_capability.root_path == state.issued_root_path and path_capability.access == state.issued_access
	end
	local issuer = { issue_capability = issue_capability, is_issued_capability = is_issued_capability } --: is(issuer, PathCapabilityIssuer)
	return issuer
end
