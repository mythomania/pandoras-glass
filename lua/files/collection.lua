-- Collections: files that are found by their properties, such as our store, TMSU, a disk with extended attributes, S3 with tags, or the parts of a program. Files have no names here and
-- can be in several collections. A Collection is a finding.Findable of Files (docs/finding.md).
--
--   Collection:
--     find(conditions, told): unordered, each file once. {} finds all
--     add_file(file, told): with its properties. Fails without adding anything if one of them can't be stored
--     add_file_in_pieces(properties, told): the same with a Writing, for large content
--     list_property_names(told): the property names in use
--
-- Some collections only store strings, or each name only once except for tags. Adding anything else fails. Properties are changed through the File. To take a file out of a collection, remove
-- the property that it's found by (file.remove_property); file.delete_everywhere deletes it.
--
-- For implementations without an index:
--   collection.filter(list, conditions, told): goes through list(told), Parts of Files, and returns those that match
--   collection.list_names(list, told): the names of all properties of these files
local file_finding = require("files.finding")
local files = require("files.file")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: NewFile = { content = results.Content(String), properties = List(property.Property) }
--: Collection = { find = results.ReadOnly(Function({ List(property.Condition), results.Told(results.Part(files.File)) }, { Running })), add_file = Optional(Function({ NewFile, results.Told(files.File) }, { Running })), add_file_in_pieces = Optional(Function({ List(property.Property), results.Told(files.Writing) }, { Running })), list_property_names = Optional(results.ReadOnly(Function({ results.Told(List(String)) }, { Running }))) }
--: extends(Collection, finding.Findable(files.File))

function M.filter(list, conditions, told) return file_finding.by_properties(list, nil).find(conditions, told) end
--: is_function(M.filter, { Function({ results.Told(results.Part(files.File)) }, { Running }), List(property.Condition), results.Told(results.Part(files.File)) }, { Running })

function M.list_names(list, told)
	--: is(list, Function({ results.Told(results.Part(files.File)) }, { Running }))
	--: is(told, results.Told(List(String)))
	local steps, names, seen = results.steps(), {}, {}
	--: is(names, List(String)); is(seen, Set(String))
	steps.now(results.list_all(list, function(listed)
		--: is(listed, results.Result(List(files.File)))
		if listed.is ~= "done" then return told(listed) end
		local at = 0
		local function next_one()
			if steps.is_stopped() then return told({ is = "stopped" }) end
			at = at + 1
			local file = listed.value[at]
			if not file then
				table.sort(names)
				return told(results.done(names))
			end
			return file_finding.ask_for(steps, file, nil, nil, told, function(properties)
				for _, one in ipairs(properties) do
					if not seen[one.name] then names[#names + 1], seen[one.name] = one.name, true end
				end
				return next_one()
			end)
		end
		--: is_function(next_one, {}, {})
		next_one()
	end))
	return steps.running
end
--: is_function(M.list_names, { Function({ results.Told(results.Part(files.File)) }, { Running }), results.Told(List(String)) }, { Running })

return M
