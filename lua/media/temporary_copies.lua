-- Files from anywhere, copied to where a program or a library can read them for as long as it needs to. They only know files of the disk. Each copy is alone in a folder of its own, so a program
-- that is shut in there gets no other.
--
--   copies.new({ tools, place, folder }) -> Copies. place and folder: the same one, which is only for this
--   copies.copy(copies, file, told) -> a Running with progress; told gets a Copy: place: the folder that it's in, only for reading. name: there. path: the whole one. remove(): once nobody
--     reads it any more
local files = require("files.file")
local folders = require("folders.folder")
local pieces = require("media.chunked_files")
local places = require("commands.path_capabilities")
local results = require("results")

local M = {}

--: Copies = { tools = results.EventLoop, place = places.PathCapability, folder = folders.Folder, count = Number }
--: Options = { tools = results.EventLoop, place = places.PathCapability, folder = folders.Folder }
--: Copy = { place = places.PathCapability, name = String, path = String, remove = Function({}, {}) }

local NAME, MOST_TRIES = "copy", 1000

function M.new(options)
	--: is(options, Options)
	--: returns(Copies)
	return { tools = options.tools, place = options.place, folder = options.folder, count = 0 }
end

function M.copy(copies, file, told)
	--: is(copies, Copies)
	--: is(file, files.File)
	--: is(told, results.ResultCallback(Copy))
	--: returns(results.Operation)
	local steps, tries, add_folder = results.create_operation_sequence_with_progress(), 0, copies.folder.add_folder
	if not add_folder then return results.deliver_later(copies.tools, told, results.failed("nothing can be added there")) end
	local add = add_folder
	local function make()
		--: returns()
		copies.count, tries = copies.count + 1, tries + 1
		local name = ("copy%d"):format(copies.count)
		steps.set_current_operation(add(name, function(added)
			if added.discriminator == "failed" and tries < MOST_TRIES and not steps.is_canceled() then return make() end
			if added.discriminator ~= "done" then return told(added) end
			local own, place, is_removed = added.value, copies.place.create_restricted_child(name, "read"), false
			local function remove(next_)
				--: is(next_, Function({}, {}))
				--: returns()
				if is_removed then return end
				is_removed = true
				folders.remove_with_contents(own, function() next_() end)
			end
			if not place then return remove(function() told(results.failed("this place can't be given to a program")) end) end
			local copying = pieces.copy(file, pieces.in_folder({ folder = own, name = NAME }), function(result)
				if result.discriminator ~= "done" then return remove(function() told(result) end) end
				local copy = { place = place, name = NAME, path = place.path .. "/" .. NAME, remove = function() remove(function() end) end } --: is(copy, Copy)
				told(results.success(copy))
			end)
			local follow = copying.subscribe_to_progress
			if follow then follow(steps.report_progress) end
			steps.set_current_operation(copying)
		end))
	end
	make()
	return steps.operation
end

return M
