-- What keeps things by their keys (pdog.persistent_references), with the files and folders of this computer's disks in a table of its own in the state folder
-- (pdog.disk_references). docs/kept.md
--
--   kept.before(files, state, log): to be called before anything in the state folder is opened. The first time this version runs there, it copies what earlier versions
--     wrote and this one writes in another form, each beside the original as NAME .. kept.BEFORE, so that an earlier version can be given its files back by hand
--   kept.new({ sys, state, saving, reach, follow, is_in_trash, log }) -> { keeping, on_disk }. follow: pdog.folder_watcher's. is_in_trash: files.trash' is_in
--   kept.NAME: of the table in the state folder. kept.OLD: what is copied, as paths in the state folder, besides every file of typed and unsaved texts ("written.N")
local abilities = require("computer.platform_interface")
local following = require("pdog.folder_watcher")
local keeping = require("pdog.persistent_references")
local kept_on_disk = require("pdog.disk_references")
local disk = require("pdog.disk")
local on_disk = require("files.file_system")
local reaching = require("pdog.resource_client")
local savings = require("files.save_queue")

local M = {}

--: Kept = { on_disk = kept_on_disk.Kept, keeping = keeping.Keeping }
--: Options = {
--:   sys = abilities.Computer,
--:   state = String,
--:   saving = savings.Saving,
--:   reach = reaching.ResourceClient,
--:   follow = following.Follow,
--:   is_in_trash = Function({ String }, { Boolean }),
--:   log = Function({ String }, {}),
--: }

M.NAME, M.BEFORE = "kept.json", ".before-kept-keys"
-- The session, and the store with its log of what isn't in its file yet. The store's large contents (copies of the clipboard history) have no addresses in them.
M.OLD = { "open.json", "open.new.json", "stores/pdog", "stores/pdog-wal", "stores/everything", "stores/everything-wal" }
 --: is(M.OLD, List(String))
-- The files of typed and unsaved texts (pdog.journal) begin so.
local WRITTEN = "written."
local PIECE = 2 ^ 20

function M.back_up_previous_version_files(files, state, log)
	--: is(files, on_disk.Files); is(state, String); is(log, Function({ String }, {}))
	--: returns()
	if files.find_file_type(state .. "/" .. M.NAME) then return end
	local names = {} --: is(names, List(String))
	for i, name in ipairs(M.OLD) do names[i] = name end
	for _, entry in ipairs(files.list(state) or {}) do
		local name = entry.name
		if name:sub(1, #WRITTEN) == WRITTEN and name:sub(-#M.BEFORE) ~= M.BEFORE then names[#names + 1] = name end
	end
	for _, name in ipairs(names) do
		local from, to = state .. "/" .. name, state .. "/" .. name .. M.BEFORE
		local source = files.find_file_type(from) == "file" and not files.find_file_type(to) and files.open(from)
		if not source then continue end
		local target, why = files.create(to)
		local size, at = source:size() or 0, 0
		while target and not why and at < size do
			local piece, trouble = source:bytes(at, math.min(PIECE, size - at))
			if piece then
				local _, failed = target:write(piece)
				why = failed
			else why = trouble or "it can't be read" end
			at = at + PIECE
		end
		source:close()
		if target then target:close() end
		if why then log("Can't keep a copy of " .. from .. " as it was: " .. why) end
	end
end

function M.new(o)
	--: is(o, Options)
	--: returns(Kept)
	local sys, path = o.sys, o.state .. "/" .. M.NAME
	local function follow(folder, name, hear)
		--: is(folder, String); is(name, String); is(hear, following.Hear)
		--: returns(Function({}, {}))
		return o.follow(disk.folder_address_from_path(o.reach, folder), name, hear, nil)
	end
	local own = kept_on_disk.new({ status = sys.files.status, volume = sys.files.volume, list = sys.files.list, read = function() return o.saving.read(path) end, write = function(text)
		o.saving.replace(path, text, function(ok, why) if not ok then o.log("Can't save " .. path .. ": " .. (why or "")) end end)
	end, random_bytes = sys.random_bytes, follow = follow, is_in_trash = o.is_in_trash, now_ms = sys.now_ms, wake = sys.schedule, now_unix_seconds = sys.now_unix_seconds, log = o.log })
	local made = { on_disk = own, keeping = keeping.new({ keeping.on_disk(own, disk.path_from_address, function(at) return disk.entry_address_from_path(o.reach, at) end) }) } --: is(made, Kept)
	return made
end

return M
