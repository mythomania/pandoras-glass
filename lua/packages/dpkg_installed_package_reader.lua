-- Implements packages.installed_package_reader for dpkg (Debian, Ubuntu and what comes from them), reading its files without running it.
--
-- Read: `status` in the admin folder, which is in the format of control files (deb-control(5), Debian Policy 5.1: paragraphs of "Field: value" lines, a line that begins
-- with a space goes on with the one before). A package counts as installed where the third word of its Status is "installed" (dpkg(1), "Package states").
-- Installed-Size is in units of 1024 bytes (Policy 5.6.20). Whether a person asked for a package isn't dpkg's knowledge but apt's: a paragraph of the states file with
-- "Auto-Installed: 1" (apt-mark(8)); without that file nobody says. The files of a package are the lines of `info/NAME.list`, or `info/NAME:ARCH.list` (dpkg-query(1), -L).
-- Since when: the time of that .list file, which dpkg writes again whenever it unpacks the package; dpkg keeps no date of its own outside its log, so this is the last
-- unpacking, not the first.
local installed_package_readers = require("packages.installed_package_reader")
local reader_support = require("packages.installed_package_reader_support")
local restricted_file_readers = require("files.restricted_file_reader")
local delay_timers = require("timers.delay_timer")

local M = {}

-- restricted_file_reader: has to read dpkg_admin_directory_path and the directory of apt_extended_states_path.
-- system_root_path: "" or a path that stands before the paths in dpkg's records, as dpkg's --root. The two other paths include it.
-- dpkg_admin_directory_path: usually "/var/lib/dpkg". apt_extended_states_path: usually "/var/lib/apt/extended_states".
--: DpkgInstalledPackageReaderDependencies = {
--:   restricted_file_reader = restricted_file_readers.RestrictedFileReader, delay_timer = delay_timers.DelayTimer, system_root_path = String,
--:   dpkg_admin_directory_path = String, apt_extended_states_path = String,
--: }
--: extends(DpkgInstalledPackageReaderDependencies, restricted_file_readers.RestrictedFileReaderDependency)
--: extends(DpkgInstalledPackageReaderDependencies, delay_timers.DelayTimerDependency)
--: extends(DpkgInstalledPackageReaderDependencies, reader_support.SystemRootPathDependency)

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

function M.create_dpkg_installed_package_reader(dependencies)
	--: is(dependencies, DpkgInstalledPackageReaderDependencies)
	--: returns(installed_package_readers.InstalledPackageReader)
	local restricted_file_reader, admin_directory_path = dependencies.restricted_file_reader, dependencies.dpkg_admin_directory_path
	local system_root_path, status_file_path, states_file_path = dependencies.system_root_path, admin_directory_path .. "/status", dependencies.apt_extended_states_path
	-- By path: the ID of the one package that has it; "": several have it, as a directory that they share.
	local owner_ids = nil --: is(owner_ids, Optional(Map(String, String)))
	local file_list_paths = {} --: is(file_list_paths, Map(String, String))
	local has_listed = false

	local function find_state_id()
		--: returns(String, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		return reader_support.describe_path_states(restricted_file_reader, { status_file_path, states_file_path })
	end

	local function list_installed_packages()
		--: returns(installed_package_readers.InstalledPackageList, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		-- Before reading, so that what changes meanwhile counts as a change.
		local state_id, state_error = find_state_id()
		if not state_id then return nil, state_error end
		local status_text, status_error = restricted_file_reader.read_restricted_file_bytes(status_file_path)
		if not status_text then return nil, reader_support.convert_file_read_error(status_error, status_file_path) end
		local automatic = nil --: is(automatic, Optional(Set(String)))
		local states_text = restricted_file_reader.read_restricted_file_bytes(states_file_path)
		if states_text then
			local marked = {} --: is(marked, Set(String))
			for _, paragraph in ipairs(paragraphs(states_text)) do
				local name = paragraph.Package
				if name and paragraph["Auto-Installed"] == "1" then marked[name .. ":" .. (paragraph.Architecture or "")], marked[name] = true, true end
			end
			automatic = marked
		end
		local all, fields, by_name = {}, {}, {} --: is(all, List(installed_package_readers.InstalledPackage)); is(fields, List(Map(String, String))); is(by_name, Map(String, String))
		file_list_paths = {}
		for _, paragraph in ipairs(paragraphs(status_text)) do
			local name, state = paragraph.Package, (paragraph.Status or ""):match("(%S+)%s*$")
			if not name or state ~= "installed" then continue end
			local architecture = paragraph.Architecture or ""
			local package_id = name .. ":" .. architecture
			local size = tonumber(paragraph["Installed-Size"])
			local file_list_path = admin_directory_path .. "/info/" .. package_id .. ".list"
			local file_list_status = restricted_file_reader.find_restricted_file_status(file_list_path)
			if not file_list_status then
				file_list_path = admin_directory_path .. "/info/" .. name .. ".list"
				file_list_status = restricted_file_reader.find_restricted_file_status(file_list_path)
			end
			local reason = nil --: is(reason, Optional(installed_package_readers.PackageInstallationReason))
			if automatic then reason = (automatic[package_id] or automatic[name .. ":"]) and "dependency" or "requested" end
			file_list_paths[package_id] = file_list_path
			by_name[name] = by_name[name] or package_id
			for provided in (paragraph.Provides or ""):gmatch("[^,]+") do
				local virtual = provided:match("^%s*([^%s(:]+)")
				if virtual then by_name[virtual] = by_name[virtual] or package_id end
			end
			all[#all + 1] = { installed_package_id = package_id, package_name = name, installed_package_version = paragraph.Version, package_summary = (paragraph.Description or ""):match("^[^\n]+"),
				installed_package_size_bytes = size and size * 1024 or nil, package_installed_at_unix_seconds = file_list_status and math.floor(file_list_status.file_modified_at_unix_seconds) or nil,
				package_installation_reason = reason, is_installation_reason_guessed = false, package_origin_name = nil, package_paths = {}, package_settings_directory_path = nil, required_package_ids = {},
				launched_program_path = nil, package_desktop_entry_path = nil }
			fields[#all] = paragraph
		end
		for i, package in ipairs(all) do
			local paragraph, is_required = fields[i], {} --: is(is_required, Set(String))
			if not paragraph then continue end
			-- Of "a | b" the first that is installed counts; a version in brackets and an architecture after ":" say nothing about which package it is.
			for needed in ((paragraph["Pre-Depends"] or "") .. "," .. (paragraph.Depends or "")):gmatch("[^,]+") do
				for choice in needed:gmatch("[^|]+") do
					local name = choice:match("^%s*([^%s(:]+)")
					local required_id = name and by_name[name]
					if required_id and required_id ~= package.installed_package_id then
						if not is_required[required_id] then package.required_package_ids[#package.required_package_ids + 1], is_required[required_id] = required_id, true end
						break
					end
				end
			end
		end
		owner_ids, has_listed = nil, true
		local list = { installed_packages = all, installed_packages_state_id = state_id, unreadable_package_losses = {} } --: is(list, installed_package_readers.InstalledPackageList)
		return list, nil
	end

	return {
		package_manager_name = "dpkg",
		list_installed_packages = list_installed_packages,
		find_package_ids_by_owned_path = function(owned_file_paths)
			--: is(owned_file_paths, List(String))
			if not has_listed then
				local list, list_error = list_installed_packages()
				if not list then return nil, list_error end
			end
			local known = owner_ids
			if not known then
				local new = {} --: is(new, Map(String, String))
				for package_id, file_list_path in pairs(file_list_paths) do
					local file_list = restricted_file_reader.read_restricted_file_bytes(file_list_path)
					for line in (file_list or ""):gmatch("[^\n]+") do
						local before = new[line]
						if not before then new[line] = package_id elseif before ~= package_id then new[line] = "" end
					end
				end
				known, owner_ids = new, new
			end
			local found = {} --: is(found, Map(String, String))
			for _, owned_path in ipairs(owned_file_paths) do
				local inside = owned_path:sub(1, #system_root_path) == system_root_path and owned_path:sub(#system_root_path + 1) or owned_path
				local package_id = known[inside]
				if package_id and package_id ~= "" then found[owned_path] = package_id end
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
