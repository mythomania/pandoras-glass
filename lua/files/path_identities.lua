-- Identifies files for implementations that only know their paths. A file keeps its identity when it's renamed, and a new file at its old
-- path gets another one. Only considers changes that are recorded here, so a file that others rename counts as another file.
--
-- Each change also applies to everything below the path.
local M = {}

--: PathIdentities = { get_identity = Function({ String }, { String }), record_rename = Function({ String, String }, {}), record_removal = Function({ String }, {}), record_hard_link = Function({ String, String }, {}) }

function M.new()
	--: returns(PathIdentities)
	-- Only contains paths whose files have changed. All others are identified by the identity of their folder and their name.
	local identity_by_path, identity_count = {}, 0
	--: is(identity_by_path, Map(String, String))
	local function create_identity()
		identity_count = identity_count + 1
		-- The zero byte distinguishes it from all paths.
		return "\0" .. identity_count
	end
	local function get_identity(path)
		--: is(path, String)
		--: returns(String)
		local known_identity = identity_by_path[path]
		if known_identity then return known_identity end
		local parent_path, name = path:match("^(.*)/([^/]+)$")
		if not parent_path or not name then return path end
		return get_identity(parent_path) .. "/" .. name
	end
	-- Removes the identities of the path and everything below it, and gives the path a new one. Returns the removed identities by what
	-- follows the path.
	local function take_identities(path)
		--: is(path, String)
		--: returns(Map(String, String))
		local identity_by_suffix, path_prefix = {}, path .. "/"
		--: is(identity_by_suffix, Map(String, String))
		for known_path, identity in pairs(identity_by_path) do if known_path:sub(1, #path_prefix) == path_prefix then identity_by_suffix[known_path:sub(#path + 1)] = identity end end
		for suffix in pairs(identity_by_suffix) do identity_by_path[path .. suffix] = nil end
		identity_by_path[path] = create_identity()
		return identity_by_suffix
	end
	local function record_rename(old_path, new_path)
		--: is(old_path, String); is(new_path, String)
		--: returns()
		local identity = get_identity(old_path)
		local identity_by_suffix = take_identities(old_path)
		take_identities(new_path)
		identity_by_path[new_path] = identity
		for suffix, suffix_identity in pairs(identity_by_suffix) do identity_by_path[new_path .. suffix] = suffix_identity end
	end
	return { get_identity = get_identity, record_rename = record_rename, record_removal = function(path) take_identities(path) end, record_hard_link = function(path, linked_path) identity_by_path[path] = get_identity(linked_path) end }
end

return M
