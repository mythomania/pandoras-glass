-- Files that a program needs while it runs, in a folder of their own that is gone afterwards. For impls.
--
--   working.with_files(work, files, steps, told, start): writes them, and calls start(folder, place, finish). finish(Result): removes the folder with all that is in it, and tells the result.
--     work: { folder, place }: the same place, as a folder.Folder and as what programs are given. files: by their names
--   working.read(folder, name, steps, fail, next): next(the content of the file with this name)
local folders = require("folders.folder")
local places = require("commands.path_capabilities")
local results = require("results")

local M = {}

--: Work = { folder = folders.Folder, place = places.PathCapability }

local count = 0

function M.with_files(work, files, steps, told, start)
	--: is(work, Work); is(files, Map(String, String)); is(steps, results.OperationSequence); is(told, results.ResultCallback(T))
	--: is(start, Function({ folders.Folder, places.PathCapability, Function({ results.Result(T) }, {}) }, {}))
	--: returns()
	local tries = 0
	local add_folder = work.folder.add_folder
	local function begin()
		--: returns()
		if not add_folder then return told(results.failed("there is no place to work in")) end
		count, tries = count + 1, tries + 1
		local name = "working-" .. count
		steps.set_current_operation(add_folder(name, function(added)
			-- Another program may have one of that name.
			if added.discriminator == "failed" and tries < 100 then return begin() end
			if added.discriminator ~= "done" then return told(added) end
			local own, place = added.value, work.place:create_child(name)
			local function finish(result)
				--: is(result, results.Result(T))
				--: returns()
				-- What became of the work is what counts, also if the folder can't be removed.
				folders.remove_with_contents(own, function() told(result) end)
			end
			if not place then return finish(results.failed("this place can't be given to a program")) end
			local add_file = own.add_file
			if not add_file then return finish(results.failed("there is no place to work in")) end
			local names = {}
			--: is(names, List(String))
			for one in pairs(files) do names[#names + 1] = one end
			table.sort(names)
			local function write(i)
				--: is(i, Number)
				--: returns()
				local one = names[i]
				if steps.is_canceled() then return finish({ discriminator = "stopped" }) end
				if not one then return start(own, place, finish) end
				steps.set_current_operation(add_file({ name = one, content = files[one] or "" }, function(written)
					if written.discriminator ~= "done" then return finish(written) end
					write(i + 1)
				end))
			end
			write(1)
		end))
	end
	begin()
end

function M.read(folder, name, steps, fail, next_)
	--: is(folder, folders.Folder); is(name, String); is(steps, results.OperationSequence); is(fail, Function({ results.ErrorResult }, {})); is(next_, Function({ String }, {}))
	--: returns()
	steps.set_current_operation(folders.get_entry_by_name(folder, name, function(found)
		if found.discriminator ~= "done" then return fail(found) end
		local entry = found.value
		if entry.discriminator ~= "file" then return fail(results.failed(name .. " isn't a file")) end
		steps.set_current_operation(entry.file.read(function(content)
			if content.discriminator ~= "done" then return fail(content) end
			next_(content.value)
		end))
	end))
end

return M
