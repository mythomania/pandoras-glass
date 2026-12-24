-- What the tests are handed: the library's parts, built from this process's
-- own memory and the native libraries, and the fonts in the repository. It is
-- itself handed what tests/run.lua has of the outside, and keeps the FFI from
-- the tests.
local outside = ...
local ffi, root, native = outside.ffi, outside.root, outside.native

local M = { root = root, clock = outside.clock, collectgarbage = outside.collectgarbage, jit_flush = outside.jit_flush, sandbox = outside.sandbox,
	bytecode = outside.bytecode, library = outside.library, library_files = outside.library_files,
	read = outside.read }

M.memory = require("system.memory")(ffi)
M.files = require("system.files")(ffi)
M.zlib = require("system.zlib")(ffi, native("libz.so"))
M.hb = require("system.harfbuzz")(ffi, native("libharfbuzz.so"), outside.jit_off)
M.png = require("draw.png")(M.memory, M.zlib)
M.outline = require("text.outline")(M.memory)
M.paint = require("text.paint")(M.memory, M.outline, M.png)

-- lua/bind, made when first used, and the entries of its libraries.
function M.bind()
	if not M.made_bind then
		M.made_bind = require("bind.bind")({ ffi = ffi, uncompiled = outside.jit_off, compile = outside.compile,
			read = outside.read, require = outside.library, architecture = outside.architecture,
			provided = { ["libc.musl-" .. outside.architecture .. ".so.1"] = true } })
		M.libraries = require("bind.libraries")(root .. "/")
		M.compile = outside.compile
	end
	return M.made_bind, M.libraries
end
M.architecture = outside.architecture
M.HARFBUZZ = root .. "/native/linux-" .. outside.architecture .. "/libharfbuzz.so"

ffi.cdef([[ int socketpair(int domain, int type, int protocol, int fds[2]); ]])
local C = require("system.libc")(ffi)

-- system.sockets and system.descriptors, which tell log what goes wrong.
function M.connections(log)
	local sockets = require("system.sockets")(ffi, log)
	local descriptors = require("system.descriptors")(ffi, sockets.watch)
	-- Two connected sockets.
	local function pair()
		local fds = ffi.new("int[2]")
		assert(C.socketpair(1, 1, 0, fds) == 0)
		return sockets.socket(fds[0]), sockets.socket(fds[1])
	end
	return sockets, descriptors, pair
end

function M.is_close_on_exec(fd)
	local F_GETFD, FD_CLOEXEC = 1, 1
	return C.fcntl(fd, F_GETFD) % 2 == FD_CLOEXEC
end

-- text.fonts for a user's locale, with system's fonts or none.
function M.fonts(locale, system)
	return require("text.fonts")({ hb = M.hb, map_file = M.files.map_file, locale = locale or "C", system = system })
end

function M.glyphs(budget) return require("text.glyphs")(M.outline, M.paint, budget or 2 ^ 24) end

M.BUNDLED = root .. "/data/fonts/MPLUS1p-Regular.ttf"
function M.test_font(name) return root .. "/tests/fonts/" .. name end

-- A layout style of the bundled font alone.
function M.style(size)
	local fonts = M.fonts()
	return { fonts = fonts.list({ assert(fonts.face(M.BUNDLED)) }), size = size or 16 }
end

function M.eq(got, want, what)
	if got ~= want then
		error((what and what .. ": " or "") .. "expected " .. tostring(want) .. ", got " .. tostring(got), 2)
	end
end

return M
