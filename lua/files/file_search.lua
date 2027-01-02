-- Finds files by their properties and their text.
local files = require("files.file")
local searchable = require("search.searchable")
local property = require("search.property")
local property_type = require("search.property_type")
local results = require("results")

local M = {}

--: local Operation = results.Operation
-- Takes the name of the file, or nil if it's unknown. Returns nil if the file has no text. documents.searchable_text creates such a
-- function.
--: ReadText = Function({ files.File, Optional(String), results.ResultCallback(Optional(results.Content(String))) }, { Operation })
-- Reads properties from the content of a file, such as those of a photo. Takes the name of the file, or nil if it's unknown. Returns nil if
-- there are none. Should only fail if that is unavoidable, because the file then can't be found by its name either.
--: ReadPropertiesFunction = Function({ files.File, Optional(String), results.ResultCallback(Optional(List(property.Property))) }, { Operation })
-- reader_version: Has to change if read_properties returns something else for the same file. An index then reads all files again.
local PropertyReader = {} --: is_interface(PropertyReader)
PropertyReader.reader_version = {} --: is_interface_field(PropertyReader.reader_version, String)
PropertyReader.read_properties = {} --: is_interface_field(PropertyReader.read_properties, ReadPropertiesFunction)

-- For create_searchable_from_requests of search.searchable. read_text: nil to leave out the text. property_reader: nil to only use the
-- properties that are stored with the file.
function M.request_file_properties(operation_sequence, file, name, read_text, on_failed, continuation, property_reader)
	--: is(property_reader, Optional(PropertyReader))
	--: is(operation_sequence, results.OperationSequence)
	--: is(file, files.File)
	--: is(name, Optional(String))
	--: is(read_text, Optional(ReadText))
	--: is(on_failed, Function({ results.ErrorResult }, {}))
	--: is(continuation, Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}))
	--: returns()
	local list_properties, unread_texts = file.list_properties, nil
	--: is(unread_texts, Optional(List(property.UnreadText)))
	if read_text then unread_texts = { { name = property.names.text, read = function(callback) return read_text(file, name, callback) end } } end
	local function add_read_properties(properties)
		--: is(properties, List(property.Property))
		--: returns()
		if not property_reader then return continuation(properties, unread_texts) end
		operation_sequence.set_current_operation(property_reader.read_properties(file, name, function(read_result)
			if read_result.discriminator ~= "done" then return on_failed(read_result) end
			local additional_properties = read_result.value
			if not additional_properties then return continuation(properties, unread_texts) end
			local all_properties = {}
			--: is(all_properties, List(property.Property))
			for _, file_property in ipairs(properties) do all_properties[#all_properties + 1] = file_property end
			for _, read_property in ipairs(additional_properties) do all_properties[#all_properties + 1] = read_property end
			return continuation(all_properties, unread_texts)
		end))
	end
	if not list_properties then return add_read_properties({}) end
	-- Most storage only has texts, and doesn't say which of them are numbers or dates.
	operation_sequence.set_current_operation(list_properties(function(stored_result) if stored_result.discriminator == "done" then return add_read_properties(property_type.with_values_parsed_from_texts(stored_result.value)) else return on_failed(stored_result) end end))
end

-- Checks each file. The parameters are those of request_file_properties.
function M.create_file_searchable(list_files, read_text, property_reader)
	--: is(property_reader, Optional(PropertyReader))
	--: is(list_files, Function({ results.ResultCallback(results.ListPage(files.File)) }, { Operation })); is(read_text, Optional(ReadText))
	--: returns(searchable.SearchableSource(files.File))
	return searchable.create_searchable_from_requests(list_files, function(operation_sequence, file, on_failed, continuation)
		--: is(file, files.File)
		return M.request_file_properties(operation_sequence, file, nil, read_text, on_failed, continuation, property_reader)
	end)
end

-- Returns the same files, which can then also be found by the property "text". Applies the other conditions first, so that only the
-- remaining files are read.
function M.add_text_search(file_source, read_text)
	--: is(file_source, searchable.SearchableSource(files.File)); is(read_text, ReadText)
	--: returns(searchable.SearchableSource(files.File))
	return { find_items = function(conditions, callback)
		--: is(conditions, List(property.Condition)); is(callback, results.ResultCallback(results.ListPage(files.File)))
		local property_conditions, text_conditions = {}, {}
		--: is(property_conditions, List(property.Condition)); is(text_conditions, List(property.Condition))
		for _, condition in ipairs(conditions) do if property.condition_depends_on_text(condition, property.names.text) then text_conditions[#text_conditions + 1] = condition else property_conditions[#property_conditions + 1] = condition end end
		if #text_conditions == 0 then return file_source.find_items(property_conditions, callback) end
		return M.create_file_searchable(function(list_callback) return file_source.find_items(property_conditions, list_callback) end, read_text).find_items(text_conditions, callback)
	end }
end

M.PropertyReader = PropertyReader
return M
