-- The file system. Functions that can fail return nil plus a message
-- naming the path.
--
--   files(c, memory) -> the functions below; c: the C library (c.libc);
--     memory: bind.memory
local libc = require("c.libc")
local memories = require("bind.memory")
local path = require("path")

-- What is read at once from a file whose size isn't known.
local CHUNK = 65536

--: local View = memories.View
--: local Descriptor = libc.Descriptor
--: local Stat = path.Stat
--: local Entry = path.Entry

-- What C is given for p. No file has a zero byte in its name, but a
-- configuration file or a theme can name one that does: that is given as a
-- name below a file, where nothing is.
local function named(p)
	--: is(p, String)
	return p:find("\0", 1, true) and "/dev/null/none" or p
end

return function(c, memory)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	local M = {}

	-- reason: what C put in errno, or nil if it gave none.
	local function message(what, p, reason)
		--: is(what, String)
		--: is(p, String)
		--: is(reason, Optional(Number))
		return what .. " " .. p .. ": " .. (reason and c.strerror(reason) or "no reason given")
	end

	local File = {}
	File.__index = File

	-- Reads bytes into room, as many as fit unless the file ends before.
	-- Returns how many, or nil and why.
	function File:fill(room)
		--: is(room, memories.Bytes)
		local fd = self.fd
		if not fd then return nil, "cannot read " .. self.path .. ": it is closed" end
		local got = 0
		while got < room:size() do
			local n, reason = c.read(fd, room:part(got, room:size() - got))
			if n == 0 then break end
			if n then
				got = got + n
			elseif reason ~= c.EINTR then
				return nil, message("cannot read", self.path, reason)
			end
		end
		return got
	end

	-- At most n bytes, "" at the end.
	function File:read(n)
		local room = memory.Bytes(n)
		local got, err = self:fill(room)
		if not got then return nil, err end
		return room:text(0, got)
	end

	function File:seek(offset)
		local fd = self.fd
		if not fd then return nil, "cannot seek in " .. self.path .. ": it is closed" end
		local at, reason = c.lseek(fd, offset, c.SEEK_SET)
		if not at then return nil, message("cannot seek in", self.path, reason) end
		return true
	end

	function File:close()
		local fd = self.fd
		if fd then c.close(fd) end
		self.fd = nil
	end

	function M.open(p)
		--: is(p, String)
		local fd, reason = c.open(named(p), c.O_RDONLY + c.O_CLOEXEC)
		if not fd then return nil, message("cannot open", p, reason) end
		return setmetatable({ fd = fd, path = p }, File)
	end

	function M.read_file(p)
		local f, err = M.open(p)
		if not f then return nil, err end
		local parts = {}
		local chunk, why = f:read(CHUNK)
		while chunk and #chunk == CHUNK do
			parts[#parts + 1] = chunk
			chunk, why = f:read(CHUNK)
		end
		f:close()
		if not chunk then return nil, why end
		parts[#parts + 1] = chunk
		return table.concat(parts)
	end

	-- Of what p links to.
	function M.stat(p)
		--: is(p, String)
		local st = c.new.stat(1)
		local ok, reason = c.stat(named(p), st)
		if not ok then return nil, message("cannot read file information of", p, reason) end
		return { size = st:get_st_size(0), mtime = st:get_st_mtime(0), mtime_ns = st:get_st_mtim_tv_nsec(0) }
	end
	--: is_function(M.stat, { String }, { Optional(Stat), Optional(String) })

	-- A file's bytes, without making a String of them: font files run to tens
	-- of megabytes.
	function M.read_bytes(p)
		local st = M.stat(p)
		-- Those that don't know their size say 0.
		if not st or st.size == 0 then
			local s, why = M.read_file(p)
			if not s then return nil, why end
			return memory.view(s)
		end
		local f, failed = M.open(p)
		if not f then return nil, failed end
		local room = memory.Bytes(st.size)
		local got, why = f:fill(room)
		f:close()
		if not got then return nil, why end
		return got < st.size and room:part(0, got) or room
	end
	--: is_function(M.read_bytes, { String }, { Optional(View), Optional(String) })

	-- "dir", "file" (anything else that exists) or nil, following links.
	function M.kind(p)
		--: is(p, String)
		local dir = c.opendir(named(p))
		if dir then
			c.closedir(dir)
			return "dir"
		end
		return c.access(named(p), c.F_OK) and "file" or nil
	end

	function M.is_link(p)
		--: is(p, String)
		return c.readlink(named(p), memory.Bytes(1)) ~= nil
	end

	-- What a directory holds, sorted by name.
	function M.list(p)
		--: is(p, String)
		local dir, reason = c.opendir(named(p))
		if not dir then return nil, message("cannot list", p, reason) end
		local out = {}
		--: is(out, List(Entry))
		local e = c.readdir(dir)
		while e do
			local name, type_ = e:get_d_name(0), e:get_d_type(0)
			if name ~= "." and name ~= ".." then
				local kind
				if type_ == c.DT_DIR then
					kind = "dir"
				elseif type_ == c.DT_REG then
					kind = "file"
				elseif type_ == c.DT_LNK then
					kind = "link"
				else -- a file system that doesn't say
					local full = path.join(p, name)
					kind = M.is_link(full) and "link" or M.kind(full) or "file"
				end
				out[#out + 1] = { name = name, kind = kind }
			end
			e = c.readdir(dir)
		end
		c.closedir(dir)
		table.sort(out, function(a, b) return a.name < b.name end)
		return out
	end

	function M.realpath(p)
		--: is(p, String)
		local real, reason = c.realpath(named(p), memory.Bytes(c.PATH_MAX))
		if not real then return nil, message("cannot resolve", p, reason) end
		return real
	end

	-- The working directory.
	function M.cwd()
		local dir, reason = c.getcwd(memory.Bytes(c.PATH_MAX))
		if not dir then return nil, message("cannot find", "the working directory", reason) end
		return dir
	end

	local function make_dirs(p)
		if M.kind(p) == "dir" then return true end
		local up = path.dirname(p)
		if up ~= p then
			local ok, err = make_dirs(up)
			if not ok then return nil, err end
		end
		local ok, reason = c.mkdir(p, 511) -- 0777, less the umask
		if ok or M.kind(p) == "dir" then return true end
		return nil, message("cannot create directory", p, reason)
	end
	--: is_function(make_dirs, { String }, { Optional(Boolean), Optional(String) })

	local function write_all(fd, bytes)
		--: is(fd, Descriptor)
		--: is(bytes, View)
		local sent = 0
		while sent < bytes:size() do
			local n, reason = c.write(fd, bytes:view(sent, bytes:size() - sent))
			if n then
				sent = sent + n
			elseif reason ~= c.EINTR then
				return false, reason
			end
		end
		return true
	end

	-- Writes p in one step (a reader sees the old contents or the new), making
	-- its directory.
	function M.replace_file(p, bytes)
		--: is(p, String)
		local ok, err = make_dirs(path.dirname(p))
		if not ok then return nil, err end
		local tmp = p .. ".tmp" .. c.getpid()
		-- One left by a process that had this id and died.
		c.unlink(tmp)
		local fd, reason = c.open_O_CREAT(tmp, c.O_WRONLY + c.O_CREAT + c.O_EXCL + c.O_CLOEXEC, 420) -- 0644
		if not fd then return nil, message("cannot create", tmp, reason) end
		local written, why = write_all(fd, memory.view(bytes))
		c.close(fd)
		if not written then
			c.unlink(tmp)
			return nil, message("cannot write", tmp, why)
		end
		local renamed, cause = c.rename(tmp, p)
		if not renamed then
			c.unlink(tmp)
			return nil, message("cannot replace", p, cause)
		end
		return true
	end

	return M
end
