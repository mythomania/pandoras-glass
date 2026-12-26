-- Files that are made piece by piece, and where they go.
--
--   pieces.in_folder(place) -> a NewFile (media.saving): a file with that name in that folder. Where a folder can't take pieces, all of it is kept until the end
--   pieces.write(new_file, coming, more, told) -> a Running; told gets the File. more(give): give(bytes) with what comes next, give(nil) after the last, or give(nil, trouble) if there will be no
--     more: it isn't there then. It's asked again once that is written
--   pieces.copy(file, new_file, told) -> a Running with progress: the same content there
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")
local saving = require("media.saving")

local M = {}

function M.in_folder(place)
	--: is(place, folders.NewPlace)
	return { begin_writing = function(coming, told)
		local in_pieces, add_file = place.folder.add_file_in_pieces, place.folder.add_file
		local steps = results.steps()
		if in_pieces then
			steps.now(in_pieces({ name = place.name, size_bytes = coming.size_bytes }, function(begun)
				if begun.is ~= "done" then return told(begun) end
				local writing = begun.value
				local own = { write = writing.write, give_up = writing.give_up, finish = function(finished)
					return writing.finish(function(result)
						if result.is ~= "done" then return finished(result) end
						finished(results.done(result.value.file))
					end)
				end } --: is(own, files.Writing)
				told(results.done(own))
			end))
			return steps.running
		end
		if not add_file then
			steps.now(place.folder.list(function() told(results.failed("nothing can be added there")) end))
			return steps.running
		end
		local add, all = add_file, {}
		--: is(all, List(String))
		-- Asking for what is there is a way to tell later without a clock.
		local function later(hear)
			--: is(hear, results.Told(results.Nothing))
			return place.folder.list(function() hear(results.nothing) end)
		end
		--: is_function(later, { results.Told(results.Nothing) }, { results.Running })
		local writing = { write = function(bytes, written)
			all[#all + 1] = bytes
			return later(written)
		end, give_up = function(given_up)
			all = {}
			return later(given_up)
		end, finish = function(finished)
			return add({ name = place.name, content = table.concat(all) }, function(result)
				if result.is ~= "done" then return finished(result) end
				finished(results.done(result.value.file))
			end)
		end } --: is(writing, files.Writing)
		steps.now(later(function() told(results.done(writing)) end))
		return steps.running
	end }
end
--: is_function(M.in_folder, { folders.NewPlace }, { saving.NewFile })

function M.write(new_file, coming, more, told)
	--: is(new_file, saving.NewFile)
	--: is(coming, files.Coming)
	--: is(more, Function({ Function({ Optional(String), Optional(results.Trouble) }, {}) }, {}))
	--: is(told, results.Told(files.File))
	local steps = results.steps()
	steps.now(new_file.begin_writing(coming, function(begun)
		if begun.is ~= "done" then return told(begun) end
		local writing = begun.value
		local function give_up(trouble)
			--: is(trouble, results.Trouble)
			writing.give_up(function() told(trouble) end)
		end
		--: is_function(give_up, { results.Trouble }, {})
		local function go_on()
			if steps.is_stopped() then return give_up({ is = "stopped" }) end
			more(function(bytes, trouble)
				if trouble then return give_up(trouble) end
				if not bytes then
					return steps.now(writing.finish(function(finished)
						if finished.is ~= "done" then return give_up(finished) end
						told(finished)
					end))
				end
				steps.now(writing.write(bytes, function(written)
					if written.is ~= "done" then return give_up(written) end
					go_on()
				end))
			end)
		end
		--: is_function(go_on, {}, {})
		go_on()
	end))
	return steps.running
end
--: is_function(M.write, { saving.NewFile, files.Coming, Function({ Function({ Optional(String), Optional(results.Trouble) }, {}) }, {}), results.Told(files.File) }, { results.Running })

function M.copy(file, new_file, told)
	--: is(file, files.File)
	--: is(new_file, saving.NewFile)
	--: is(told, results.Told(files.File))
	return files.write_content(file, function(begun) return new_file.begin_writing({ size_bytes = file.size_bytes }, begun) end, told)
end
--: is_function(M.copy, { files.File, saving.NewFile, results.Told(files.File) }, { results.Running })

return M
