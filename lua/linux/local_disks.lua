-- The disks of this computer from UDisks (disks.udisks), for open_disks of computer.platform_interface.
local disks = require("disks.disk")
local folders = require("folders.folder")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local proc_and_sys = require("linux.proc_and_sys")
local results = require("results")
local services = require("dbus.service")
local socket_event_loops = require("linux.socket_event_loop")
local udisks = require("disks.udisks")

--: extends(proc_and_sys.FileSystemSpace, disks.VolumeSpace)
-- connect_to_system_bus(): Called each time the disks are opened, not before.
--: DisksDependencies = {
--:   c = libc.Library,
--:   memory = memories.Memory,
--:   socket_event_loop = socket_event_loops.SocketEventLoop,
--:   now_ms = Function({}, { Number }),
--:   connect_to_system_bus = Function({}, { services.Bus }),
--: }
--: is_data_type(DisksDependencies)

-- The text has the names of at most this many programs, and the number of the others.
local MAX_LISTED_PROGRAMS = 4

local M = {}

-- Returns open_disks(get_folder). get_folder(path): Returns the folder of a mounted volume.
function M.create_disks_opener(dependencies)
	--: is(dependencies, DisksDependencies)
	--: returns(Function({ Function({ String }, { folders.Folder }) }, { disks.Disks }))
	local c = dependencies.c
	local files = linux_files(c, dependencies.memory)
	local kernel_info = proc_and_sys.create_kernel_info({ c = c, memory = dependencies.memory, documentation_facts = "" })

	local function is_in_folder(path, folder_path)
		--: is(path, Optional(String)); is(folder_path, String)
		--: returns(Boolean)
		return path ~= nil and (path == folder_path or path:sub(1, #folder_path + 1) == folder_path .. "/")
	end

	-- Returns the programs whose working directory or open files are in the folder. Programs of other users aren't included, because /proc
	-- doesn't show their files, so the list can be empty although the volume is in use.
	local function list_using_programs(folder_path)
		--: is(folder_path, String)
		--: returns(List(String))
		local program_names, seen_names = {}, {} --: is(program_names, List(String)); is(seen_names, Set(String))
		for _, entry in ipairs(files.list_directory("/proc") or {}) do
			if entry.name:find("^%d+$") then
				local process_path = "/proc/" .. entry.name
				local is_using_folder = is_in_folder(files.read_link(process_path .. "/cwd"), folder_path)
				if not is_using_folder then
					for _, descriptor_entry in ipairs(files.list_directory(process_path .. "/fd") or {}) do
						if is_in_folder(files.read_link(process_path .. "/fd/" .. descriptor_entry.name), folder_path) then
							is_using_folder = true
							break
						end
					end
				end
				local program_name = is_using_folder and (files.read_file(process_path .. "/comm") or ""):match("^[^\n]+") or nil
				if program_name and not seen_names[program_name] then
					seen_names[program_name] = true
					program_names[#program_names + 1] = program_name
				end
			end
		end
		table.sort(program_names)
		if #program_names > MAX_LISTED_PROGRAMS then
			local omitted_count = #program_names - MAX_LISTED_PROGRAMS
			for _ = 1, omitted_count do program_names[#program_names] = nil end
			program_names[#program_names + 1] = omitted_count == 1 and "1 other app" or omitted_count .. " other apps"
		end
		return program_names
	end

	return function(get_folder)
		--: is(get_folder, Function({ String }, { folders.Folder }))
		local event_loop = { now_ms = dependencies.now_ms, schedule = dependencies.socket_event_loop.schedule } --: is(event_loop, results.EventLoop)
		return udisks.create_udisks_disks({ event_loop = event_loop, bus = dependencies.connect_to_system_bus(), user_id = c.getuid(), get_folder = get_folder, read_file_system_space = kernel_info.read_file_system_space,
			list_using_programs = list_using_programs, open_image_file = function(path)
				--: is(path, String)
				if path:find("\0", 1, true) then return nil, "no file has a zero in its name" end
				local fd, errno = c.open(path, c.O_RDONLY + c.O_CLOEXEC)
				if not fd then return nil, errno and c.strerror(errno) or "it can't be opened" end
				return fd, nil
			end })
	end
end

return M
