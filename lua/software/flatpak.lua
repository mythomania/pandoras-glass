-- What one Flatpak installation has, read from its folder without running flatpak.
--
--   flatpak({ tools, disk, id, name, place, home, is_system }) -> a source.Source. place: the installation's folder: "/var/lib/flatpak" for the system's,
--     "$XDG_DATA_HOME/flatpak" for a person's own (flatpak(1)). home: of the person, for where an app keeps its data; nil: nobody's. is_system: whether changing it takes privileges
--
-- Read, for each `app/ID/ARCH/BRANCH/active` and `runtime/ID/ARCH/BRANCH/active`, which is a link to the folder of the commit that is in use (flatpak's
-- common/flatpak-dir.c):
--   `metadata`: a key file (flatpak-metadata(5)). [Application] or [Runtime] `runtime` is the runtime that it needs, as ID/ARCH/BRANCH. [ExtensionOf] `ref` is what an
--     extension belongs to
--   `deploy`: a serialized GVariant of type (ssasta{sv}): the remote that it came from, the commit, the subpaths, the installed size in bytes as a big-endian number,
--     and more by name, of which `appdata-name`, `appdata-summary` and `appdata-version` are what its AppStream data says of it (flatpak-dir.c, flatpak_deploy_data_*)
--   `repo/config` of the installation: [remote "NAME"] `url`
-- An app keeps its data and settings in `~/.var/app/ID` (flatpak(1)). Flatpak has no record of what a person asked for: apps count as asked for, and a runtime or
-- extension as pulled in if something installed here needs it; of the others nobody says. Since when: the time of the commit's folder.
-- An app here can use a runtime of another installation, which this doesn't see.
local results = require("results")
local sources = require("software.source")

--: Options = {
--:   tools = results.Tools,
--:   disk = sources.Disk,
--:   id = String,
--:   name = String,
--:   place = String,
--:   home = Optional(String),
--:   is_system = Boolean,
--: }
--: Deployed = {
--:   origin = Optional(String),
--:   size_bytes = Optional(Number),
--:   named = Map(String, String),
--: }

-- GVariant, as the specification "GVariant Serialisation" has it, for the one type of `deploy`. Numbers of the format are little-endian here, as on the computers that
-- flatpak writes this file on; where a container's members end is written at its end, in numbers as wide as its size needs.
local function number(bytes, at, wide)
	--: is(bytes, String); is(at, Number); is(wide, Number)
	local value = 0
	for i = wide, 1, -1 do value = value * 256 + (bytes:byte(at + i - 1) or 0) end
	return value
end
--: is_function(number, { String, Number, Number }, { Number })
local function wide_of(size)
	--: is(size, Number)
	return size <= 0xff and 1 or size <= 0xffff and 2 or size <= 0xffffffff and 4 or 8
end
--: is_function(wide_of, { Number }, { Number })
local function text_at(bytes, from, to)
	--: is(bytes, String); is(from, Number); is(to, Number)
	return (bytes:sub(from, to):match("^[^%z]*")) or ""
end
--: is_function(text_at, { String, Number, Number }, { String })
local function aligned(at)
	--: is(at, Number)
	return math.ceil(at / 8) * 8
end
--: is_function(aligned, { Number }, { Number })

local function deployed(bytes)
	--: is(bytes, String)
	local own = { origin = nil, size_bytes = nil, named = {} } --: is(own, Deployed)
	local size = #bytes
	local wide = wide_of(size)
	if size < 3 * wide + 8 then return own end
	-- The ends of the two texts and of the list of subpaths, counted from the beginning.
	local origin_end, commit_end, subpaths_end = number(bytes, size - wide + 1, wide), number(bytes, size - 2 * wide + 1, wide), number(bytes, size - 3 * wide + 1, wide)
	if origin_end > commit_end or commit_end > subpaths_end or subpaths_end > size then return own end
	own.origin = text_at(bytes, 1, origin_end)
	local size_at = aligned(subpaths_end)
	local high, low = 0, 0
	for i = 1, 4 do high, low = high * 256 + (bytes:byte(size_at + i) or 0), low * 256 + (bytes:byte(size_at + 4 + i) or 0) end
	own.size_bytes = high * 2 ^ 32 + low
	-- The entries by name: a list whose members end where the numbers at its end say; each is a text, a value, and where the text ends.
	local from, to = size_at + 8, size - 3 * wide
	local length = to - from
	if length <= 0 then return own end
	local step = wide_of(length)
	local last = number(bytes, to - step + 1, step)
	if last > length or (length - last) % step ~= 0 then return own end
	local count, begins = (length - last) / step, 0
	for i = 1, count do
		local ends = number(bytes, from + last + (i - 1) * step + 1, step)
		if ends < begins or ends > last then break end
		local entry = bytes:sub(from + begins + 1, from + ends)
		local key_wide = wide_of(#entry)
		local key_end = number(entry, #entry - key_wide + 1, key_wide)
		local key = text_at(entry, 1, key_end)
		-- A value is its bytes, a zero byte and its type; only texts ("s") are taken.
		local value = entry:sub(aligned(key_end) + 1, #entry - key_wide)
		if value:sub(-2) == "\0s" then own.named[key] = text_at(value, 1, #value - 2) end
		begins = aligned(ends)
	end
	return own
end
--: is_function(deployed, { String }, { Deployed })

-- The keys of a key file, as "Group.key".
local function keys_of(text)
	--: is(text, String)
	local all, group = {}, "" --: is(all, Map(String, String))
	for line in text:gmatch("[^\r\n]+") do
		local named = line:match("^%s*%[(.*)%]%s*$")
		if named then group = named
		else
			local key, value = line:match("^%s*([^=#%s][^=]-)%s*=%s*(.-)%s*$")
			if key and value then all[group .. "." .. key] = value end
		end
	end
	return all
end
--: is_function(keys_of, { String }, { Map(String, String) })

return function(o)
	--: is(o, Options)
	local disk, place = o.disk, o.place
	-- By the folder of a commit: the key of what is deployed there.
	local owners = {} --: is(owners, Map(String, String))

	local function read()
		local remotes = keys_of(disk.read_file(place .. "/repo/config") or "")
		local all, needed, extends, has = {}, {}, {}, {}
		--: is(all, List(sources.Package)); is(needed, List(String)); is(extends, List(String)); is(has, Map(String, sources.Package))
		owners = {}
		for _, kind in ipairs({ "app", "runtime" }) do
			local ids = disk.list(place .. "/" .. kind) or {}
			table.sort(ids)
			for _, id in ipairs(ids) do
				for _, architecture in ipairs(disk.list(place .. "/" .. kind .. "/" .. id) or {}) do
					if architecture == "current" then continue end
					for _, branch in ipairs(disk.list(place .. "/" .. kind .. "/" .. id .. "/" .. architecture) or {}) do
						local key = kind .. "/" .. id .. "/" .. architecture .. "/" .. branch
						local folder = disk.real(place .. "/" .. key .. "/active")
						if not folder then continue end
						local said, data = keys_of(disk.read_file(folder .. "/metadata") or ""), deployed(disk.read_file(folder .. "/deploy") or "")
						local origin = data.origin
						local address = origin and remotes['remote "' .. origin .. '".url']
						local settings = kind == "app" and o.home and o.home .. "/.var/app/" .. id or nil
						local is_requested = nil --: is(is_requested, Optional(Boolean))
						if kind == "app" then is_requested = true end
						local new = { key = key, name = id, version = data.named["appdata-version"] or branch, about = data.named["appdata-summary"] or data.named["appdata-name"], size_bytes = data.size_bytes,
							installed_unix_seconds = disk.changed(folder), is_requested = is_requested, is_request_guessed = nil, origin = origin and (address and origin .. " (" .. address .. ")" or origin) or nil,
							folders = { folder }, settings = settings and disk.kind(settings) == "dir" and settings or nil, needs = {}, program = nil, entry = nil } --: is(new, sources.Package)
						all[#all + 1], has[key], owners[folder] = new, new, key
						needed[#all] = "runtime/" .. (said["Application.runtime"] or said["Runtime.runtime"] or "")
						extends[#all] = said["ExtensionOf.ref"] or ""
					end
				end
			end
		end
		for i, package in ipairs(all) do
			local runtime = has[needed[i] or ""]
			if runtime and runtime ~= package then
				package.needs[#package.needs + 1] = runtime.key
				if runtime.is_requested == nil then runtime.is_requested = false end
			end
			-- What an extension belongs to is what uses it.
			local base = has[extends[i] or ""]
			if base and base ~= package then
				base.needs[#base.needs + 1] = package.key
				if package.is_requested == nil then package.is_requested = false end
			end
		end
		return all
	end
	--: is_function(read, {}, { List(sources.Package) })

	-- The system's installation is changed through flatpak's helper, which asks polkit; a person's own needs nothing. A running app keeps its version until it's started again.
	local need = { privileges = o.is_system, declaration = nil, restart = "program" } --: is(need, sources.Need)
	local own = { id = o.id, name = o.name, list = function(told)
		--: is(told, results.Told(results.WithLosses(List(sources.Package))))
		if disk.kind(place) ~= "dir" then return results.later(o.tools, told, results.failed("no Flatpak installation at " .. place)) end
		return results.later(o.tools, told, results.with_losses(read(), {}))
	end, find_owner = function(path)
		--: is(path, String)
		-- place/KIND/ID/ARCH/BRANCH/COMMIT, and what is in it.
		local folder = path:sub(1, #place + 1) == place .. "/" and path:sub(#place + 2):match("^[^/]+/[^/]+/[^/]+/[^/]+/[^/]+")
		return folder and owners[place .. "/" .. folder] or nil
	end, list_updates = nil, install = need, remove = need, update = need }
	--: is(own, sources.Source)
	return own
end
