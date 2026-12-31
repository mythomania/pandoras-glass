-- What apk has installed (Alpine Linux), read from its database without running it.
--
--   apk({ tools, disk, root, database, world }) -> a source.Source. root: "" or a path that stands before all others, as apk's --root. database: usually
--     "/lib/apk/db/installed". world: usually "/etc/apk/world"
--
-- Read: the installed database, paragraphs of lines "X:value" with an empty line between packages (Alpine wiki, "Apk spec", Installed Database V2): P the name, V the
-- version, T the description, U the project's address, I the installed size in bytes, t when it was built (not when it was installed, which apk doesn't keep), o the
-- package that it was built from, D what it needs and p what it provides, both separated by spaces, F a folder and R a file in the folder named last. A dependency can be
-- a package's name, "so:" and a library or "cmd:" and a command that some package provides, each with an optional version after "<", ">", "=" or "~"; one that begins
-- with "!" is a conflict. The world file has what a person asked for, one name per line with an optional version (apk-world(5)); everything else is there for those.
local results = require("results")
local sources = require("software.software_source")

--: Options = {
--:   event_loop = results.EventLoop,
--:   disk = sources.Disk,
--:   root = String,
--:   database = String,
--:   world = String,
--: }

return function(o)
	--: is(o, Options)
	local disk = o.disk
	local owners = {} --: is(owners, Map(String, String))

	local function read()
		--: returns(Optional(List(sources.Package)), Optional(String))
		local text = disk.read_file(o.root .. o.database)
		if not text then return nil, "can't read " .. o.root .. o.database end
		local requested = nil --: is(requested, Optional(Set(String)))
		local world = disk.read_file(o.root .. o.world)
		if world then
			local named = {} --: is(named, Set(String))
			for line in world:gmatch("[^\n]+") do
				local name = line:match("^%s*([^<>=~%s]+)")
				if name then named[name] = true end
			end
			requested = named
		end
		local all, needed, by_name = {}, {}, {} --: is(all, List(sources.Package)); is(needed, List(String)); is(by_name, Map(String, String))
		local now, folder = nil, "" --: is(now, Optional(sources.Package))
		owners = {}
		for line in (text .. "\n"):gmatch("([^\n]*)\n") do
			local field, value = line:sub(1, 1), line:sub(3)
			if line == "" then now = nil
			elseif field == "P" then
				local is_requested = nil --: is(is_requested, Optional(Boolean))
				if requested then is_requested = requested[value] == true end
				local new = { key = value, name = value, version = nil, about = nil, size_bytes = nil, installed_unix_seconds = nil, is_requested = is_requested, is_request_guessed = nil, origin = nil, folders = {},
					settings = nil, needs = {}, program = nil, entry = nil } --: is(new, sources.Package)
				local place = #all + 1
				all[place], needed[place], by_name[value] = new, "", value
				now = all[place]
			elseif not now then continue
			elseif field == "V" then now.version = value
			elseif field == "T" then now.about = value
			elseif field == "U" then now.origin = value
			elseif field == "I" then now.size_bytes = tonumber(value)
			elseif field == "D" then needed[#all] = value
			elseif field == "p" then
				for provided in value:gmatch("%S+") do
					local name = provided:match("^[^<>=~]+")
					if name then by_name[name] = by_name[name] or now.key end
				end
			elseif field == "F" then folder = value
			elseif field == "R" then owners["/" .. (folder ~= "" and folder .. "/" or "") .. value] = now.key end
		end
		for i, package in ipairs(all) do
			local has = {} --: is(has, Set(String))
			for one in (needed[i] or ""):gmatch("%S+") do
				local key = one:sub(1, 1) ~= "!" and by_name[one:match("^[^<>=~]+") or ""] or nil
				if key and key ~= package.key and not has[key] then package.needs[#package.needs + 1], has[key] = key, true end
			end
		end
		return all, nil
	end

	local own = { id = "apk", name = "apk", list = function(told)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(sources.Package))))
		local all, why = read()
		if not all then return results.deliver_later(o.event_loop, told, results.failed(why or "")) end
		return results.deliver_later(o.event_loop, told, results.success_with_data_losses(all, {}))
	end, find_owner = function(path)
		--: is(path, String)
		return owners[path:sub(1, #o.root) == o.root and path:sub(#o.root + 1) or path]
	end, list_updates = nil,
		-- apk(8): changes are made as root.
		install = { privileges = true, declaration = nil, restart = nil }, remove = { privileges = true, declaration = nil, restart = nil }, update = { privileges = true, declaration = nil, restart = nil } }
	--: is(own, sources.Source)
	return own
end
