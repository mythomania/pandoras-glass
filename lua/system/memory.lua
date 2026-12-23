-- Plain memory for the code that computes on pixels and bytes, so that it
-- needs no access to the FFI, which reaches everything else too.
--
--   memory(ffi) -> {
--     bytes(n), pixels(n), floats(n): zeroed arrays of n uint8_t, uint32_t
--       and float, indexed from 0 and freed when unreferenced;
--     view(s), words(s): the bytes of Lua string s as read-only uint8_t
--       and uint32_t (native byte order), valid while s is referenced;
--     copy(dst, src, n): n bytes, not overlapping; src may be a string;
--     move(dst, src, n): n bytes, which may overlap;
--     string(p, n): n bytes at p as a Lua string;
--     from_double(v), to_double(s): a number as its 8 bytes, and back }
local libc = require("system.libc")

return function(ffi)
	local C = libc(ffi)
	local bytes, pixels, floats = ffi.typeof("uint8_t[?]"), ffi.typeof("uint32_t[?]"), ffi.typeof("float[?]")
	local byte_view, word_view = ffi.typeof("const uint8_t *"), ffi.typeof("const uint32_t *")
	local double = ffi.typeof("double[1]")
	return {
		bytes = function(n) return bytes(n) end,
		pixels = function(n) return pixels(n) end,
		floats = function(n) return floats(n) end,
		view = function(s) return ffi.cast(byte_view, s) end,
		words = function(s) return ffi.cast(word_view, s) end,
		copy = function(dst, src, n) ffi.copy(dst, src, n) end,
		move = function(dst, src, n) C.memmove(dst, src, n) end,
		string = function(p, n) return ffi.string(p, n) end,
		from_double = function(v) return ffi.string(double(v), 8) end,
		to_double = function(s)
			local d = double()
			ffi.copy(d, s, 8)
			return d[0]
		end,
	}
end
