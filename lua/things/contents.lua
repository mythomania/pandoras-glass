-- Large contents of a store: pictures, films, books. Each is a file that is written once, named by the SHA-256 of its bytes.
-- docs/store.md, "Parts and large contents", says why. What refers to them is in things.kept; who may read them, things.store says.
--
--   contents.open({ files, memory, directory, random, clock }) -> contents. files: linux.files; directory: made when it's first needed;
--     random, clock: as things.kept has them. Hashes are their 32 bytes
--   contents:begin() -> incoming, or nil and why: a new file. incoming.name; incoming:write(text) -> true, or nil and why: more of it, at
--     its end; incoming:close()
--   contents:taking(name, path) -> step: what is in that new file becomes a content, or a copy of the file at `path`, put into a new file
--     with this name. step() -> whether it's done, then the hash and size, or nil, nil and why. Each step is a small piece, but the last one
--     waits for the disk. Whatever ends it in between, it can be begun again with the same
--   contents:drop(name): a new file that nobody wants
--   contents:path(hash), contents:is_there(hash), contents:read(hash, at, count) -> bytes from `at` on (from 0), fewer at the end, or nil and why
--   contents:erase(hash, time): removes one that was erased from the store at that time
--   contents:sweeping(kept) -> step() -> whether there is more: takes away what programs left that ended in between
local digest = require("things.digest")
local hash = require("web.hash")
local kept_things = require("things.kept")
local on_disk = require("files.on_disk")
local memories = require("bind.memory")

local M = {}

-- So much is read, hashed and written in one step: about 3 ms.
local PIECE = 2 ^ 18
-- What nothing refers to is left alone for so long (s): somebody may be about to.
local LEFT = 86400
-- How many files one step of sweeping looks at.
local AT_ONCE = 100

--: Options = { files = on_disk.Files, memory = memories.Memory, directory = String, random = Function({ Number }, { String }), clock = Function({}, { Number }) }
--: Step = Function({}, { Boolean, Optional(String), Optional(Number), Optional(String) })

local Contents = {}
Contents.__index = Contents
local Incoming = {}
Incoming.__index = Incoming

function M.open(options)
	--: is(options, Options)
	return setmetatable({ files = options.files, memory = options.memory, directory = options.directory, random = options.random, clock = options.clock }, Contents)
end
--: is_function(M.open, { Options }, { Contents })

local function in_directory(self, name)
	--: is(self, Contents)
	--: is(name, String)
	return self.directory .. "/" .. name
end

function Contents:path(named)
	--: is(named, String)
	return in_directory(self, hash.hex(named))
end

function Contents:is_there(named)
	--: is(named, String)
	return self.files.stat(self:path(named)) ~= nil
end

function Contents:new_name() return "new-" .. hash.hex(self.random(16)) end

function Contents:begin()
	local ok, why = self.files.make_private(self.directory)
	if not ok then return nil, why end
	local name = self:new_name()
	local file, reason = self.files.create(in_directory(self, name))
	if not file then return nil, reason end
	return setmetatable({ name = name, file = file, memory = self.memory }, Incoming)
end
--: is_function(Contents.begin, { Contents }, { Optional(Incoming), Optional(String) })

function Incoming:write(text)
	--: is(text, String)
	return self.file:write(self.memory.view(text))
end

function Incoming:close() self.file:close() end

function Contents:drop(name)
	--: is(name, String)
	self.files.remove(in_directory(self, name))
end

function Contents:read(named, at, count)
	--: is(named, String)
	--: is(at, Number); is(count, Number)
	local file, why = self.files.open(self:path(named))
	if not file then return nil, why end
	local bytes, reason = file:bytes(at, count)
	file:close()
	if not bytes then return nil, reason end
	return bytes:text(0, bytes:size())
end
--: is_function(Contents.read, { Contents, String, Number, Number }, { Optional(String), Optional(String) })

function Contents:taking(name, from)
	--: is(name, String)
	--: is(from, Optional(String))
	local files, to = self.files, in_directory(self, name)
	local room, sum, size = self.memory.Bytes(PIECE), digest(self.memory), 0
	local source, into = nil, nil
	--: is(source, Optional(on_disk.File))
	--: is(into, Optional(on_disk.File))
	local function open()
		if not from then
			local file, why = files.open(to)
			source, into = file, file
			return file ~= nil, why
		end
		local ok, why = files.make_private(self.directory)
		if not ok then return false, why end
		-- Anything else could never end.
		if files.kind(from) ~= "file" then return false, "there is no file " .. from end
		local file, reason = files.open(from)
		if not file then return false, reason end
		source = file
		-- Of a time before, which something ended.
		files.remove(to)
		local new, trouble = files.create(to)
		into = new
		return new ~= nil, trouble
	end
	--: is_function(open, {}, { Boolean, Optional(String) })
	local function fail(why)
		--: is(why, Optional(String))
		if source then source:close() end
		if into then into:close() end
		files.remove(to)
		return true, nil, nil, why or "it can't be stored"
	end
	--: is_function(fail, { Optional(String) }, { Boolean, Optional(String), Optional(Number), Optional(String) })
	local step = function()
		if not source then
			local ok, why = open()
			if not ok then return fail(why) end
		end
		local reading, writing = source, into
		if not reading or not writing then return fail(nil) end
		local got, why = reading:fill(room)
		if not got then return fail(why) end
		sum.add(room, got)
		size = size + got
		if from and got > 0 then
			local ok, reason = writing:write(room:view(0, got))
			if not ok then return fail(reason) end
		end
		if got == PIECE then return false end
		-- First the bytes, then the name, then that the name is there. Only then does anybody hear of it: so no change can name what a power
		-- cut would take away.
		local ok, reason = writing:sync()
		if not ok then return fail(reason) end
		reading:close()
		writing:close()
		local named = sum.finish()
		-- One that is there already is the same, or was damaged. It's as new then, so nobody sweeps it away.
		local moved, trouble = files.rename(to, self:path(named))
		if not moved then return fail(trouble) end
		local is_sure, problem = files.sync_dir(self.directory)
		if not is_sure then return true, nil, nil, problem end
		return true, named, size
	end
	--: is(step, Step)
	return step
end
--: is_function(Contents.taking, { Contents, String, Optional(String) }, { Step })

-- What remove of kept:finish_erasing does. A file that is newer than that was written again since, by somebody who is about to name it.
function Contents:erase(named, time)
	--: is(named, String); is(time, Number)
	local path = self:path(named)
	local stat = self.files.stat(path)
	if stat and stat.mtime <= time then self.files.remove(path) end
end

local function from_hex(name)
	--: is(name, String)
	if #name ~= 64 or name:find("[^0-9a-f]") then return nil end
	return (name:gsub("..", function(two)
		--: is(two, String)
		return string.char(tonumber(two, 16) or 0)
	end))
end
--: is_function(from_hex, { String }, { Optional(String) })

function Contents:sweeping(kept)
	--: is(kept, kept_things.Kept)
	local names, at = self.files.list(self.directory) or {}, 0
	return function()
		for _ = 1, AT_ONCE do
			at = at + 1
			local one = names[at]
			if not one then return false end
			local named = from_hex(one.name)
			-- Anything else isn't ours.
			if one.name:match("^new%-%x+$") or named and not kept:is_content(named) then
				local file = in_directory(self, one.name)
				-- Somebody else could be about to name it, or have just written it anew.
				kept:alone(function()
					local stat = self.files.stat(file)
					if stat and stat.mtime < self.clock() - LEFT and not (named and kept:is_content(named)) then self.files.remove(file) end
				end)
			end
		end
		return true
	end
end
--: is_function(Contents.sweeping, { Contents, kept_things.Kept }, { Function({}, { Boolean }) })

M.Contents = Contents

return M
