-- What dpkg has installed (Debian, Ubuntu and what comes from them), read from its own files without running it.
--
--   dpkg({ tools, disk, root, admin, states }) -> a source.Source. root: "" or a path that stands before all others, as dpkg's --root. admin: dpkg's folder, usually
--     "/var/lib/dpkg". states: apt's record of what was installed for another package, usually "/var/lib/apt/extended_states"
--
-- Read: `status` in the admin folder, which is in the format of control files (deb-control(5), Debian Policy 5.1: paragraphs of "Field: value" lines, a line that begins
-- with a space goes on with the one before). A package counts as installed where the third word of its Status is "installed" (dpkg(1), "Package states").
-- Installed-Size is in units of 1024 bytes (Policy 5.6.20). Whether a person asked for a package isn't dpkg's knowledge but apt's: a paragraph of the states file with
-- "Auto-Installed: 1" (apt-mark(8)); without that file nobody says. The files of a package are the lines of `info/NAME.list`, or `info/NAME:ARCH.list` (dpkg-query(1), -L).
-- Since when: the time of that .list file, which dpkg writes again whenever it unpacks the package; dpkg keeps no date of its own outside its log, so this is the last
-- unpacking, not the first.
local results = require("results")
local sources = require("software.software_source")

--: Options = {
--:   event_loop = results.EventLoop,
--:   disk = sources.Disk,
--:   root = String,
--:   admin = String,
--:   states = String,
--: }

-- The paragraphs of a control file, each as its fields; of a field that goes over several lines, the lines are joined by "\n".
local function paragraphs(text)
	--: is(text, String)
	--: returns(List(Map(String, String)))
	local all, now, last = {}, nil, nil --: is(all, List(Map(String, String))); is(now, Optional(Map(String, String))); is(last, Optional(String))
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		if line:find("^%s*$") then now, last = nil, nil
		elseif line:find("^[ \t]") then
			if now and last then now[last] = (now[last] or "") .. "\n" .. line:sub(2) end
		else
			local name, value = line:match("^([^:%s]+):%s*(.-)%s*$")
			if name and value then
				if not now then
					local place = #all + 1
					all[place] = {}
					now = all[place]
				end
				now[name], last = value, name
			end
		end
	end
	return all
end

return function(o)
	--: is(o, Options)
	local disk, admin = o.disk, o.root .. o.admin
	-- By path: the key of the one package that has it; "": several have it, as a folder that they share.
	local owners = nil --: is(owners, Optional(Map(String, String)))
	local lists = {} --: is(lists, Map(String, String))

	local function list_file(name, architecture)
		--: is(name, String); is(architecture, String)
		--: returns(String)
		local with = admin .. "/info/" .. name .. ":" .. architecture .. ".list"
		if disk.find_file_type(with) then return with end
		return admin .. "/info/" .. name .. ".list"
	end

	local function read()
		--: returns(Optional(List(sources.Package)), Optional(String))
		local text = disk.read_file(admin .. "/status")
		if not text then return nil, "can't read " .. admin .. "/status" end
		local automatic = nil --: is(automatic, Optional(Set(String)))
		local states = disk.read_file(o.root .. o.states)
		if states then
			local marked = {} --: is(marked, Set(String))
			for _, one in ipairs(paragraphs(states)) do
				local name = one.Package
				if name and one["Auto-Installed"] == "1" then marked[name .. ":" .. (one.Architecture or "")], marked[name] = true, true end
			end
			automatic = marked
		end
		local all, fields, by_name = {}, {}, {} --: is(all, List(sources.Package)); is(fields, List(Map(String, String))); is(by_name, Map(String, String))
		lists = {}
		for _, one in ipairs(paragraphs(text)) do
			local name, state = one.Package, (one.Status or ""):match("(%S+)%s*$")
			if not name or state ~= "installed" then continue end
			local architecture = one.Architecture or ""
			local key = name .. ":" .. architecture
			local size, file = tonumber(one["Installed-Size"]), list_file(name, architecture)
			local is_requested = nil --: is(is_requested, Optional(Boolean))
			if automatic then is_requested = not (automatic[key] or automatic[name .. ":"]) end
			lists[key] = file
			by_name[name] = by_name[name] or key
			for provided in (one.Provides or ""):gmatch("[^,]+") do
				local virtual = provided:match("^%s*([^%s(:]+)")
				if virtual then by_name[virtual] = by_name[virtual] or key end
			end
			all[#all + 1] = { key = key, name = name, version = one.Version, about = (one.Description or ""):match("^[^\n]+"), size_bytes = size and size * 1024 or nil,
				installed_unix_seconds = disk.read_modified_unix_seconds(file), is_requested = is_requested, is_request_guessed = nil, origin = nil, folders = {}, settings = nil, needs = {}, program = nil, entry = nil }
			fields[#all] = one
		end
		for i, package in ipairs(all) do
			local one, has = fields[i], {} --: is(has, Set(String))
			if not one then continue end
			-- Of "a | b" the first that is installed counts; a version in brackets and an architecture after ":" say nothing about which package it is.
			for needed in ((one["Pre-Depends"] or "") .. "," .. (one.Depends or "")):gmatch("[^,]+") do
				for choice in needed:gmatch("[^|]+") do
					local name = choice:match("^%s*([^%s(:]+)")
					local key = name and by_name[name]
					if key and key ~= package.key then
						if not has[key] then package.needs[#package.needs + 1], has[key] = key, true end
						break
					end
				end
			end
		end
		owners = nil
		return all, nil
	end

	local own = { id = "dpkg", name = "dpkg", list = function(told)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(sources.Package))))
		local all, why = read()
		if not all then return results.deliver_later(o.event_loop, told, results.failed(why or "")) end
		return results.deliver_later(o.event_loop, told, results.success_with_data_losses(all, {}))
	end, find_owner = function(path)
		--: is(path, String)
		local known = owners
		if not known then
			local new = {} --: is(new, Map(String, String))
			for key, file in pairs(lists) do
				for line in (disk.read_file(file) or ""):gmatch("[^\n]+") do
					local before = new[line]
					if not before then new[line] = key elseif before ~= key then new[line] = "" end
				end
			end
			known, owners = new, new
		end
		local inside = path:sub(1, #o.root) == o.root and path:sub(#o.root + 1) or path
		local key = known[inside]
		return key ~= "" and key or nil
	end, list_updates = nil,
		-- apt(8), dpkg(1): changes are made as root.
		install = { privileges = true, declaration = nil, restart = nil }, remove = { privileges = true, declaration = nil, restart = nil }, update = { privileges = true, declaration = nil, restart = nil } }
	--: is(own, sources.Source)
	return own
end
