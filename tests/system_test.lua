-- What the system modules do with real descriptors, and that the rest of the
-- library reaches nothing by itself.
local ffi = require("ffi")
local support = require("support")

local eq = support.eq

ffi.cdef([[ int socketpair(int domain, int type, int protocol, int fds[2]); ]])
local C = require("system.libc")(ffi)

local log = {}
local sockets = require("system.sockets")(ffi, function(message) log[#log + 1] = message end)
local descriptors = require("system.descriptors")(ffi, sockets.watch)

local function pair()
	local fds = ffi.new("int[2]")
	assert(C.socketpair(1, 1, 0, fds) == 0)
	return sockets.socket(fds[0]), sockets.socket(fds[1])
end

local T = {}

function T.descriptors_received_are_close_on_exec()
	local a, b = pair()
	local memory = assert(descriptors.shared_memory("test", 4096))
	memory.px[0] = 42
	assert(a.send("x", { memory.fd }))
	local data, fds = b.recv(16, 1000)
	eq(data, "x") eq(#fds, 1)
	local F_GETFD, FD_CLOEXEC = 1, 1
	eq(C.fcntl(fds[1], F_GETFD) % 2, FD_CLOEXEC, "the descriptor's flags")
	eq(descriptors.take_mapped(fds[1], 4), "\42\0\0\0")
	memory.free() a.close() b.close()
end

function T.a_wait_ends_when_something_else_was_served()
	local a, b = pair()
	local c, d = pair()
	local got
	sockets.watch(d.fd, function() got = d.recv(16, 0) end)
	c.send("hello")
	local data, fds, served = b.recv(16, -1)
	eq(data, "") eq(#fds, 0) eq(served, true) eq(got, "hello")
	sockets.watch(d.fd, nil)
	data, fds, served = b.recv(16, 0)
	eq(data, "") eq(served, false)
	a.close()
	local ended, why = b.recv(16, -1)
	eq(ended, nil) eq(why, "closed")
	for _, s in ipairs({ b, c, d }) do s.close() end
end

function T.text_through_a_pipe()
	local text = ("text "):rep(100000)
	local r, w = descriptors.pipe()
	local sent, got
	descriptors.write_all(w, text, function(ok) sent = ok end)
	descriptors.read_all(r, function(data) got = data end)
	local a, b = pair()
	while not (sent and got) do b.recv(16, 1000) end
	eq(#got, #text)
	-- A reader that goes away ends the write.
	r, w = descriptors.pipe()
	sent = nil
	descriptors.close(r)
	descriptors.write_all(w, text, function(ok) sent = ok end)
	while sent == nil do b.recv(16, 1000) end
	eq(sent, false)
	a.close() b.close()
	eq(#log, 0)
end

-- Every global a module names, read or written, by its bytecode; tests/run.lua
-- refuses those that reach outside, but only where a test comes by.
function T.modules_name_no_ambient_access()
	local util = require("jit.util")
	local bit = require("bit")
	local function op(f, pc) return bit.band(util.funcbc(f, pc) or 0, 0xff) end
	local GGET, GSET
	local probe = loadstring("global_probe = other_probe")
	for pc = 1, 8 do
		local code = util.funcbc(probe, pc)
		if code then
			local name = util.funck(probe, -bit.rshift(code, 16) - 1)
			if name == "other_probe" and not GGET then GGET = op(probe, pc) end
			if name == "global_probe" and not GSET then GSET = op(probe, pc) end
		end
	end
	assert(GGET and GSET and GGET ~= GSET)
	local allowed = {}
	for name in ([[assert error getmetatable ipairs math next pairs pcall rawequal rawget rawset require select
		setmetatable string table tonumber tostring type unpack xpcall]]):gmatch("%S+") do allowed[name] = true end
	local function check(f, file)
		local pc = 1
		while true do
			local code = util.funcbc(f, pc)
			if not code then break end
			local o = bit.band(code, 0xff)
			if o == GGET or o == GSET then
				local name = util.funck(f, -bit.rshift(code, 16) - 1)
				assert(allowed[name] and o == GGET, file .. " uses the global " .. tostring(name))
			end
			pc = pc + 1
		end
		local k = -1
		while true do
			local v = util.funck(f, k)
			if v == nil then break end
			if type(v) == "proto" then check(v, file) end
			k = k - 1
		end
	end
	local count = 0
	local found = io.popen("find '" .. support.root .. "/lua' -name '*.lua'")
	for file in found:lines() do
		if not file:find("/lua/linux.lua", 1, true) then
			check(assert(loadfile(file)), file)
			local name = file:match("/lua/(.*)%.lua$"):gsub("/", ".")
			package.loaders[2](name)(name) -- tests/run.lua's, which checks what it requires
			count = count + 1
		end
	end
	found:close()
	assert(count > 40, count .. " modules")
end

return T
