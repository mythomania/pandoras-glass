-- What keeps things by their keys (everything.keeping), with the files and folders of this computer's disks in a table of its own in the state folder
-- (everything.kept_on_disk). docs/kept.md
--
--   kept.before(files, state, log): to be called before anything in the state folder is opened. The first time this version runs there, it copies what earlier versions
--     wrote and this one writes in another form, each beside the original as NAME .. kept.BEFORE, so that an earlier version can be given its files back by hand
--   kept.new({ sys, state, saving, reach, follow, is_in_trash, log }) -> { keeping, on_disk }. follow: everything.following's. is_in_trash: files.trash' is_in
--   kept.NAME: of the table in the state folder. kept.OLD: what is copied, as paths in the state folder, besides every file of typed and unsaved texts ("written.N")
local abilities = require("computer.abilities")
local following = require("everything.following")
local keeping = require("everything.keeping")
local kept_on_disk = require("everything.kept_on_disk")
local disk = require("everything.disk")
local on_disk = require("files.on_disk")
local reaching = require("everything.reach")
local savings = require("files.saving")

local M = {}

--: Kept = { on_disk = kept_on_disk.Kept, keeping = keeping.Keeping }
--: Options = {
--:   sys = abilities.Computer,
--:   state = String,
--:   saving = savings.Saving,
--:   reach = reaching.Reach,
--:   follow = following.Follow,
--:   is_in_trash = Function({ String }, { Boolean }),
--:   log = Function({ String }, {}),
--: }

M.NAME, M.BEFORE = "kept.json", ".before-kept-keys"
-- The session, and the store with its log of what isn't in its file yet. The store's large contents (copies of the clipboard history) have no addresses in them.
M.OLD = { "open.json", "open.new.json", "stores/everything", "stores/everything-wal" } --: is(M.OLD, List(String))
-- The files of typed and unsaved texts (everything.journal) begin so.
local WRITTEN = "written."
local PIECE = 2 ^ 20

function M.before(files, state, log)
	--: is(files, on_disk.Files); is(state, String); is(log, Function({ String }, {}))
	if files.kind(state .. "/" .. M.NAME) then return end
	local names = {} --: is(names, List(String))
	for i, name in ipairs(M.OLD) do names[i] = name end
	for _, entry in ipairs(files.list(state) or {}) do
		local name = entry.name
		if name:sub(1, #WRITTEN) == WRITTEN and name:sub(-#M.BEFORE) ~= M.BEFORE then names[#names + 1] = name end
	end
	for _, name in ipairs(names) do
		local from, to = state .. "/" .. name, state .. "/" .. name .. M.BEFORE
		local source = files.kind(from) == "file" and not files.kind(to) and files.open(from)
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
--: is_function(M.before, { on_disk.Files, String, Function({ String }, {}) }, {})

function M.new(o)
	--: is(o, Options)
	local sys, path = o.sys, o.state .. "/" .. M.NAME
	local function follow(folder, name, hear)
		--: is(folder, String); is(name, String); is(hear, following.Hear)
		return o.follow(disk.folder_at(o.reach, folder), name, hear, nil)
	end
	--: is_function(follow, { String, String, following.Hear }, { Function({}, {}) })
	local own = kept_on_disk.new({ status = sys.files.status, volume = sys.files.volume, list = sys.files.list, read = function() return o.saving.read(path) end, write = function(text)
		o.saving.replace(path, text, function(ok, why) if not ok then o.log("Can't save " .. path .. ": " .. (why or "")) end end)
	end, random = sys.random, follow = follow, is_in_trash = o.is_in_trash, now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time, log = o.log })
	local made = { on_disk = own, keeping = keeping.new({ keeping.on_disk(own, disk.path_of, function(at) return disk.at_of(o.reach, at) end) }) } --: is(made, Kept)
	return made
end
--: is_function(M.new, { Options }, { Kept })

return M
