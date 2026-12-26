-- Where a path leads, link by link.
--
--   leading.places(files, path) -> the places whose change can make `path` another file: each link on the way, also those that are directories, and at last what it leads to, which may not be there. Each as directory and name, the
--     directory without links. files: has is_link and read_link, as files.on_disk
--   leading.watched(files, path) -> the places to follow so as to notice every change of what `path` leads to: those of `places` whose directory exists, and the directories above them, as those can be missing or be replaced.
--     The ones above are included as far up as the person can write, as others don't change them; is_above: it's one of those. files: also has can_write and kind
local M = {}

--: Place = { directory = String, name = String }
--: Files = { is_link = Function({ String }, { Boolean }), read_link = Function({ String }, { Optional(String), Optional(String) }) }

-- As Linux has it, for links that lead to themselves.
local MOST_LINKS = 40

function M.places(files, path)
	--: is(files, Files); is(path, String)
	local out, rest, at, count = {}, {}, "", 0 --: is(out, List(Place)); is(rest, List(String))
	-- The names still to go, the next one at the end.
	local function add(names)
		--: is(names, String)
		local all = {} --: is(all, List(String))
		for one in names:gmatch("[^/]+") do all[#all + 1] = one end
		for i = #all, 1, -1 do rest[#rest + 1] = all[i] or "" end
	end
	add(path)
	while #rest > 0 do
		local name = table.remove(rest) or ""
		if name == "." then continue end
		if name == ".." then
			at = at:match("^(.*)/") or ""
			continue
		end
		local here = at .. "/" .. name
		local leads_to = count < MOST_LINKS and files.is_link(here) and files.read_link(here) or nil
		if leads_to or #rest == 0 then out[#out + 1] = { directory = at == "" and "/" or at, name = name } end
		if leads_to then
			count = count + 1
			if leads_to:sub(1, 1) == "/" then at = "" end
			add(leads_to)
		else at = here end
	end
	return out
end
--: is_function(M.places, { Files, String }, { List(Place) })

--: Watched = { directory = String, name = String, is_above = Boolean }
--: WatchedFiles = { is_link = Function({ String }, { Boolean }), read_link = Function({ String }, { Optional(String), Optional(String) }), can_write = Function({ String }, { Boolean }), kind = Function({ String }, { Optional(String) }) }
--: extends(WatchedFiles, Files)

function M.watched(files, path)
	--: is(files, WatchedFiles); is(path, String)
	local out, known = {}, {} --: is(out, List(Watched)); is(known, Set(String))
	local function add(directory, name, is_above)
		--: is(directory, String); is(name, String); is(is_above, Boolean)
		local key = directory .. "\0" .. name
		if known[key] or files.kind(directory) ~= "dir" then return end
		known[key] = true
		out[#out + 1] = { directory = directory, name = name, is_above = is_above }
	end
	--: is_function(add, { String, String, Boolean }, {})
	for _, place in ipairs(M.places(files, path)) do
		add(place.directory, place.name, false)
		local at = place.directory
		while at ~= "/" do
			local above, name = at:match("^(.*)/([^/]+)$")
			if not above or not name then break end
			if above == "" then above = "/" end
			if files.kind(at) == "dir" and not files.can_write(above) then break end
			add(above, name, true)
			at = above
		end
	end
	return out
end
--: is_function(M.watched, { WatchedFiles, String }, { List(Watched) })

return M
