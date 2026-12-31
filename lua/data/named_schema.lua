-- named_schema(spoken, doc) -> the beginning of a data file, for data.schemas' find, and the schema that a "$schema" in its first entries names, or nil. spoken: the data.language that read doc.
local language = require("data.language")

-- So many bytes, and so many entries.
local BEGINS, FIRST = 4096, 100

return function(spoken, doc)
	--: is(spoken, language.Language); is(doc, language.Doc)
	local named, whole = nil, doc.get_container_content(language.WHOLE, "") --: is(named, Optional(String))
	local top = whole.entry(1)
	local inside = top and top.node_type == "record" and doc.get_container_content(top.value_from, top.key) or whole
	for i = 1, math.min(FIRST, inside.count) do
		local one = inside.entry(i)
		if one and one.name == "$schema" and one.node_type == "text" then named = spoken.typed_of(doc, one) end
	end
	return doc.get_text_range(0, math.min(BEGINS, doc.content.byte_count)), named
end
