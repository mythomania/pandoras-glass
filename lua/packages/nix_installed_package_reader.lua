-- Implements packages.installed_package_reader for what one Nix root has installed: a NixOS system or a profile, read from the store and the store's database
-- without running nix and without evaluating anything.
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
local coroutine_tasks = require("coroutine_tasks")
local delay_timers = require("timers.delay_timer")
local failures = require("failures")
local installed_package_readers = require("packages.installed_package_reader")
local json = require("web.json")
local reader_support = require("packages.installed_package_reader_support")
local restricted_file_readers = require("files.restricted_file_reader")
local results = require("results")
--: local sqlite = require("tables.sqlite")

local M = {}

-- restricted_file_reader: has to read the store and the links that lead to installed_top_path and environment_path.
-- nix_database_client: of the store's database, usually "/nix/var/nix/db/db.sqlite", that only reads.
-- system_root_path: "" or a path that stands before the paths that the database records. nix_store_path: usually "/nix/store", as the database has it.
-- installed_top_path: what is installed is this path's closure: "/run/current-system", or a profile's link such as "~/.nix-profile". It includes the system root
--   where it's the system's, and so does environment_path.
-- environment_path: the path under which the packages lie that were asked for, such as "/run/current-system/sw"; nil: installed_top_path is a profile,
--   whose manifest names them.
-- find_configured_package_names(built_unix_seconds): the names of the packages that were asked for where that is written down
--   (packages.nixos_configuration_package_names), in lower case, given when the top came into the store; nil, or it gives nil: nothing says.
-- default_package_origin_name: where its packages come from, for display.
--: NixInstalledPackageReaderDependencies = {
--:   restricted_file_reader = restricted_file_readers.RestrictedFileReader, delay_timer = delay_timers.DelayTimer, reader_package_manager_name = String, system_root_path = String,
--:   nix_database_client = sqlite.DatabaseClient, nix_store_path = String, installed_top_path = String, environment_path = Optional(String),
--:   find_configured_package_names = Optional(Function({ Optional(Number) }, { Optional(Set(String)) })), default_package_origin_name = String,
--: }
--: extends(NixInstalledPackageReaderDependencies, restricted_file_readers.RestrictedFileReaderDependency)
--: extends(NixInstalledPackageReaderDependencies, delay_timers.DelayTimerDependency)
--: extends(NixInstalledPackageReaderDependencies, reader_support.PackageManagerNameDependency)
--: extends(NixInstalledPackageReaderDependencies, reader_support.SystemRootPathDependency)
--: is_data_type(NixInstalledPackageReaderDependencies)
-- One path of the closure. refs: the numbers of the paths that it refers to
--: StorePathRecord = {
--:   store_path = String,
--:   content_size_bytes = Optional(Number),
--:   store_registration_unix_seconds = Optional(Number),
--:   referenced_path_numbers = List(Number),
--: }
--: ClosureQueryOutcome = { closure_query_error = Optional(results.ErrorResult), closure_answers = Optional(List(sqlite.Answer)) }

-- The names that nixpkgs gives outputs other than the first (nixpkgs manual, "Multiple-output packages").
local OUTPUTS = { bin = true, dev = true, lib = true, man = true, doc = true, info = true, devdoc = true, static = true, debug = true, terminfo = true, data = true, dist = true, out = true }
--: is(OUTPUTS, Set(String))
-- How deep environments in environments are followed, and how many entries of a folder are looked at to tell an environment.
local DEEPEST, LOOKED_AT = 4, 16

local function quoted(text)
	--: is(text, String)
	--: returns(String)
	return "'" .. text:gsub("'", "''") .. "'"
end

-- "firefox-128.0.3-man" -> "firefox", "128.0.3", "man".
local function named(rest)
	--: is(rest, String)
	--: returns(String, Optional(String), Optional(String))
	local output = rest:match("%-(%a+)$")
	local base = output and OUTPUTS[output] and rest:sub(1, -#output - 2) or rest
	if base == rest then output = nil end
	local from = base:find("%-%d")
	if not from then return base, nil, output end
	return base:sub(1, from - 1), base:sub(from + 1), output
end

function M.create_nix_installed_package_reader(dependencies)
	--: is(dependencies, NixInstalledPackageReaderDependencies)
	--: returns(installed_package_readers.InstalledPackageReader)
	local restricted_file_reader, root, store = dependencies.restricted_file_reader, dependencies.system_root_path, dependencies.nix_store_path
	local owner_ids = {} --: is(owner_ids, Map(String, String))
	local has_listed = false

	local function without_root(path)
		--: is(path, String)
		--: returns(String)
		return path:sub(1, #root) == root and path:sub(#root + 1) or path
	end

	-- The path in the store that a path leads to, without the root; nil: none.
	local function stored(path)
		--: is(path, String)
		--: returns(Optional(String))
		local real = restricted_file_reader.resolve_path_links(path)
		if not real then return nil end
		local inside = without_root(real)
		local name = inside:sub(1, #store + 1) == store .. "/" and inside:sub(#store + 2):match("^[^/]+")
		return name and store .. "/" .. name or nil
	end

	local function is_directory(path)
		--: is(path, String)
		--: returns(Boolean)
		local status = restricted_file_reader.find_restricted_file_status(path)
		return status ~= nil and status.is_restricted_path_directory
	end

	local function list_names(path)
		--: is(path, String)
		--: returns(List(String))
		return restricted_file_reader.list_directory_entry_names(path) or {}
	end

	-- Whether this is a link that leads out of the directory `of`.
	local function leads_out(at, of)
		--: is(at, String); is(of, String)
		--: returns(Boolean)
		local real, resolve_error = restricted_file_reader.resolve_path_links(at)
		-- A link to where this reader may not read leads out too.
		if not real then return resolve_error ~= nil and resolve_error.discriminator == "permission denied" end
		return real ~= at and real:sub(1, #of + 1) ~= of .. "/"
	end
	local function is_environment(path)
		--: is(path, String)
		--: returns(Boolean)
		local full = root .. path
		local is_any = false
		for _, name in ipairs(list_names(full)) do
			local at = full .. "/" .. name
			if leads_out(at, full) then is_any = true
			elseif is_directory(at) then
				for i, inner in ipairs(list_names(at)) do
					if i > LOOKED_AT then break end
					local below = at .. "/" .. inner
					if leads_out(below, full) then is_any = true elseif not is_directory(below) then return false end
				end
			else return false end
		end
		return is_any
	end

	-- What a profile's manifest names, each with where it's from.
	local function elements_of(top)
		--: is(top, String)
		--: returns(List(String), Map(String, String))
		local paths, from = {}, {} --: is(paths, List(String)); is(from, Map(String, String))
		local text = restricted_file_reader.read_restricted_file_bytes(root .. top .. "/manifest.json")
		local read = text and json.parse(text)
		local elements = type(read) == "table" and read.discriminator == "object" and read.fields.elements or nil
		if type(elements) == "table" and elements.discriminator ~= "null" then
			local all = {} --: is(all, List(json.Json))
			-- Version 3 has them by name, the ones before as a list.
			if elements.discriminator == "object" then for _, one in pairs(elements.fields) do all[#all + 1] = one end
			else for _, one in ipairs(elements.items) do all[#all + 1] = one end end
			for _, one in ipairs(all) do
				if type(one) ~= "table" or one.discriminator ~= "object" then continue end
				local address, attribute, list = one.fields.originalUrl, one.fields.attrPath, one.fields.storePaths
				for _, path in ipairs(type(list) == "table" and list.discriminator == "list" and list.items or {}) do
					if type(path) ~= "string" then continue end
					paths[#paths + 1] = path
					if type(address) == "string" then from[path] = type(attribute) == "string" and address .. "#" .. attribute or address end
				end
			end
			return paths, from
		end
		for path in (restricted_file_reader.read_restricted_file_bytes(root .. top .. "/manifest.nix") or ""):gmatch('outPath = "([^"]+)"') do paths[#paths + 1] = path end
		return paths, from
	end

	local function packages_of(top, paths, by_path)
		--: is(top, String); is(paths, Map(Number, StorePathRecord)); is(by_path, Map(String, Number))
		--: returns(List(installed_package_readers.InstalledPackage))
		local asked, environments, from = {}, { [top] = true }, {} --: is(asked, Set(String)); is(environments, Set(String)); is(from, Map(String, String))
		-- What a manifest lists itself, not through an environment.
		local recorded = {} --: is(recorded, Set(String))
		local top_path = paths[by_path[top] or -1]
		local find_names = dependencies.find_configured_package_names
		local named_now = find_names and find_names(top_path and top_path.store_registration_unix_seconds or nil) or nil
		local expand = function(_, _) end --: is(expand, Function({ String, Number }, {}))
		expand = function(path, depth)
			local own = paths[by_path[path] or -1]
			if not own or environments[path] or asked[path] then return end
			if depth < DEEPEST and is_environment(path) then
				environments[path] = true
				for _, number in ipairs(own.referenced_path_numbers) do
					local member = paths[number]
					if member and member.store_path ~= path then expand(member.store_path, depth + 1) end
				end
			else asked[path] = true end
		end
		local environment = dependencies.environment_path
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
			local path = own.store_path
			if environments[path] or not is_directory(root .. path) then continue end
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

		local packages = {} --: is(packages, List(installed_package_readers.InstalledPackage))
		owner_ids = {}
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
				folders[#folders + 1], owner_ids[path] = root .. path, key
				size = size + (own.content_size_bytes or 0)
				local time = own.store_registration_unix_seconds
				if time and (not registered or time > registered) then registered = time end
				if asked[path] then is_requested = true end
				if recorded[path] then is_certain = true end
				origin = origin or from[path]
				for _, number in ipairs(own.referenced_path_numbers) do
					local other = paths[number]
					local needed = other and main_of[other.store_path]
					if needed and not has[needed] then needs[#needs + 1], has[needed] = needed:sub(#store + 2), true end
				end
			end
			local reason = "dependency" --: is(reason, installed_package_readers.PackageInstallationReason)
			if is_requested or is_certain then reason = "requested" end
			packages[#packages + 1] = { installed_package_id = key, package_name = name, installed_package_version = version, package_summary = nil, installed_package_size_bytes = size > 0 and size or nil,
				package_installed_at_unix_seconds = registered, package_installation_reason = reason, is_installation_reason_guessed = is_requested and not is_certain,
				package_origin_name = origin or dependencies.default_package_origin_name, package_paths = folders, package_settings_directory_path = nil, required_package_ids = needs,
				launched_program_path = nil, package_desktop_entry_path = nil }
		end
		return packages
	end

	local function find_state_id()
		--: returns(String, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		local real, resolve_error = restricted_file_reader.resolve_path_links(dependencies.installed_top_path)
		if not real then return nil, reader_support.convert_file_read_error(resolve_error, dependencies.installed_top_path) end
		-- A store path never changes, so what is installed is another exactly when the top leads to another one.
		return real, nil
	end

	local function query_database(statements)
		--: is(statements, List(String))
		--: returns(ClosureQueryOutcome)
		return coroutine_tasks.await(function(continue)
			--: is(continue, Function({ ClosureQueryOutcome }, {}))
			dependencies.nix_database_client.ask("long", statements, results.create_operation_sequence(), function(trouble) continue({ closure_query_error = trouble, closure_answers = nil }) end,
				function(answers) continue({ closure_query_error = nil, closure_answers = answers }) end)
		end)
	end

	local function list_installed_packages()
		--: returns(installed_package_readers.InstalledPackageList, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		local state_id, state_error = find_state_id()
		if not state_id then return nil, state_error end
		local top = stored(dependencies.installed_top_path)
		if not top then return nil, { discriminator = "request rejected", rejection_message = dependencies.installed_top_path .. " doesn't lead into the store" } end
		local closure = "WITH RECURSIVE closure(id) AS (SELECT id FROM ValidPaths WHERE path = " .. quoted(top) .. " UNION SELECT reference FROM Refs JOIN closure ON referrer = closure.id) "
		local outcome = query_database({ closure .. "SELECT v.id, v.path, v.narSize, v.registrationTime FROM ValidPaths v JOIN closure c ON v.id = c.id",
			closure .. "SELECT referrer, reference FROM Refs JOIN closure ON referrer = closure.id" })
		local answers, trouble = outcome.closure_answers, outcome.closure_query_error
		if not answers then
			if trouble and trouble.discriminator == "not now" then return nil, failures.service_unavailable end
			return nil, { discriminator = "request rejected", rejection_message = trouble and results.error_message_from_result(trouble) or "the Nix database gave no answer" }
		end
		local paths, by_path = {}, {} --: is(paths, Map(Number, StorePathRecord)); is(by_path, Map(String, Number))
		local rows, edges = answers[1], answers[2]
		while rows do
			local row = rows.next()
			if not row then break end
			local number, path, size, registered = row[1], row[2], row[3], row[4]
			if type(number) == "number" and type(path) == "string" then
				paths[number], by_path[path] = { store_path = path, content_size_bytes = type(size) == "number" and size or nil, store_registration_unix_seconds = type(registered) == "number" and registered or nil, referenced_path_numbers = {} }, number
			end
		end
		while edges do
			local row = edges.next()
			if not row then break end
			local from, to = row[1], row[2]
			local own = type(from) == "number" and paths[from] or nil
			if own and type(to) == "number" and to ~= from then own.referenced_path_numbers[#own.referenced_path_numbers + 1] = to end
		end
		if not by_path[top] then return nil, { discriminator = "request rejected", rejection_message = "the Nix database doesn't have " .. top } end
		local packages = packages_of(top, paths, by_path)
		has_listed = true
		local list = { installed_packages = packages, installed_packages_state_id = state_id, unreadable_package_losses = {} } --: is(list, installed_package_readers.InstalledPackageList)
		return list, nil
	end

	return {
		package_manager_name = dependencies.reader_package_manager_name,
		list_installed_packages = list_installed_packages,
		find_package_ids_by_owned_path = function(owned_file_paths)
			--: is(owned_file_paths, List(String))
			if not has_listed then
				local list, list_error = list_installed_packages()
				if not list then return nil, list_error end
			end
			local found = {} --: is(found, Map(String, String))
			for _, owned_path in ipairs(owned_file_paths) do
				local inside = without_root(owned_path)
				local name = inside:sub(1, #store + 1) == store .. "/" and inside:sub(#store + 2):match("^[^/]+")
				if name then found[owned_path] = owner_ids[store .. "/" .. name] end
			end
			return found, nil
		end,
		await_installed_packages_change = function(known_state_id)
			--: is(known_state_id, String)
			return reader_support.await_state_id_change(dependencies.delay_timer, find_state_id, known_state_id)
		end,
	}
end

return M
