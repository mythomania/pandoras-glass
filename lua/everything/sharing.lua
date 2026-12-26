-- Sharing files and folders with browsers on other devices (docs/web.md, "The app in a browser"): where it can be reached, which devices are connected, and what each of them can see.
-- Off until somebody turns it on. What it's set to is a file for people to read and change, sharing.json.
--
--   sharing.new(options) -> Sharing; options:
--     read(), write(text) -> whether it could, and why not: sharing.json. read_devices(), write_devices(text): the devices, whose keys are only there as hashes
--     prepare(told): gets ready what serve needs, which can take half a minute; told(why): why it can't, or nil
--     serve(settings, bases, devices, keep) -> web.server's Handing, or nil and why. addresses(): linux.addresses'
--   Sharing: settings(): as they are now. set(settings) -> nil, or why it doesn't work: saves and applies them. again(): somebody else has changed the file
--     handing(): while it's on, or nil. problem(): why it isn't on although it should be, or nil. is_preparing(): it's about to be on
--     bases(settings) -> the addresses that a link can begin with, the best one first. stop(): until the next start
--     changes: things.changes, "sharing"
--   sharing.written(settings) -> the file. sharing.gives(path, can_change) -> what a device gets with a link to that. sharing.path_of(gives) -> the path, or nil
--   sharing.may_change(settings, gives, is_private) -> whether such a device can change what it gets. is_private: as in web.devices. sharing.is_private(link): whether nobody on the way can read what is sent there
local changes = require("things.changes")
local devices = require("web.devices")
local json = require("web.json")
local servers = require("web.server")
local values = require("web.values")

local M = {}

-- One that no known service has, so that a link stays good after a new start. Browsers keep what they are connected by for each port.
M.PORT = 8427
M.HERE, M.NETWORK = "localhost", "0.0.0.0"

--: local Json = json.Json
--: Settings = { is_on = Boolean, listen = List(String), port = Number, addresses = List(String), changes_without_encryption = Boolean, keeps_versions = Boolean }
--: Sharing = { settings = Function({}, { Settings }), set = Function({ Settings }, { Optional(String) }), again = Function({}, {}), handing = Function({}, { Optional(servers.Handing) }), problem = Function({}, { Optional(String) }), is_preparing = Function({}, { Boolean }), bases = Function({ Settings }, { List(String) }), stop = Function({}, {}), changes = changes.Changes }
--: Options = { read = Function({}, { Optional(String) }), write = Function({ String }, { Boolean, String }), read_devices = Function({}, { Optional(String) }), write_devices = Function({ String }, {}), prepare = Function({ Function({ Optional(String) }, {}) }, {}), serve = Function({ Settings, List(String), List(devices.Device), Function({ List(devices.Device) }, {}) }, { Optional(servers.Handing), Optional(String) }), addresses = Function({}, { List(String) }), log = Function({ String }, {}) }

local function list_of(items)
	--: is(items, List(String))
	local all = {} --: is(all, List(Json))
	for i, one in ipairs(items) do all[i] = one end
	return { is = "list", items = all }
end
--: is_function(list_of, { List(String) }, { Json })

local function texts_in(value)
	--: is(value, Optional(Json))
	local all = {} --: is(all, List(String))
	for i, one in ipairs(values.items(value)) do all[i] = values.text(one) end
	return all
end
--: is_function(texts_in, { Optional(Json) }, { List(String) })

-- What isn't said is as it is at first. An error: it isn't written as it should be.
local function read_settings(text)
	--: is(text, Optional(String))
	local settings = { is_on = false, listen = { M.HERE }, port = M.PORT, addresses = {}, changes_without_encryption = false, keeps_versions = true } --: is(settings, Settings)
	if not text then return settings end
	local value, why = json.read(text)
	if value == nil then error("it isn't valid JSON: " .. tostring(why), 0) end
	local f = values.fields(value)
	if f.on ~= nil then settings.is_on = f.on == true end
	if f.listen ~= nil then settings.listen = texts_in(f.listen) end
	if f.port ~= nil then settings.port = values.number(f.port) end
	if f.addresses ~= nil then settings.addresses = texts_in(f.addresses) end
	if f.changes_without_encryption ~= nil then settings.changes_without_encryption = f.changes_without_encryption == true end
	if f.keep_previous_versions ~= nil then settings.keeps_versions = f.keep_previous_versions ~= false end
	if settings.port < 0 or settings.port > 65535 or settings.port % 1 ~= 0 then error("“port” must be a whole number up to 65535", 0) end
	for _, one in ipairs(settings.addresses) do
		if not servers.address(one) then error("“" .. one .. "” isn't an address such as https://example.org or https://example.org/files/", 0) end
	end
	return settings
end
--: is_function(read_settings, { Optional(String) }, { Settings })

function M.written(settings)
	--: is(settings, Settings)
	return ('{\n\t"on": %s,\n\t"listen": %s,\n\t"port": %d,\n\t"addresses": %s,\n\t"changes_without_encryption": %s,\n\t"keep_previous_versions": %s\n}\n'):format(settings.is_on and "true" or "false", json.write(list_of(settings.listen)), settings.port, json.write(list_of(settings.addresses)),
		settings.changes_without_encryption and "true" or "false", settings.keeps_versions and "true" or "false")
end
--: is_function(M.written, { Settings }, { String })

function M.gives(path, can_change)
	--: is(path, String); is(can_change, Boolean)
	local fields = { path = path, can_change = can_change or nil } --: is(fields, Map(String, Json))
	return json.write_any({ is = "object", fields = fields })
end
--: is_function(M.gives, { String, Boolean }, { String })
function M.path_of(gives)
	--: is(gives, String)
	return (attempt(function()
		local value = json.read_any(gives)
		return values.text(values.fields(value).path)
	end))
end
--: is_function(M.path_of, { String }, { Optional(String) })
local function wants_change(gives)
	--: is(gives, String)
	return (attempt(function() return values.fields(json.read_any(gives)).can_change == true end)) == true
end
M.wants_change = wants_change
function M.may_change(settings, gives, is_private)
	--: is(settings, Settings); is(gives, String); is(is_private, Boolean)
	return wants_change(gives) and (is_private or settings.changes_without_encryption)
end
function M.is_private(link)
	--: is(link, String)
	return link:sub(1, 6) == "https:" or servers.is_here(link)
end

local function read_devices(text)
	--: is(text, String)
	local all = {} --: is(all, List(devices.Device))
	for i, one in ipairs(values.items(json.read_any(text))) do
		local f = values.fields(one)
		all[i] = { id = values.text(f.id), since = values.number(f.since), says = values.text(f.says), hash = values.text(f.hash), gives = values.text(f.gives), is_private = f.is_private == true }
	end
	return all
end
--: is_function(read_devices, { String }, { List(devices.Device) })
local function devices_text(all)
	--: is(all, List(devices.Device))
	local items = {} --: is(items, List(Json))
	for i, one in ipairs(all) do
		local fields = { id = one.id, since = one.since, says = one.says, hash = one.hash, gives = one.gives or "", is_private = one.is_private == true } --: is(fields, Map(String, Json))
		items[i] = { is = "object", fields = fields }
	end
	return json.write_any({ is = "list", items = items })
end
--: is_function(devices_text, { List(devices.Device) }, { String })

local function same(one, other)
	--: is(one, Settings); is(other, Settings)
	return M.written(one) == M.written(other)
end

function M.new(o)
	--: is(o, Options)
	local noted, settings, handing, problem = changes.new(), read_settings(nil), nil, nil
	--: is(handing, Optional(servers.Handing)); is(problem, Optional(String))
	-- Those that are there stay connected when it's turned off and on, or changed.
	local known = {} --: is(known, List(devices.Device))
	local text = o.read_devices()
	if text then
		local all, why = attempt(function() return read_devices(text) end)
		if all then known = all else o.log("Can't read which devices are connected: " .. (why or "")) end
	end
	-- Which start is the last one, as others may have been given up while they were prepared.
	local starts, is_preparing = 0, false
	local function stop()
		starts, is_preparing = starts + 1, false
		local now = handing
		handing = nil
		if now then now:stop() end
	end
	local function bases(now)
		--: is(now, Settings)
		local all, seen = {}, {} --: is(all, List(String)); is(seen, Set(String))
		local function add(address)
			--: is(address, String)
			if not seen[address] then all[#all + 1] = address end
			seen[address] = true
		end
		local function add_host(host) add(("http://%s:%d"):format(host, now.port)) end
		--: is_function(add_host, { String }, {})
		for _, one in ipairs(now.addresses) do add(one) end
		local is_here = false
		for _, place in ipairs(now.listen) do
			if place == M.NETWORK or place == "::" then
				for _, one in ipairs(o.addresses()) do add_host(one) end
				is_here = true
			elseif place == M.HERE then is_here = true
			elseif place:sub(1, 1) ~= "/" then add_host(place:find(":", 1, true) and "[" .. place .. "]" or place) end
		end
		if is_here then add_host("localhost") end
		return all
	end
	--: is_function(bases, { Settings }, { List(String) })
	local function apply()
		stop()
		problem = nil
		local mine = starts
		local function start(why)
			--: is(why, Optional(String))
			if starts ~= mine then return end
			is_preparing = false
			if why then
				problem = why
				o.log("Can't share: " .. why)
				return noted:wrote("sharing")
			end
			handing, problem = o.serve(settings, bases(settings), known, function(all)
				known = all
				o.write_devices(devices_text(all))
			end)
			if problem then o.log("Can't share: " .. problem) end
			for _, why in ipairs(handing and handing.troubles or {}) do o.log("Sharing: " .. why) end
			noted:wrote("sharing")
		end
		if settings.is_on then
			is_preparing = true
			o.prepare(start)
		end
		noted:wrote("sharing")
	end
	local function again()
		local now, why = attempt(function() return read_settings(o.read()) end)
		if not now then
			problem = "sharing.json can't be used: " .. (why or "")
			o.log(problem)
			return noted:wrote("sharing")
		end
		if same(now, settings) and not problem then return end
		settings = now
		apply()
	end
	again()
	return { changes = noted, stop = stop, again = again, settings = function()
		noted:read("sharing")
		return settings
	end, handing = function()
		noted:read("sharing")
		return handing
	end, problem = function()
		noted:read("sharing")
		return problem
	end, is_preparing = function()
		noted:read("sharing")
		return is_preparing
	end, set = function(new)
		-- One that somebody has written and that can't be read isn't replaced.
		local is_good, why = attempt(function()
			read_settings(o.read())
			return true
		end)
		if not is_good then return "sharing.json can't be used: " .. (why or "") end
		local ok, trouble = o.write(M.written(new))
		if not ok then return trouble end
		settings = new
		apply()
		return problem
	end, bases = bases }
end
--: is_function(M.new, { Options }, { Sharing })

return M
