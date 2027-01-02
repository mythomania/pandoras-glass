-- Files that are found by their properties, such as in the store, TMSU, or S3 with tags. They don't have names here and can be in several
-- collections.
--
-- To take a file out of a collection, remove the property that it's found by (File.remove_property). File.delete_everywhere deletes the
-- file.
local file_search = require("files.file_search")
local files = require("files.file")
local searchable = require("search.searchable")
local property = require("search.property")
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: NewCollectionFile = { content = results.Content(String), properties = List(property.Property) }
-- Some collections can only store texts, or each name only once except for tags. Adding anything else fails.
-- find_items(conditions, callback): Returns each file once, in any order. {} finds all files.
-- add_file(new_file, callback): Fails without adding anything if one of the properties can't be stored.
-- add_file_in_chunks(properties, callback): The same for large content.
-- list_property_names(callback): Returns the names of all properties in the collection.
local Collection = {} --: is_interface(Collection)
function Collection.find_items(search_conditions, on_collection_find_items_result)
	--: is(search_conditions, List(property.Condition))
	--: is(on_collection_find_items_result, results.ResultCallback(results.ListPage(files.File)))
	--: returns(Operation)
end
Collection.add_file = {} --: is_interface_field(Collection.add_file, Optional(Function({ NewCollectionFile, results.ResultCallback(files.File) }, { Operation })))
Collection.add_file_in_chunks = {} --: is_interface_field(Collection.add_file_in_chunks, Optional(Function({ List(property.Property), results.ResultCallback(files.FileContentWriter) }, { Operation })))
Collection.list_property_names = {} --: is_interface_field(Collection.list_property_names, Optional(Function({ results.ResultCallback(List(String)) }, { Operation })))
--: extends(Collection, searchable.SearchableSource(files.File))

-- For collections without an index: checks each file.
function M.find_matching_files(list_files, conditions, callback)
	--: is(list_files, Function({ results.ResultCallback(results.ListPage(files.File)) }, { Operation }))
	--: is(conditions, List(property.Condition)); is(callback, results.ResultCallback(results.ListPage(files.File)))
	--: returns(Operation)
	return file_search.create_file_searchable(list_files, nil).find_items(conditions, callback)
end

-- Returns the sorted names of all properties of these files.
function M.list_property_names_of_files(list_files, callback)
	--: is(list_files, Function({ results.ResultCallback(results.ListPage(files.File)) }, { Operation }))
	--: is(callback, results.ResultCallback(List(String)))
	--: returns(Operation)
	local operation_sequence, property_names, is_name_listed = results.create_operation_sequence(), {}, {}
	--: is(property_names, List(String)); is(is_name_listed, Set(String))
	operation_sequence.set_current_operation(results.list_all_ignoring_data_losses(list_files, function(result)
		--: is(result, results.Result(List(files.File)))
		if result.discriminator ~= "done" then return callback(result) end
		local index = 0
		local function read_next_file()
			--: returns()
			if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
			index = index + 1
			local file = result.value[index]
			if not file then
				table.sort(property_names)
				return callback(results.success(property_names))
			end
			return file_search.request_file_properties(operation_sequence, file, nil, nil, callback, function(properties)
				for _, file_property in ipairs(properties) do
					if not is_name_listed[file_property.name] then property_names[#property_names + 1], is_name_listed[file_property.name] = file_property.name, true end
				end
				return read_next_file()
			end)
		end
		read_next_file()
	end))
	return operation_sequence.operation
end

M.Collection = Collection
M.collection_interface_function_effects = {
	[Collection.find_items] = { changes_nothing_observable = true },
	[Collection.list_property_names] = { changes_nothing_observable = true },
}
--: is(M.collection_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
