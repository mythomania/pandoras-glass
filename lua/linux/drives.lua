-- The disks of this computer, as linux.system hands them out.
--
--   drives({ c, memory, socket, now_ms, bus }) -> open(folder_at) -> the disks.disk.Disks that UDisks has (disks.udisks), with what it needs of this computer.
--     bus(): a connection to the system's bus, made at the first call of open. folder_at(path): the Folder there
--
-- What uses a folder is read from /proc: the programs of this user whose working directory or open files are below it. Those of other users can't be seen, so a volume can be
-- in use by nobody that is named.
local disks = require("disks.disk")
local libc = require("c.libc")
local linux_files = require("linux.files")
local machine = require("linux.proc_and_sys")
local memories = require("bind.memory")
local results = require("results")
local services = require("dbus.service")
local sockets = require("linux.sockets")
local udisks = require("disks.udisks")
local folders = require("folders.folder")

--: Options = {
--:   c = libc.Library,
--:   memory = memories.Memory,
--:   socket = sockets.SocketEventLoop,
--:   now_ms = Function({}, { Number }),
--:   bus = Function({}, { services.Bus }),
--: }

-- How many programs are named.
local MOST_NAMED = 4

return function(o)
	--: is(o, Options)
	local c = o.c
	local files = linux_files(c, o.memory)
	local own = machine({ c = c, memory = o.memory, facts = "" })

	local function is_below(path, top)
		--: is(path, Optional(String)); is(top, String)
		--: returns(Boolean)
		return path ~= nil and (path == top or path:sub(1, #top + 1) == top .. "/")
	end

	local function users_of(top)
		--: is(top, String)
		--: returns(List(String))
		local names, seen = {}, {} --: is(names, List(String)); is(seen, Set(String))
		for _, entry in ipairs(files.list_directory("/proc") or {}) do
			local id = entry.name
			if id:find("^%d+$") then
				local at = "/proc/" .. id
				local uses = is_below(files.read_link(at .. "/cwd"), top)
				if not uses then
					for _, fd in ipairs(files.list_directory(at .. "/fd") or {}) do
						if is_below(files.read_link(at .. "/fd/" .. fd.name), top) then
							uses = true
							break
						end
					end
				end
				local name = uses and (files.read_file(at .. "/comm") or ""):match("^[^\n]+") or nil
				if name and not seen[name] then
					seen[name] = true
					names[#names + 1] = name
				end
			end
		end
		table.sort(names)
		if #names > MOST_NAMED then
			local more = #names - MOST_NAMED
			for _ = 1, more do names[#names] = nil end
			names[#names + 1] = more == 1 and "1 other app" or more .. " other apps"
		end
		return names
	end

	return function(folder_at)
		--: is(folder_at, Function({ String }, { folders.Folder }))
		local tools = { now_ms = o.now_ms, schedule = o.socket.schedule } --: is(tools, results.EventLoop)
		return udisks.create_udisks_disks({ event_loop = tools, bus = o.bus(), user_id = c.getuid(), get_folder = folder_at, read_file_system_space = function(path)
			--: is(path, String)
			local room, why = own.room(path)
			if not room then return nil, why end
			local volume_space = { total_bytes = room.size, available_bytes = room.available } --: is(volume_space, disks.VolumeSpace)
			return volume_space, nil
		end, list_using_programs = users_of, open_image_file = function(path)
			--: is(path, String)
			if path:find("\0", 1, true) then return nil, "no file has a zero in its name" end
			local fd, reason = c.open(path, c.O_RDONLY + c.O_CLOEXEC)
			if not fd then return nil, reason and c.strerror(reason) or "it can't be opened" end
			return fd, nil
		end })
	end
end
