-- What the program was called before, for whatever it left behind under that name: the folders of its own, the database in the state folder, and the name by which the one that runs is found.
-- pdog.starting.moving_folders moves the folders. Whatever couldn't be moved yet is used where it is, so nothing here ever looks empty that isn't.
--
--   earlier_name.EARLIER, earlier_name.NAME: the two names
--   earlier_name.path_in(files, folder) -> the path of what is the program's in this folder: the one with the earlier name if only that exists
--   earlier_name.is_earlier(folder) -> whether this folder of the program's still has the earlier name. Then the database in it keeps its name, too, so that an earlier version finds it

--   earlier_name.instances(state) -> the names that the program can run under with this state folder. The first is its own; whoever runs holds all of them, so that no earlier version starts beside it
--   earlier_name.move_store(files, folder) -> nil, or why the database in this folder keeps its earlier name. Nobody may have it open
-- TODO: goes, with all that asks it, once nobody updates from a version with the earlier name any more.
local on_disk = require("files.on_disk")
local paths = require("path")

local M = {}

M.EARLIER, M.NAME = "everything", "pdog"

function M.path_in(files, folder)
	--: is(files, on_disk.Files); is(folder, String)
	local before, now = paths.join(folder, M.EARLIER), paths.join(folder, M.NAME)
	return files.kind(before) and not files.kind(now) and before or now
end
--: is_function(M.path_in, { on_disk.Files, String }, { String })

function M.is_earlier(folder)
	--: is(folder, String)
	return folder:match("[^/]*$") == M.EARLIER
end
--: is_function(M.is_earlier, { String }, { Boolean })

function M.instances(state)
	--: is(state, String)
	return { M.NAME .. " " .. state, M.EARLIER .. " " .. state }
end
--: is_function(M.instances, { String }, { List(String) })

function M.move_store(files, folder)
	--: is(files, on_disk.Files); is(folder, String)
	local before = folder .. "/" .. M.EARLIER
	if not files.kind(before) then return nil end
	if not files.is_free(folder .. "/" .. M.NAME) then return folder .. "/" .. M.NAME .. " exists already" end
	-- The database itself last: until then all of it is still under the earlier name for whoever looks, and what was cut off is gone on with.
	local names, moved = {}, {} --: is(names, List(String)); is(moved, List({ String, String }))
	for _, one in ipairs(files.list(folder) or {}) do if one.name:sub(1, #M.EARLIER + 1):find("^" .. M.EARLIER .. "[-.]") then names[#names + 1] = one.name end end
	names[#names + 1] = M.EARLIER
	for _, name in ipairs(names) do
		local from, to = folder .. "/" .. name, folder .. "/" .. M.NAME .. name:sub(#M.EARLIER + 1)
		local ok, why = files.rename_to_free(from, to)
		if not ok then
			for i = #moved, 1, -1 do
				local one = moved[i]
				if one then files.rename_to_free(one[2], one[1]) end
			end
			return why or "it can't be renamed"
		end
		moved[#moved + 1] = { from, to }
	end
	files.sync_dir(folder)
	return nil
end
--: is_function(M.move_store, { on_disk.Files, String }, { Optional(String) })

return M
