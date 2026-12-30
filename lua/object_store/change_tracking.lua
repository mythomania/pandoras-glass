-- What changed in a thing, for whoever wants to know; it knows of no UI. A thing calls read(key) where it gives something
-- out and wrote(key) where it changes something. Two ways to use it:
--
--   A reader that uses little (a part of a UI) runs inside changes.reading(reader, f). It is told once when something it
--   read there is written: reader.changed becomes true, and reader.told(reader) is called.
--   One that uses much (an index of all songs) keeps a version and asks since(version) which keys were written after it.
--
-- Keys are the thing's own words, such as the id of a song. Whoever reads "*" is told of any write.
local M = {}

-- As many writes are remembered; who asks for older ones gets nil and has to look at everything.
local REMEMBERED = 4096

local Changes = {}
Changes.__index = Changes

-- Who reads the key; of: where that is found by key. It goes with the last reader, so that what nobody shows costs nothing.
--: Noted = { by = Map(ChangeReader, Boolean), count = Number, key = String, of = Map(String, Noted) }
-- reads: where the reader is noted, to take it out before it runs again.
--: ChangeReader = { is_invalidated = Boolean, reads = List(Noted), on_invalidated = Function({ ChangeReader }, {}) }

local current = nil
--: is(current, Optional(ChangeReader))

function M.new()
	local log, readers = {}, {}
	--: is(log, Map(Number, String))
	--: is(readers, Map(String, Noted))
	return setmetatable({ version = 0, log = log, readers = readers }, Changes)
end

function M.reader(told)
	--: is(told, Function({ ChangeReader }, {}))
	--: returns(ChangeReader)
	local reads = {}
	--: is(reads, List(Noted))
	return { is_invalidated = false, reads = reads, on_invalidated = told }
end

function M.forget(reader)
	--: is(reader, ChangeReader)
	--: returns()
	for _, noted in ipairs(reader.reads) do
		if noted.by[reader] then
			noted.by[reader], noted.count = nil, noted.count - 1
			if noted.count == 0 and noted.of[noted.key] == noted then noted.of[noted.key] = nil end
		end
	end
	reader.reads = {}
end

-- Runs f; what it reads is what reader depends on from here on. Gives f's result, or nil and why it failed.
function M.track_reads(reader, f)
	--: is(reader, ChangeReader)
	M.forget(reader)
	reader.is_invalidated = false
	local before = current
	current = reader
	local worked, result_or_why = pcall(f)
	current = before
	if not worked then return nil, result_or_why end
	return result_or_why, nil
end

-- Runs f so that nobody depends on what it reads.
function M.run_untracked(f)
	local before = current
	current = nil
	local worked, result_or_why = pcall(f)
	current = before
	if not worked then error(result_or_why, 0) end
	if result_or_why == nil then error("nothing was returned", 0) end
	return result_or_why
end

function Changes:read(key)
	--: is(key, String)
	--: returns()
	local reader = current
	if not reader then return end
	local known = self.readers[key]
	local noted = known or { by = {}, count = 0, key = key, of = self.readers }
	--: is(noted, Noted)
	if not noted.by[reader] then
		noted.by[reader], noted.count = true, noted.count + 1
		reader.reads[#reader.reads + 1] = noted
	end
	if not known then self.readers[key] = noted end
end

-- Tells who reads a key, without remembering it: for what follows from the things and isn't one, such as how far a list is.
function Changes:tell(key)
	--: is(self, Changes)
	--: is(key, String)
	--: returns()
	local noted = self.readers[key]
	if not noted then return end
	-- Whoever runs again notes itself anew, so the old note goes, and no key keeps a place that nobody reads.
	self.readers[key] = nil
	for reader in pairs(noted.by) do
		if not reader.is_invalidated then
			reader.is_invalidated = true
			reader.on_invalidated(reader)
		end
	end
end

function Changes:record_change(key)
	--: is(key, String)
	--: returns()
	self.version = self.version + 1
	self.log[self.version] = key
	self.log[self.version - REMEMBERED] = nil
	self:tell(key)
	self:tell("*")
end

-- For so many writes at once that each reader is told sooner than each key. Whoever asks since(version) gets nil.
function Changes:wrote_much()
	local keys, log = {}, {}
	--: is(keys, List(String))
	--: is(log, Map(Number, String))
	self.version, self.log = self.version + REMEMBERED + 1, log
	for key in pairs(self.readers) do keys[#keys + 1] = key end
	for _, key in ipairs(keys) do self:tell(key) end
end

function Changes:since(version)
	--: is(version, Number)
	--: returns(Optional(List(String)))
	if version < self.version - REMEMBERED then return nil end
	local keys = {}
	--: is(keys, List(String))
	for v = version + 1, self.version do keys[#keys + 1] = self.log[v] end
	return keys
end

M.Changes = Changes

return M
