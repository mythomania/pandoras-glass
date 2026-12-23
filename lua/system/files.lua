-- The file system. Functions that can fail return nil plus a message
-- naming the path.
--
--   files(ffi) -> {
--     read_file(p) -> bytes
--     map_file(p) -> { ptr, size, keep }: a file's bytes mapped into memory
--       read-only for the rest of the process's life, so pages nobody
--       touches are never read (font files run to tens of megabytes);
--       read whole where mapping fails
--     open(p) -> file: file:read(n) -> at most n bytes ("" at the end),
--       file:seek(offset), file:close()
--     kind(p) -> "dir", "file" (anything else that exists) or nil,
--       following links
--     is_link(p)
--     stat(p) -> { size (bytes), mtime (seconds since the epoch), mtime_ns }
--       of what p links to
--     list(p) -> { { name, kind ("dir", "file" or "link") }, ... } sorted
--     realpath(p)
--     cwd()
--     replace_file(p, bytes) -> true: writes p in one step (a reader sees
--       the old contents or the new), making its directory }
local bit = require("bit")
local libc = require("system.libc")
local path = require("system.path")

local O_RDONLY, O_WRONLY, O_CREAT, O_EXCL, O_CLOEXEC = 0, 1, 0x40, 0x80, 0x80000
local PROT_READ, MAP_PRIVATE = 1, 2
local EINTR = 4
local DT_DIR, DT_REG, DT_LNK = 4, 8, 10
-- Offsets of st_size and st_mtim in struct stat, which 256 bytes hold.
local STAT_SIZE, SIZE_AT, MTIME_AT = 256, 48, 88
local CHUNK = 65536

return function(ffi)
	local C = libc(ffi)
	local M = {}

	local function fail(what, p)
		return nil, what .. " " .. p .. ": " .. ffi.string(C.strerror(ffi.errno()))
	end

	local File = {}
	File.__index = File

	function File:read(n)
		local buf = ffi.new("uint8_t[?]", n)
		local got = 0
		while got < n do
			local r = tonumber(C.read(self.fd, buf + got, n - got))
			if r < 0 then
				if ffi.errno() ~= EINTR then return fail("cannot read", self.path) end
			elseif r == 0 then
				break
			else
				got = got + r
			end
		end
		return ffi.string(buf, got)
	end

	function File:seek(offset)
		if C.lseek(self.fd, offset, 0) < 0 then return fail("cannot seek in", self.path) end
		return true
	end

	function File:close()
		if self.fd then C.close(self.fd) end
		self.fd = nil
	end

	function M.open(p)
		local fd = C.open(p, bit.bor(O_RDONLY, O_CLOEXEC))
		if fd < 0 then return fail("cannot open", p) end
		return setmetatable({ fd = fd, path = p }, File)
	end

	function M.read_file(p)
		local f, err = M.open(p)
		if not f then return nil, err end
		local parts = {}
		while true do
			local chunk, rerr = f:read(CHUNK)
			if not chunk then
				f:close()
				return nil, rerr
			end
			parts[#parts + 1] = chunk
			if #chunk < CHUNK then break end
		end
		f:close()
		return table.concat(parts)
	end

	function M.stat(p)
		local buf = ffi.new("uint8_t[?]", STAT_SIZE)
		if C.stat(p, buf) ~= 0 then return fail("cannot read file information of", p) end
		local mtime = ffi.cast("int64_t *", buf + MTIME_AT)
		return { size = tonumber(ffi.cast("int64_t *", buf + SIZE_AT)[0]), mtime = tonumber(mtime[0]),
			mtime_ns = tonumber(mtime[1]) }
	end

	function M.map_file(p)
		local st = M.stat(p)
		if st and st.size > 0 then
			local fd = C.open(p, bit.bor(O_RDONLY, O_CLOEXEC))
			if fd >= 0 then
				local ptr = C.mmap(nil, st.size, PROT_READ, MAP_PRIVATE, fd, 0)
				C.close(fd)
				if ptr ~= ffi.cast("void *", -1) then return { ptr = ptr, size = st.size } end
			end
		end
		local data, err = M.read_file(p)
		if not data then return nil, err end
		return { ptr = ffi.cast("const uint8_t *", data), size = #data, keep = data }
	end

	function M.kind(p)
		local d = C.opendir(p)
		if d ~= nil then
			C.closedir(d)
			return "dir"
		end
		return C.access(p, 0) == 0 and "file" or nil
	end

	function M.is_link(p)
		return C.readlink(p, ffi.new("char[1]"), 1) >= 0
	end

	function M.list(p)
		local d = C.opendir(p)
		if d == nil then return fail("cannot list", p) end
		local out = {}
		while true do
			local e = C.readdir(d)
			if e == nil then break end
			local name = ffi.string(e.name)
			if name ~= "." and name ~= ".." then
				local t, kind = e.type, nil
				if t == DT_DIR then
					kind = "dir"
				elseif t == DT_REG then
					kind = "file"
				elseif t == DT_LNK then
					kind = "link"
				else -- a file system that doesn't say
					local full = path.join(p, name)
					kind = M.is_link(full) and "link" or M.kind(full) or "file"
				end
				out[#out + 1] = { name = name, kind = kind }
			end
		end
		C.closedir(d)
		table.sort(out, function(a, b) return a.name < b.name end)
		return out
	end

	function M.realpath(p)
		local r = C.realpath(p, nil)
		if r == nil then return fail("cannot resolve", p) end
		local s = ffi.string(r)
		C.free(r)
		return s
	end

	function M.cwd()
		local buf = ffi.new("char[4096]")
		if C.getcwd(buf, 4096) == nil then return fail("cannot find", "the working directory") end
		return ffi.string(buf)
	end

	local function make_dirs(p)
		if M.kind(p) == "dir" then return true end
		local up = path.dirname(p)
		if up ~= p then
			local ok, err = make_dirs(up)
			if not ok then return nil, err end
		end
		if C.mkdir(p, 511) == 0 or M.kind(p) == "dir" then return true end -- 0777, less the umask
		return fail("cannot create directory", p)
	end

	function M.replace_file(p, bytes)
		local ok, err = make_dirs(path.dirname(p))
		if not ok then return nil, err end
		local tmp = p .. ".tmp" .. C.getpid()
		-- One left by a process that had this id and died.
		C.unlink(tmp)
		local fd = C.open(tmp, bit.bor(O_WRONLY, O_CREAT, O_EXCL, O_CLOEXEC), ffi.cast("int", 420)) -- 0644
		if fd < 0 then return fail("cannot create", tmp) end
		local src, sent = ffi.cast("const uint8_t *", bytes), 0
		while sent < #bytes do
			local n = tonumber(C.write(fd, src + sent, #bytes - sent))
			if n >= 0 then
				sent = sent + n
			elseif ffi.errno() ~= EINTR then
				err = select(2, fail("cannot write", tmp))
				C.close(fd)
				C.unlink(tmp)
				return nil, err
			end
		end
		C.close(fd)
		if C.rename(tmp, p) ~= 0 then
			err = select(2, fail("cannot replace", p))
			C.unlink(tmp)
			return nil, err
		end
		return true
	end

	return M
end
