-- What the system modules do with real descriptors, and that the library
-- needs nothing it isn't handed.
local support = ...

local eq = support.eq

local log = {}
local sockets, descriptors, pair = support.connections(function(message) log[#log + 1] = message end)

local T = {}

function T.descriptors_received_are_close_on_exec()
	local a, b = pair()
	local memory = assert(descriptors.shared_memory("test", 4096))
	memory.px[0] = 42
	assert(a.send("x", { memory.fd }))
	local data, fds = b.recv(16, 1000)
	eq(data, "x") eq(#fds, 1)
	eq(support.is_close_on_exec(fds[1]), true)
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

function T.every_module_loads_with_nothing()
	for _, file in ipairs(support.library_files) do
		assert(support.library(file:match("^%./(.*)%.lua$"):gsub("/", ".")), file)
	end
	assert(#support.library_files > 40, #support.library_files .. " modules")
end

return T
