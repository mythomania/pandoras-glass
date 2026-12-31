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
	--: is(place, folders.EntryDestination)
	--: returns(saving.NewFile)
	return { begin_writing = function(coming, told)
		local in_pieces, add_file = place.folder.add_file_in_chunks, place.folder.add_file
		local steps = results.create_operation_sequence()
		if in_pieces then
			steps.set_current_operation(in_pieces({ name = place.name, size_bytes = coming.size_bytes }, function(begun)
				if begun.discriminator ~= "done" then return told(begun) end
				local writing = begun.value
				local own = { write = writing.write, cancel = writing.cancel, finish = function(finished)
					return writing.finish(function(result)
						if result.discriminator ~= "done" then return finished(result) end
						finished(results.success(result.value.file))
					end)
				end } --: is(own, files.Writing)
				told(results.success(own))
			end))
			return steps.operation
		end
		if not add_file then
			steps.set_current_operation(place.folder.list(function() told(results.failed("nothing can be added there")) end))
			return steps.operation
		end
		local add, all = add_file, {}
		--: is(all, List(String))
		-- Asking for what is there is a way to tell later without a clock.
		local function later(hear)
			--: is(hear, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			return place.folder.list(function() hear(results.success_without_value) end)
		end
		local writing = { write = function(bytes, written)
			all[#all + 1] = bytes
			return later(written)
		end, cancel = function(given_up)
			all = {}
			return later(given_up)
		end, finish = function(finished)
			return add({ name = place.name, content = table.concat(all) }, function(result)
				if result.discriminator ~= "done" then return finished(result) end
				finished(results.success(result.value.file))
			end)
		end } --: is(writing, files.Writing)
		steps.set_current_operation(later(function() told(results.success(writing)) end))
		return steps.operation
	end }
end

function M.write(new_file, coming, more, told)
	--: is(new_file, saving.NewFile)
	--: is(coming, files.ExpectedContentSize)
	--: is(more, Function({ Function({ Optional(String), Optional(results.ErrorResult) }, {}) }, {}))
	--: is(told, results.ResultCallback(files.File))
	--: returns(results.Operation)
	local steps = results.create_operation_sequence()
	steps.set_current_operation(new_file.begin_writing(coming, function(begun)
		if begun.discriminator ~= "done" then return told(begun) end
		local writing = begun.value
		local function give_up(trouble)
			--: is(trouble, results.ErrorResult)
			--: returns()
			writing.cancel(function() told(trouble) end)
		end
		local function go_on()
			--: returns()
			if steps.is_canceled() then return give_up({ discriminator = "stopped" }) end
			more(function(bytes, trouble)
				if trouble then return give_up(trouble) end
				if not bytes then
					return steps.set_current_operation(writing.finish(function(finished)
						if finished.discriminator ~= "done" then return give_up(finished) end
						told(finished)
					end))
				end
				steps.set_current_operation(writing.write(bytes, function(written)
					if written.discriminator ~= "done" then return give_up(written) end
					go_on()
				end))
			end)
		end
		go_on()
	end))
	return steps.operation
end

function M.copy(file, new_file, told)
	--: is(file, files.File)
	--: is(new_file, saving.NewFile)
	--: is(told, results.ResultCallback(files.File))
	--: returns(results.Operation)
	return files.write_content(file, function(begun) return new_file.begin_writing({ size_bytes = file.size_bytes }, begun) end, told)
end

return M
