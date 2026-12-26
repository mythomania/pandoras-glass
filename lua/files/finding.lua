-- Finding files by what is known about them, and by what is written in them.
--
--   ReadText: read(file, name, told): all that is written in it, or nil if it's nothing that can be read as a text. name: nil if it has none here. documents.searching makes one
--   finding.with_texts(findable, read_text) -> the same Files, also found by their property "text". Whatever doesn't depend on that is still looked up as before, and only what is left is read
--
-- For impls:
--   finding.by_properties(list, read_text) -> a finding.Findable of Files: looks at each. read_text: nil: their texts can't be known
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

local function depends_on_text(condition)
	--: is(condition, property.Condition)
	if condition.is == "not" then return depends_on_text(condition.condition) end
	if condition.is == "any of" then
		for _, one in ipairs(condition.conditions) do if depends_on_text(one) then return true end end
		return false
	end
	if condition.is == "text has" then return condition.name == nil or condition.name == property.names.text end
	if condition.is == "text is" then return condition.name == nil or condition.name == property.names.text end
	return condition.name == property.names.text
end
--: is_function(depends_on_text, { property.Condition }, { Boolean })

function M.with_texts(findable, read_text)
	--: is(findable, finding.Findable(files.File)); is(read_text, ReadText)
	return { find = function(conditions, told)
		--: is(conditions, List(property.Condition)); is(told, results.Told(results.Part(files.File)))
		local known, rest = {}, {}
		--: is(known, List(property.Condition)); is(rest, List(property.Condition))
		for _, one in ipairs(conditions) do if depends_on_text(one) then rest[#rest + 1] = one else known[#known + 1] = one end end
		if #rest == 0 then return findable.find(known, told) end
		return M.by_properties(function(hear) return findable.find(known, hear) end, read_text).find(rest, told)
	end }
end
--: is_function(M.with_texts, { finding.Findable(files.File), ReadText }, { finding.Findable(files.File) })

return M
