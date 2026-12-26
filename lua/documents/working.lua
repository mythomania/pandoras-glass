-- Files that a program needs while it runs, in a folder of their own that is gone afterwards. For impls.
--
--   working.with_files(work, files, steps, told, start): writes them, and calls start(folder, place, finish). finish(Result): removes the folder with all that is in it, and tells the result.
--     work: { folder, place }: the same place, as a folder.Folder and as what programs are given. files: by their names
--   working.read(folder, name, steps, fail, next): next(the content of the file with this name)
local folders = require("folders.folder")
local places = require("commands.places")
local results = require("results")

local M = {}

--: Work = { folder = folders.Folder, place = places.Place }

local count = 0

function M.with_files(work, files, steps, told, start)
	--: is(work, Work); is(files, Map(String, String)); is(steps, results.Steps); is(told, results.Told(T))
	--: is(start, Function({ folders.Folder, places.Place, Function({ results.Result(T) }, {}) }, {}))
	local tries, add_folder = 0, work.folder.add_folder
	if not add_folder then return told(results.failed("no folder can be made where this is worked on")) end
	local function begin()
		count, tries = count + 1, tries + 1
		local name = "working-" .. count
		steps.now(add_folder(name, function(added)
			-- Another program may have one of that name.
			if added.is == "failed" and tries < 100 then return begin() end
			if added.is ~= "done" then return told(added) end
			local own, place = added.value, work.place:child(name)
			local function finish(result)
				--: is(result, results.Result(T))
				-- What became of the work is what counts, also if the folder can't be removed.
				folders.remove_with_contents(own, function() told(result) end)
			end
			--: is_function(finish, { results.Result(T) }, {})
			if not place then return finish(results.failed("this place can't be given to a program")) end
			local names = {}
			--: is(names, List(String))
			for one in pairs(files) do names[#names + 1] = one end
			table.sort(names)
			local function write(i)
				--: is(i, Number)
				local one = names[i]
				if steps.is_stopped() then return finish({ is = "stopped" }) end
				if not one then return start(own, place, finish) end
				local add, file = own.add_file, { name = one, content = files[one] or "" } --: is(file, folders.NewFile)
				if not add then return finish(results.failed("no file can be added where this is worked on")) end
				steps.now(add(file, function(written)
					if written.is ~= "done" then return finish(written) end
					write(i + 1)
				end))
			end
			--: is_function(write, { Number }, {})
			write(1)
		end))
	end
	--: is_function(begin, {}, {})
	begin()
end
--: is_function(M.with_files, { Work, Map(String, String), results.Steps, results.Told(T), Function({ folders.Folder, places.Place, Function({ results.Result(T) }, {}) }, {}) }, {})

function M.read(folder, name, steps, fail, next_)
	--: is(folder, folders.Folder); is(name, String); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ String }, {}))
	steps.now(folders.find(folder, name, function(found)
		if found.is ~= "done" then return fail(found) end
		local entry = found.value
		if entry.is ~= "file" then return fail(results.failed(name .. " isn't a file")) end
		steps.now(entry.file.read(function(content)
			if content.is ~= "done" then return fail(content) end
			next_(content.value)
		end))
	end))
end
--: is_function(M.read, { folders.Folder, String, results.Steps, Function({ results.Trouble }, {}), Function({ String }, {}) }, {})

return M
