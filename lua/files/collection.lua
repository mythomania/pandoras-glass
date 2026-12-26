-- What holds files that are found by what is known about them: our own store, a tag file system, a disk with extended attributes, S3 with its tags, the parts of a
-- program. A file has no name in it, and can be in any number of others. Whatever takes a finding.Findable of Files can take it (docs/finding.md).
--
--   Collection:
--     find(wanted, told): in no particular order, each once, even if there are several reasons for it. property.anything finds all
--     add_file(file, told): with these properties. If it can't have one of them, it fails, and nothing is added
--     add_file_in_pieces(properties, told): the same with a Writing, for what is too much to have at once
--     list_property_names(told): what files in it are said to have
--
-- Some keep only texts, or only one of each name but for tags; then adding anything else fails, and so nothing else is found there. A File's own functions say how
-- properties are changed. To take a file out, take the property from it by which it's found (file.remove_property). file.delete_everywhere deletes it.
--
-- For impls that can't look something up:
--   collection.filter(list, wanted, told): lists all with list(told), a Part of Files at a time, and tells those that fit
--   collection.list_names(list, told): the names of all properties that these have
local files = require("files.file")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: NewFile = { content = results.Content(String), properties = List(property.Property) }
--: Collection = { find = Function({ property.Wanted, results.Told(results.Part(files.File)) }, { Running }), add_file = Optional(Function({ NewFile, results.Told(files.File) }, { Running })), add_file_in_pieces = Optional(Function({ List(property.Property), results.Told(files.Writing) }, { Running })), list_property_names = Optional(Function({ results.Told(List(String)) }, { Running })) }
--: extends(Collection, finding.Findable(files.File))

-- take(file, properties) for each, one after the other; then next_()
local function look_at(steps, all, take, fail, next_)
	--: is(steps, results.Steps)
	--: is(all, List(files.File))
	--: is(take, Function({ files.File, List(property.Property) }, {}))
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({}, {}))
	local at = 0
	local function go_on()
		if steps.is_stopped() then return fail({ is = "stopped" }) end
		at = at + 1
		local file = all[at]
		if not file then return next_() end
		local list_properties = file.list_properties
		if not list_properties then
			take(file, {})
			return go_on()
		end
		steps.now(list_properties(function(known)
			if known.is ~= "done" then return fail(known) end
			take(file, known.value)
			go_on()
		end))
	end
	--: is_function(go_on, {}, {})
	go_on()
end
--: is_function(look_at, { results.Steps, List(files.File), Function({ files.File, List(property.Property) }, {}), Function({ results.Trouble }, {}), Function({}, {}) }, {})

function M.filter(list, wanted, told)
	--: is(list, Function({ results.Told(results.Part(files.File)) }, { Running }))
	--: is(wanted, property.Wanted)
	--: is(told, results.Told(results.Part(files.File)))
	local steps = results.steps()
	steps.now(list(function(listed)
		if listed.is ~= "done" then return told(listed) end
		local found, list_more, more = {}, listed.value.list_more, nil
		--: is(found, List(files.File)); is(more, Optional(Function({ results.Told(results.Part(files.File)) }, { Running })))
		if list_more then
			local own = list_more
			more = function(more_told) return M.filter(own, wanted, more_told) end
		end
		look_at(steps, listed.value.items, function(file, properties) if property.fits(properties, wanted) then found[#found + 1] = file end end, told, function() told(results.part(found, more, listed.value.losses)) end)
	end))
	return steps.running
end
--: is_function(M.filter, { Function({ results.Told(results.Part(files.File)) }, { Running }), property.Wanted, results.Told(results.Part(files.File)) }, { Running })

function M.list_names(list, told)
	--: is(list, Function({ results.Told(results.Part(files.File)) }, { Running }))
	--: is(told, results.Told(List(String)))
	local steps, names, seen = results.steps(), {}, {}
	--: is(names, List(String)); is(seen, Set(String))
	steps.now(results.list_all(list, function(listed)
		--: is(listed, results.Result(List(files.File)))
		if listed.is ~= "done" then return told(listed) end
		look_at(steps, listed.value, function(_, properties)
			for _, one in ipairs(properties) do
				if not seen[one.name] then names[#names + 1], seen[one.name] = one.name, true end
			end
		end, told, function()
			table.sort(names)
			told(results.done(names))
		end)
	end))
	return steps.running
end
--: is_function(M.list_names, { Function({ results.Told(results.Part(files.File)) }, { Running }), results.Told(List(String)) }, { Running })

return M
