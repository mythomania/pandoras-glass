-- Files that are made piece by piece, in any Folder.
--
--   pieces.write(place, more, told) -> a Running; told gets the File. more(give): give(bytes) with what comes next, give(nil) after the last, or give(nil, trouble) if there will be no more: it
--     isn't there then. It's asked again once that is written. Where a folder can't take pieces, all of it is kept until the end
local folders = require("folders.folder")
local results = require("results")

local M = {}


function M.write(place, more, told)
	--: is(place, folders.NewPlace)
	--: is(more, Function({ Function({ Optional(String), Optional(results.Trouble) }, {}) }, {}))
	--: is(told, results.Told(folders.File))
	local steps, begin = results.steps(), place.folder.add_file_in_pieces
	if not begin then
		local all = {} --: is(all, List(String))
		local function go_on()
			if steps.is_stopped() then return told({ is = "stopped" }) end
			more(function(bytes, trouble)
				if trouble then return told(trouble) end
				if not bytes then return steps.now(place.folder.add_file({ name = place.name, content = table.concat(all) }, told)) end
				all[#all + 1] = bytes
				go_on()
			end)
		end
		--: is_function(go_on, {}, {})
		go_on()
		return steps.running
	end
	steps.now(begin(place.name, function(begun)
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
--: is_function(M.write, { folders.NewPlace, Function({ Function({ Optional(String), Optional(results.Trouble) }, {}) }, {}), results.Told(folders.File) }, { results.Running })

return M
