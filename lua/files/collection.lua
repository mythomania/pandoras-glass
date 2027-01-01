-- Collections: files that are found by their properties, such as our store, TMSU, a disk with extended attributes, S3 with tags, or the parts of a program. Files have no names here and
-- can be in several collections. A Collection is a finding.Findable of Files (docs/finding.md).
--
--   Collection:
--     find(conditions, told): unordered, each file once. {} finds all
--     add_file(file, told): with its properties. Fails without adding anything if one of them can't be stored
--     add_file_in_chunks(properties, told): the same with a Writing, for large content
--     list_property_names(told): the property names in use
--
-- Some collections only store strings, or each name only once except for tags. Adding anything else fails. Properties are changed through the File. To take a file out of a collection, remove
-- the property that it's found by (file.remove_property); file.delete_everywhere deletes it.
--
-- For implementations without an index:
--   collection.filter(list, conditions, told): goes through list(told), Parts of Files, and returns those that match
--   collection.list_names(list, told): the names of all properties of these files
local file_search = require("files.file_search")
local files = require("files.file")
local searchable = require("search.searchable")
local property = require("search.property")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: NewFile = { content = results.Content(String), properties = List(property.Property) }
--: Collection = { find_items = results.ReadOnly(Function({ List(property.Condition), results.ResultCallback(results.ListPage(files.File)) }, { Running })), add_file = Optional(Function({ NewFile, results.ResultCallback(files.File) }, { Running })), add_file_in_chunks = Optional(Function({ List(property.Property), results.ResultCallback(files.Writing) }, { Running })), list_property_names = Optional(results.ReadOnly(Function({ results.ResultCallback(List(String)) }, { Running }))) }
--: extends(Collection, searchable.SearchableSource(files.File))

function M.filter(list, conditions, told)
	--: is(list, Function({ results.ResultCallback(results.ListPage(files.File)) }, { Running }))
	--: is(conditions, List(property.Condition)); is(told, results.ResultCallback(results.ListPage(files.File)))
	--: returns(Running)
	return file_search.by_properties(list, nil).find_items(conditions, told)
end

function M.list_names(list, told)
	--: is(list, Function({ results.ResultCallback(results.ListPage(files.File)) }, { Running }))
	--: is(told, results.ResultCallback(List(String)))
	--: returns(Running)
	local steps, names, seen = results.create_operation_sequence(), {}, {}
	--: is(names, List(String)); is(seen, Set(String))
	steps.set_current_operation(results.list_all_ignoring_data_losses(list, function(listed)
		--: is(listed, results.Result(List(files.File)))
		if listed.discriminator ~= "done" then return told(listed) end
		local at = 0
		local function next_one()
			--: returns()
			if steps.is_canceled() then return told({ discriminator = "stopped" }) end
			at = at + 1
			local file = listed.value[at]
			if not file then
				table.sort(names)
				return told(results.success(names))
			end
			return file_search.ask_for(steps, file, nil, nil, told, function(properties)
				for _, one in ipairs(properties) do
					if not seen[one.name] then names[#names + 1], seen[one.name] = one.name, true end
				end
				return next_one()
			end)
		end
		next_one()
	end))
	return steps.operation
end

return M
