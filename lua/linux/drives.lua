-- The disks of this computer, as linux.system hands them out.
--
--   drives({ c, memory, socket, now_ms, bus }) -> open(folder_at) -> the disks.disk.Disks that UDisks has (disks.udisks), with what it needs of this computer.
--     bus(): a connection to the system's bus, made at the first call of open. folder_at(path): the Folder there
--
-- What uses a folder is read from /proc: the programs of this user whose working directory or open files are below it. Those of other users can't be seen, so a volume can be
-- in use by nobody that is named.
local libc = require("c.libc")
local linux_files = require("linux.files")
local machine = require("linux.machine")
local memories = require("bind.memory")
local results = require("results")
local services = require("dbus.service")
local sockets = require("linux.sockets")
local udisks = require("disks.udisks")
local folders = require("folders.folder")

--: Options = {
--:   c = libc.Library,
--:   memory = memories.Memory,
--:   socket = sockets.M,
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
		return path ~= nil and (path == top or path:sub(1, #top + 1) == top .. "/")
	end
	--: is_function(is_below, { Optional(String), String }, { Boolean })

	local function users_of(top)
		--: is(top, String)
		local names, seen = {}, {} --: is(names, List(String)); is(seen, Set(String))
		for _, entry in ipairs(files.list("/proc") or {}) do
			local id = entry.name
			if id:find("^%d+$") then
				local at = "/proc/" .. id
				local uses = is_below(files.read_link(at .. "/cwd"), top)
				if not uses then
					for _, fd in ipairs(files.list(at .. "/fd") or {}) do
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
	--: is_function(users_of, { String }, { List(String) })

	return function(folder_at)
		--: is(folder_at, Function({ String }, { folders.Folder }))
		local tools = { now_ms = o.now_ms, wake = o.socket.wake } --: is(tools, results.Tools)
		return udisks({ tools = tools, bus = o.bus(), user_id = c.getuid(), folder_at = folder_at, room_at = function(path)
			--: is(path, String)
			local room, why = own.room(path)
			if not room then return nil, why end
			local as = { size = room.size, free = room.free, available = room.available } --: is(as, udisks.Room)
			return as, nil
		end, users_of = users_of, open_image = function(path)
			--: is(path, String)
			if path:find("\0", 1, true) then return nil, "no file has a zero in its name" end
			local fd, reason = c.open(path, c.O_RDONLY + c.O_CLOEXEC)
			if not fd then return nil, reason and c.strerror(reason) or "it can't be opened" end
			return fd, nil
		end })
	end
end
