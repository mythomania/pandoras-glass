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

local INVITATION_LIFETIME_MS = 5 * 60 * 1000
-- What a device says of itself is only for a person to recognize it by.
local MAX_USER_AGENT_BYTES = 400

--: Device = { id = String, connected_at_unix_seconds = Number, user_agent = String, credentials_hash = String, granted_access = Optional(String), is_connection_private = Optional(Boolean) }
--: DeviceInvitation = { valid_until_ms = Number, access_to_grant = Optional(String) }
--: SavedDevices = List(Device)
--: DeviceRegistryOptions = { random = Function({ Number }, { String }), now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), initial_devices = Optional(SavedDevices), on_devices_changed = Optional(Function({ SavedDevices }, {})) }

local DeviceRegistry = {}
DeviceRegistry.__index = DeviceRegistry

local function hash_secret(secret)
	--: is(secret, String)
	--: returns(String)
	return hash.hex_from_bytes(hash.sha256(secret))
end

function M.new(options)
	--: is(options, DeviceRegistryOptions)
	--: returns(DeviceRegistry)
	local devices, invitations_by_token_hash = {}, {}
	--: is(devices, List(Device))
	--: is(invitations_by_token_hash, Map(String, DeviceInvitation))
	for index, device in ipairs(options.initial_devices or {}) do devices[index] = { id = device.id, connected_at_unix_seconds = device.connected_at_unix_seconds, user_agent = device.user_agent, credentials_hash = device.credentials_hash, granted_access = device.granted_access, is_connection_private = device.is_connection_private } end
	-- words: by their hashes. ends: until when it works.
	return setmetatable({ devices = devices, invitations_by_token_hash = invitations_by_token_hash, on_devices_changed = options.on_devices_changed, random = options.random, now_ms = options.now_ms, unix_time = options.unix_time, changes = changes.new() }, DeviceRegistry)
end

local function notify_devices_changed(self)
	--: is(self, DeviceRegistry)
	--: returns()
	local devices = {}
	--: is(devices, SavedDevices)
	for index, device in ipairs(self.devices) do devices[index] = { id = device.id, connected_at_unix_seconds = device.connected_at_unix_seconds, user_agent = device.user_agent, credentials_hash = device.credentials_hash, granted_access = device.granted_access, is_connection_private = device.is_connection_private } end
	if self.on_devices_changed then self.on_devices_changed(devices) end
	self.changes:record_change("list")
end

function DeviceRegistry:create_invitation_token(access_to_grant)
	--: is(access_to_grant, Optional(String))
	--: returns(String)
	local token, now_ms = hash.hex_from_bytes(self.random(16)), self.now_ms()
	for token_hash, invitation in pairs(self.invitations_by_token_hash) do
		if invitation.valid_until_ms <= now_ms then self.invitations_by_token_hash[token_hash] = nil end
	end
	local new_invitation = { valid_until_ms = now_ms + INVITATION_LIFETIME_MS, access_to_grant = access_to_grant } --: is(new_invitation, DeviceInvitation)
	self.invitations_by_token_hash[hash_secret(token)] = new_invitation
	return token
end

-- How long a word still works (ms), or nil if it doesn't.
function DeviceRegistry:get_remaining_token_ms(token)
	--: is(token, String)
	--: returns(Optional(Number))
	self.changes:read("words")
	local invitation, now_ms = self.invitations_by_token_hash[hash_secret(token)], self.now_ms()
	return invitation and invitation.valid_until_ms > now_ms and invitation.valid_until_ms - now_ms or nil
end

function DeviceRegistry:register_device(token, user_agent, is_connection_private)
	--: is(token, String)
	--: is(user_agent, String)
	--: is(is_connection_private, Optional(Boolean))
	--: returns(Optional(String), Optional(String))
	local token_hash = hash_secret(token)
	local invitation = self.invitations_by_token_hash[token_hash]
	self.invitations_by_token_hash[token_hash] = nil
	if invitation then self.changes:record_change("words") end
	if not invitation or invitation.valid_until_ms <= self.now_ms() then return nil end
	local path, secret_key = hash.hex_from_bytes(self.random(16)), hash.hex_from_bytes(self.random(32))
	if #user_agent > MAX_USER_AGENT_BYTES or not json.is_utf8(user_agent) then user_agent = "" end
	local device = { id = hash.hex_from_bytes(self.random(8)), connected_at_unix_seconds = self.unix_time(), user_agent = user_agent, credentials_hash = hash_secret(path .. "/" .. secret_key), granted_access = invitation.access_to_grant, is_connection_private = is_connection_private == true }
	--: is(device, Device)
	self.devices[#self.devices + 1] = device
	notify_devices_changed(self)
	return path, secret_key
end

function DeviceRegistry:find_device_id(path, secret_key)
	--: is(path, String)
	--: is(secret_key, String)
	--: returns(Optional(String))
	-- By their hashes, so how long it takes says nothing about them.
	local credentials_hash = hash_secret(path .. "/" .. secret_key)
	for _, device in ipairs(self.devices) do
		if device.credentials_hash == credentials_hash then return device.id end
	end
	return nil
end

function DeviceRegistry:get_granted_access(device_id)
	--: is(device_id, String)
	--: returns(Optional(String))
	for _, device in ipairs(self.devices) do if device.id == device_id then return device.granted_access end end
	return nil
end

function DeviceRegistry:is_connection_private(device_id)
	--: is(device_id, String)
	--: returns(Boolean)
	for _, device in ipairs(self.devices) do if device.id == device_id then return device.is_connection_private == true end end
	return false
end

--: DeviceInfo = { id = String, connected_since_unix_seconds = Number, reported_user_agent = String, granted_access = Optional(String), is_connection_private = Boolean }
function DeviceRegistry:list_devices()
	self.changes:read("list")
	local devices = {}
	--: is(devices, List(DeviceInfo))
	for index, device in ipairs(self.devices) do devices[index] = { id = device.id, connected_since_unix_seconds = device.connected_at_unix_seconds, reported_user_agent = device.user_agent, granted_access = device.granted_access, is_connection_private = device.is_connection_private == true } end
	return devices
end

function DeviceRegistry:remove_device(device_id)
	--: is(device_id, String)
	--: returns()
	for index, device in ipairs(self.devices) do
		if device.id == device_id then
			table.remove(self.devices, index)
			return notify_devices_changed(self)
		end
	end
end

function DeviceRegistry:revoke_invitations() self.invitations_by_token_hash = {} end

M.DeviceRegistry = DeviceRegistry

return M
