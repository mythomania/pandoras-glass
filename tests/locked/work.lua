-- What the locked processes of tests/locked_test.lua do: whatever the text of a
-- question says.
local message = require("locked.message")

return function(sys)
	local c, memory = sys.c, sys.memory
	return function(place)
		-- What only works before locking.
		local film = c.dup(0)
		local open = {}
		local dir = c.opendir("/proc/self/fd")
		local entry = c.readdir(dir)
		while entry do
			local name = entry:get_d_name(0)
			if tonumber(name) then
				local room = memory.Bytes(100)
				open[#open + 1] = name .. " " .. room:text(0, c.readlink("/proc/self/fd/" .. name, room) or 0)
			end
			entry = c.readdir(dir)
		end
		c.closedir(dir)
		local socket = c.dup(3)
		-- With the first use, lua/bind looks what it is, which a locked process can't.
		c.write(socket, memory.view(""))
		c.lseek(film, 0, c.SEEK_CUR)

		local tries = {
			open = function() return c.open("/dev/null", c.O_RDONLY) end,
			create = function() return c.open_O_CREAT("/tmp/locked", c.O_WRONLY + c.O_CREAT + c.O_EXCL, 384) end,
			socket = function() return c.socket(c.AF_UNIX, c.SOCK_STREAM, 0) end,
			signal = function() return c.kill(c.getpid(), 0) end,
			program = function() return c.posix_spawn("/bin/sh", nil, nil, { "sh" }, {}) end,
			memory_file = function() return c.memfd_create("more", c.MFD_CLOEXEC) end,
		}
		return function(numbers, text)
			if text == "echo" then
				return numbers, text
			elseif text == "open" and numbers[1] == 1 then
				return { #open }, table.concat(open, " ")
			elseif tries[text] then
				local result, reason = tries[text]()
				return { result and 1 or 0, reason or 0 }, ""
			elseif text == "go_to" then
				return { (c.lseek(film, numbers[1], c.SEEK_SET)) or -1 }, ""
			elseif text == "copy" then
				local room = memory.Bytes(numbers[1])
				local n = assert(c.pread(film, room, numbers[2]))
				return { n, (c.pwrite(place, room:part(0, n), numbers[3])) or -1 }, ""
			elseif text == "fail" then
				error("this film\nhas no pictures", 0)
			elseif text == "too_large" then
				return { 2 ^ 60 }, ""
			elseif text == "forever" then
				while true do end
			elseif text == "nonsense" then
				c.write(socket, memory.view(("x"):rep(message.SIZE)))
			elseif text == "unasked" then
				c.write(socket, memory.view(message.write("a", {}, "")))
			elseif text == "fill" then
				local all = {}
				while true do all[#all + 1] = ("x"):rep(2 ^ 20) .. #all end
			end
			return {}, ""
		end
	end
end
