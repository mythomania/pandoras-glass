-- What the tests build the library's parts from: this process's own memory,
-- the native libraries, and the fonts in the repository.
local ffi = require("ffi")

local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/.."
local arch = ({ x64 = "x86_64", arm64 = "aarch64" })[jit.arch]
local function native(name) return ffi.load(root .. "/native/linux-" .. arch .. "/" .. name) end

local M = { root = root, ffi = ffi }

M.memory = require("system.memory")(ffi)
M.files = require("system.files")(ffi)
M.zlib = require("system.zlib")(ffi, native("libz.so"))
M.hb = require("system.harfbuzz")(ffi, native("libharfbuzz.so"), jit.off)
M.png = require("draw.png")(M.memory, M.zlib)
M.outline = require("text.outline")(M.memory)
M.paint = require("text.paint")(M.memory, M.outline, M.png)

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
