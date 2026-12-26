-- Adding files to a collection that keeps them in a folder: the file first, then what is known about it. If that fails, the file is taken away again.
--
--   placing.new({ tools, folder, name_new_file, describe }) -> add_file, add_file_in_pieces, as a collection.Collection has them; either is nil if the folder has none
--     describe(steps, placed, properties, told): gives a new file its properties, and tells the File
local collections = require("files.collection")
local files = require("files.file")
local folders = require("folders.folder")
local property = require("finding.property")
local results = require("results")

--: NameNewFile = Function({ List(property.Property) }, { String })
--: Options = { tools = results.Tools, folder = folders.Folder, name_new_file = NameNewFile, describe = Function({ results.Steps, folders.PlacedFile, List(property.Property), results.Told(files.File) }, {}) }
--: local Running = results.Running

local M = {}

function M.new(options)
	--: is(options, Options)
	local folder, name_new_file = options.folder, options.name_new_file
	local function describe(steps, properties, told)
		--: is(steps, results.Steps)
		--: is(properties, List(property.Property))
		--: is(told, results.Told(files.File))
		return function(added)
			--: is(added, results.Result(folders.PlacedFile))
			if added.is ~= "done" then return told(added) end
			local placed = added.value
			options.describe(steps, placed, properties, function(described)
				if described.is == "done" then return told(described) end
				local remove = placed.remove
				if not remove then return told(described) end
				-- Not one of the steps, as it has to happen also if they were stopped.
				remove(function(removed)
					if removed.is == "done" then return told(described) end
					told({ is = "unclear", why = results.why(described) .. "; and the file is there without its properties: " .. results.why(removed) })
				end)
			end)
		end
	end
	--: is_function(describe, { results.Steps, List(property.Property), results.Told(files.File) }, { results.Told(folders.PlacedFile) })
	local add, begin = folder.add_file, folder.add_file_in_pieces
	local add_file, add_file_in_pieces = nil, nil
	--: is(add_file, Optional(Function({ collections.NewFile, results.Told(files.File) }, { Running })))
	--: is(add_file_in_pieces, Optional(Function({ List(property.Property), results.Told(files.Writing) }, { Running })))
	if add then
		add_file = function(file, told)
			local steps = results.steps()
			steps.now(add({ name = name_new_file(file.properties), content = file.content }, describe(steps, file.properties, told)))
			return steps.running
		end
	end
	if begin then
		add_file_in_pieces = function(properties, told)
			return begin({ name = name_new_file(properties), size_bytes = nil }, function(begun)
				if begun.is ~= "done" then return told(begun) end
				local writing = begun.value
				local own = { write = writing.write, give_up = writing.give_up, finish = function(finished)
					local steps = results.steps()
					steps.now(writing.finish(describe(steps, properties, finished)))
					return steps.running
				end } --: is(own, files.Writing)
				told(results.done(own))
			end)
		end
	end
	return add_file, add_file_in_pieces
end
--: is_function(M.new, { Options }, { Optional(Function({ collections.NewFile, results.Told(files.File) }, { Running })), Optional(Function({ List(property.Property), results.Told(files.Writing) }, { Running })) })

return M
