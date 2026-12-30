-- Which devices are let in (docs/web.md, "Authorization"). A word that works once and for a few minutes gets a device a key of its
-- own, and a path that the key belongs to: a browser sends the key to each port of our name, but only if it's asked for that path.
-- So both are secrets. Only hashes are kept, so whoever reads what is saved can't get in with it.
--
--   devices.new({ random(count) -> bytes, now_ms(), unix_time() -> seconds since 1970, saved, keep(list) }) -> devices. saved: what keep was
--     given last. keep: called at once when one comes or goes, with all that are let in; words aren't in it
--   devices:invite(gives) -> a word. gives: what the device that uses it may reach, for whoever hands things out; it's kept with the device
--   devices:gives(id) -> that, or nil
--   devices:enter(word, says, is_private) -> a path and a key, or nil: 32 and 64 hex digits. says: what the device tells of itself. is_private: nobody on the way between can read what is sent
--   devices:is_private(id) -> what was said of it then
--   devices:of(path, key) -> the device's id, or nil
--   devices:list() -> { id, since (seconds since 1970), says, gives, is_private }, the first first
--   devices:finish(id): its key counts no more
--   devices:close(): no word that was given out works any more
--   devices.changes: "list" is written when one comes or goes
local changes = require("object_store.change_tracking")
local hash = require("web.hash")
local json = require("web.json")

local M = {}

local MINUTES = 5 * 60 * 1000
-- What a device says of itself is only for a person to recognize it by.
local SAYS = 400

--: Device = { id = String, connected_at_unix_seconds = Number, user_agent = String, hash = String, granted_access = Optional(String), is_private = Optional(Boolean) }
--: Word = { ends = Number, gives = Optional(String) }
--: Saved = List(Device)
--: Options = { random = Function({ Number }, { String }), now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), saved = Optional(Saved), keep = Optional(Function({ Saved }, {})) }

local Devices = {}
Devices.__index = Devices

local function hashed(secret)
	--: is(secret, String)
	--: returns(String)
	return hash.hex(hash.sha256(secret))
end

function M.new(o)
	--: is(o, Options)
	--: returns(Devices)
	local all, words = {}, {}
	--: is(all, List(Device))
	--: is(words, Map(String, Word))
	for i, one in ipairs(o.saved or {}) do all[i] = { id = one.id, connected_at_unix_seconds = one.connected_at_unix_seconds, user_agent = one.user_agent, hash = one.hash, granted_access = one.granted_access, is_private = one.is_private } end
	-- words: by their hashes. ends: until when it works.
	return setmetatable({ all = all, words = words, keep = o.keep, random = o.random, now_ms = o.now_ms, unix_time = o.unix_time, changes = changes.new() }, Devices)
end

local function kept(self)
	--: is(self, Devices)
	--: returns()
	local all = {}
	--: is(all, Saved)
	for i, one in ipairs(self.all) do all[i] = { id = one.id, connected_at_unix_seconds = one.connected_at_unix_seconds, user_agent = one.user_agent, hash = one.hash, granted_access = one.granted_access, is_private = one.is_private } end
	if self.keep then self.keep(all) end
	self.changes:record_change("list")
end

function Devices:invite(gives)
	--: is(gives, Optional(String))
	--: returns(String)
	local word, now = hash.hex(self.random(16)), self.now_ms()
	for other, one in pairs(self.words) do
		if one.ends <= now then self.words[other] = nil end
	end
	local one = { ends = now + MINUTES, gives = gives } --: is(one, Word)
	self.words[hashed(word)] = one
	return word
end

-- How long a word still works (ms), or nil if it doesn't.
function Devices:left(word)
	--: is(word, String)
	--: returns(Optional(Number))
	self.changes:read("words")
	local one, now = self.words[hashed(word)], self.now_ms()
	return one and one.ends > now and one.ends - now or nil
end

function Devices:enter(word, says, is_private)
	--: is(word, String)
	--: is(says, String)
	--: is(is_private, Optional(Boolean))
	--: returns(Optional(String), Optional(String))
	local known = hashed(word)
	local one = self.words[known]
	self.words[known] = nil
	if one then self.changes:record_change("words") end
	if not one or one.ends <= self.now_ms() then return nil end
	local path, key = hash.hex(self.random(16)), hash.hex(self.random(32))
	if #says > SAYS or not json.is_utf8(says) then says = "" end
	local device = { id = hash.hex(self.random(8)), connected_at_unix_seconds = self.unix_time(), user_agent = says, hash = hashed(path .. "/" .. key), granted_access = one.gives, is_private = is_private == true }
	--: is(device, Device)
	self.all[#self.all + 1] = device
	kept(self)
	return path, key
end

function Devices:of(path, key)
	--: is(path, String)
	--: is(key, String)
	--: returns(Optional(String))
	-- By their hashes, so how long it takes says nothing about them.
	local known = hashed(path .. "/" .. key)
	for _, one in ipairs(self.all) do
		if one.hash == known then return one.id end
	end
	return nil
end

function Devices:get_granted_access(id)
	--: is(id, String)
	--: returns(Optional(String))
	for _, one in ipairs(self.all) do if one.id == id then return one.granted_access end end
	return nil
end

function Devices:is_private(id)
	--: is(id, String)
	--: returns(Boolean)
	for _, one in ipairs(self.all) do if one.id == id then return one.is_private == true end end
	return false
end

--: Listed = { id = String, since = Number, says = String, granted_access = Optional(String), is_private = Boolean }
function Devices:list()
	self.changes:read("list")
	local all = {}
	--: is(all, List(Listed))
	for i, one in ipairs(self.all) do all[i] = { id = one.id, since = one.connected_at_unix_seconds, says = one.user_agent, granted_access = one.granted_access, is_private = one.is_private == true } end
	return all
end

function Devices:finish(id)
	--: is(id, String)
	--: returns()
	for i, one in ipairs(self.all) do
		if one.id == id then
			table.remove(self.all, i)
			return kept(self)
		end
	end
end

function Devices:close() self.words = {} end

M.Devices = Devices

return M
