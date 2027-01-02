-- The installed packages of all package managers as one list (packages.installed_software_rows), in which a program that several of them know is one row. The list
-- follows the changes that the readers notice.
--
-- How things are joined:
--   A desktop entry belongs to the package that its file belongs to (find_package_ids_by_owned_path of the file's path without links). That is the package manager's
--     own record.
--   A package of one reader whose launched_program_path belongs to a package of another reader is that package's launcher: it's no row, and its entry goes to that
--     package.
--   Packages of several readers with the same first path are one row with several sources, as a store path that a system and a profile both have.
--   A process belongs to the package that its program file belongs to. Guess: if that package was pulled in and exactly one requested package needs it directly,
--     the process also counts as that one's, as a browser that is started by a wrapper package.
--   Settings: what the reader says; else, as a guess, a directory in settings_parent_directory_paths named as the package or as its desktop entry.
local condition_variables = require("condition_variable")
local coroutine_tasks = require("coroutine_tasks")
local entries = require("programs.desktop_entry")
local installed_package_readers = require("packages.installed_package_reader")
--: local reader_support = require("packages.installed_package_reader_support")
local property = require("search.property")
local restricted_file_readers = require("files.restricted_file_reader")
local results = require("results")
local rows = require("packages.installed_software_rows")
local row_messages = require("packages.installed_software_row_messages")

local M = {}

--: local Operation = results.Operation
-- package_reader_key: tells the readers apart, and is part of the keys of rows, so it stays the same between runs.
--: ListedPackageReader = {
--:   package_reader_key = String,
--:   installed_package_reader = installed_package_readers.InstalledPackageReader,
--:   package_manager_change_requirements = rows.SoftwareChangeRequirements,
--: }
--: RunningSoftwareProcess = { process_row_key = String, running_process_name = String, program_file_path = String }
--: extends(RunningSoftwareProcess, rows.RunningProcessReference)
-- listed_package_readers: in the order in which they claim a file. restricted_file_reader: to read .desktop files and to find settings directories with.
-- desktop_entry_directory_paths: the directories of the desktop's menu, the first wins (XDG Base Directory Specification: "applications" in the data directories).
-- find_icon_file_path(icon_name): the path of the file of an icon that a desktop entry names, or nil. list_running_processes(): those that this person can see.
--: InstalledSoftwareListingDependencies = {
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }), restricted_file_reader = restricted_file_readers.RestrictedFileReader, desktop_entry_directory_paths = List(String),
--:   listing_event_loop = results.EventLoop,
--:   listed_package_readers = List(ListedPackageReader),
--:   find_icon_file_path = Function({ String }, { Optional(String) }),
--:   list_running_processes = Function({}, { List(RunningSoftwareProcess) }),
--:   settings_parent_directory_paths = List(String),
--: }
--: extends(InstalledSoftwareListingDependencies, condition_variables.ConditionVariableDependency)
--: extends(InstalledSoftwareListingDependencies, restricted_file_readers.RestrictedFileReaderDependency)
--: extends(InstalledSoftwareListingDependencies, reader_support.DesktopEntryDirectoryPathsDependency)
--: is_data_type(InstalledSoftwareListingDependencies)
--: ListedPackageReaderReference = { listed_package_reader = ListedPackageReader }
--: ReaderState = {
--:   listed_package_reader = ListedPackageReader,
--:   last_read_packages = List(installed_package_readers.InstalledPackage),
--:   last_read_state_id = String,
--:   reader_data_losses = List(results.DataLoss),
--: }
--: extends(ReaderState, ListedPackageReaderReference)
--: SoftwareMember = { listed_package_reader = ListedPackageReader, package = installed_package_readers.InstalledPackage }
--: extends(SoftwareMember, ListedPackageReaderReference)
-- One row. desktop_entry_ids: the names of its desktop entries' files without ".desktop". shown_entry_count: how many of them the menu shows
--: JoinedSoftware = {
--:   software_row_key = String, software_name = String,
--:   software_members = List(SoftwareMember),
--:   desktop_entry_ids = List(String),
--:   shown_entry_count = Number,
--:   icon_file_path = Optional(String),
--:   software_summary = Optional(String),
--:   required_joined_software = List(JoinedSoftware),
--:   dependent_joined_software = List(JoinedSoftware),
--:   software_installation_reason = Optional(installed_package_readers.PackageInstallationReason),
--:   is_software_installation_reason_guessed = Boolean,
--: }
--: extends(JoinedSoftware, rows.SoftwareReference)

-- A key is part of an address, so it has letters, digits, "." and "-" as they are, and every other byte as "_" and two digits.
local function encode_row_key(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[^%w.-]", function(one) return ("_%02x"):format(one:byte() or 0) end))
end
local function text_property(name, value)
	--: is(name, String); is(value, String)
	--: returns(property.TextProperty)
	local own = { discriminator = "text", name = name, text = value } --: is(own, property.TextProperty)
	return own
end
local function describe_read_error(read_error)
	--: is(read_error, installed_package_readers.InstalledPackageReadError)
	--: returns(String)
	if read_error.discriminator == "request rejected" and read_error.rejection_message ~= "" then return read_error.rejection_message end
	if read_error.discriminator == "permission denied" then return "permission denied" end
	if read_error.discriminator == "service unavailable" then return "it can't be reached now" end
	return "it couldn't be read"
end

function M.create_installed_software_listing(dependencies)
	--: is(dependencies, InstalledSoftwareListingDependencies)
	--: returns(rows.InstalledSoftwareListing)
	local restricted_file_reader = dependencies.restricted_file_reader
	local reader_states = {} --: is(reader_states, List(ReaderState))
	for i, listed_package_reader in ipairs(dependencies.listed_package_readers) do
		reader_states[i] = { listed_package_reader = listed_package_reader, last_read_packages = {}, last_read_state_id = "", reader_data_losses = {} }
	end
	local all_software, software_by_key, software_by_package = {}, {}, {} --: is(all_software, List(JoinedSoftware)); is(software_by_key, Map(String, JoinedSoftware)); is(software_by_package, Map(String, JoinedSoftware))
	local completed_read_count, is_busy, busy_end = 0, false, dependencies.create_condition_variable() --: is(completed_read_count, Number); is(is_busy, Boolean)
	-- The rows of a list as they were last, by key, as they are written for comparing.
	local published_rows = {} --: is(published_rows, Map(String, String))
	local followers, next_follower_number, is_watching = {}, 0, false --: is(followers, Map(Number, results.EventListener(rows.InstalledSoftwareChanges))); is(next_follower_number, Number); is(is_watching, Boolean)

	-- The readers are read and asked one at a time, as a reader answers from what it read last.
	local function run_alone(body)
		--: is(body, Function({}, {}))
		--: returns()
		while is_busy do busy_end.wait_for_change() end
		is_busy = true
		body()
		is_busy = false
		busy_end.resume_waiting_tasks()
	end

	-- For each of the paths, the software that it belongs to, by the first reader that claims it. The reader with excluded_package_reader_key isn't asked.
	local function find_owners(file_paths, excluded_package_reader_key)
		--: is(file_paths, List(String)); is(excluded_package_reader_key, Optional(String))
		--: returns(Map(String, JoinedSoftware))
		local owners = {} --: is(owners, Map(String, JoinedSoftware))
		for _, state in ipairs(reader_states) do
			local listed_package_reader = state.listed_package_reader
			local reader_key = listed_package_reader.package_reader_key
			if reader_key == excluded_package_reader_key or #state.last_read_packages == 0 then continue end
			local package_ids = listed_package_reader.installed_package_reader.find_package_ids_by_owned_path(file_paths)
			for file_path, package_id in pairs(package_ids or {}) do
				local software = software_by_package[reader_key .. "/" .. package_id]
				if software and not owners[file_path] then owners[file_path] = software end
			end
		end
		return owners
	end

	local function add_desktop_entry(software, entry_path)
		--: is(software, JoinedSoftware); is(entry_path, String)
		--: returns()
		local own = entries.read(restricted_file_reader.read_restricted_file_bytes(entry_path) or "")
		if own.Type ~= "Application" then return end
		software.desktop_entry_ids[#software.desktop_entry_ids + 1] = (entry_path:match("([^/]+)%.desktop$")) or entry_path
		local icon, title = own.Icon, own.Name
		if not software.icon_file_path and icon then software.icon_file_path = dependencies.find_icon_file_path(icon) end
		software.software_summary = software.software_summary or own.Comment or own.GenericName
		if own.NoDisplay == "true" or own.Hidden == "true" or not title then return end
		software.shown_entry_count = software.shown_entry_count + 1
		software.software_name = software.shown_entry_count == 1 and title or (software.software_members[1] and software.software_members[1].package.package_name or software.software_name)
	end

	local function create_joined_software(member)
		--: is(member, SoftwareMember)
		--: returns(JoinedSoftware)
		local package = member.package
		local new = { software_row_key = encode_row_key(member.listed_package_reader.package_reader_key .. "/" .. package.installed_package_id), software_name = package.package_name, software_members = {}, desktop_entry_ids = {}, shown_entry_count = 0,
			icon_file_path = nil, software_summary = package.package_summary, required_joined_software = {}, dependent_joined_software = {}, software_installation_reason = nil, is_software_installation_reason_guessed = false } --: is(new, JoinedSoftware)
		return new
	end

	local function add_member(software, member)
		--: is(software, JoinedSoftware); is(member, SoftwareMember)
		--: returns()
		local package = member.package
		software.software_members[#software.software_members + 1] = member
		local reason = package.package_installation_reason
		if reason == "requested" then
			-- Asked for in one package manager without a guess counts over a guess in another.
			if software.software_installation_reason ~= "requested" or not package.is_installation_reason_guessed then software.is_software_installation_reason_guessed = package.is_installation_reason_guessed end
			software.software_installation_reason = "requested"
		elseif reason and not software.software_installation_reason then software.software_installation_reason = reason end
		software_by_package[member.listed_package_reader.package_reader_key .. "/" .. package.installed_package_id] = software
	end

	local function join()
		--: returns()
		local all, by_first_path = {}, {} --: is(all, List(JoinedSoftware)); is(by_first_path, Map(String, JoinedSoftware))
		software_by_key, software_by_package = {}, {}
		local launchers = {} --: is(launchers, List(SoftwareMember))
		for _, state in ipairs(reader_states) do
			for _, package in ipairs(state.last_read_packages) do
				local member = { listed_package_reader = state.listed_package_reader, package = package } --: is(member, SoftwareMember)
				if package.launched_program_path then
					launchers[#launchers + 1] = member
					continue
				end
				local first_path = package.package_paths[1]
				local known = first_path and by_first_path[first_path]
				local software = known or create_joined_software(member)
				add_member(software, member)
				if not known then
					all[#all + 1], software_by_key[software.software_row_key] = software, software
					if first_path then by_first_path[first_path] = software end
				end
			end
		end
		-- A program that is only a file is a row unless a package has that file.
		for _, member in ipairs(launchers) do
			local package = member.package
			local program_path, entry_path = package.launched_program_path, package.package_desktop_entry_path
			-- A launcher of a program that a package has is that package's own entry, found among the menu's below, or a person's shortcut, which names nothing.
			if program_path and find_owners({ program_path }, member.listed_package_reader.package_reader_key)[program_path] then continue end
			local software = create_joined_software(member)
			add_member(software, member)
			all[#all + 1], software_by_key[software.software_row_key] = software, software
			if entry_path then add_desktop_entry(software, entry_path) end
		end
		local is_seen_name, entry_paths = {}, {} --: is(is_seen_name, Set(String)); is(entry_paths, List(String))
		for _, directory_path in ipairs(dependencies.desktop_entry_directory_paths) do
			local names = restricted_file_reader.list_directory_entry_names(directory_path) or {}
			table.sort(names)
			for _, name in ipairs(names) do
				if name:sub(-8) ~= ".desktop" or is_seen_name[name] then continue end
				is_seen_name[name] = true
				local resolved_path = restricted_file_reader.resolve_path_links(directory_path .. "/" .. name)
				if resolved_path then entry_paths[#entry_paths + 1] = resolved_path end
			end
		end
		local entry_owners = find_owners(entry_paths, nil)
		for _, entry_path in ipairs(entry_paths) do
			local owner = entry_owners[entry_path]
			if owner then add_desktop_entry(owner, entry_path) end
		end
		for _, software in ipairs(all) do
			local is_required = {} --: is(is_required, Set(String))
			for _, member in ipairs(software.software_members) do
				for _, package_id in ipairs(member.package.required_package_ids) do
					local other = software_by_package[member.listed_package_reader.package_reader_key .. "/" .. package_id]
					if other and other ~= software and not is_required[other.software_row_key] then
						is_required[other.software_row_key] = true
						software.required_joined_software[#software.required_joined_software + 1], other.dependent_joined_software[#other.dependent_joined_software + 1] = other, software
					end
				end
			end
		end
		all_software = all
	end

	local function create_list_row(software)
		--: is(software, JoinedSoftware)
		--: returns(rows.InstalledSoftwareRow)
		local properties = {} --: is(properties, List(property.Property))
		-- The first reader's name last: a column shows the last of several properties of one name.
		for i = #software.software_members, 1, -1 do
			local member = software.software_members[i]
			if member then properties[#properties + 1] = text_property("source", member.listed_package_reader.installed_package_reader.package_manager_name) end
		end
		local size, installed_at, origin, version = nil, nil, nil, nil
		--: is(size, Optional(Number)); is(installed_at, Optional(Number)); is(origin, Optional(String)); is(version, Optional(String))
		for _, member in ipairs(software.software_members) do
			local package = member.package
			size, installed_at = size or package.installed_package_size_bytes, installed_at or package.package_installed_at_unix_seconds
			origin, version = origin or package.package_origin_name, version or package.installed_package_version
		end
		local first = software.software_members[1]
		if first then properties[#properties + 1] = text_property("package", first.package.package_name) end
		if version then properties[#properties + 1] = text_property("version", version) end
		if size then properties[#properties + 1] = { discriminator = "number", name = "size_bytes", number = size } end
		if installed_at then properties[#properties + 1] = { discriminator = "time", name = "installed", unix_seconds = installed_at } end
		properties[#properties + 1] = text_property("installed_as", software.software_installation_reason or "unknown")
		if software.software_installation_reason == "requested" and software.is_software_installation_reason_guessed then properties[#properties + 1] = { discriminator = "yes or no", name = "installed_as_guessed", is_true = true } end
		local summary, icon = software.software_summary, software.icon_file_path
		if summary then properties[#properties + 1] = text_property("note", summary) end
		if origin then properties[#properties + 1] = text_property("origin", origin) end
		if icon then properties[#properties + 1] = text_property("icon", icon) end
		local row = { key = software.software_row_key, name = software.software_name, properties = properties, installed_file_paths = {}, required_software = {}, dependent_software = {}, running_processes = {},
			software_change_requirements = nil } --: is(row, rows.InstalledSoftwareRow)
		return row
	end

	local function find_settings_directory(software)
		--: is(software, JoinedSoftware)
		--: returns(Optional(String), Boolean)
		local names = {} --: is(names, List(String))
		for _, member in ipairs(software.software_members) do
			local settings_path = member.package.package_settings_directory_path
			if settings_path then return settings_path, false end
			names[#names + 1] = member.package.package_name
		end
		for _, entry_id in ipairs(software.desktop_entry_ids) do names[#names + 1], names[#names + 2] = entry_id, entry_id:match("[^.]+$") or entry_id end
		for _, parent_path in ipairs(dependencies.settings_parent_directory_paths) do
			for _, name in ipairs(names) do
				for _, spelling in ipairs({ name, name:lower() }) do
					if spelling == "" or spelling:find("/", 1, true) then continue end
					local path = parent_path .. "/" .. spelling
					local status = restricted_file_reader.find_restricted_file_status(path)
					if status and status.is_restricted_path_directory then return path, true end
				end
			end
		end
		return nil, false
	end

	local function find_running_processes(software)
		--: is(software, JoinedSoftware)
		--: returns(List(rows.RunningProcessReference))
		local processes = dependencies.list_running_processes()
		local program_paths = {} --: is(program_paths, List(String))
		for i, process in ipairs(processes) do program_paths[i] = process.program_file_path end
		local owners = find_owners(program_paths, nil)
		local own_processes = {} --: is(own_processes, List(rows.RunningProcessReference))
		for _, process in ipairs(processes) do
			local owner = owners[process.program_file_path]
			local is_own = owner == software
			if owner and not is_own and owner.software_installation_reason ~= "requested" then
				local only, count = nil, 0 --: is(only, Optional(JoinedSoftware))
				for _, other in ipairs(owner.dependent_joined_software) do if other.software_installation_reason == "requested" then only, count = other, count + 1 end end
				is_own = count == 1 and only == software
			end
			if is_own then own_processes[#own_processes + 1] = { process_row_key = process.process_row_key, running_process_name = process.running_process_name } end
		end
		return own_processes
	end

	local function create_software_references(all)
		--: is(all, List(JoinedSoftware))
		--: returns(List(rows.SoftwareReference))
		local references = {} --: is(references, List(rows.SoftwareReference))
		for i, software in ipairs(all) do references[i] = { software_row_key = software.software_row_key, software_name = software.software_name } end
		table.sort(references, function(a, b)
			if a.software_name ~= b.software_name then return a.software_name < b.software_name end
			return a.software_row_key < b.software_row_key
		end)
		return references
	end

	local function create_full_row(software)
		--: is(software, JoinedSoftware)
		--: returns(rows.InstalledSoftwareRow)
		local row = create_list_row(software)
		local is_listed_path = {} --: is(is_listed_path, Set(String))
		for _, member in ipairs(software.software_members) do
			for _, path in ipairs(member.package.package_paths) do
				if not is_listed_path[path] then row.installed_file_paths[#row.installed_file_paths + 1], is_listed_path[path] = path, true end
			end
		end
		local settings_path, is_guessed = find_settings_directory(software)
		if settings_path then
			row.properties[#row.properties + 1] = text_property("settings", settings_path)
			if is_guessed then row.properties[#row.properties + 1] = { discriminator = "yes or no", name = "settings_guessed", is_true = true } end
		end
		row.required_software = create_software_references(software.required_joined_software)
		row.dependent_software = create_software_references(software.dependent_joined_software)
		row.running_processes = find_running_processes(software)
		local first = software.software_members[1]
		row.software_change_requirements = first and first.listed_package_reader.package_manager_change_requirements or nil
		return row
	end

	local function read_one(state)
		--: is(state, ReaderState)
		--: returns()
		local reader = state.listed_package_reader.installed_package_reader
		local list, read_error = reader.list_installed_packages()
		if list then
			state.last_read_packages, state.last_read_state_id, state.reader_data_losses = list.installed_packages, list.installed_packages_state_id, list.unreadable_package_losses
		else
			state.last_read_packages = {}
			state.reader_data_losses = { { lost_item_description = reader.package_manager_name, identifying_content = nil, reason = read_error and describe_read_error(read_error) or "it couldn't be read",
				changes_missing_since_unix_seconds = nil } }
		end
	end

	local function read_all()
		--: returns()
		for _, state in ipairs(reader_states) do read_one(state) end
		completed_read_count = completed_read_count + 1
	end

	local function list_data_losses()
		--: returns(List(results.DataLoss))
		local losses = {} --: is(losses, List(results.DataLoss))
		for _, state in ipairs(reader_states) do for _, loss in ipairs(state.reader_data_losses) do losses[#losses + 1] = loss end end
		return losses
	end

	-- Joins what was read, tells the followers what is different from last time, and returns the rows.
	local function publish()
		--: returns(List(rows.InstalledSoftwareRow))
		join()
		local list_rows, changed_rows, now_published = {}, {}, {} --: is(list_rows, List(rows.InstalledSoftwareRow)); is(changed_rows, List(rows.InstalledSoftwareRow)); is(now_published, Map(String, String))
		for i, software in ipairs(all_software) do
			local row = create_list_row(software)
			local written = row_messages.describe_row(row)
			list_rows[i], now_published[row.key] = row, written
			if published_rows[row.key] ~= written then changed_rows[#changed_rows + 1] = row end
		end
		local removed_keys = {} --: is(removed_keys, List(String))
		for key in pairs(published_rows) do if not now_published[key] then removed_keys[#removed_keys + 1] = key end end
		published_rows = now_published
		if #changed_rows > 0 or #removed_keys > 0 then
			for _, follower in pairs(followers) do follower.on_event({ changed_rows = changed_rows, removed_keys = removed_keys }) end
		end
		return list_rows
	end

	local function watch_reader(state)
		--: is(state, ReaderState)
		--: returns()
		local reader = state.listed_package_reader.installed_package_reader
		while true do
			local state_id = reader.await_installed_packages_change(state.last_read_state_id)
			if not state_id then return end
			run_alone(function()
				if state.last_read_state_id == state_id then return end
				read_one(state)
				-- After a failed read too, so that the next look waits for another change.
				state.last_read_state_id = state_id
				publish()
			end)
		end
	end

	local function start_watching()
		--: returns()
		if is_watching then return end
		is_watching = true
		coroutine_tasks.start_task(function()
			run_alone(function()
				if completed_read_count > 0 then return end
				read_all()
				publish()
			end)
			for _, state in ipairs(reader_states) do coroutine_tasks.start_task(function() watch_reader(state) end) end
		end)
	end

	-- Runs answer() as a task, alone. on_result is called once: with its result, or with "stopped" if it was canceled first.
	local function answer_as_task(on_result, answer)
		--: is(on_result, results.ResultCallback(T)); is(answer, Function({}, { results.Result(T) }))
		--: returns(Operation)
		local is_over = false
		-- After this call has returned, as the interface has it.
		dependencies.listing_event_loop.schedule(function()
			coroutine_tasks.start_task(function()
				run_alone(function()
					if is_over then return end
					local result = answer()
					if is_over then return end
					is_over = true
					on_result(result)
				end)
			end)
		end, dependencies.listing_event_loop.now_ms())
		return { cancel = function()
			if is_over then return end
			is_over = true
			on_result({ discriminator = "stopped" })
		end }
	end

	local function list(on_software_listing_list_result)
		--: is(on_software_listing_list_result, results.ResultCallback(results.ListPage(rows.InstalledSoftwareRow)))
		--: returns(Operation)
		-- A read that ends after this call began after it too, or close enough before: what changes during a read is noticed and read again.
		local count_at_call = completed_read_count
		return answer_as_task(on_software_listing_list_result, function()
			if completed_read_count == count_at_call then read_all() end
			local list_rows = publish()
			return results.success_with_list_page(list_rows, nil, list_data_losses())
		end)
	end

	local listing = {
		list = list,
		find_row_by_key = function(software_row_key, on_software_listing_find_row_by_key_result)
			--: is(software_row_key, String); is(on_software_listing_find_row_by_key_result, results.ResultCallback(Optional(rows.InstalledSoftwareRow)))
			return answer_as_task(on_software_listing_find_row_by_key_result, function()
				if completed_read_count == 0 then
					read_all()
					publish()
				end
				local software = software_by_key[software_row_key]
				return results.success(software and create_full_row(software) or nil)
			end)
		end,
		subscribe_to_changes = function(follower)
			--: is(follower, results.EventListener(rows.InstalledSoftwareChanges))
			next_follower_number = next_follower_number + 1
			local follower_number = next_follower_number
			followers[follower_number] = follower
			follower.on_started({ can_have_missed_events = false })
			start_watching()
			return { cancel = function() followers[follower_number] = nil end }
		end,
	} --: is(listing, rows.InstalledSoftwareListing)
	return listing
end

return M
