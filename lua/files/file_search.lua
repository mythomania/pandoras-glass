-- Finding files by their properties and their text.
--
--   ReadText: read(file, name, told): the text of the file, or nil if it can't be read as text. name: nil if it has none here. documents.searchable_text makes one
--   ReadProperties: read(file, name, told): properties from the content of the file, such as those of a photo, or nil if there are none; name: as above. It has to tell in any case, and shouldn't fail, as the file could then not be found by its name either
--     version: changes when it returns something else for the same file. The index then reads all files again
--   finding.with_texts(findable, read_text) -> the same Files, also found by the property "text". Other conditions are applied first, so that only the remaining files are read
--
-- For implementations:
--   finding.by_properties(list, read_text, read_properties) -> a finding.Findable of Files that checks each file. read_text: nil: no search in texts. read_properties: nil: only the properties that the file has itself
--   finding.ask_for(steps, file, name, read_text, fail, next_, read_properties): as finding.by_asking takes it. A text among the properties that the file has itself
--     also comes as what it's written as (search.property_type's `readings`): "4" under "rating" is also the number 4
local files = require("files.file")
local searchable = require("search.searchable")
local property = require("search.property")
local property_type = require("search.property_type")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: ReadText = Function({ files.File, Optional(String), results.ResultCallback(Optional(results.Content(String))) }, { Running })
--: ReadPropertiesOf = Function({ files.File, Optional(String), results.ResultCallback(Optional(List(property.Property))) }, { Running })
--: ReadProperties = { version = String, read = ReadPropertiesOf }

function M.ask_for(steps, file, name, read_text, fail, next_, read_properties)
	--: is(read_properties, Optional(ReadProperties))
	--: is(steps, results.OperationSequence)
	--: is(file, files.File)
	--: is(name, Optional(String))
	--: is(read_text, Optional(ReadText))
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}))
	--: returns()
	local list_properties, unread = file.list_properties, nil
	--: is(unread, Optional(List(property.UnreadText)))
	if read_text then unread = { { name = property.names.text, read = function(told) return read_text(file, name, told) end } } end
	local function add_read(own)
		--: is(own, List(property.Property))
		--: returns()
		if not read_properties then return next_(own, unread) end
		steps.set_current_operation(read_properties.read(file, name, function(read)
			if read.discriminator ~= "done" then return fail(read) end
			local more = read.value
			if not more then return next_(own, unread) end
			local all = {}
			--: is(all, List(property.Property))
			for _, one in ipairs(own) do all[#all + 1] = one end
			for _, one in ipairs(more) do all[#all + 1] = one end
			return next_(all, unread)
		end))
	end
	if not list_properties then return add_read({}) end
	-- What a file keeps of itself is texts (extended attributes), and nobody here knows the kinds that are declared for their names.
	steps.set_current_operation(list_properties(function(known) if known.discriminator == "done" then return add_read(property_type.with_values_parsed_from_texts(known.value)) else return fail(known) end end))
end

function M.by_properties(list, read_text, read_properties)
	--: is(read_properties, Optional(ReadProperties))
	--: is(list, Function({ results.ResultCallback(results.ListPage(files.File)) }, { Running })); is(read_text, Optional(ReadText))
	--: returns(searchable.SearchableSource(files.File))
	return searchable.create_searchable_from_requests(list, function(steps, file, fail, next_)
		--: is(file, files.File)
		return M.ask_for(steps, file, nil, read_text, fail, next_, read_properties)
	end)
end

function M.with_texts(findable, read_text)
	--: is(findable, searchable.SearchableSource(files.File)); is(read_text, ReadText)
	--: returns(searchable.SearchableSource(files.File))
	return { find_items = function(conditions, told)
		--: is(conditions, List(property.Condition)); is(told, results.ResultCallback(results.ListPage(files.File)))
		local known, rest = {}, {}
		--: is(known, List(property.Condition)); is(rest, List(property.Condition))
		for _, one in ipairs(conditions) do if property.condition_depends_on_text(one, property.names.text) then rest[#rest + 1] = one else known[#known + 1] = one end end
		if #rest == 0 then return findable.find_items(known, told) end
		return M.by_properties(function(hear) return findable.find_items(known, hear) end, read_text).find_items(rest, told)
	end }
end

return M
