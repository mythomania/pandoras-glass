-- Files from anywhere, copied to where a program or a library can read them for as long as it needs to. They only know files of the disk. Each copy is alone in a folder of its own, so a program
-- that is shut in there gets no other.
--
--   copies.new({ tools, place, folder }) -> Copies. place and folder: the same one, which is only for this
--   copies.copy(copies, file, told) -> a Running with progress; told gets a Copy: place: the folder that it's in, only for reading. name: there. path: the whole one. remove(): once nobody
--     reads it any more
local files = require("files.file")
local folders = require("folders.folder")
local pieces = require("media.pieces")
local places = require("commands.places")
local results = require("results")

local M = {}

--: Copies = { tools = results.Tools, place = places.Place, folder = folders.Folder, count = Number }
--: Options = { tools = results.Tools, place = places.Place, folder = folders.Folder }
--: Copy = { place = places.Place, name = String, path = String, remove = Function({}, {}) }

local NAME, MOST_TRIES = "copy", 1000

function M.new(options)
	--: is(options, Options)
	return { tools = options.tools, place = options.place, folder = options.folder, count = 0 }
end
--: is_function(M.new, { Options }, { Copies })

function M.copy(copies, file, told)
	--: is(copies, Copies)
	--: is(file, files.File)
	--: is(told, results.Told(Copy))
	local steps, tries, add_folder = results.steps_with_progress(), 0, copies.folder.add_folder
	if not add_folder then return results.later(copies.tools, told, results.failed("nothing can be added there")) end
	local add = add_folder
	local function make()
		copies.count, tries = copies.count + 1, tries + 1
		local name = ("copy%d"):format(copies.count)
		steps.now(add(name, function(added)
			if added.is == "failed" and tries < MOST_TRIES and not steps.is_stopped() then return make() end
			if added.is ~= "done" then return told(added) end
			local own, place, is_removed = added.value, copies.place:only(name, "read"), false
			local function remove(next_)
				--: is(next_, Function({}, {}))
				if is_removed then return end
				is_removed = true
				folders.remove_with_contents(own, function() next_() end)
			end
			--: is_function(remove, { Function({}, {}) }, {})
			if not place then return remove(function() told(results.failed("this place can't be given to a program")) end) end
			local copying = pieces.copy(file, pieces.in_folder({ folder = own, name = NAME }), function(result)
				if result.is ~= "done" then return remove(function() told(result) end) end
				local copy = { place = place, name = NAME, path = place.path .. "/" .. NAME, remove = function() remove(function() end) end } --: is(copy, Copy)
				told(results.done(copy))
			end)
			local follow = copying.follow_progress
			if follow then follow(steps.tell_progress) end
			steps.now(copying)
		end))
	end
	--: is_function(make, {}, {})
	make()
	return steps.running
end
--: is_function(M.copy, { Copies, files.File, results.Told(Copy) }, { results.Running })

return M
