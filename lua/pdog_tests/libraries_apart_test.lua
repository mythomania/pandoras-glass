-- Libraries in processes of their own (library_process.libraries), called by their headers alone (library_process.headers, bind.conventions). The libraries are the repository's
-- HarfBuzz, and with it the C library, of which a header made here tells some truths and some lies.
local support = ...
local eq, c = support.eq, support.libc
local libraries = require("library_process.libraries")
local ROOT = assert(support.files.realpath(support.root))
local HARFBUZZ = assert(support.files.realpath(support.HARFBUZZ))

local sockets = support.connections(function() end)
local start = libraries.libraries({ c = c, memory = support.memory, architecture = support.architecture, root = ROOT, socket = sockets, now_ms = support.now_ms, log = function() end })

local function wait_for(is_done, what)
	local give_up = support.now_ms() + 30000
	while not is_done() do
		assert(support.now_ms() < give_up, what or "nothing happens")
		sockets.wait_for_events(20)
	end
end

-- LIES: strlen takes a number, for it.
local HEADER = [[
void abort(void);
int raise(int signal);
int pause(void);
int open(const char *path, int flags);
int strlen(int text);
int socket(int domain, int type, int protocol);
int execve(const char *path, int arguments, int environment);
int getpid(void);
struct moment { long seconds, nanoseconds; };
int clock_gettime(int clock, struct moment *moment);
]]

local function harfbuzz(headers, directories, may)
	local library = assert(start({ adapter_name = "headers", name = "harfbuzz", version = "", path = HARFBUZZ, directories = directories, library = HARFBUZZ,
		permissions = may or libraries.no_permissions(), adapter_options = { headers = headers, where = { "hb-", "lies" } } }))
	wait_for(function() return library:state() ~= "starting" end)
	local state, why = library:state()
	eq(state, "there", why)
	return library
end

local function call(library, name, ...)
	local results, trouble
	library:call(name, { ... }, function(a, b) results, trouble = a, b end)
	assert(not results and not trouble, "it answers before call returns")
	wait_for(function() return results or trouble end, name .. " never answers")
	return results, trouble
end

local function with_lies(run, may)
	local directory = support.directory()
	directory.write("lies.h", HEADER)
	local library = harfbuzz({ "lies.h" }, { directory.path }, may)
	local ok, why = pcall(run, library, directory)
	library:close()
	directory.remove()
	assert(ok, why)
end

local tests = {}

function tests.calls_by_the_headers_alone()
	local library = harfbuzz({ "hb.h" }, { ROOT .. "/data/c/harfbuzz" })
	eq(call(library, "hb_version_string")[1]:match("^%d+%.%d+%.%d+$") ~= nil, true)
	local buffer = call(library, "hb_buffer_create")[1]
	eq(buffer.discriminator, "thing")
	assert(call(library, "hb_buffer_add_utf8", buffer, "hello", 0, 5))
	eq(call(library, "hb_buffer_get_length", buffer)[1], 5)
	library:close()
end

function tests.nonsense_is_refused_and_nothing_ends()
	local library = harfbuzz({ "hb.h" }, { ROOT .. "/data/c/harfbuzz" })
	local buffer = call(library, "hb_buffer_create")[1]
	for _, wrong in ipairs({ { "hb_buffer_get_length" }, { "hb_buffer_get_length", 5 }, { "hb_buffer_get_length", "text" }, { "hb_face_get_index", buffer }, { "no_such_function" },
		{ "hb_buffer_add_utf8", buffer, "short", 0, 5000 } }) do
		local results, trouble = call(library, unpack(wrong))
		-- HarfBuzz is told no length of the text's memory by its header.
		if not wrong[4] then
			eq(results, nil, wrong[1])
			eq(trouble.discriminator, "wrong", wrong[1])
		end
		eq(library:state(), "there", wrong[1])
	end
	library:close()
end

function tests.a_crash_is_a_trouble_and_it_can_start_again()
	with_lies(function(library)
		local changes = {}
		library:on_change(function(state) changes[#changes + 1] = state end)
		for _, crash in ipairs({ { "raise", 6 }, { "strlen", 12345 } }) do
			local first = call(library, "getpid")[1]
			local results, trouble = call(library, unpack(crash))
			eq(results, nil)
			eq(trouble.discriminator, "gone")
			eq(library:state(), "gone")
			eq(select(2, call(library, "getpid")).discriminator, "gone")
			library:start_again()
			wait_for(function() return library:state() == "there" end)
			eq(call(library, "getpid")[1] ~= first, true)
		end
		eq(table.concat(changes, " "), "gone starting there gone starting there")
	end)
end

function tests.what_was_made_before_it_ended_is_gone()
	local directory = support.directory()
	directory.write("lies.h", '#include "hb.h"\n' .. HEADER)
	local library = harfbuzz({ "lies.h" }, { ROOT .. "/data/c/harfbuzz", directory.path })
	local buffer = call(library, "hb_buffer_create")[1]
	call(library, "raise", 9)
	library:start_again()
	wait_for(function() return library:state() == "there" end)
	local _, trouble = call(library, "hb_buffer_get_length", buffer)
	eq(trouble and trouble.discriminator, "gone")
	library:close()
	directory.remove()
end

function tests.one_that_never_answers_can_be_ended()
	with_lies(function(library)
		local trouble
		library:call("pause", {}, function(_, b) trouble = b end)
		local t = support.now_ms()
		for _ = 1, 3 do sockets.wait_for_events(20) end
		eq(support.now_ms() - t < 5000, true, "the program goes on")
		eq(trouble, nil)
		library:close()
		wait_for(function() return trouble end)
		eq(trouble.discriminator, "gone")
	end)
end

function tests.it_reaches_only_what_it_was_given()
	local readable = support.directory()
	readable.write("file", "x")
	local may = libraries.no_permissions()
	may.read = { readable.path }
	with_lies(function(library, directory)
		local function opens(path) return (call(library, "open", path, c.O_RDONLY) or { -1 })[1] >= 0 end
		eq(opens(readable.path .. "/file"), true)
		eq(opens(directory.path .. "/lies.h"), false)
		eq(opens("/etc/passwd"), false)
		eq((call(library, "open", readable.path .. "/file", c.O_RDWR) or { -1 })[1], -1)
		-- No sockets of any kind, and no other program.
		for _, domain in ipairs({ c.AF_UNIX, c.AF_INET, c.AF_NETLINK }) do eq((call(library, "socket", domain, 1, 0) or { -1 })[1], -1) end
		eq((call(library, "execve", directory.path, 0, 0) or { -1 })[1], -1)
		eq(library:state(), "there")
	end, may)
	readable.remove()
end

function tests.a_place_for_a_result_can_be_left_out()
	with_lies(function(library)
		local results = assert(call(library, "clock_gettime", 0))
		eq(results[#results].discriminator, "fields")
		eq(results[#results].fields.seconds ~= nil, true)
	end)
end

function tests.a_function_that_never_returns_is_not_called()
	with_lies(function(library)
		eq(select(2, call(library, "abort")).discriminator, "impossible")
		eq(library:state(), "there")
	end)
end

function tests.a_library_that_is_not_there()
	local library, why = start({ adapter_name = "headers", name = "none", version = "", path = "/nonexistent/libnone.so", directories = {}, library = "/nonexistent/libnone.so",
		permissions = libraries.no_permissions(), adapter_options = { headers = { "none.h" } } })
	if library then
		wait_for(function() return library:state() ~= "starting" end)
		local results, trouble = call(library, "none")
		eq(results, nil)
		eq(trouble ~= nil, true)
		library:close()
	else
		eq(type(why), "string")
	end
end

return tests
