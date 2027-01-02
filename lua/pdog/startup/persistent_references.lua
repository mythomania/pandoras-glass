-- What keeps things by their keys (pdog.persistent_references), with the files and folders of this computer's disks in a table of its own in the state folder
-- (pdog.disk_references). docs/kept.md
--
--   kept.new({ sys, state, saving, reach, follow, is_in_trash, log }) -> { keeping, on_disk }. follow: pdog.folder_watcher's. is_in_trash: files.trash' is_in
--   kept.NAME: of the table in the state folder
local abilities = require("computer.platform_interface")
local following = require("pdog.folder_watcher")
local keeping = require("pdog.persistent_references")
local kept_on_disk = require("pdog.disk_references")
local disk = require("pdog.disk")
local reaching = require("pdog.resource_client")
local savings = require("files.save_queue")

local M = {}

--: Kept = { on_disk = kept_on_disk.Kept, keeping = keeping.Keeping }
--: Options = {
--:   sys = abilities.Computer,
--:   state = String,
--:   saving = savings.SaveQueue,
--:   reach = reaching.ResourceClient,
--:   follow = following.Follow,
--:   is_in_trash = Function({ String }, { Boolean }),
--:   log = Function({ String }, {}),
--: }
--: is_data_type(Options)

M.NAME = "kept.json"

function M.new(o)
	--: is(o, Options)
	--: returns(Kept)
	local sys, path = o.sys, o.state .. "/" .. M.NAME
	local function follow(folder, name, hear)
		--: is(folder, String); is(name, String); is(hear, following.Hear)
		--: returns(Function({}, {}))
		return o.follow(disk.folder_address_from_path(o.reach, folder), name, hear, nil)
	end
	local own = kept_on_disk.new({ status = sys.files.status, volume = sys.files.find_volume_id, list_directory = sys.files.list_directory, read = function() return o.saving.read(path) end, write = function(text)
		o.saving.replace(path, text, function(ok, why) if not ok then o.log("Can't save " .. path .. ": " .. (why or "")) end end)
	end, random_bytes = sys.random_bytes, follow = follow, is_in_trash = o.is_in_trash, now_ms = sys.now_ms, wake = sys.schedule, now_unix_seconds = sys.now_unix_seconds, log = o.log })
	local made = { on_disk = own, keeping = keeping.new({ keeping.on_disk(own, disk.path_from_address, function(at) return disk.entry_address_from_path(o.reach, at) end) }) } --: is(made, Kept)
	return made
end

return M
