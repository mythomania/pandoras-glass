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
local MAX_LOGGED_CHANGES = 4096

local ChangeLog = {}
ChangeLog.__index = ChangeLog

-- Who reads the key; of: where that is found by key. It goes with the last reader, so that what nobody shows costs nothing.
--: KeyReaders = { is_reader = Map(ChangeReader, Boolean), reader_count = Number, key = String, readers_by_key = Map(String, KeyReaders) }
-- reads: where the reader is noted, to take it out before it runs again.
--: ChangeReader = { is_invalidated = Boolean, read_keys = List(KeyReaders), on_invalidated = Function({ ChangeReader }, {}) }

local current = nil
--: is(current, Optional(ChangeReader))

function M.create_change_log()
	local log, readers = {}, {}
	--: is(log, Map(Number, String))
	--: is(readers, Map(String, KeyReaders))
	return setmetatable({ version = 0, log = log, readers = readers }, ChangeLog)
end

function M.create_change_reader(told)
	--: is(told, Function({ ChangeReader }, {}))
	--: returns(ChangeReader)
	local reads = {}
	--: is(reads, List(KeyReaders))
	return { is_invalidated = false, read_keys = reads, on_invalidated = told }
end

function M.stop_tracking_reads(reader)
	--: is(reader, ChangeReader)
	--: returns()
	for _, noted in ipairs(reader.read_keys) do
		if noted.is_reader[reader] then
			noted.is_reader[reader], noted.reader_count = nil, noted.reader_count - 1
			if noted.reader_count == 0 and noted.readers_by_key[noted.key] == noted then noted.readers_by_key[noted.key] = nil end
		end
	end
	reader.read_keys = {}
end

-- Runs f; what it reads is what reader depends on from here on. Gives f's result, or nil and why it failed.
function M.track_reads(reader, f)
	--: is(reader, ChangeReader)
	M.stop_tracking_reads(reader)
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

function ChangeLog:record_read(key)
	--: is(key, String)
	--: returns()
	local reader = current
	if not reader then return end
	local known = self.readers[key]
	local noted = known or { is_reader = {}, reader_count = 0, key = key, readers_by_key = self.readers }
	--: is(noted, KeyReaders)
	if not noted.is_reader[reader] then
		noted.is_reader[reader], noted.reader_count = true, noted.reader_count + 1
		reader.read_keys[#reader.read_keys + 1] = noted
	end
	if not known then self.readers[key] = noted end
end

-- Tells who reads a key, without remembering it: for what follows from the things and isn't one, such as how far a list is.
function ChangeLog:notify_readers(key)
	--: is(self, ChangeLog)
	--: is(key, String)
	--: returns()
	local noted = self.readers[key]
	if not noted then return end
	-- Whoever runs again notes itself anew, so the old note goes, and no key keeps a place that nobody reads.
	self.readers[key] = nil
	for reader in pairs(noted.is_reader) do
		if not reader.is_invalidated then
			reader.is_invalidated = true
			reader.on_invalidated(reader)
		end
	end
end

function ChangeLog:record_change(key)
	--: is(key, String)
	--: returns()
	self.version = self.version + 1
	self.log[self.version] = key
	self.log[self.version - MAX_LOGGED_CHANGES] = nil
	self:notify_readers(key)
	self:notify_readers("*")
end

-- For so many writes at once that each reader is told sooner than each key. Whoever asks since(version) gets nil.
function ChangeLog:record_change_to_all_keys()
	local keys, log = {}, {}
	--: is(keys, List(String))
	--: is(log, Map(Number, String))
	self.version, self.log = self.version + MAX_LOGGED_CHANGES + 1, log
	for key in pairs(self.readers) do keys[#keys + 1] = key end
	for _, key in ipairs(keys) do self:notify_readers(key) end
end

function ChangeLog:list_changed_keys_since(version)
	--: is(version, Number)
	--: returns(Optional(List(String)))
	if version < self.version - MAX_LOGGED_CHANGES then return nil end
	local keys = {}
	--: is(keys, List(String))
	for v = version + 1, self.version do keys[#keys + 1] = self.log[v] end
	return keys
end

M.ChangeLog = ChangeLog

return M
