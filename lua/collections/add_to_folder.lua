-- Adding files to a collection that keeps them in a folder: the file first, then what is known about it. If that fails, the file is taken away again.
--
--   placing.new({ tools, folder, name_new_file, describe }) -> add_file, add_file_in_chunks, as a collection.Collection has them; either is nil if the folder has none
--     describe(steps, placed, properties, told): gives a new file its properties, and tells the File
local collections = require("files.collection")
local files = require("files.file")
local folders = require("folders.folder")
local property = require("search.property")
local results = require("results")

--: NameNewFile = Function({ List(property.Property) }, { String })
--: Options = { tools = results.EventLoop, folder = folders.Folder, name_new_file = NameNewFile, describe = Function({ results.OperationSequence, folders.FileEntry, List(property.Property), results.ResultCallback(files.File) }, {}) }
--: is_data_type(Options)
--: local Running = results.Operation

local M = {}

function M.new(options)
	--: is(options, Options)
	--: returns(Optional(Function({ collections.NewCollectionFile, results.ResultCallback(files.File) }, { Running })), Optional(Function({ List(property.Property), results.ResultCallback(files.FileContentWriter) }, { Running })))
	local folder, name_new_file = options.folder, options.name_new_file
	local function describe(steps, properties, told)
		--: is(steps, results.OperationSequence)
		--: is(properties, List(property.Property))
		--: is(told, results.ResultCallback(files.File))
		--: returns(results.ResultCallback(folders.FileEntry))
		return function(added)
			--: is(added, results.Result(folders.FileEntry))
			if added.discriminator ~= "done" then return told(added) end
			local placed = added.value
			options.describe(steps, placed, properties, function(described)
				if described.discriminator == "done" then return told(described) end
				local remove = placed.remove
				if not remove then return told(described) end
				-- Not one of the steps, as it has to happen also if they were stopped.
				remove(function(removed)
					if removed.discriminator == "done" then return told(described) end
					told({ discriminator = "unclear", error_message = results.error_message_from_result(described) .. "; and the file is there without its properties: " .. results.error_message_from_result(removed) })
				end)
			end)
		end
	end
	local add, begin = folder.add_file, folder.add_file_in_chunks
	local add_file, add_file_in_chunks = nil, nil
	--: is(add_file, Optional(Function({ collections.NewCollectionFile, results.ResultCallback(files.File) }, { Running })))
	--: is(add_file_in_chunks, Optional(Function({ List(property.Property), results.ResultCallback(files.FileContentWriter) }, { Running })))
	if add then
		add_file = function(file, told)
			local steps = results.create_operation_sequence()
			steps.set_current_operation(add({ name = name_new_file(file.properties), content = file.content }, describe(steps, file.properties, told)))
			return steps.operation
		end
	end
	if begin then
		add_file_in_chunks = function(properties, told)
			return begin({ name = name_new_file(properties), size_bytes = nil }, function(begun)
				if begun.discriminator ~= "done" then return told(begun) end
				local writing = begun.value
				local own = { write = writing.write, cancel = writing.cancel, finish = function(finished)
					local steps = results.create_operation_sequence()
					steps.set_current_operation(writing.finish(describe(steps, properties, finished)))
					return steps.operation
				end } --: is(own, files.FileContentWriter)
				told(results.success(own))
			end)
		end
	end
	return add_file, add_file_in_chunks
end

return M
