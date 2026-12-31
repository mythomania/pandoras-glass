-- What pacman has installed (Arch Linux and what comes from it), read from its local database without running it.
--
--   pacman({ tools, disk, root, database }) -> a source.Source. root: "" or a path that stands before all others, as pacman's --root. database: usually "/var/lib/pacman"
--
-- Read: `local/NAME-VERSION/desc` and `local/NAME-VERSION/files` in the database folder. Both are texts of sections: a line "%NAME%", then its values, one per line, then an
-- empty line (libalpm's be_local.c writes and reads them; alpm-local-db(7) of newer pacman documents the layout). %SIZE% is in bytes, %INSTALLDATE% in seconds since 1970,
-- %REASON% is 1 for a package that was installed for another one and missing or 0 for one that was asked for (pacman(8), --asdeps and --asexplicit).
-- %DEPENDS% names a package or something that one provides, with an optional version after "<", ">" or "=". %FILES% in `files` has the paths without the first "/";
-- those of folders end with "/".
local results = require("results")
local sources = require("software.software_source")

--: Options = {
--:   event_loop = results.EventLoop,
--:   disk = sources.Disk,
--:   root = String,
--:   database = String,
--: }

-- The sections of a desc or files text, each as the list of its lines.
local function sections(text)
	--: is(text, String)
	--: returns(Map(String, List(String)))
	local all, now = {}, nil --: is(all, Map(String, List(String))); is(now, Optional(List(String)))
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local name = line:match("^%%(.+)%%$")
		if name then
			all[name] = {}
			now = all[name]
		elseif line == "" then now = nil
		elseif now then now[#now + 1] = line end
	end
	return all
end

return function(o)
	--: is(o, Options)
	local disk, place = o.disk, o.root .. o.database .. "/local"
	local owners = nil --: is(owners, Optional(Map(String, String)))
	local folders = {} --: is(folders, Map(String, String))

	local function first(all, name)
		--: is(all, Map(String, List(String))); is(name, String)
		--: returns(Optional(String))
		local lines = all[name]
		return lines and lines[1] or nil
	end

	local function read()
		--: returns(Optional(List(sources.Package)), List(results.DataLoss), Optional(String))
		local names = disk.list(place)
		if not names then return nil, {}, "can't read " .. place end
		local all, read_all, by_name, losses = {}, {}, {}, {}
		--: is(all, List(sources.Package)); is(read_all, List(Map(String, List(String)))); is(by_name, Map(String, String)); is(losses, List(results.DataLoss))
		folders = {}
		table.sort(names)
		for _, folder in ipairs(names) do
			if disk.find_file_type(place .. "/" .. folder) ~= "dir" then continue end
			local text = disk.read_file(place .. "/" .. folder .. "/desc")
			local one = text and sections(text)
			local name = one and first(one, "NAME")
			if not one or not name then
				losses[#losses + 1] = { lost_item_description = folder, identifying_content = nil, reason = "it has no readable desc file", changes_missing_since_unix_seconds = nil }
				continue
			end
			local reason = first(one, "REASON")
			folders[name] = place .. "/" .. folder
			by_name[name] = name
			for _, provided in ipairs(one.PROVIDES or {}) do
				local virtual = provided:match("^[^<>=]+")
				if virtual then by_name[virtual] = by_name[virtual] or name end
			end
			all[#all + 1] = { key = name, name = name, version = first(one, "VERSION"), about = first(one, "DESC"), size_bytes = tonumber(first(one, "SIZE") or ""),
				installed_unix_seconds = tonumber(first(one, "INSTALLDATE") or ""), is_requested = reason ~= "1", is_request_guessed = nil, origin = first(one, "PACKAGER"), folders = {}, settings = nil, needs = {},
				program = nil, entry = nil }
			read_all[#all] = one
		end
		for i, package in ipairs(all) do
			local one, has = read_all[i], {} --: is(has, Set(String))
			for _, needed in ipairs(one and one.DEPENDS or {}) do
				local key = by_name[needed:match("^[^<>=]+") or ""]
				if key and key ~= package.key and not has[key] then package.needs[#package.needs + 1], has[key] = key, true end
			end
		end
		owners = nil
		return all, losses, nil
	end

	local own = { id = "pacman", name = "pacman", list = function(told)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(sources.Package))))
		local all, losses, why = read()
		if not all then return results.deliver_later(o.event_loop, told, results.failed(why or "")) end
		return results.deliver_later(o.event_loop, told, results.success_with_data_losses(all, losses))
	end, find_owner = function(path)
		--: is(path, String)
		local known = owners
		if not known then
			local new = {} --: is(new, Map(String, String))
			for key, folder in pairs(folders) do
				for _, line in ipairs(sections(disk.read_file(folder .. "/files") or "").FILES or {}) do
					-- A folder belongs to every package that puts something into it.
					if line:sub(-1) ~= "/" then new["/" .. line] = key end
				end
			end
			known, owners = new, new
		end
		return known[path:sub(1, #o.root) == o.root and path:sub(#o.root + 1) or path]
	end, list_updates = nil,
		-- pacman(8): changes are made as root.
		install = { privileges = true, declaration = nil, restart = nil }, remove = { privileges = true, declaration = nil, restart = nil }, update = { privileges = true, declaration = nil, restart = nil } }
	--: is(own, sources.Source)
	return own
end
