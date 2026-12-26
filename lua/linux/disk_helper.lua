-- The inside of the process that waits for a disk instead of the program (linux.disks): does one thing after the other until the program is gone.
--
--   helper({ c, memory, parent })
local apart_values = require("apart.values")
local disk_work = require("linux.disk_work")
local files = require("linux.files")
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")

--: Options = { c = libc.Library, memory = memories.Memory, parent = Number }

return function(opts)
	--: is(opts, Options)
	local c, memory = opts.c, opts.memory
	-- It ends with the program, between two things or in one: what is half done is a file that hasn't got its name yet.
	assert((c.prctl_PR_SET_PDEATHSIG(c.SIGKILL)), "cannot end with the program")
	if c.getppid() ~= opts.parent then return end
	local fd = assert((c.dup(3)), "there is no socket")
	local connection, disk, read = sockets(c, memory, function() end).socket(fd), files(c, memory), apart_values.reader()
	local work = disk_work.work(disk, memory, function(size)
		local file = assert(disk.open("/dev/urandom"))
		local bytes = assert((file:read(size)))
		file:close()
		return bytes
	end)
	while true do
		local got = connection:recv(1048576, -1)
		if not got then return end
		local messages = read(got.data)
		if not messages then return end
		for _, message in ipairs(messages) do
			local list, why = nil, nil
			--: is(list, Optional(List(apart_values.Value))); is(why, Optional(String))
			local ok, trouble = attempt(function()
				list, why = work(message.name, message.values)
				return true
			end)
			if not ok then list, why = nil, trouble end
			local answer = { word = list and "done" or "failed", id = message.id, name = "", values = list or { why or "it can't be done" } }
			--: is(answer, apart_values.Message)
			if not connection:send(apart_values.write(answer)) then return end
		end
	end
end
