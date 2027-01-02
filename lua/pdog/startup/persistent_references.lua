-- What keeps things by their keys (pdog.persistent_references), with the files and folders of this computer's disks in a table of its own in the state folder
-- (pdog.disk_references). docs/kept.md
--
--   kept.new({ state, saving, reach, follow, is_in_trash, log }, file_system, event_loop, get_current_unix_seconds, generate_random_bytes) -> { keeping, on_disk }. follow: pdog.folder_watcher's. is_in_trash: files.trash' is_in
--   kept.NAME: of the table in the state folder
local file_systems = require("files.file_system")
local results = require("results")
local abilities = require("computer.platform_interface")
local following = require("pdog.folder_watcher")
local keeping = require("pdog.persistent_references")
local kept_on_disk = require("pdog.disk_references")
local disk = require("pdog.disk")
local reaching = require("pdog.resource_client")
local savings = require("files.save_queue")
local codec = require("web.codec")
local resource_opener_codec = require("pdog.resource_opener_codec")
local disk_addresses = disk.create_disk_addresses({ folder_to_open_json_codec = resource_opener_codec.Where(codec.DATA_ONLY_ENDPOINT), archive_to_open_json_codec = resource_opener_codec.Inside(codec.DATA_ONLY_ENDPOINT), remote_place_to_open_json_codec = resource_opener_codec.Place(codec.DATA_ONLY_ENDPOINT) })

local M = {}

--: Kept = { on_disk = kept_on_disk.Kept, keeping = keeping.Keeping }
--: Options = {
--:   state = String,
--:   saving = savings.SaveQueue,
--:   reach = reaching.ResourceClient,
--:   follow = following.Follow,
--:   is_in_trash = Function({ String }, { Boolean }),
--:   log = Function({ String }, {}),
--: }
--: is_data_type(Options)

M.NAME = "kept.json"

function M.new(o, file_system, event_loop, get_current_unix_seconds, generate_random_bytes)
	--: is(o, Options)
	--: is(file_system, file_systems.FileSystem); is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(generate_random_bytes, Function({ Number }, { String }))
	--: returns(Kept)
	local path = o.state .. "/" .. M.NAME
	local function follow(folder, name, hear)
		--: is(folder, String); is(name, String); is(hear, following.Hear)
		--: returns(Function({}, {}))
		return o.follow(disk_addresses.folder_address_from_path(o.reach, folder), name, hear, nil)
	end
	local own = kept_on_disk.new({ status = file_system.status, volume = file_system.find_volume_id, list_directory = file_system.list_directory, read = function() return o.saving.read(path) end, write = function(text)
		o.saving.replace(path, text, function(ok, why) if not ok then o.log("Can't save " .. path .. ": " .. (why or "")) end end)
	end, random_bytes = generate_random_bytes, follow = follow, is_in_trash = o.is_in_trash, now_ms = event_loop.now_ms, wake = event_loop.schedule, now_unix_seconds = get_current_unix_seconds, log = o.log })
	local made = { on_disk = own, keeping = keeping.new({ keeping.on_disk(own, disk_addresses.path_from_address, function(at) return disk_addresses.entry_address_from_path(o.reach, at) end) }) } --: is(made, Kept)
	return made
end

return M
