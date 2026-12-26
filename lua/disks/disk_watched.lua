-- From lua/disks/disk.lua. Made by tools/watched/write.lua: don't change it here.
local disk = require("disks.disk")
local folders_watched = require("folders.folder_watched")
local plans_watched = require("plans.plan_watched")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local NeedsPassword_originals = weak_map() --: is(NeedsPassword_originals, Map(disk.NeedsPassword, disk.NeedsPassword))
local Volume_originals = weak_map() --: is(Volume_originals, Map(disk.Volume, disk.Volume))
local Disk_originals = weak_map() --: is(Disk_originals, Map(disk.Disk, disk.Disk))
local Disks_originals = weak_map() --: is(Disks_originals, Map(disk.Disks, disk.Disks))

function kinds.Space(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, disk.Space)
		return "Space { total_bytes = " .. watching.number.describe(value.total_bytes) .. ", free_bytes = " .. watching.number.describe(value.free_bytes) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Space, { Watcher }, { watching.Kind(disk.Space) })

function kinds.IsOpen(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, disk.IsOpen)
		return "IsOpen { folder = " .. folders_watched.kinds.Folder(watcher).describe(value.folder) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, disk.IsOpen)
		return { is = "open", folder = folders_watched.kinds.Folder(watcher).unwrap(value.folder) }
	end, wrap = function(value)
		--: is(value, disk.IsOpen)
		return {
			is = "open",
			folder = folders_watched.kinds.Folder(watcher).wrap(value.folder),
		}
	end }
end
--: is_function(kinds.IsOpen, { Watcher }, { watching.Kind(disk.IsOpen) })

function kinds.NeedsPassword(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, disk.NeedsPassword)
		return "NeedsPassword { is_first = " .. watching.boolean.describe(value.is_first) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, disk.NeedsPassword)
		return NeedsPassword_originals[value] or value
	end, wrap = function(value)
		--: is(value, disk.NeedsPassword)
		local function on() return describe(value) end
		local wrapped = {
			is = "needs password",
			is_first = value.is_first,
			go_on = watching.called_with(watcher, on, "go_on", value.go_on, watching.login(watcher), kinds.Opened(watcher)),
		} --: is(wrapped, disk.NeedsPassword)
		NeedsPassword_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.NeedsPassword, { Watcher }, { watching.Kind(disk.NeedsPassword) })

function kinds.Opened(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, disk.Opened)
		if value.is == "open" then return kinds.IsOpen(watcher).describe(value)
		else return kinds.NeedsPassword(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, disk.Opened)
		if value.is == "open" then return kinds.IsOpen(watcher).wrap(value)
		else return kinds.NeedsPassword(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, disk.Opened)
		if value.is == "open" then return kinds.IsOpen(watcher).unwrap(value)
		else return kinds.NeedsPassword(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Opened, { Watcher }, { watching.Kind(disk.Opened) })

function kinds.Volume(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, disk.Volume)
		return "Volume { label = " .. watching.optional(watching.text(watcher, "Volume.label")).describe(value.label) .. ", format = " .. watching.optional(watching.text(watcher, "Volume.format")).describe(value.format) .. ", size_bytes = " .. watching.number.describe(value.size_bytes) .. ", folder = " .. watching.optional(folders_watched.kinds.Folder(watcher)).describe(value.folder) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, disk.Volume)
		return Volume_originals[value] or value
	end, wrap = function(value)
		--: is(value, disk.Volume)
		local function on() return describe(value) end
		local wrapped = {
			label = value.label,
			format = value.format,
			size_bytes = value.size_bytes,
			folder = watching.optional(folders_watched.kinds.Folder(watcher)).wrap(value.folder),
			find_space = value.find_space and watching.called(watcher, on, "find_space", value.find_space, kinds.Space(watcher)) or nil,
			open = value.open and watching.called(watcher, on, "open", value.open, kinds.Opened(watcher)) or nil,
			close = value.close and watching.called(watcher, on, "close", value.close, watching.nothing) or nil,
		} --: is(wrapped, disk.Volume)
		Volume_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Volume, { Watcher }, { watching.Kind(disk.Volume) })

function kinds.Wanted(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, disk.Wanted)
		return "Wanted { size_bytes = " .. watching.optional(watching.number).describe(value.size_bytes) .. ", label = " .. watching.optional(watching.text(watcher, "Wanted.label")).describe(value.label) .. ", format = " .. watching.optional(watching.text(watcher, "Wanted.format")).describe(value.format) .. ", keeps = " .. watching.optional(kinds.Volume(watcher)).describe(value.keeps) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, disk.Wanted)
		return { size_bytes = value.size_bytes, label = value.label, format = value.format, keeps = watching.optional(kinds.Volume(watcher)).unwrap(value.keeps) }
	end, wrap = function(value)
		--: is(value, disk.Wanted)
		return {
			size_bytes = value.size_bytes,
			label = value.label,
			format = value.format,
			keeps = watching.optional(kinds.Volume(watcher)).wrap(value.keeps),
		}
	end }
end
--: is_function(kinds.Wanted, { Watcher }, { watching.Kind(disk.Wanted) })

function kinds.Disk(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, disk.Disk)
		return "Disk { name = " .. watching.text(watcher, "Disk.name").describe(value.name) .. ", size_bytes = " .. watching.number.describe(value.size_bytes) .. ", is_removable = " .. watching.boolean.describe(value.is_removable) .. ", volumes = " .. watching.list(kinds.Volume(watcher)).describe(value.volumes) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, disk.Disk)
		return Disk_originals[value] or value
	end, wrap = function(value)
		--: is(value, disk.Disk)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			size_bytes = value.size_bytes,
			is_removable = value.is_removable,
			volumes = watching.list(kinds.Volume(watcher)).wrap(value.volumes),
			plan_division = value.plan_division and watching.called_with(watcher, on, "plan_division", value.plan_division, watching.list(kinds.Wanted(watcher)), plans_watched.kinds.Plan(watcher)) or nil,
			take_out = value.take_out and watching.called(watcher, on, "take_out", value.take_out, watching.nothing) or nil,
		} --: is(wrapped, disk.Disk)
		Disk_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Disk, { Watcher }, { watching.Kind(disk.Disk) })

function kinds.Disks(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Disks"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, disk.Disks)
		return Disks_originals[value] or value
	end, wrap = function(value)
		--: is(value, disk.Disks)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.Disk(watcher))),
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, watching.list(kinds.Disk(watcher))) or nil,
		} --: is(wrapped, disk.Disks)
		Disks_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Disks, { Watcher }, { watching.Kind(disk.Disks) })

function M.Disks(value, watcher)
	--: is(value, disk.Disks)
	--: is(watcher, Watcher)
	return kinds.Disks(watcher).wrap(value)
end
--: is_function(M.Disks, { disk.Disks, Watcher }, { disk.Disks })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
