-- Finding files by their properties and their text.
--
--   ReadText: read(file, name, told): the text of the file, or nil if it can't be read as text. name: nil if it has none here. documents.searching makes one
--   finding.with_texts(findable, read_text) -> the same Files, also found by the property "text". Other conditions are applied first, so that only the remaining files are read
--
-- For implementations:
--   finding.by_properties(list, read_text) -> a finding.Findable of Files that checks each file. read_text: nil: no search in texts
--   finding.ask_for(steps, file, name, read_text, fail, next_): as finding.by_asking takes it
local files = require("files.file")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: ReadText = Function({ files.File, Optional(String), results.Told(Optional(results.Content(String))) }, { Running })

function M.ask_for(steps, file, name, read_text, fail, next_)
	--: is(steps, results.Steps)
	--: is(file, files.File)
	--: is(name, Optional(String))
	--: is(read_text, Optional(ReadText))
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}))
	local list_properties, unread = file.list_properties, nil
	--: is(unread, Optional(List(property.UnreadText)))
	if read_text then unread = { { name = property.names.text, read = function(told) return read_text(file, name, told) end } } end
	if not list_properties then return next_({}, unread) end
	steps.now(list_properties(function(known) if known.is == "done" then return next_(known.value, unread) else return fail(known) end end))
end
--: is_function(M.ask_for, { results.Steps, files.File, Optional(String), Optional(ReadText), Function({ results.Trouble }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {})

function M.by_properties(list, read_text)
	--: is(list, Function({ results.Told(results.Part(files.File)) }, { Running })); is(read_text, Optional(ReadText))
	return finding.by_asking(list, function(steps, file, fail, next_)
		--: is(file, files.File)
		return M.ask_for(steps, file, nil, read_text, fail, next_)
	end)
end
--: is_function(M.by_properties, { Function({ results.Told(results.Part(files.File)) }, { Running }), Optional(ReadText) }, { finding.Findable(files.File) })

function M.with_texts(findable, read_text)
	--: is(findable, finding.Findable(files.File)); is(read_text, ReadText)
	return { find = function(conditions, told)
		--: is(conditions, List(property.Condition)); is(told, results.Told(results.Part(files.File)))
		local known, rest = {}, {}
		--: is(known, List(property.Condition)); is(rest, List(property.Condition))
		for _, one in ipairs(conditions) do if property.depends_on(one, property.names.text) then rest[#rest + 1] = one else known[#known + 1] = one end end
		if #rest == 0 then return findable.find(known, told) end
		return M.by_properties(function(hear) return findable.find(known, hear) end, read_text).find(rest, told)
	end }
end
--: is_function(M.with_texts, { finding.Findable(files.File), ReadText }, { finding.Findable(files.File) })

return M
