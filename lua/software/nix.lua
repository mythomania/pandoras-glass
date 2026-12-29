-- What one Nix root has installed: a NixOS system or a profile, read from the store and the store's database without running nix and without evaluating anything.
--
--   nix({ tools, disk, ask, id, name, root, store, top, environment, named, origin, install, remove, update }) -> a source.Source
--     ask: the store's database, usually "/nix/var/nix/db/db.sqlite", as a tables.sqlite Asking that only reads. root: "" or a path that stands before all others
--     store: usually "/nix/store". top: what is installed is this path's closure: "/run/current-system", or a profile's link such as "~/.nix-profile"
--     environment: the path under which the packages lie that were asked for, such as "/run/current-system/sw"; nil: `top` is a profile, whose manifest names them
--     top and environment are paths of this computer as they are, so with the root before them where they are the system's
--     named(built_unix_seconds) -> the names of the packages that were asked for where that is written down (software.nixos_configuration), in lower case,
--       given when `top` came into the store; nil, or it gives nil: nothing says
--     origin: where its packages come from, for people. install, remove, update: as source.Source has them, as they differ between a system and a profile
--
-- Read:
--   the store's database (nix's src/libstore/schema.sql): ValidPaths (id, path, registrationTime, narSize) and Refs (referrer, reference). The closure of `top` is every
--     path reached through Refs. narSize is the size of a path's content in Nix's archive format, close to what it takes on a disk without deduplication.
--     registrationTime is when the path came into this store (built or fetched), not when it was added to the system or profile, which nothing records
--   a profile's `manifest.json` (nix profile: `elements`, each with `storePaths` and where it's from) or `manifest.nix` (nix-env: only `outPath = "..."` is taken)
--   folders of the store, to tell an environment from a package and a folder from a single file
-- A path's name is what follows the hash and "-". Its version begins at the first "-" that a digit follows (the rule of Nix's builtins.parseDrvName).
--
-- Asked for (is_requested), from the most certain:
--   what a profile's manifest lists, and a package whose name `named` has: not a guess
--   what the environment links to directly, otherwise: a guess (is_request_guessed). An environment (buildEnv: every entry a link into other store paths, or a
--     folder of such) that is linked to counts as its members, so a profile that home-manager fills gives its packages. NixOS modules and defaults put packages
--     there that nobody typed; they count too
-- Other guesses, as the store doesn't record these:
--   Outputs: a path named as another with "-" and an output's usual name ("-man", "-dev", "-lib") after it belongs to that one package, if exactly one such path is
--     in the closure.
--   Not software: paths that are single files (units, scripts, patches) are left out.
local json = require("web.json")
local results = require("results")
local sources = require("software.source")
local sqlite = require("tables.sqlite")

--: Options = {
--:   tools = results.Tools,
--:   disk = sources.Disk,
--:   ask = sqlite.Asking,
--:   id = String,
--:   name = String,
--:   root = String,
--:   store = String,
--:   top = String,
--:   environment = Optional(String),
--:   named = Optional(Function({ Optional(Number) }, { Optional(Set(String)) })),
--:   origin = String,
--:   install = Optional(sources.Need),
--:   remove = Optional(sources.Need),
--:   update = Optional(sources.Need),
--: }
-- One path of the closure. refs: the numbers of the paths that it refers to
--: Path = {
--:   path = String,
--:   size = Optional(Number),
--:   registered = Optional(Number),
--:   refs = List(Number),
--: }

-- The names that nixpkgs gives outputs other than the first (nixpkgs manual, "Multiple-output packages").
local OUTPUTS = { bin = true, dev = true, lib = true, man = true, doc = true, info = true, devdoc = true, static = true, debug = true, terminfo = true, data = true, dist = true, out = true }
--: is(OUTPUTS, Set(String))
-- How deep environments in environments are followed, and how many entries of a folder are looked at to tell an environment.
local DEEPEST, LOOKED_AT = 4, 16

local function quoted(text)
	--: is(text, String)
	return "'" .. text:gsub("'", "''") .. "'"
end
--: is_function(quoted, { String }, { String })

-- "firefox-128.0.3-man" -> "firefox", "128.0.3", "man".
local function named(rest)
	--: is(rest, String)
	local output = rest:match("%-(%a+)$")
	local base = output and OUTPUTS[output] and rest:sub(1, -#output - 2) or rest
	if base == rest then output = nil end
	local from = base:find("%-%d")
	if not from then return base, nil, output end
	return base:sub(1, from - 1), base:sub(from + 1), output
end
--: is_function(named, { String }, { String, Optional(String), Optional(String) })

return function(o)
	--: is(o, Options)
	local disk, root, store = o.disk, o.root, o.store
	local owners = {} --: is(owners, Map(String, String))

	-- The path in the store that a path leads to, without the root; nil: none.
	local function stored(path)
		--: is(path, String)
		local real = disk.real(path)
		local inside = real and real:sub(1, #root) == root and real:sub(#root + 1) or real
		local name = inside and inside:sub(1, #store + 1) == store .. "/" and inside:sub(#store + 2):match("^[^/]+")
		return name and store .. "/" .. name or nil
	end
	--: is_function(stored, { String }, { Optional(String) })

	local function leads_out(at, of)
		--: is(at, String); is(of, String)
		local real = disk.real(at)
		return real ~= nil and real ~= at and real:sub(1, #of + 1) ~= of .. "/"
	end
	--: is_function(leads_out, { String, String }, { Boolean })
	local function is_environment(path)
		--: is(path, String)
		local full = root .. path
		local is_any = false
		for _, name in ipairs(disk.list(full) or {}) do
			local at = full .. "/" .. name
			if leads_out(at, full) then is_any = true
			elseif disk.kind(at) == "dir" then
				for i, inner in ipairs(disk.list(at) or {}) do
					if i > LOOKED_AT then break end
					local below = at .. "/" .. inner
					if leads_out(below, full) then is_any = true elseif disk.kind(below) ~= "dir" then return false end
				end
			else return false end
		end
		return is_any
	end
	--: is_function(is_environment, { String }, { Boolean })

	-- What a profile's manifest names, each with where it's from.
	local function elements_of(top)
		--: is(top, String)
		local paths, from = {}, {} --: is(paths, List(String)); is(from, Map(String, String))
		local text = disk.read_file(root .. top .. "/manifest.json")
		local read = text and json.read(text)
		local elements = type(read) == "table" and read.is == "object" and read.fields.elements or nil
		if type(elements) == "table" and elements.is ~= "null" then
			local all = {} --: is(all, List(json.Json))
			-- Version 3 has them by name, the ones before as a list.
			if elements.is == "object" then for _, one in pairs(elements.fields) do all[#all + 1] = one end
			else for _, one in ipairs(elements.items) do all[#all + 1] = one end end
			for _, one in ipairs(all) do
				if type(one) ~= "table" or one.is ~= "object" then continue end
				local address, attribute, list = one.fields.originalUrl, one.fields.attrPath, one.fields.storePaths
				for _, path in ipairs(type(list) == "table" and list.is == "list" and list.items or {}) do
					if type(path) ~= "string" then continue end
					paths[#paths + 1] = path
					if type(address) == "string" then from[path] = type(attribute) == "string" and address .. "#" .. attribute or address end
				end
			end
			return paths, from
		end
		for path in (disk.read_file(root .. top .. "/manifest.nix") or ""):gmatch('outPath = "([^"]+)"') do paths[#paths + 1] = path end
		return paths, from
	end
	--: is_function(elements_of, { String }, { List(String), Map(String, String) })

	local function packages_of(top, paths, by_path)
		--: is(top, String); is(paths, Map(Number, Path)); is(by_path, Map(String, Number))
		local asked, environments, from = {}, { [top] = true }, {} --: is(asked, Set(String)); is(environments, Set(String)); is(from, Map(String, String))
		-- What a manifest lists itself, not through an environment.
		local recorded = {} --: is(recorded, Set(String))
		local top_path = paths[by_path[top] or -1]
		local named_now = o.named and o.named(top_path and top_path.registered or nil) or nil
		local expand = function(_, _) end --: is(expand, Function({ String, Number }, {}))
		expand = function(path, depth)
			local own = paths[by_path[path] or -1]
			if not own or environments[path] or asked[path] then return end
			if depth < DEEPEST and is_environment(path) then
				environments[path] = true
				for _, number in ipairs(own.refs) do
					local member = paths[number]
					if member and member.path ~= path then expand(member.path, depth + 1) end
				end
			else asked[path] = true end
		end
		local environment = o.environment
		if environment then
			local path = stored(environment)
			if path then expand(path, 0) end
		else
			local listed, origins = elements_of(top)
			from = origins
			for _, path in ipairs(listed) do
				expand(path, 1)
				if asked[path] then recorded[path] = true end
			end
		end

		-- Members by the name without an output; a path with an output's name joins the one base path that there is.
		local bases, rests = {}, {} --: is(bases, Map(String, List(String))); is(rests, Map(String, String))
		local all = {} --: is(all, List(String))
		for _, own in pairs(paths) do
			local path = own.path
			if environments[path] or disk.kind(root .. path) ~= "dir" then continue end
			local rest = path:sub(#store + 2):match("^[^-]*%-(.+)$")
			if not rest then continue end
			all[#all + 1], rests[path] = path, rest
			local name, version, output = named(rest)
			if not output then
				local whole = name .. (version and "-" .. version or "")
				local same = bases[whole] or {}
				same[#same + 1], bases[whole] = path, same
			end
		end
		table.sort(all)
		local main_of, members = {}, {} --: is(main_of, Map(String, String)); is(members, Map(String, List(String)))
		for _, path in ipairs(all) do
			local name, version, output = named(rests[path] or "")
			local same = output and bases[name .. (version and "-" .. version or "")] or nil
			local main = same and #same == 1 and same[1] or path
			main_of[path] = main
			local group = members[main] or {}
			group[#group + 1], members[main] = path, group
		end

		local packages = {} --: is(packages, List(sources.Package))
		owners = {}
		for _, main in ipairs(all) do
			local group = members[main]
			if main_of[main] ~= main or not group then continue end
			local name, version = named(rests[main] or "")
			local key = main:sub(#store + 2)
			local size, registered, is_requested, origin = 0, nil, false, nil --: is(registered, Optional(Number)); is(origin, Optional(String))
			local is_certain = named_now ~= nil and named_now[name:lower()] == true
			local folders, needs, has = {}, {}, { [main] = true } --: is(folders, List(String)); is(needs, List(String)); is(has, Set(String))
			for _, path in ipairs(group) do
				local own = paths[by_path[path] or -1]
				if not own then continue end
				folders[#folders + 1], owners[path] = root .. path, key
				size = size + (own.size or 0)
				local time = own.registered
				if time and (not registered or time > registered) then registered = time end
				if asked[path] then is_requested = true end
				if recorded[path] then is_certain = true end
				origin = origin or from[path]
				for _, number in ipairs(own.refs) do
					local other = paths[number]
					local needed = other and main_of[other.path]
					if needed and not has[needed] then needs[#needs + 1], has[needed] = needed:sub(#store + 2), true end
				end
			end
			packages[#packages + 1] = { key = key, name = name, version = version, about = nil, size_bytes = size > 0 and size or nil, installed_unix_seconds = registered, is_requested = is_requested or is_certain,
				is_request_guessed = is_requested and not is_certain or nil, origin = origin or o.origin, folders = folders, settings = nil, needs = needs, program = nil, entry = nil }
		end
		return packages
	end
	--: is_function(packages_of, { String, Map(Number, Path), Map(String, Number) }, { List(sources.Package) })

	local own = { id = o.id, name = o.name, list = function(told)
		--: is(told, results.Told(results.WithLosses(List(sources.Package))))
		local top = stored(o.top)
		if not top then return results.later(o.tools, told, results.failed("no " .. o.top)) end
		local steps = results.steps()
		local closure = "WITH RECURSIVE closure(id) AS (SELECT id FROM ValidPaths WHERE path = " .. quoted(top) .. " UNION SELECT reference FROM Refs JOIN closure ON referrer = closure.id) "
		o.ask.ask("long", { closure .. "SELECT v.id, v.path, v.narSize, v.registrationTime FROM ValidPaths v JOIN closure c ON v.id = c.id",
			closure .. "SELECT referrer, reference FROM Refs JOIN closure ON referrer = closure.id" }, steps, function(trouble) told(trouble) end, function(answers)
			local paths, by_path = {}, {} --: is(paths, Map(Number, Path)); is(by_path, Map(String, Number))
			local rows, edges = answers[1], answers[2]
			while rows do
				local row = rows.next()
				if not row then break end
				local number, path, size, registered = row[1], row[2], row[3], row[4]
				if type(number) == "number" and type(path) == "string" then
					paths[number], by_path[path] = { path = path, size = type(size) == "number" and size or nil, registered = type(registered) == "number" and registered or nil, refs = {} }, number
				end
			end
			while edges do
				local row = edges.next()
				if not row then break end
				local from, to = row[1], row[2]
				local own = type(from) == "number" and paths[from] or nil
				if own and type(to) == "number" and to ~= from then own.refs[#own.refs + 1] = to end
			end
			if not by_path[top] then return told(results.failed("the Nix database doesn't have " .. top)) end
			told(results.with_losses(packages_of(top, paths, by_path), {}))
		end)
		return steps.running
	end, find_owner = function(path)
		--: is(path, String)
		local inside = path:sub(1, #root) == root and path:sub(#root + 1) or path
		local name = inside:sub(1, #store + 1) == store .. "/" and inside:sub(#store + 2):match("^[^/]+")
		return name and owners[store .. "/" .. name] or nil
	end, list_updates = nil, install = o.install, remove = o.remove, update = o.update }
	--: is(own, sources.Source)
	return own
end
