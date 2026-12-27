-- Extended attributes of a file as named texts (files.named_texts), and back. An attribute is a named text as it is, but for the two that other programs agree on
-- (the freedesktop.org "Common Extended Attributes"), which are read and written in their form, so that what is set here is seen by the file managers that use them, and
-- the other way round:
--   user.xdg.tags: names with commas between them. Each is a name without a text here, which is what a named text calls a tag
--   user.xdg.comment: the text called "comment" here
-- Names are without the "user." that all of them have.
--
--   attribute_names.read(attributes) -> the named texts that they are
--   attribute_names.write(attributes, change) -> { set, remove }: the attributes to write and the names of those to remove, for a named_texts.Change of what `read` gave; or nil and
--     why it can't be written
local named_texts = require("files.named_texts")

local M = {}

M.TAGS, M.COMMENT = "xdg.tags", "xdg.comment"
local COMMENT_NAME = "comment"

--: local NamedText = named_texts.NamedText
--: Written = { set = List(NamedText), remove = List(String) }

-- The names in a list with commas, without the blanks around them, each once.
local function tags_of(text)
	--: is(text, String)
	local out, has = {}, {} --: is(out, List(String)); is(has, Set(String))
	for one in text:gmatch("[^,]+") do
		local name = one:match("^%s*(.-)%s*$") or ""
		if name ~= "" and not has[name] then out[#out + 1], has[name] = name, true end
	end
	return out, has
end
--: is_function(tags_of, { String }, { List(String), Set(String) })

function M.read(attributes)
	--: is(attributes, List(NamedText))
	local out = {} --: is(out, List(NamedText))
	for _, one in ipairs(attributes) do
		if one.name == M.TAGS then
			for _, name in ipairs((tags_of(one.text))) do out[#out + 1] = { name = name, text = "" } end
		elseif one.name == M.COMMENT then
			if one.text ~= "" then out[#out + 1] = { name = COMMENT_NAME, text = one.text } end
		else out[#out + 1] = { name = one.name, text = one.text } end
	end
	return out
end
--: is_function(M.read, { List(NamedText) }, { List(NamedText) })

function M.write(attributes, change)
	--: is(attributes, List(NamedText)); is(change, named_texts.Change)
	local tags, has_tag, is_there, tags_text = {}, {}, {}, nil
	--: is(tags, List(String)); is(has_tag, Set(String)); is(is_there, Set(String)); is(tags_text, Optional(String))
	for _, one in ipairs(attributes) do
		is_there[one.name] = true
		if one.name == M.TAGS then
			tags, has_tag = tags_of(one.text)
			tags_text = one.text
		end
	end
	local set, remove, before = {}, {}, table.concat(tags, ",")
	--: is(set, List(NamedText)); is(remove, List(String))
	for _, one in ipairs(change.put) do
		if one.name == M.TAGS or one.name == M.COMMENT then return nil, "“" .. one.name .. "” is where tags and the comment are kept: set a tag or “comment” instead" end
		if one.text == "" then
			if one.name:find(",", 1, true) then return nil, "a tag can't contain a comma there" end
			-- One that is an attribute without a text already stays that.
			if not has_tag[one.name] and not is_there[one.name] then tags[#tags + 1], has_tag[one.name] = one.name, true end
		elseif one.name == COMMENT_NAME then set[#set + 1] = { name = M.COMMENT, text = one.text }
		else set[#set + 1] = { name = one.name, text = one.text } end
	end
	for _, name in ipairs(change.take) do
		if has_tag[name] then
			has_tag[name] = nil
			for i, one in ipairs(tags) do
				if one == name then
					table.remove(tags, i)
					break
				end
			end
		end
		if name == COMMENT_NAME and is_there[M.COMMENT] then remove[#remove + 1] = M.COMMENT end
		if is_there[name] and name ~= M.TAGS and name ~= M.COMMENT then remove[#remove + 1] = name end
	end
	local after = table.concat(tags, ",")
	if after == "" then
		if tags_text then remove[#remove + 1] = M.TAGS end
	elseif after ~= before then set[#set + 1] = { name = M.TAGS, text = after } end
	return { set = set, remove = remove }, nil
end
--: is_function(M.write, { List(NamedText), named_texts.Change }, { Optional(Written), Optional(String) })

return M
