-- Finds all the places in the file system that determine what a path with symbolic links leads to.
local M = {}

-- directory_path: Doesn't contain links.
--: PathEntry = { directory_path = String, base_name = String }
local LinkReader = {} --: is_interface(LinkReader)
function LinkReader.is_link(item_path)
	--: is(item_path, String)
	--: returns(Boolean)
end
function LinkReader.read_link(link_path)
	--: is(link_path, String)
	--: returns(Optional(String), Optional(String))
end

-- As on Linux. Without a limit, a link to itself would never end.
local MAX_LINKS = 40

-- Returns each link on the way, including links to directories, and finally the target, which doesn't need to exist. The path leads to
-- another file only if one of these entries changes.
function M.list_links_and_target(files, path)
	--: is(files, LinkReader); is(path, String)
	--: returns(List(PathEntry))
	local path_entries, remaining_names, current_path, link_count = {}, {}, "", 0 --: is(path_entries, List(PathEntry)); is(remaining_names, List(String))
	-- The next one is the last one.
	local function add(relative_path)
		--: is(relative_path, String)
		--: returns()
		local path_parts = {} --: is(path_parts, List(String))
		for path_part in relative_path:gmatch("[^/]+") do path_parts[#path_parts + 1] = path_part end
		for i = #path_parts, 1, -1 do remaining_names[#remaining_names + 1] = path_parts[i] or "" end
	end
	add(path)
	while #remaining_names > 0 do
		local name = table.remove(remaining_names) or ""
		if name == "." then continue end
		if name == ".." then
			current_path = current_path:match("^(.*)/") or ""
			continue
		end
		local entry_path = current_path .. "/" .. name
		local link_target = link_count < MAX_LINKS and files.is_link(entry_path) and files.read_link(entry_path) or nil
		if link_target or #remaining_names == 0 then path_entries[#path_entries + 1] = { directory_path = current_path == "" and "/" or current_path, base_name = name } end
		if link_target then
			link_count = link_count + 1
			if link_target:sub(1, 1) == "/" then current_path = "" end
			add(link_target)
		else current_path = entry_path end
	end
	return path_entries
end

--: WatchLocation = { directory_path = String, base_name = String, is_ancestor = Boolean }
-- is_ancestor: The entry is a directory above one of those that list_links_and_target returns.
--: extends(WatchLocation, PathEntry)
local WatchPathInspector = {} --: is_interface(WatchPathInspector)
WatchPathInspector.is_link = LinkReader.is_link
WatchPathInspector.read_link = LinkReader.read_link
function WatchPathInspector.can_write(item_path)
	--: is(item_path, String)
	--: returns(Boolean)
end
function WatchPathInspector.find_file_type(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
--: extends(WatchPathInspector, LinkReader)

function M.list_watch_locations(files, path)
	-- Returns the entries to watch for noticing every change of what the path leads to: those of list_links_and_target whose directory
	-- exists, and the directories above them, because they can be missing or replaced. Goes up from each only until an existing directory
	-- whose parent this user can't write to, because only others could replace that one.
	--: is(files, WatchPathInspector); is(path, String)
	--: returns(List(WatchLocation))
	local watch_locations, is_listed = {}, {} --: is(watch_locations, List(WatchLocation)); is(is_listed, Set(String))
	local function add(directory, name, is_ancestor)
		--: is(directory, String); is(name, String); is(is_ancestor, Boolean)
		--: returns()
		local key = directory .. "\0" .. name
		if is_listed[key] or files.find_file_type(directory) ~= "dir" then return end
		is_listed[key] = true
		watch_locations[#watch_locations + 1] = { directory_path = directory, base_name = name, is_ancestor = is_ancestor }
	end
	for _, path_entry in ipairs(M.list_links_and_target(files, path)) do
		add(path_entry.directory_path, path_entry.base_name, false)
		local descendant_path = path_entry.directory_path
		while descendant_path ~= "/" do
			local parent_path, name = descendant_path:match("^(.*)/([^/]+)$")
			if not parent_path or not name then break end
			if parent_path == "" then parent_path = "/" end
			if files.find_file_type(descendant_path) == "dir" and not files.can_write(parent_path) then break end
			add(parent_path, name, true)
			descendant_path = parent_path
		end
	end
	return watch_locations
end

M.LinkReader = LinkReader
M.WatchPathInspector = WatchPathInspector
return M
