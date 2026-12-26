-- A file for another program that is nowhere but in memory: it has no name in any folder, only this user and root can reach it, and it's gone when it's closed or when this process ends, however
-- that happens. Like all memory it can be written to a swap partition.
--
--   memory_file(c, memory) -> make(name) -> a MemoryFile, empty, or nil and why. name: shows in /proc, so nothing private
--   MemoryFile: path: where other programs find it, as long as this process runs. close(): as often as one likes
local libc = require("c.libc")
local memories = require("bind.memory")

--: MemoryFile = { path = String, close = Function({}, {}) }

return function(c, memory)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	local files = require("linux.files")(c, memory)
	-- The numbers of all descriptors of this process that are files of this name.
	local function numbers(name)
		--: is(name, String)
		local all = {} --: is(all, Set(String))
		for _, entry in ipairs(files.list("/proc/self/fd") or {}) do
			if files.read_link("/proc/self/fd/" .. entry.name) == "/memfd:" .. name .. " (deleted)" then all[entry.name] = true end
		end
		return all
	end
	--: is_function(numbers, { String }, { Set(String) })
	local function make(name)
		--: is(name, String)
		local before = numbers(name)
		local file, why = files.in_memory(name, "")
		if not file then return nil, why end
		local own = file
		for number in pairs(numbers(name)) do
			-- Whoever has the right to look into this directory: the same user, and root (proc_pid_fd(5)).
			if not before[number] then return { path = ("/proc/%d/fd/%s"):format(c.getpid(), number), close = function() own:close() end } end
		end
		own:close()
		return nil, "a file in memory can't be reached by other programs: /proc isn't there"
	end
	--: is_function(make, { String }, { Optional(MemoryFile), Optional(String) })
	return make
end
