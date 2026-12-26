-- Finds in a log of folders (folders.folder_watched) what was done with one file.
--
--   file_log.about(file, calls) -> is_about(call): whether the call made the file, was called on it, or gave it another name or place. calls: all of the log, in which
--     the file is followed through its names and places, forward and back. What was at one of these places before or after it counts, too, as nobody can
--     tell that apart. That a folder told the file in a list doesn't count, and neither does what was done with the folder that it's in
local folders = require("folders.folder")
local watched = require("folders.folder_watched")
local results = require("results")

local M = {}

-- The file as it was and as it is then, if the call gave it another name or place.
local function renamed(call)
	--: is(call, watched.Call)
	local result = nil
	--: is(result, Optional(results.Result(folders.File)))
	if call.does == "folder.File.rename" then result = call.result elseif call.does == "folder.File.move_to" then result = call.result else return nil, nil end
	if not result or result.is ~= "done" then return nil, nil end
	return call.on, result.value
end
--: is_function(renamed, { watched.Call }, { Optional(folders.File), Optional(folders.File) })

function M.about(file, calls)
	--: is(file, folders.File)
	--: is(calls, List(watched.Call))
	local known = { file } --: is(known, List(folders.File))
	local function is_known(other)
		--: is(other, folders.File)
		for _, one in ipairs(known) do if one.is_same_as(other) then return true end end
		return false
	end
	local count = 0
	while count < #known do
		count = #known
		for _, call in ipairs(calls) do
			local from, to = renamed(call)
			if from and to then
				local before, after = is_known(from), is_known(to)
				if before and not after then known[#known + 1] = to elseif after and not before then known[#known + 1] = from end
			end
		end
	end
	return function(call)
		if call.does == "folder.Folder.list" or call.does == "folder.Subfolder.list" then return false end
		local is_about = false
		watched.visit(call, { File = function(one) is_about = is_about or is_known(one) end })
		return is_about
	end
end
--: is_function(M.about, { folders.File, List(watched.Call) }, { Function({ watched.Call }, { Boolean }) })

return M
