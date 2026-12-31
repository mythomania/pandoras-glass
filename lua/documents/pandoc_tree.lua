-- The tree that pandoc reads documents into (pandoc-types 1.23, as JSON), and Blocks.
--
--   pandoc_tree.read(text) -> { blocks, title, author_names }, or nil and why
--   pandoc_tree.DEEPEST: for json.read
--   pandoc_tree.pictures(value) -> the pictures in that JSON, as they are in it: changing them changes it
--   pandoc_tree.write(blocks, title, lose) -> the JSON. lose(what, why, content): something for which there is no place in it, as in a Loss of results
local dates = require("documents.timestamps")
local documents = require("documents.document")
local json = require("web.json")
local nesting = require("documents.nested_markup")
local schema = require("net.schema")

local M = {}

--: local Block = documents.DocumentBlock
--: local TextBlock = documents.TextBlock
--: local Mark = documents.InlineMark
--: local Json = json.Json
--: Read = { blocks = List(Block), title = Optional(String), author_names = List(String) }
--: Lose = Function({ String, String, Optional(String) }, {})
--: Text = { text = String, marks = List(Mark) }

-- Deeper than what strangers may send, since every table and list is several levels.
M.DEEPEST = 400
local LOOKS = { Emph = "emphasized", Strong = "strong", Strikeout = "struck", Underline = "underlined", Superscript = "raised", Subscript = "lowered" }
--: is(LOOKS, Map(String, documents.InlineStyle))
local TAGS = { emphasized = "Emph", strong = "Strong", struck = "Strikeout", underlined = "Underline", raised = "Superscript", lowered = "Subscript" }
--: is(TAGS, Map(documents.InlineStyle, String))
local CHECKED, UNCHECKED = "\226\152\146", "\226\152\144"

local fields, items_of, text_of, number_of = schema.fields, schema.items, schema.text, schema.number
local function items(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	return items_of(value) or {}
end

-- What a node is, and what is in it.
local function node_of(value)
	--: is(value, Optional(Json))
	--: returns(String, Optional(Json))
	local own = fields(value)
	return own and text_of(own.t) or "", own and own.c
end

--: Attributes = { id = String, classes = List(String), values = Map(String, String) }
local function attributes_of(value)
	--: is(value, Optional(Json))
	--: returns(Attributes)
	local own, classes, values = items(value), {}, {}
	--: is(classes, List(String)); is(values, Map(String, String))
	for _, one in ipairs(items(own[2])) do classes[#classes + 1] = text_of(one) end
	for _, one in ipairs(items(own[3])) do
		local pair = items(one)
		values[text_of(pair[1]) or ""] = text_of(pair[2])
	end
	return { id = text_of(own[1]) or "", classes = classes, values = values }
end

local blocks_of = nil
--: is(blocks_of, Optional(Function({ List(Json) }, { List(Block) })))

local function text_in(list)
	--: is(list, List(Json))
	--: returns(Text)
	local out, marks, length = {}, {}, 0
	--: is(out, List(String)); is(marks, List(Mark))
	local comments = {}
	--: is(comments, Map(String, documents.CommentMark))
	local function say(text)
		--: is(text, String)
		--: returns()
		out[#out + 1] = text
		length = length + #text
	end
	local add = nil
	--: is(add, Optional(Function({ List(Json) }, {})))
	local function one_inline(value)
		--: is(value, Json)
		--: returns()
		local kind, inside = node_of(value)
		local own, from_byte = items(inside), length
		local function go(list_)
			--: is(list_, List(Json))
			--: returns()
			if add then add(list_) end
		end
		local look = LOOKS[kind]
		if look then
			go(own)
			marks[#marks + 1] = { discriminator = "style", start_byte = from_byte, end_byte = length, text_style = look }
		elseif kind == "Str" then say(text_of(inside) or "")
		elseif kind == "Space" or kind == "SoftBreak" then say(" ")
		elseif kind == "LineBreak" then say("\n")
		elseif kind == "SmallCaps" then go(own)
		elseif kind == "Quoted" then
			local is_single = node_of(own[1]) == "SingleQuote"
			say(is_single and "\226\128\152" or "\226\128\156")
			go(items(own[2]))
			say(is_single and "\226\128\153" or "\226\128\157")
		elseif kind == "Code" then
			say(text_of(own[2]) or "")
			marks[#marks + 1] = { discriminator = "code", start_byte = from_byte, end_byte = length }
		elseif kind == "Math" then
			say(text_of(own[2]) or "")
			marks[#marks + 1] = { discriminator = "formula", start_byte = from_byte, end_byte = length, notation = "TeX", source = text_of(own[2]) or "", is_display = node_of(own[1]) == "DisplayMath" }
		elseif kind == "RawInline" then marks[#marks + 1] = { discriminator = "unknown", start_byte = from_byte, end_byte = from_byte, description = (text_of(own[1]) or "") .. ": " .. (text_of(own[2]) or "") }
		elseif kind == "Link" or kind == "Image" then
			go(items(own[2]))
			local target = items(own[3])
			local address, title = text_of(target[1]) or "", text_of(target[2]) or ""
			if kind == "Link" then marks[#marks + 1] = { discriminator = "link", start_byte = from_byte, end_byte = length, destination = address, title = title ~= "" and title or nil }
			else
				local values = attributes_of(own[1]).values
				marks[#marks + 1] = { discriminator = "image", start_byte = from_byte, end_byte = length, destination = address, title = title ~= "" and title or nil, html_width = values.width, html_height = values.height }
			end
		elseif kind == "Note" then
			local inner = blocks_of and blocks_of(own) or {}
			marks[#marks + 1] = { discriminator = "footnote", start_byte = from_byte, end_byte = from_byte, blocks = inner }
		elseif kind == "Cite" then
			go(items(own[2]))
			local cited = {}
			--: is(cited, List(documents.CitedSource))
			for _, one in ipairs(items(own[1])) do
				local its = fields(one)
				if its then cited[#cited + 1] = { key = text_of(its.citationId) or "", prefix = text_in(items(its.citationPrefix)).text, suffix = text_in(items(its.citationSuffix)).text:match("^,?%s*(.-)%s*$") or "" } end
			end
			marks[#marks + 1] = { discriminator = "citation", start_byte = from_byte, end_byte = length, cited_sources = cited }
		elseif kind == "Span" then
			local about = attributes_of(own[1])
			local class, id = about.classes[1] or "", about.values.id or ""
			local by, at_unix_seconds = about.values.author, dates.read(about.values.date or "")
			if class == "comment-start" then comments[id] = { discriminator = "comment", start_byte = length, end_byte = length, author_name = by, text = text_in(items(own[2])).text }
			elseif class == "comment-end" then
				local comment = comments[id]
				if comment then
					comment.end_byte = length
					marks[#marks + 1] = comment
				end
			else
				go(items(own[2]))
				if class == "insertion" then marks[#marks + 1] = { discriminator = "insertion", start_byte = from_byte, end_byte = length, author_name = by, suggested_at_unix_seconds = at_unix_seconds }
				elseif class == "deletion" then marks[#marks + 1] = { discriminator = "deletion", start_byte = from_byte, end_byte = length, author_name = by, suggested_at_unix_seconds = at_unix_seconds }
				elseif class == "mark" then marks[#marks + 1] = { discriminator = "style", start_byte = from_byte, end_byte = length, text_style = "highlighted" } end
			end
		end
	end
	add = function(values) for _, value in ipairs(values) do one_inline(value) end end
	add(list)
	return { text = table.concat(out), marks = marks }
end

local function rows_of(list, is_heading, heading_columns, out)
	--: is(list, List(Json)); is(is_heading, Boolean); is(heading_columns, Number); is(out, List(List(documents.DocumentTableCell)))
	--: returns()
	for _, row in ipairs(list) do
		local cells = {}
		--: is(cells, List(documents.DocumentTableCell))
		for i, one in ipairs(items(items(row)[2])) do
			local cell = items(one)
			cells[i] = { blocks = blocks_of and blocks_of(items(cell[5])) or {}, is_header = is_heading or i <= heading_columns, row_span = number_of(cell[3]) or 1, column_span = number_of(cell[4]) or 1 }
		end
		out[#out + 1] = cells
	end
end

local function one_block(value, out)
	--: is(value, Json); is(out, List(Block))
	--: returns()
	local kind, inside = node_of(value)
	local own = items(inside)
	local function inner(list)
		--: is(list, List(Json))
		--: returns(List(Block))
		return blocks_of and blocks_of(list) or {}
	end
	local function group(what, blocks)
		--: is(what, String); is(blocks, List(Block))
		--: returns()
		if #blocks > 0 then out[#out + 1] = { discriminator = "group", group_role = what, blocks = blocks } end
	end
	if kind == "Para" or kind == "Plain" then
		local text = text_in(own)
		out[#out + 1] = { discriminator = "paragraph", text = text.text, marks = text.marks }
	elseif kind == "LineBlock" then
		local all = {}
		--: is(all, List(Json))
		for i, line in ipairs(own) do
			if i > 1 then all[#all + 1] = { discriminator = "object", fields = { t = "LineBreak" } } end
			for _, one in ipairs(items(line)) do all[#all + 1] = one end
		end
		local text = text_in(all)
		out[#out + 1] = { discriminator = "paragraph", text = text.text, marks = text.marks }
	elseif kind == "Header" then
		local text, id = text_in(items(own[3])), attributes_of(own[2]).id
		out[#out + 1] = { discriminator = "heading", text = text.text, marks = text.marks, level = number_of(own[1]) or 1, name = id ~= "" and id or nil }
	elseif kind == "CodeBlock" then out[#out + 1] = { discriminator = "code", text = text_of(own[2]) or "", marks = {}, language = attributes_of(own[1]).classes[1] }
	elseif kind == "RawBlock" then out[#out + 1] = { discriminator = "unknown", description = (text_of(own[1]) or "") .. ": " .. (text_of(own[2]) or "") }
	elseif kind == "BlockQuote" then out[#out + 1] = { discriminator = "quote", blocks = inner(own) }
	elseif kind == "BulletList" or kind == "OrderedList" then
		local list = {}
		--: is(list, List(documents.ListItem))
		for i, one in ipairs(kind == "BulletList" and own or items(own[2])) do
			local blocks, is_checked = inner(items(one)), nil
			--: is(is_checked, Optional(Boolean))
			local first = blocks[1]
			local text = first and documents.text_block_from_block(first)
			local box = text and text.text:sub(1, 4)
			if text and (box == CHECKED .. " " or box == UNCHECKED .. " ") then
				is_checked = box == CHECKED .. " "
				text.text = text.text:sub(5)
				for _, mark in ipairs(text.marks) do mark.start_byte, mark.end_byte = math.max(0, mark.start_byte - 4), math.max(0, mark.end_byte - 4) end
			end
			list[i] = { blocks = blocks, is_checked = is_checked }
		end
		out[#out + 1] = { discriminator = "list", items = list, is_ordered = kind == "OrderedList", first_item_number = kind == "OrderedList" and number_of(items(own[1])[1]) or 1 }
	elseif kind == "DefinitionList" then
		local blocks = {}
		--: is(blocks, List(Block))
		for _, one in ipairs(own) do
			local pair = items(one)
			local term = text_in(items(pair[1]))
			blocks[#blocks + 1] = { discriminator = "group", group_role = "term", blocks = { { discriminator = "paragraph", text = term.text, marks = term.marks } } }
			for _, definition in ipairs(items(pair[2])) do blocks[#blocks + 1] = { discriminator = "group", group_role = "definition", blocks = inner(items(definition)) } end
		end
		group("definitions", blocks)
	elseif kind == "HorizontalRule" then out[#out + 1] = { discriminator = "thematic break" }
	elseif kind == "Table" then
		local rows = {}
		--: is(rows, List(List(documents.DocumentTableCell)))
		rows_of(items(items(own[4])[2]), true, 0, rows)
		for _, one in ipairs(items(own[5])) do
			local body = items(one)
			rows_of(items(body[3]), true, 0, rows)
			rows_of(items(body[4]), false, number_of(body[2]) or 0, rows)
		end
		rows_of(items(items(own[6])[2]), false, 0, rows)
		out[#out + 1] = { discriminator = "table", rows = rows }
		group("caption", inner(items(items(own[2])[2])))
	elseif kind == "Figure" then
		local blocks = inner(items(own[3]))
		local caption = inner(items(items(own[2])[2]))
		-- The same text is often there twice, as what is said instead of the picture, too.
		if #caption > 0 and documents.plain_text_from_blocks(caption) ~= documents.plain_text_from_blocks(blocks) then blocks[#blocks + 1] = { discriminator = "group", group_role = "caption", blocks = caption } end
		group("figure", blocks)
	elseif kind == "Div" then group(attributes_of(own[1]).classes[1] or "part", inner(items(own[2])))
	elseif kind ~= "Null" then out[#out + 1] = { discriminator = "unknown", description = kind } end
end
blocks_of = function(list)
	--: is(list, List(Json))
	--: returns(List(Block))
	local out = {}
	--: is(out, List(Block))
	for _, one in ipairs(list) do one_block(one, out) end
	return out
end

-- The text of a value of the metadata, however it's said.
local function said_in(value)
	--: is(value, Optional(Json))
	--: returns(String)
	local kind, inside = node_of(value)
	if kind == "MetaInlines" then return text_in(items(inside)).text
	elseif kind == "MetaString" then return text_of(inside) or ""
	elseif kind == "MetaBlocks" then return documents.plain_text_from_blocks(blocks_of and blocks_of(items(inside)) or {}) else return "" end
end

function M.read(text)
	--: is(text, String)
	--: returns(Optional(Read), Optional(String))
	local value, why = json.parse(text, M.DEEPEST)
	local top = fields(value)
	if not top or not top.blocks then return nil, why or "this isn't what pandoc writes" end
	local meta, names = fields(top.meta), {}
	--: is(names, List(String))
	local author = meta and meta.author
	local kind, inside = node_of(author)
	for _, one in ipairs(kind == "MetaList" and items(inside) or { author }) do
		local name = said_in(one)
		if name ~= "" then names[#names + 1] = name end
	end
	local title = said_in(meta and meta.title)
	return { blocks = blocks_of and blocks_of(items(top.blocks)) or {}, title = title ~= "" and title or nil, author_names = names }, nil
end

-- All pictures in a tree: their fields, whose address is the first item of the third.
function M.pictures(value)
	--: is(value, Json)
	--: returns(List(schema.Fields))
	local found = {}
	--: is(found, List(schema.Fields))
	local function look(one)
		--: is(one, Json)
		--: returns()
		local list, own = items_of(one), fields(one)
		if list then for _, inner in ipairs(list) do look(inner) end
		elseif own then
			if own.t == "Image" then found[#found + 1] = own end
			for _, inner in pairs(own) do look(inner) end
		end
	end
	look(value)
	return found
end

-- Each node ends with a sign that JSON never has in it as such, which becomes the comma between two of them.
local NEXT = "\1"
local function joined(text)
	--: is(text, String)
	--: returns(String)
	return "[" .. (text:gsub("\1$", ""):gsub("\1%]", "]"):gsub("\1", ",")) .. "]"
end
local function node(kind, inside)
	--: is(kind, String); is(inside, Optional(String))
	--: returns(String)
	return '{"t":"' .. kind .. '"' .. (inside and ',"c":' .. inside or "") .. "}" .. NEXT
end
local function attributes(id, class, values)
	--: is(id, String); is(class, Optional(String)); is(values, Optional(List(List(String))))
	--: returns(String)
	local pairs_ = {}
	--: is(pairs_, List(String))
	for i, one in ipairs(values or {}) do pairs_[i] = "[" .. json.serialize_text(one[1] or "") .. "," .. json.serialize_text(one[2] or "") .. "]" end
	return "[" .. json.serialize_text(id) .. ",[" .. (class and json.serialize_text(class) or "") .. "],[" .. table.concat(pairs_, ",") .. "]]"
end

local function inlines(text)
	--: is(text, String)
	--: returns(String)
	local out, at = {}, 1
	--: is(out, List(String))
	while at <= #text do
		local piece = text:match("^[^ \n\t]+", at) or text:match("^[ \t]+", at) or text:sub(at, at)
		if piece == "\n" then out[#out + 1] = node("LineBreak")
		elseif piece == " " then out[#out + 1] = node("Space")
		else out[#out + 1] = node("Str", json.serialize_text(piece)) end
		at = at + #piece
	end
	return table.concat(out)
end

function M.write(blocks, title, lose)
	--: is(blocks, List(Block)); is(title, Optional(String)); is(lose, Lose)
	--: returns(String)
	local comments, written = 0, nil
	--: is(written, Optional(Function({ List(Block) }, { String })))
	local function inner(list)
		--: is(list, List(Block))
		--: returns(String)
		return written and written(list) or ""
	end
	local function around(kind, before)
		--: is(kind, String); is(before, Optional(String))
		--: returns(nesting.Written)
		return { opening = '{"t":"' .. kind .. '","c":' .. (before and "[" .. before .. "," or "") .. "[", closing = "]" .. (before and "]" or "") .. "}" .. NEXT, instead = nil }
	end
	local function who(by, at_unix_seconds, id)
		--: is(by, Optional(String)); is(at_unix_seconds, Optional(Number)); is(id, Optional(String))
		--: returns(List(List(String)))
		local values = {}
		--: is(values, List(List(String)))
		if id then values[1] = { "id", id } end
		if by then values[#values + 1] = { "author", by } end
		if at_unix_seconds then values[#values + 1] = { "date", dates.write(at_unix_seconds) } end
		return values
	end
	local function text_of_block(block)
		--: is(block, TextBlock)
		--: returns(String)
		local text = nesting.nested(block.text, block.marks, inlines, function(mark, under)
			if mark.discriminator == "style" and mark.text_style == "highlighted" then return around("Span", attributes("", "mark"))
			elseif mark.discriminator == "style" then return around(TAGS[mark.text_style] or "Emph")
			elseif mark.discriminator == "code" then return { opening = "", closing = "", instead = node("Code", "[" .. attributes("") .. "," .. json.serialize_text(under) .. "]") }
			elseif mark.discriminator == "link" or mark.discriminator == "image" then
				local size = {}
				--: is(size, List(List(String)))
				if mark.discriminator == "image" then
					local width, height = mark.html_width, mark.html_height
					if width then size[1] = { "width", width } end
					if height then size[#size + 1] = { "height", height } end
				else end
				local own = around(mark.discriminator == "link" and "Link" or "Image", attributes("", nil, size))
				return { opening = own.opening, closing = "],[" .. json.serialize_text(mark.destination) .. "," .. json.serialize_text(mark.title or "") .. "]]}" .. NEXT, instead = nil }
			elseif mark.discriminator == "formula" then
				if mark.notation ~= "TeX" then
					lose("a formula", "it isn't in TeX", under)
					return nil
				end
				return { opening = "", closing = "", instead = node("Math", '[{"t":"' .. (mark.is_display and "DisplayMath" or "InlineMath") .. '"},' .. json.serialize_text(mark.source) .. "]") }
			elseif mark.discriminator == "footnote" then return { opening = node("Note", joined(inner(mark.blocks))), closing = "", instead = nil }
			elseif mark.discriminator == "citation" then
				local cited = {}
				--: is(cited, List(String))
				for i, one in ipairs(mark.cited_sources) do
					cited[i] = '{"citationId":' .. json.serialize_text(one.key) .. ',"citationPrefix":' .. joined(inlines(one.prefix)) .. ',"citationSuffix":' .. joined(inlines(one.suffix ~= "" and ", " .. one.suffix or "")) ..
						',"citationMode":{"t":"NormalCitation"},"citationNoteNum":1,"citationHash":0}'
				end
				return around("Cite", "[" .. table.concat(cited, ",") .. "]")
			elseif mark.discriminator == "insertion" then return around("Span", attributes("", "insertion", who(mark.author_name, mark.suggested_at_unix_seconds, nil)))
			elseif mark.discriminator == "deletion" then return around("Span", attributes("", "deletion", who(mark.author_name, mark.suggested_at_unix_seconds, nil)))
			elseif mark.discriminator == "comment" then
				comments = comments + 1
				local id = tostring(comments)
				return { opening = node("Span", "[" .. attributes("", "comment-start", who(mark.author_name or "", nil, id)) .. "," .. joined(inlines(mark.text)) .. "]"), closing = node("Span", "[" .. attributes("", "comment-end", who(nil, nil, id)) .. ",[]]"), instead = nil }
			elseif mark.discriminator == "tag" then
				lose("that " .. mark.name .. " is a tag", "pandoc has none")
				return nil
			elseif mark.discriminator == "embed" then
				lose("the embedded content of " .. mark.destination, "it can't be found without the original location")
				return nil
			elseif mark.discriminator == "placeholder" then
				lose("that a placeholder was written", "pandoc has nothing for that", mark.placeholder)
				return nil
			else
				lose("something", "it wasn't understood when it was read", mark.description)
				return nil
			end
		end)
		return text
	end
	-- A single paragraph in a cell or an item is written without space around it.
	local function tight(list)
		--: is(list, List(Block))
		--: returns(String)
		local first = list[1]
		if first and first.discriminator == "paragraph" then
			local rest = {}
			--: is(rest, List(Block))
			for i = 2, #list do rest[#rest + 1] = list[i] end
			return joined(node("Plain", joined(text_of_block(first))) .. inner(rest))
		end
		return joined(inner(list))
	end
	written = function(list)
		--: is(list, List(Block))
		--: returns(String)
		local out = {}
		--: is(out, List(String))
		for _, block in ipairs(list) do
			if block.discriminator == "paragraph" then out[#out + 1] = node("Para", joined(text_of_block(block)))
			elseif block.discriminator == "heading" then out[#out + 1] = node("Header", "[" .. block.level .. "," .. attributes(block.name or "") .. "," .. joined(text_of_block(block)) .. "]")
			elseif block.discriminator == "code" then
				for _, mark in ipairs(block.marks) do lose(documents.get_type_label(mark.discriminator) .. " in code", "pandoc has nothing for this") end
				out[#out + 1] = node("CodeBlock", "[" .. attributes("", block.language) .. "," .. json.serialize_text(block.text:gsub("\n$", "")) .. "]")
			elseif block.discriminator == "quote" then out[#out + 1] = node("BlockQuote", joined(inner(block.blocks)))
			elseif block.discriminator == "thematic break" then out[#out + 1] = node("HorizontalRule")
			elseif block.discriminator == "unknown" then lose("something", "it wasn't understood when it was read", block.description)
			elseif block.discriminator == "list" then
				local all = {}
				--: is(all, List(String))
				for i, item in ipairs(block.items) do
					local own = item.blocks
					if item.is_checked ~= nil then
						local first, box = own[1], (item.is_checked and CHECKED or UNCHECKED) .. " "
						local text = first and documents.text_block_from_block(first)
						local copy = { { discriminator = "paragraph", text = box .. (text and text.text or ""), marks = {} } }
						--: is(copy, List(Block))
						for k = text and 2 or 1, #own do copy[#copy + 1] = own[k] end
						if text and #text.marks > 0 then
							-- Before the text with its marks, as those count from its beginning.
							all[i] = joined(node("Plain", joined(inlines(box) .. text_of_block(text))) .. inner({ unpack(own, 2) }))
						else all[i] = tight(copy) end
					else all[i] = tight(own) end
				end
				if block.is_ordered then out[#out + 1] = node("OrderedList", "[[" .. block.first_item_number .. ',{"t":"Decimal"},{"t":"Period"}],[' .. table.concat(all, ",") .. "]]")
				else out[#out + 1] = node("BulletList", "[" .. table.concat(all, ",") .. "]") end
			elseif block.discriminator == "table" then
				local columns, headings, bodies = 0, {}, {}
				--: is(headings, List(String)); is(bodies, List(String))
				for _, row in ipairs(block.rows) do
					local cells, width, is_heading = {}, 0, #row > 0 and #bodies == 0
					--: is(cells, List(String))
					for i, cell in ipairs(row) do
						is_heading, width = is_heading and cell.is_header, width + cell.column_span
						cells[i] = "[" .. attributes("") .. ',{"t":"AlignDefault"},' .. cell.row_span .. "," .. cell.column_span .. "," .. tight(cell.blocks) .. "]"
					end
					columns = math.max(columns, width)
					local text = "[" .. attributes("") .. ",[" .. table.concat(cells, ",") .. "]]"
					if is_heading then headings[#headings + 1] = text else bodies[#bodies + 1] = text end
				end
				local widths = {}
				--: is(widths, List(String))
				for i = 1, columns do widths[i] = '[{"t":"AlignDefault"},{"t":"ColWidthDefault"}]' end
				out[#out + 1] = node("Table", "[" .. attributes("") .. ",[null,[]],[" .. table.concat(widths, ",") .. "],[" .. attributes("") .. ",[" .. table.concat(headings, ",") .. "]],[[" .. attributes("") .. ",0,[],[" .. table.concat(bodies, ",") .. "]]],[" .. attributes("") .. ",[]]]")
			elseif block.discriminator == "group" then out[#out + 1] = node("Div", "[" .. attributes("", block.group_role) .. "," .. joined(inner(block.blocks)) .. "]")
			else continue end
		end
		return table.concat(out)
	end
	local meta = title and '{"title":{"t":"MetaString","c":' .. json.serialize_text(title) .. "}}" or "{}"
	local text = joined(inner(blocks))
	return '{"pandoc-api-version":[1,23,1],"meta":' .. meta .. ',"blocks":' .. text .. "}"
end

return M
