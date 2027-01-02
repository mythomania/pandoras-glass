-- What the tests are handed: the library's parts, built from the C libraries, and the fonts in the repository. It is itself
-- handed what lua/pdog_tests/run.lua has of the outside, and keeps the FFI from the tests.
--
-- Each part is made when a test first asks for it: what a test never asks for, it doesn't depend on.
local outside = ...
local root = outside.root

local M = { root = root, clock = outside.clock, collectgarbage = outside.collectgarbage, jit_flush = outside.jit_flush, sandbox = outside.sandbox,
	bytecode = outside.bytecode, library = outside.library, read = outside.read, remove = outside.remove, compile = outside.compile,
	architecture = outside.architecture, platform = "linux-" .. outside.architecture }

-- What a file of lua/pdog_tests/ returns when it's handed this table.
function M.load(path) return outside.load(path)(M) end

local native = root .. "/native/" .. M.platform .. "/"
M.HARFBUZZ, M.SQLITE = native .. "libharfbuzz.so", native .. "libsqlite.so"
M.BUNDLED = root .. "/data/fonts/MPLUS1p-Regular.ttf"
function M.test_font(name) return root .. "/data/tests/fonts/" .. name end
-- A face that has all weights and nothing but the letter I.
M.WEIGHTS = M.test_font("var.ttf")

local function make_bind()
	return require("bind.bind")({ ffi = outside.ffi, uncompiled = outside.jit_off, compile = outside.compile,
		read = outside.read, require = outside.library, platform = M.platform,
		provided = { ["libc.musl-" .. outside.architecture .. ".so.1"] = true } })
end
local function all(entry, path)
	if path then outside.note(path) end
	local library, problems = M.shared_bind.all(entry, path)
	return library or error(problems[1].file .. ": " .. problems[1].message)
end

local parts = {}
function parts.shared_bind() return make_bind() end
function parts.libraries() return require("bind.libraries")(root .. "/") end
function parts.memory() return M.shared_bind.memory end
-- lua/bind opens no library once C was called, so whoever asks for one opens all.
function parts.opened()
	return { libc = all(M.libraries.libc), harfbuzz = all(M.libraries.harfbuzz, M.HARFBUZZ), sqlite = all(M.libraries.sqlite, M.SQLITE) }
end
function parts.harfbuzz() return M.opened.harfbuzz end
function parts.sqlite() return M.opened.sqlite end
function parts.libc()
	local c = M.opened.libc
	-- Whatever is read or started past `read`, a test can depend on: see lua/pdog_tests/run.lua.
	local own = setmetatable({}, { __index = c })
	for _, name in ipairs({ "open", "open_O_CREAT", "opendir", "posix_spawn" }) do
		own[name] = function(...)
			outside.note_all()
			return c[name](...)
		end
	end
	return own
end
function parts.files() return require("linux.files")(M.libc, M.memory) end
function parts.now_ms() return require("linux.processes").create_process_functions(M.libc).now_ms end
function parts.zlib() return require("inflate")(M.memory) end
function parts.hb() return require("text.harfbuzz")(M.harfbuzz, M.memory) end
function parts.png() return require("draw.png_decoder")(M.memory, M.zlib) end
function parts.outline() return require("text.glyph_rasterizer")(M.memory) end
function parts.compositor() return M.load("compositor.lua") end
function parts.paint() return require("text.color_glyphs")(M.memory, M.outline, M.png) end
setmetatable(M, { __index = function(_, name)
	local value = parts[name] and parts[name]()
	M[name] = value
	return value
end })

-- What starts processes of our own: worker_process.lua's start.
function M.companions(sockets)
	return require("linux.worker_process").create_worker_process_starter({ c = M.libc, memory = M.memory, architecture = M.architecture, root = root, socket_event_loop = sockets, now_ms = M.now_ms })
end

-- What starts locked processes (sandboxed_process.process), as linux.system does it, and signal(process, number), for tests that do something to them. log(why): what goes wrong while they
-- tell something.
function M.locked(sockets, log)
	local c, last, pids = M.libc, nil, setmetatable({}, { __mode = "k" })
	local noting = setmetatable({ posix_spawn = function(...)
		local pid, why = c.posix_spawn(...)
		last = pid
		return pid, why
	end }, { __index = c })
	local start = require("sandboxed_process.process")({ start_process = require("linux.sandboxed_process").create_sandboxed_process_starter({ c = noting, memory = M.memory, architecture = M.architecture, root = root, socket_event_loop = sockets,
		read_file = function(path) return (M.files.read_file(path)) end, now_ms = M.now_ms }), schedule = sockets.schedule, now_ms = M.now_ms, log = log })
	return function(work)
		local process, why = start(work)
		if process then pids[process] = last end
		return process, why
	end, function(process, number) return c.kill(assert(pids[process]), number) end
end

-- lua/bind for its own tests, another than the one the library's parts were built with, and the entries of its libraries.
function M.bind()
	outside.note_all()
	M.made_bind = M.made_bind or make_bind()
	return M.made_bind, M.libraries
end

-- linux.sockets and linux.descriptors, which tell log what goes wrong.
function M.connections(log)
	local c = M.libc
	local sockets = require("linux.sockets").create_socket_event_loop(c, M.memory, log)
	local descriptors = require("linux.descriptors").create_descriptor_functions(c, M.memory, sockets.watch_descriptor)
	-- Two connected sockets.
	local function pair()
		local one, other = c.socketpair(c.AF_UNIX, c.SOCK_STREAM, 0)
		return sockets.socket_from_descriptor(assert(one)), sockets.socket_from_descriptor(other)
	end
	return sockets, descriptors, pair
end
function M.socket_pair()
	local _, _, pair = M.connections(error)
	return pair()
end
function M.is_close_on_exec(fd) return M.libc.fcntl_F_GETFD(fd) == M.libc.FD_CLOEXEC end

-- text.fonts for a user's locale, with system's fonts or none.
function M.fonts(locale, system)
	return require("text.fonts")({ harfbuzz = M.hb, files = M.files, locale = locale or "C", system_fonts = system })
end
function M.glyphs(budget) return require("text.glyphs")(M.outline, M.paint, budget or 2 ^ 24, M.memory) end
-- A layout style of the bundled font alone.
function M.style(size)
	local fonts = M.fonts()
	return { fonts = fonts.create_font_list({ assert(fonts.load_face(M.BUNDLED)) }), size = size or 16 }
end
-- The fonts for text of a weight.
local weighing
function M.weighing(weight)
	weighing = weighing or M.fonts()
	return weighing.create_font_list({ assert(weighing.load_face(M.WEIGHTS, 0, { wght = weight })) })
end

-- What becomes of plain data that is written down and read again.
function M.through_text(value)
	local plain = require("object_store.lua_table_text")
	return assert(plain.parse_value(plain.serialize_value(value)))
end

function M.eq(got, want, what)
	if got ~= want then
		error((what and what .. ": " or "") .. "expected " .. tostring(want) .. ", got " .. tostring(got), 2)
	end
end

return M
