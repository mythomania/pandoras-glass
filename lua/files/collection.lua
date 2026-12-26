-- What holds files that are found by what is known about them: our own store, a tag file system, a disk with extended attributes, S3 with its tags, the parts of a
-- program. A file has no name in it, and can be in any number of others. Whatever takes a finding.Findable of Files can take it (docs/finding.md).
--
--   Collection:
--     find(conditions, told): in no particular order, each once, even if there are several reasons for it. {} finds all
--     add_file(file, told): with these properties. If it can't have one of them, it fails, and nothing is added
--     add_file_in_pieces(properties, told): the same with a Writing, for what is too much to have at once
--     list_property_names(told): what files in it are said to have
--
-- Some keep only texts, or only one of each name but for tags; then adding anything else fails, and so nothing else is found there. A File's own functions say how
-- properties are changed. To take a file out, take the property from it by which it's found (file.remove_property). file.delete_everywhere deletes it.
--
-- For impls that can't look something up:
--   collection.filter(list, conditions, told): lists all with list(told), a Part of Files at a time, and tells those that fit
--   collection.list_names(list, told): the names of all properties that these have
local files = require("files.file")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: NewFile = { content = results.Content(String), properties = List(property.Property) }
--: Collection = { find = results.ReadOnly(Function({ List(property.Condition), results.Told(results.Part(files.File)) }, { Running })), add_file = Optional(Function({ NewFile, results.Told(files.File) }, { Running })), add_file_in_pieces = Optional(Function({ List(property.Property), results.Told(files.Writing) }, { Running })), list_property_names = Optional(results.ReadOnly(Function({ results.Told(List(String)) }, { Running }))) }
--: extends(Collection, finding.Findable(files.File))

local function ask_for(steps, file, fail, next_)
	--: is(steps, results.Steps)
	--: is(file, files.File)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}))
	local list_properties = file.list_properties
	if not list_properties then return next_({}, nil) end
	steps.now(list_properties(function(known) if known.is == "done" then return next_(known.value, nil) else return fail(known) end end))
end
--: is_function(ask_for, { results.Steps, files.File, Function({ results.Trouble }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {})

function M.filter(list, conditions, told) return finding.by_asking(list, ask_for).find(conditions, told) end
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
			return ask_for(steps, file, told, function(properties)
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
