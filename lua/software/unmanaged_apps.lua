-- Programs that are only files: an AppImage, or a folder that somebody unpacked, with a .desktop file that a person or the program itself put into the menu. No
-- manager knows of them, so the desktop entry is the only record that they are installed.
--
--   loose({ tools, disk, folders, home, find_program }) -> a source.Source. folders: where such .desktop files are, usually "$XDG_DATA_HOME/applications" alone.
--     home: of the person. find_program(name) -> the path of a program that an Exec key names without a path, or nil
--
-- Every entry of type Application whose program exists is listed with `program` and `entry` set; whoever joins sources leaves out those whose program belongs to a
-- package of another source, as they are that package's launcher (software.installed_software).
-- Read: the .desktop files (Desktop Entry Specification 1.5) and, of the program, its size, time and first bytes. An AppImage is an ELF file with "AI" and the type
-- (1 or 2) at byte 8 (AppImage specification, "Image format"); its version is the entry's X-AppImage-Version where that is there.
-- Guesses: the folder of an unpacked program is the one that its file is in, or the one above a folder "bin"; if that would be the home folder or a folder that
-- holds programs of several origins (".local/bin", "bin", "Applications", "Downloads", "Desktop"), the file alone is what is installed. Since when: the file's time.
local entries = require("programs.desktop_entry")
local results = require("results")
local sources = require("software.software_source")

--: Options = {
--:   event_loop = results.EventLoop,
--:   disk = sources.Disk,
--:   folders = List(String),
--:   home_folder_path = String,
--:   find_program = Function({ String }, { Optional(String) }),
--: }
--: is_data_type(Options)

local SHARED = { bin = true, Applications = true, AppImages = true, Downloads = true, Desktop = true, apps = true, Apps = true, opt = true } --: is(SHARED, Set(String))

return function(o)
	--: is(o, Options)
	local disk = o.disk
	-- By folder or file: the key of what it is.
	local owners = {} --: is(owners, Map(String, String))

	local function package_of(file, path)
		--: is(file, String); is(path, String)
		--: returns(Optional(sources.Package))
		local own = entries.read(disk.read_file(path) or "")
		if own.Type ~= "Application" or own.Hidden == "true" then return nil end
		local words = entries.parse_exec_without_field_codes(own.Exec or "")
		local first = words and words[1]
		if not first then return nil end
		local found = first:sub(1, 1) == "/" and first or o.find_program(first)
		local program = found and disk.real(found)
		if not program or disk.find_file_type(program) ~= "file" then return nil end
		local begins = disk.read_beginning(program, 16)
		local is_image = begins ~= nil and begins:sub(1, 4) == "\127ELF" and begins:sub(9, 10) == "AI"
		local place = program
		if not is_image then
			local folder = program:match("^(.*)/[^/]+$") or ""
			if folder:match("[^/]+$") == "bin" then folder = folder:match("^(.*)/[^/]+$") or "" end
			local last = folder:match("[^/]+$")
			if folder ~= "" and folder ~= o.home_folder_path and last and not SHARED[last] and folder ~= o.home_folder_path .. "/.local" then place = folder end
		end
		local package = { key = file, name = own.Name or file, version = own["X-AppImage-Version"], about = own.Comment or own.GenericName, size_bytes = place == program and disk.size(program) or nil,
			installed_unix_seconds = disk.read_modified_unix_seconds(program), is_requested = true, is_request_guessed = nil, origin = disk.origin(program), folders = { place }, settings = nil, needs = {}, program = program, entry = path }
		--: is(package, sources.Package)
		return package
	end

	local own = { id = "files", name = "Files", list = function(told)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(sources.Package))))
		local all, has = {}, {} --: is(all, List(sources.Package)); is(has, Set(String))
		owners = {}
		for _, folder in ipairs(o.folders) do
			local names = disk.list(folder) or {}
			table.sort(names)
			for _, file in ipairs(names) do
				if file:sub(-8) ~= ".desktop" or has[file] then continue end
				has[file] = true
				local package = package_of(file, folder .. "/" .. file)
				local place = package and package.folders[1]
				if package and place then all[#all + 1], owners[place] = package, package.key end
			end
		end
		return results.deliver_later(o.event_loop, told, results.success_with_data_losses(all, {}))
	end, find_owner = function(path)
		--: is(path, String)
		local at = path --: is(at, Optional(String))
		while at and at ~= "" do
			local key = owners[at]
			if key then return key end
			at = at:match("^(.*)/[^/]+$")
		end
		return nil
	end, list_updates = nil,
		-- Nothing installs these but copying a file, and nothing knows of newer versions.
		install = nil, remove = { privileges = false, declaration = nil, restart = nil }, update = nil }
	--: is(own, sources.Source)
	return own
end
