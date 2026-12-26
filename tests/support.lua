-- What the tests are handed: the library's parts, built from the C libraries,
-- and the fonts in the repository. It is itself handed what tests/run.lua has
-- of the outside, and keeps the FFI from the tests.
local outside = ...
local root = outside.root

local M = { root = root, clock = outside.clock, collectgarbage = outside.collectgarbage, jit_flush = outside.jit_flush, sandbox = outside.sandbox,
	bytecode = outside.bytecode, library = outside.library, library_files = outside.library_files,
	read = outside.read, remove = outside.remove, example = outside.example, look = outside.example }

M.architecture = outside.architecture
M.platform = "linux-" .. outside.architecture
M.HARFBUZZ = root .. "/native/linux-" .. outside.architecture .. "/libharfbuzz.so"

local function make_bind()
	return require("bind.bind")({ ffi = outside.ffi, uncompiled = outside.jit_off, compile = outside.compile,
		read = outside.read, require = outside.library, platform = M.platform,
		provided = { ["libc.musl-" .. outside.architecture .. ".so.1"] = true } })
end
M.libraries = require("bind.libraries")(root .. "/")

local bind = make_bind()
local function all(entry, path)
	local library, problems = bind.all(entry, path)
	return library or error(problems[1].file .. ": " .. problems[1].message)
end
local c, hb = all(M.libraries.libc), all(M.libraries.harfbuzz, M.HARFBUZZ)
M.ROWS = root .. "/native/linux-" .. outside.architecture .. "/librows.so"
M.rows = all(M.libraries.rows, M.ROWS)

M.memory = bind.memory
M.libc, M.harfbuzz = c, hb
M.files = require("linux.files")(c, M.memory)
M.now_ms = require("linux.processes")(c).now_ms
-- What starts processes of our own: companions.lua's start.
function M.companions(sockets)
	return require("linux.companions").new({ c = c, memory = M.memory, architecture = M.architecture, root = root, socket = sockets, now_ms = M.now_ms }).start
end
M.zlib = require("inflate")(M.memory)
M.hb = require("text.harfbuzz")(hb, M.memory)
M.png = require("draw.png")(M.memory, M.zlib)
M.outline = require("text.outline")(M.memory)
M.paint = require("text.paint")(M.memory, M.outline, M.png)

-- lua/bind for its own tests, another than the one the library's parts were
-- built with, and the entries of its libraries.
function M.bind()
	M.made_bind = M.made_bind or make_bind()
	M.compile = outside.compile
	return M.made_bind, M.libraries
end

-- linux.sockets and linux.descriptors, which tell log what goes wrong.
function M.connections(log)
	local sockets = require("linux.sockets")(c, M.memory, log)
	local descriptors = require("linux.descriptors")(c, M.memory, sockets.watch)
	-- Two connected sockets.
	local function pair()
		local one, other = c.socketpair(c.AF_UNIX, c.SOCK_STREAM, 0)
		return sockets.socket(assert(one)), sockets.socket(other)
	end
	return sockets, descriptors, pair
end

function M.socket_pair()
	local _, _, pair = M.connections(error)
	return pair()
end

function M.is_close_on_exec(fd) return c.fcntl_F_GETFD(fd) == c.FD_CLOEXEC end

-- text.fonts for a user's locale, with system's fonts or none.
function M.fonts(locale, system)
	return require("text.fonts")({ hb = M.hb, files = M.files, locale = locale or "C", system = system })
end

function M.glyphs(budget) return require("text.glyphs")(M.outline, M.paint, budget or 2 ^ 24) end

M.BUNDLED = root .. "/data/fonts/MPLUS1p-Regular.ttf"
function M.test_font(name) return root .. "/tests/fonts/" .. name end

-- A layout style of the bundled font alone.
function M.style(size)
	local fonts = M.fonts()
	return { fonts = fonts.list({ assert(fonts.face(M.BUNDLED)) }), size = size or 16 }
end

-- The fonts for text of a weight, from a face that has all of them and nothing but the letter I. M.WEIGHTS: its file.
M.WEIGHTS = M.test_font("var.ttf")
local weighing = M.fonts()
function M.weighing(weight) return weighing.list({ assert(weighing.face(M.WEIGHTS, 0, { wght = weight })) }) end

-- What becomes of plain data that is written down and read again.
function M.through_text(value)
	local plain = require("things.plain")
	return assert(plain.read(plain.write(value)))
end

function M.eq(got, want, what)
	if got ~= want then
		error((what and what .. ": " or "") .. "expected " .. tostring(want) .. ", got " .. tostring(got), 2)
	end
end

-- For tests/stored.lua.
M.ui_texts = require("ui_texts")

return M
