-- Decompression (zlib and gzip data) and CRC-32, by the zlib library.
--
--   zlib(ffi, lib) -> { decoder, crc32, decompress }; lib: the loaded
--     library.
--   decoder() -> d: d:push(data, emit) -> true, or nil and why: calls
--     emit(chunk) for each decoded chunk; d:finish() -> true, or nil and
--     why when the data ended early. Gzip members may follow each other.
--   decompress(data) -> the whole of it decoded, or nil and why
--   crc32(crc, data) -> crc (0 to start) continued over data
local DECLARATIONS = [[
	typedef struct {
		const uint8_t *next_in; unsigned int avail_in; unsigned long total_in;
		uint8_t *next_out; unsigned int avail_out; unsigned long total_out;
		const char *msg; void *state;
		void *zalloc, *zfree, *opaque;
		int data_type; unsigned long adler, reserved;
	} z_stream;
	const char *zlibVersion(void);
	int inflateInit2_(z_stream *s, int window_bits, const char *version, int stream_size);
	int inflate(z_stream *s, int flush);
	int inflateReset(z_stream *s);
	int inflateEnd(z_stream *s);
	unsigned long crc32(unsigned long crc, const uint8_t *buf, unsigned int len);
]]

local Z_OK, Z_STREAM_END, Z_BUF_ERROR = 0, 1, -5
-- The largest window, and the header (zlib or gzip) told from the data.
local WINDOW_BITS = 15 + 32
local CHUNK = 65536

return function(ffi, lib)
	-- The declarations are global to the process and can't be repeated.
	if not pcall(ffi.typeof, "z_stream") then ffi.cdef(DECLARATIONS) end

	local M = {}
	local Decoder = {}
	Decoder.__index = Decoder

	function M.decoder()
		local s = ffi.new("z_stream")
		local rc = lib.inflateInit2_(s, WINDOW_BITS, lib.zlibVersion(), ffi.sizeof("z_stream"))
		if rc ~= Z_OK then error("inflateInit2 failed (" .. rc .. ")") end
		ffi.gc(s, lib.inflateEnd)
		return setmetatable({ s = s, out = ffi.new("uint8_t[?]", CHUNK), ended = false }, Decoder)
	end

	function Decoder:push(data, emit)
		local s = self.s
		s.next_in = ffi.cast("const uint8_t *", data)
		s.avail_in = #data
		local more = #data > 0
		while more do
			if self.ended then
				lib.inflateReset(s)
				self.ended = false
			end
			s.next_out = self.out
			s.avail_out = CHUNK
			local rc = lib.inflate(s, 0)
			local n = CHUNK - s.avail_out
			if n > 0 then emit(ffi.string(self.out, n)) end
			if rc == Z_STREAM_END then
				self.ended = true
			elseif rc ~= Z_OK and rc ~= Z_BUF_ERROR then
				return nil, "inflate: " .. (s.msg ~= nil and ffi.string(s.msg) or ("error " .. rc))
			end
			-- A full chunk may leave output pending with no input left.
			more = s.avail_in > 0 or (n == CHUNK and not self.ended)
		end
		return true
	end

	function Decoder:finish()
		if not self.ended then return nil, "compressed data is truncated" end
		return true
	end

	function M.decompress(data)
		local parts = {}
		local d = M.decoder()
		local ok, err = d:push(data, function(chunk) parts[#parts + 1] = chunk end)
		if ok then ok, err = d:finish() end
		if not ok then return nil, err end
		return table.concat(parts)
	end

	function M.crc32(crc, data)
		return tonumber(lib.crc32(crc, ffi.cast("const uint8_t *", data), #data))
	end

	return M
end
