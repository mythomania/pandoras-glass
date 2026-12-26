-- Which devices are let in (docs/web.md, section 7). A word that works once and for a few minutes gets a device a key of its
-- own, and a path that the key belongs to: a browser sends the key to each port of our name, but only if it's asked for that path.
-- So both are secrets. Only hashes are kept, so whoever reads what is saved can't get in with it.
--
--   devices.new({ random(count) -> bytes, now_ms(), unix_time() -> seconds since 1970, saved, keep(list) }) -> devices. saved: what keep was
--     given last. keep: called at once when one comes or goes, with all that are let in; words aren't in it
--   devices:invite() -> a word
--   devices:enter(word, says) -> a path and a key, or nil: 32 and 64 hex digits. says: what the device tells of itself
--   devices:of(path, key) -> the device's id, or nil
--   devices:list() -> { id, since (seconds since 1970), says }, the first first
--   devices:keeps_content(id), devices:set_keeps_content(id, does): whether its browser may keep what results.Content marks, such as the text of a mail.
--     What results.Password marks is never kept, and everything else is
--   devices:finish(id): its key counts no more
--   devices:close(): no word that was given out works any more
--   devices.changes: "list" is written when one comes or goes
local changes = require("things.changes")
local hash = require("web.hash")
local json = require("web.json")

local M = {}

local MINUTES = 5 * 60 * 1000
-- What a device says of itself is only for a person to recognize it by.
local SAYS = 400
-- For a device of which nobody said it. TODO: the user hasn't decided yet what a page may keep.
local KEEPS_CONTENT = false

--: Device = { id = String, since = Number, says = String, hash = String, keeps_content = Optional(Boolean) }
--: Saved = List(Device)
--: Options = { random = Function({ Number }, { String }), now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), saved = Optional(Saved), keep = Optional(Function({ Saved }, {})) }

local Devices = {}
Devices.__index = Devices

local function hashed(secret) return hash.hex(hash.sha256(secret)) end
--: is_function(hashed, { String }, { String })

function M.new(o)
	--: is(o, Options)
	local all, words = {}, {}
	--: is(all, List(Device))
	--: is(words, Map(String, Number))
	for i, one in ipairs(o.saved or {}) do all[i] = { id = one.id, since = one.since, says = one.says, hash = one.hash, keeps_content = one.keeps_content } end
	-- words: until when each works, by its hash.
	return setmetatable({ all = all, words = words, keep = o.keep, random = o.random, now_ms = o.now_ms, unix_time = o.unix_time, changes = changes.new() }, Devices)
end

local function kept(self)
	--: is(self, Devices)
	local all = {}
	--: is(all, Saved)
	for i, one in ipairs(self.all) do all[i] = { id = one.id, since = one.since, says = one.says, hash = one.hash, keeps_content = one.keeps_content } end
	if self.keep then self.keep(all) end
	self.changes:wrote("list")
end

function Devices:invite()
	local word, now = hash.hex(self.random(16)), self.now_ms()
	for other, ends in pairs(self.words) do
		if ends <= now then self.words[other] = nil end
	end
	self.words[hashed(word)] = now + MINUTES
	return word
end
--: is_function(Devices.invite, { Devices }, { String })

-- How long a word still works (ms), or nil if it doesn't.
function Devices:left(word)
	--: is(word, String)
	self.changes:read("words")
	local ends, now = self.words[hashed(word)], self.now_ms()
	return ends and ends > now and ends - now or nil
end
--: is_function(Devices.left, { Devices, String }, { Optional(Number) })

function Devices:enter(word, says)
	--: is(word, String)
	--: is(says, String)
	local known = hashed(word)
	local ends = self.words[known]
	self.words[known] = nil
	if ends then self.changes:wrote("words") end
	if not ends or ends <= self.now_ms() then return nil end
	local path, key = hash.hex(self.random(16)), hash.hex(self.random(32))
	if #says > SAYS or not json.is_utf8(says) then says = "" end
	local device = { id = hash.hex(self.random(8)), since = self.unix_time(), says = says, hash = hashed(path .. "/" .. key) }
	--: is(device, Device)
	self.all[#self.all + 1] = device
	kept(self)
	return path, key
end
--: is_function(Devices.enter, { Devices, String, String }, { Optional(String), Optional(String) })

function Devices:of(path, key)
	--: is(path, String)
	--: is(key, String)
	-- By their hashes, so how long it takes says nothing about them.
	local known = hashed(path .. "/" .. key)
	for _, one in ipairs(self.all) do
		if one.hash == known then return one.id end
	end
	return nil
end
--: is_function(Devices.of, { Devices, String, String }, { Optional(String) })

--: Listed = { id = String, since = Number, says = String }
function Devices:list()
	self.changes:read("list")
	local all = {}
	--: is(all, List(Listed))
	for i, one in ipairs(self.all) do all[i] = { id = one.id, since = one.since, says = one.says } end
	return all
end

function Devices:keeps_content(id)
	--: is(id, String)
	for _, one in ipairs(self.all) do
		if one.id == id and one.keeps_content ~= nil then return one.keeps_content == true end
	end
	return KEEPS_CONTENT
end
--: is_function(Devices.keeps_content, { Devices, String }, { Boolean })

function Devices:set_keeps_content(id, does)
	--: is(id, String)
	--: is(does, Boolean)
	for _, one in ipairs(self.all) do
		if one.id == id then
			one.keeps_content = does
			return kept(self)
		end
	end
end

function Devices:finish(id)
	--: is(id, String)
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
