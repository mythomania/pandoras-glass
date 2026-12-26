-- Files of any Folder, copied to where a program or a library can read them for as long as it needs to. They only know files of the disk.
--
--   copies.new({ tools, place, folder }) -> Copies. place and folder: the same one, which is only for this
--   copies.copy(copies, file, told) -> a Running with progress; told gets a Copy: name: in that folder. path: the whole one. remove(): once nobody reads it any more
local folders = require("folders.folder")
local places = require("commands.places")
local results = require("results")

local M = {}

--: Copies = { tools = results.Tools, place = places.Place, folder = folders.Folder, count = Number }
--: Options = { tools = results.Tools, place = places.Place, folder = folders.Folder }
--: Copy = { name = String, path = String, remove = Function({}, {}) }

function M.new(options)
	--: is(options, Options)
	return { tools = options.tools, place = options.place, folder = options.folder, count = 0 }
end
--: is_function(M.new, { Options }, { Copies })

function M.copy(copies, file, told)
	--: is(copies, Copies)
	--: is(file, folders.File)
	--: is(told, results.Told(Copy))
	copies.count = copies.count + 1
	-- Some formats are only known by the end of the name.
	local ending = file.name:match("%.(%w+)$")
	local name = ("copy%d%s"):format(copies.count, ending and "." .. ending:lower() or "")
	return folders.copy_file(file, { folder = copies.folder, name = name }, function(result)
		if result.is ~= "done" then return told(result) end
		local there, is_removed = result.value.value, false
		local copy = { name = name, path = copies.place.path .. "/" .. name, remove = function()
			if is_removed then return end
			is_removed = true
			there.remove(function() end)
		end } --: is(copy, Copy)
		told(results.done(copy))
	end)
end
--: is_function(M.copy, { Copies, folders.File, results.Told(Copy) }, { results.Running })

return M
