-- The documents of Word (docx; ECMA-376, part 1), which are changed in place: only what is around the change in its XML is written anew.
--
--   docx.reader(tools) -> a Reader. tools: those of files.formats.zip. docx.FORMAT
--
-- What a program calculates, such as a table of contents or a page number, is in the text, and can't be changed. Suggestions are Word's tracked changes. Those about the look of something, or about whole
-- paragraphs and rows, aren't told.
-- What can't be added here: pictures, citations, formulas in TeX, and lists, if the document has no numbering for them. New documents: another Writer, such as documents.pandoc.
local archives = require("documents.archive")
local dates = require("documents.dates")
local documents = require("documents.document")
local json = require("web.json")
local results = require("results")
local source = require("documents.source")
local tags = require("documents.tags")
local schema = require("net.schema")
local zips = require("files.formats.zip")

local M = {}

--: local Block = documents.Block
--: local TextBlock = documents.TextBlock
--: local Mark = documents.Mark
--: local Element = tags.Element
--: local Reading = source.Reading
--: local Edit = source.Edit

M.FORMAT = { name = "Word (docx)", file_extension = "docx" } --: is(M.FORMAT, documents.Format)

-- The texts that a document consists of here, in this order.
local BODY, NOTES, ENDNOTES, COMMENTS, LINKS, STYLES, NUMBERING, ABOUT, TYPES = 1, 2, 3, 4, 5, 6, 7, 8, 9
local KINDS = { [NOTES] = "footnotes", [ENDNOTES] = "endnotes", [COMMENTS] = "comments", [STYLES] = "styles", [NUMBERING] = "numbering" }
--: is(KINDS, Map(Number, String))
local W = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
-- What isn't in the file yet, as it is once something is in it.
local EMPTY = { [NOTES] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<w:footnotes xmlns:w="' .. W .. '"></w:footnotes>', [COMMENTS] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<w:comments xmlns:w="' .. W .. '"></w:comments>' }
--: is(EMPTY, Map(Number, String))

-- 17.3.2.28: the order that a program may insist on.
local ORDER = {}
--: is(ORDER, Map(String, Number))
do
	local count = 0
	for name in ("rStyle rFonts b bCs i iCs caps smallCaps strike dstrike outline shadow emboss imprint noProof snapToGrid vanish webHidden color spacing w kern position sz szCs highlight u effect bdr shd fitText vertAlign rtl cs em lang " ..
		"eastAsianLayout specVanish oMath"):gmatch("%S+") do
		count = count + 1
		ORDER[name] = count
	end
end
local FONTS = { ["Courier New"] = true, Consolas = true, Courier = true, ["Liberation Mono"] = true, Menlo = true, ["DejaVu Sans Mono"] = true }
--: is(FONTS, Set(String))
local WRITTEN = { emphasized = "<w:i/>", strong = "<w:b/>", struck = "<w:strike/>", underlined = '<w:u w:val="single"/>', raised = '<w:vertAlign w:val="superscript"/>', lowered = '<w:vertAlign w:val="subscript"/>', highlighted = '<w:highlight w:val="yellow"/>', code = '<w:rFonts w:ascii="Courier New" w:hAnsi="Courier New" w:cs="Courier New"/>' }
--: is(WRITTEN, Map(String, String))
-- The elements that say each look.
local SAYS = { emphasized = "i iCs", strong = "b bCs", struck = "strike dstrike", underlined = "u", raised = "vertAlign", lowered = "vertAlign", highlighted = "highlight", code = "rFonts" }
--: is(SAYS, Map(String, String))

local NONE = {} --: is(NONE, schema.Fields)
local child, children = tags.child, tags.children
local function value_of(element, name)
	--: is(element, Optional(Element)); is(name, String)
	local own = element and child(element, name)
	return own and tags.attribute(own, "val")
end
--: is_function(value_of, { Optional(Element), String }, { Optional(String) })
local function is_on(element, name)
	--: is(element, Optional(Element)); is(name, String)
	local own = element and child(element, name)
	if not own then return false end
	local value = tags.attribute(own, "val")
	return value ~= "0" and value ~= "false" and value ~= "none" and value ~= "off"
end

--: Style = { name = String, based_on = Optional(String), level = Optional(Number), list = Optional(String), list_level = Number, looks = Set(String) }
--: Level = { is_numbered = Boolean, first = Number }
--: Field = { code = String, is_result = Boolean, from_byte = Number, from = Number, inner_from = Number }

local function looks_of(properties, looks)
	--: is(properties, Optional(Element)); is(looks, Set(String))
	for _, one in ipairs({ { "i", "emphasized" }, { "b", "strong" }, { "strike", "struck" }, { "dstrike", "struck" }, { "u", "underlined" }, { "highlight", "highlighted" } }) do
		local name, look = one[1] or "", one[2] or ""
		if properties and child(properties, name) then
			if is_on(properties, name) then looks[look] = true else looks[look] = nil end
		end
	end
	local raised = value_of(properties, "vertAlign")
	if raised == "superscript" then looks.raised = true elseif raised == "subscript" then looks.lowered = true end
	local fonts = properties and child(properties, "rFonts")
	if fonts and FONTS[tags.attribute(fonts, "ascii") or ""] then looks.code = true end
end

local function read(parts)
	--: is(parts, List(String))
	local reading = source.reading()
	local trees = {}
	--: is(trees, List(Element))
	for number, text in ipairs(parts) do
		local tree, why = tags.read(text, false, false)
		if not tree then return nil, why end
		trees[number] = children(tree, nil)[1] or tree
	end
	local function part(number) return trees[number] or error("a part is missing", 0) end
	--: is_function(part, { Number }, { Element })

	local styles, links, bullets = {}, {}, {}
	--: is(styles, Map(String, Style)); is(links, Map(String, String)); is(bullets, Map(String, Map(String, Level)))
	local usual = nil
	--: is(usual, Optional(String))
	for _, one in ipairs(children(part(STYLES), "style")) do
		local id, paragraph = tags.attribute(one, "styleId") or "", child(one, "pPr")
		local numbers = paragraph and child(paragraph, "numPr")
		local looks = {}
		--: is(looks, Set(String))
		looks_of(child(one, "rPr"), looks)
		local name, level = value_of(one, "name") or id, value_of(paragraph, "outlineLvl")
		styles[id] = { name = name, based_on = value_of(one, "basedOn"), level = tonumber(name:lower():match("^heading (%d)$") or "") or level and (tonumber(level) or 9) < 9 and (tonumber(level) or 0) + 1 or nil,
			list = value_of(numbers, "numId"), list_level = tonumber(value_of(numbers, "ilvl") or "") or 0, looks = looks }
		if tags.attribute(one, "default") and tags.attribute(one, "type") == "paragraph" then usual = id end
	end
	-- What a style has by itself or from those that it's based on.
	local function from_styles(id, get)
		--: is(id, Optional(String)); is(get, Function({ Style }, { Optional(T) }))
		local count = 0
		while id and count < 20 do
			local own = styles[id]
			if not own then return nil end
			local found = get(own)
			if found ~= nil then return found end
			id, count = own.based_on, count + 1
		end
		return nil
	end
	--: is_function(from_styles, { Optional(String), Function({ Style }, { Optional(T) }) }, { Optional(T) })
	for _, one in ipairs(children(part(LINKS), nil)) do links[tags.attribute(one, "Id") or ""] = tags.attribute(one, "Target") end
	do
		local abstract = {}
		--: is(abstract, Map(String, Map(String, Level)))
		for _, one in ipairs(children(part(NUMBERING), "abstractNum")) do
			local levels = {}
			--: is(levels, Map(String, Level))
			for _, level in ipairs(children(one, "lvl")) do
				levels[tags.attribute(level, "ilvl") or "0"] = { is_numbered = (value_of(level, "numFmt") or "decimal") ~= "bullet" and value_of(level, "numFmt") ~= "none", first = tonumber(value_of(level, "start") or "") or 1 }
			end
			abstract[tags.attribute(one, "abstractNumId") or ""] = levels
		end
		for _, one in ipairs(children(part(NUMBERING), "num")) do
			local levels = {}
			--: is(levels, Map(String, Level))
			for level, own in pairs(abstract[value_of(one, "abstractNumId") or ""] or {}) do levels[level] = own end
			for _, other in ipairs(children(one, "lvlOverride")) do
				local level = tags.attribute(other, "ilvl") or "0"
				local start, own = tonumber(value_of(other, "startOverride") or ""), levels[level]
				if start then levels[level] = { is_numbered = not own or own.is_numbered, first = start } end
			end
			bullets[tags.attribute(one, "numId") or ""] = levels
		end
	end
	for _, one in ipairs(children(part(ABOUT), nil)) do
		local said = tags.plain(parts[ABOUT] or "", one, false)
		if one.name == "title" and said ~= "" then reading.title = said end
		if one.name == "creator" then for name in said:gmatch("[^;]+") do reading.author_names[#reading.author_names + 1] = name:match("^%s*(.-)%s*$") end end
	end
	local notes, comments = {}, {}
	--: is(notes, Map(String, { part = Number, element = Element })); is(comments, Map(String, Element))
	for number, name in pairs({ [NOTES] = "footnote", [ENDNOTES] = "endnote" }) do
		for _, one in ipairs(children(part(number), name)) do notes[name .. (tags.attribute(one, "id") or "")] = { part = number, element = one } end
	end
	for _, one in ipairs(children(part(COMMENTS), "comment")) do comments[tags.attribute(one, "id") or ""] = one end

	local blocks_in = nil
	--: is(blocks_in, Optional(Function({ Number, Element, List(Block) }, {})))

	--: Open = { list = documents.ListBlock, id = String, level = Number, at = source.BlockPlace }
	-- What a paragraph says. list: in which one it is, and how deep
	--: Paragraph = { block = Block, list = Optional(String), level = Number, is_quote = Boolean }
	local function paragraph(number, element)
		--: is(number, Number); is(element, Element)
		local text, own = parts[number] or "", source.texts(number, reading.marks)
		local properties = child(element, "pPr")
		local style = value_of(properties, "pStyle") or usual
		local active, name, is_line = {}, nil, false
		--: is(active, Map(String, Number)); is(name, Optional(String))
		local fields, comment_from = {}, {}
		--: is(fields, List(Field)); is(comment_from, Map(String, Element)); 
		local begun = {}
		--: is(begun, Map(String, Number))

		local function looks_now(looks)
			--: is(looks, Set(String))
			local names = {}
			--: is(names, List(String))
			for one in pairs(active) do if not looks[one] then names[#names + 1] = one end end
			table.sort(names)
			for _, one in ipairs(names) do
				local from_byte = active[one] or 0
				active[one] = nil
				if own.length() > from_byte then
					if one == "code" then own.marks[#own.marks + 1] = { is = "code", from_byte = from_byte, to_byte = own.length() }
					else
						local look = one == "strong" and "strong" or one == "struck" and "struck" or one == "underlined" and "underlined" or one == "raised" and "raised" or one == "lowered" and "lowered" or one == "highlighted" and "highlighted" or "emphasized"
						--: is(look, documents.LookOf)
						own.marks[#own.marks + 1] = { is = "look", from_byte = from_byte, to_byte = own.length(), look = look }
					end
				end
			end
			for one in pairs(looks) do if not active[one] then active[one] = own.length() end end
		end

		local function end_field(field, from, to)
			--: is(field, Field); is(from, Number); is(to, Number)
			local code = field.code:match("^%s*(.-)%s*$") or ""
			local kind, rest = code:match("^(%S*)%s*(.*)$")
			rest = rest or ""
			local function mark(one) own.mark(one, field.from, field.inner_from, from, to) end
			--: is_function(mark, { Mark }, {})
			local from_byte, to_byte = field.from_byte, own.length()
			if kind == "HYPERLINK" then
				local anchor = rest:match('\\l%s+"([^"]*)"')
				local address = rest:match('^"([^"]*)"') or not anchor and rest:match("^(%S+)") or ""
				return mark({ is = "link", from_byte = from_byte, to_byte = to_byte, address = address .. (anchor and "#" .. anchor or ""), title = rest:match('\\o%s+"([^"]*)"') })
			end
			local cited = {}
			--: is(cited, List(documents.Cited))
			if kind == "CITATION" then
				cited[1] = { key = rest:match("^(%S+)") or "", before = rest:match('\\f%s+"([^"]*)"') or "", after = rest:match('\\s%s+"([^"]*)"') or (rest:match("\\p%s+(%S+)") and "p. " .. (rest:match("\\p%s+(%S+)") or "")) or "" }
				for key in rest:gmatch("\\m%s+(%S+)") do cited[#cited + 1] = { key = key, before = "", after = "" } end
			elseif code:find("CSL_CITATION", 1, true) then
				-- Zotero and Mendeley keep it as JSON.
				local top = schema.fields(json.read(code:match("(%{.*%})") or "", 50)) or NONE
				for _, one in ipairs(schema.items(top.citationItems) or {}) do
					local item = schema.fields(one) or NONE
					local inner = schema.fields(item.itemData) or NONE
					local key, locator = inner["citation-key"] or inner.id or item.id, schema.text(item.locator)
					cited[#cited + 1] = { key = (type(key) == "string" or type(key) == "number") and tostring(key) or "?", before = schema.text(item.prefix) or "", after = (locator and "p. " .. locator or "") .. (schema.text(item.suffix) or "") }
				end
			end
			if #cited > 0 then return mark({ is = "citation", from_byte = from_byte, to_byte = to_byte, cited = cited }) end
			mark({ is = "unknown", from_byte = from_byte, to_byte = to_byte, what = "field " .. (kind or "") })
		end

		-- How the text here has to be written: "" if it can't be, or where the properties of its run are and how it is in it.
		local function run_of(run, how)
			--: is(run, Element); is(how, String)
			for _, field in ipairs(fields) do
				if field.is_result and not field.code:find("^%s*HYPERLINK") then return "field" end
			end
			local its = child(run, "rPr")
			return ("%s:%d:%d"):format(how, its and its.from or run.inner_from, its and its.to or run.inner_from)
		end

		local content = nil
		--: is(content, Optional(Function({ Element, Set(String) }, {})))
		local function run(element_)
			--: is(element_, Element)
			local its, looks = child(element_, "rPr"), {}
			--: is(looks, Set(String))
			local style_name = value_of(its, "rStyle")
			for key in pairs(from_styles(style, function(one) return next(one.looks) and one.looks or nil end) or {}) do
				-- A heading is bold as a heading.
				if key == "code" then looks[key] = true end
			end
			local of_run = style_name and styles[style_name]
			if of_run then
				local low = of_run.name:lower()
				if low:find("hyperlink", 1, true) or low:find("note reference", 1, true) or low:find("footnote", 1, true) or low:find("annotation", 1, true) then
					-- Its look comes with what it is.
					looks.raised = nil
				else
					for key in pairs(from_styles(style_name, function(one) return next(one.looks) and one.looks or nil end) or {}) do looks[key] = true end
				end
				if low:find("verbatim", 1, true) or low == "source text" or low == "html code" or low:find("code", 1, true) then looks.code = true end
			end
			looks_of(its, looks)
			local is_instruction = false
			for _, one in ipairs(children(element_, nil)) do is_instruction = is_instruction or one.name == "fldChar" or one.name == "instrText" end
			local is_reference = child(element_, "footnoteReference") ~= nil or child(element_, "endnoteReference") ~= nil or child(element_, "commentReference") ~= nil
			if not is_instruction and not is_reference then looks_now(looks) end
			for _, one in ipairs(children(element_, nil)) do
				local from_byte = own.length()
				if one.name == "t" or one.name == "delText" then
					local is_hidden = false
					for _, field in ipairs(fields) do is_hidden = is_hidden or not field.is_result end
					if not is_hidden then
						for _, node in ipairs(one.nodes) do
							if node.is == "text" then
								tags.decoded(text, node.from, node.to, false, function(said, from, to, is_exact) own.add(said, from, to, is_exact, run_of(element_, one.name)) end)
							else continue end
						end
					end
				elseif one.name == "tab" or one.name == "ptab" then own.add("\t", one.from, one.to, false, run_of(element_, "element"))
				elseif one.name == "br" or one.name == "cr" then
					if (tags.attribute(one, "type") or "") ~= "page" then own.add("\n", one.from, one.to, false, run_of(element_, "element")) end
				elseif one.name == "noBreakHyphen" then own.add("\226\128\145", one.from, one.to, false, run_of(element_, "element"))
				elseif one.name == "fldChar" then
					local kind, field = tags.attribute(one, "fldCharType"), fields[#fields]
					if kind == "begin" then fields[#fields + 1] = { code = "", is_result = false, from_byte = from_byte, from = element_.from, inner_from = element_.to }
					elseif kind == "separate" and field then field.is_result, field.from_byte, field.inner_from = true, from_byte, element_.to
					elseif kind == "end" and field then
						table.remove(fields)
						end_field(field, element_.from, element_.to)
					end
				elseif one.name == "instrText" then
					local field = fields[#fields]
					if field then field.code = field.code .. tags.plain(text, one, false) end
				elseif one.name == "footnoteReference" or one.name == "endnoteReference" then
					local note = notes[one.name:gsub("Reference$", "") .. (tags.attribute(one, "id") or "")]
					local go = blocks_in
					if note and go then
						local inner = {}
						--: is(inner, List(Block))
						go(note.part, note.element, inner)
						local mark = { is = "note", from_byte = from_byte, to_byte = from_byte, blocks = inner }
						--: is(mark, Mark)
						own.mark(mark, element_.from, element_.to, element_.to, element_.to)
						reading.goes_with[mark] = { { part = note.part, from_source = note.element.from, inner_from = note.element.from, inner_to = note.element.to, to_source = note.element.to } }
					end
				elseif one.name == "drawing" or one.name == "pict" or one.name == "object" then
					local address, said, is_rule = "", nil, false
					--: is(said, Optional(String))
					local function look(inner)
						--: is(inner, Element)
						for _, other in ipairs(children(inner, nil)) do
							if other.name == "blip" or other.name == "imagedata" then address = links[tags.attribute(other, "embed") or tags.attribute(other, "id") or tags.attribute(other, "link") or ""] or address end
							if other.name == "docPr" then said = said or tags.attribute(other, "descr") end
							if tags.attribute(other, "hr") == "t" then is_rule = true end
							look(other)
						end
					end
					--: is_function(look, { Element }, {})
					look(one)
					if is_rule then is_line = true
					elseif address == "" then own.mark({ is = "unknown", from_byte = from_byte, to_byte = from_byte, what = one.name }, element_.from, element_.to, element_.to, element_.to)
					else
						own.add(said or "", one.from, one.to, false, "picture")
						own.mark({ is = "picture", from_byte = from_byte, to_byte = own.length(), address = address, title = nil }, element_.from, element_.to, element_.to, element_.to)
					end
				elseif one.name == "sym" then own.mark({ is = "unknown", from_byte = from_byte, to_byte = from_byte, what = "a letter of the font " .. (tags.attribute(one, "font") or "") }, one.from, one.to, one.to, one.to) end
			end
		end

		content = function(inside, _)
			--: is(inside, Element)
			local go = content
			for _, one in ipairs(children(inside, nil)) do
				local from_byte = own.length()
				local function mark(what) own.mark(what, one.from, one.inner_from, one.inner_to, one.to) end
				--: is_function(mark, { Mark }, {})
				if one.name == "r" then run(one)
				elseif one.name == "hyperlink" then
					local anchor, address = tags.attribute(one, "anchor"), links[tags.attribute(one, "id") or ""] or ""
					if go then go(one, {}) end
					mark({ is = "link", from_byte = from_byte, to_byte = own.length(), address = address .. (anchor and "#" .. anchor or ""), title = tags.attribute(one, "tooltip") })
				elseif one.name == "ins" or one.name == "moveTo" then
					if go then go(one, {}) end
					mark({ is = "insertion", from_byte = from_byte, to_byte = own.length(), by = tags.attribute(one, "author"), at_unix_seconds = dates.read(tags.attribute(one, "date") or "") })
				elseif one.name == "del" or one.name == "moveFrom" then
					if go then go(one, {}) end
					mark({ is = "deletion", from_byte = from_byte, to_byte = own.length(), by = tags.attribute(one, "author"), at_unix_seconds = dates.read(tags.attribute(one, "date") or "") })
				elseif one.name == "fldSimple" then
					local field = { code = tags.attribute(one, "instr") or "", is_result = true, from_byte = from_byte, from = one.from, inner_from = one.inner_from }
					--: is(field, Field)
					fields[#fields + 1] = field
					if go then go(one, {}) end
					table.remove(fields)
					end_field(field, one.inner_to, one.to)
				elseif one.name == "oMath" or one.name == "oMathPara" then
					own.add(tags.plain(text, one, false), one.from, one.to, false, "formula")
					mark({ is = "formula", from_byte = from_byte, to_byte = own.length(), notation = "Office", source = text:sub(one.from + 1, one.to), is_alone = one.name == "oMathPara" })
				elseif one.name == "commentRangeStart" then
					local id = tags.attribute(one, "id") or ""
					comment_from[id], begun[id] = one, from_byte
				elseif one.name == "commentRangeEnd" then
					local id = tags.attribute(one, "id") or ""
					local comment, start = comments[id], comment_from[id]
					if comment and start then
						local what = { is = "comment", from_byte = begun[id] or from_byte, to_byte = from_byte, by = tags.attribute(comment, "author"), text = tags.plain(parts[COMMENTS] or "", comment, false) }
						--: is(what, Mark)
						own.mark(what, start.from, start.to, one.from, one.to)
						local places = { { part = COMMENTS, from_source = comment.from, inner_from = comment.from, inner_to = comment.to, to_source = comment.to } }
						--: is(places, List(source.MarkPlace))
						for _, other in ipairs(children(inside, "r")) do
							local reference = child(other, "commentReference")
							if reference and tags.attribute(reference, "id") == id then places[#places + 1] = { part = number, from_source = other.from, inner_from = other.from, inner_to = other.to, to_source = other.to } end
						end
						reading.goes_with[what] = places
					end
				elseif one.name == "bookmarkStart" then
					local own_name, ids = tags.attribute(one, "name"), reading.ids[number] or {}
					name = name or own_name
					reading.ids[number] = ids
					if own_name then ids[own_name] = one.from end
				elseif one.name == "sdt" then
					local inner = child(one, "sdtContent")
					if inner and go then go(inner, {}) end
				elseif one.name == "smartTag" or one.name == "customXml" or one.name == "dir" or one.name == "bdo" then if go then go(one, {}) end end
			end
		end
		local go = content
		if go then go(element, {}) end
		looks_now({})
		-- A field can go on in the next paragraph, as a table of contents does.
		for i = #fields, 1, -1 do
			local field = fields[i]
			if field then own.marks[#own.marks + 1] = { is = "unknown", from_byte = field.from_byte, to_byte = own.length(), what = "field " .. (field.code:match("%S+") or "") } end
		end

		local style_name = (from_styles(style, function(one) return one.name end) or ""):lower()
		local level = tonumber(value_of(properties, "outlineLvl") or "")
		local numbers = properties and child(properties, "numPr")
		local list, list_level = value_of(numbers, "numId"), tonumber(value_of(numbers, "ilvl") or "")
		if not numbers then
			list, list_level = from_styles(style, function(one) return one.list end), from_styles(style, function(one) return one.list and one.list_level or nil end)
		end
		local heading = level and level < 9 and level + 1 or from_styles(style, function(one) return one.level end)
		if style_name == "title" then heading = 1 end
		if list == "0" or heading then list = nil end
		if is_line and own.length() == 0 then return { block = { is = "line" }, list = nil, level = 0, is_quote = false } end
		local block = { is = "paragraph", text = own.text(), marks = own.marks }
		--: is(block, TextBlock)
		if heading then block = { is = "heading", text = own.text(), marks = own.marks, level = heading, name = name }
		elseif style_name == "source code" or style_name == "html preformatted" or style_name == "preformatted text" or style_name == "code" then
			-- All of it is code already.
			local marks = {}
			--: is(marks, List(Mark))
			for _, one in ipairs(own.marks) do if one.is == "code" then continue else marks[#marks + 1] = one end end
			block = { is = "code", text = own.text(), marks = marks, language = nil }
		end
		reading.texts[block] = own.place("text", not element.is_single and element.inner_to or nil, "")
		local is_quote = style_name == "block text" or style_name == "quote" or style_name == "intense quote" or style_name == "quotations" or style_name == "block quotation"
		return { block = block, list = list, level = list_level or 0, is_quote = is_quote }
	end
	--: is_function(paragraph, { Number, Element }, { Paragraph })

	blocks_in = function(number, element, out)
		--: is(number, Number); is(element, Element); is(out, List(Block))
		-- The lists that are open, from the outermost.
		local open = {}
		--: is(open, List(Open))
		local quote = nil
		--: is(quote, Optional(documents.Quote))
		local function one_by_one(inside)
			--: is(inside, Element)
			for _, one in ipairs(children(inside, nil)) do
				local at = { part = number, from_source = one.from, to_source = one.to, before = "" }
				--: is(at, source.BlockPlace)
				if one.name == "p" then
					local own = paragraph(number, one)
					local id = own.list
					reading.blocks_at[own.block] = at
					if id then
						quote = nil
						while true do
							local last = open[#open]
							if not last or last.level < own.level or last.level == own.level and last.id == id then break end
							table.remove(open)
						end
						local last = open[#open]
						if not last or last.level < own.level then
							local levels = bullets[id] or {}
							local kind = levels[tostring(own.level)]
							local list = { is = "list", items = {}, is_numbered = kind ~= nil and kind.is_numbered, first_number = kind and kind.first or 1 }
							--: is(list, documents.ListBlock)
							local above = last and last.list.items[#last.list.items]
							if above then above.blocks[#above.blocks + 1] = list else out[#out + 1] = list end
							local whole = { part = number, from_source = one.from, to_source = one.to, before = "" }
							--: is(whole, source.BlockPlace)
							reading.blocks_at[list] = whole
							local new = { list = list, id = id, level = own.level, at = whole } --: is(new, Open)
							last = new
							open[#open + 1] = new
						end
						for _, each in ipairs(open) do each.at.to_source = one.to end
						last.list.items[#last.list.items + 1] = { blocks = { own.block }, is_checked = nil }
					else
						open = {}
						if own.is_quote then
							local known = quote
							if not known then
								local new = { is = "quote", blocks = {} } --: is(new, documents.Quote)
								known, quote = new, new
								out[#out + 1] = new
							end
							local whole = reading.blocks_at[known]
							if not whole then
								local new = { part = number, from_source = one.from, to_source = one.to, before = "" } --: is(new, source.BlockPlace)
								whole = new
							end
							whole.to_source = one.to
							reading.blocks_at[known] = whole
							known.blocks[#known.blocks + 1] = own.block
						else
							quote = nil
							out[#out + 1] = own.block
						end
					end
				elseif one.name == "tbl" then
					open, quote = {}, nil
					local rows = {}
					--: is(rows, List(List(documents.Cell)))
					local covering = {}
					--: is(covering, Map(Number, documents.Cell))
					local function rows_in(table_)
						--: is(table_, Element)
						for _, row in ipairs(children(table_, nil)) do
							if row.name == "tr" then
								local cells, is_heading, column = {}, is_on(child(row, "trPr"), "tblHeader"), 0
								--: is(cells, List(documents.Cell))
								for _, cell in ipairs(children(row, nil)) do
									local inner_cell = cell.name == "sdt" and child(cell, "sdtContent")
									cell = inner_cell and child(inner_cell, "tc") or cell
									if cell.name == "tc" then
										local its = child(cell, "tcPr")
										local width = tonumber(value_of(its, "gridSpan") or "") or 1
										local merge = its and child(its, "vMerge")
										local above = covering[column]
										if merge and (tags.attribute(merge, "val") or "continue") == "continue" and above then above.rows = above.rows + 1
										else
											local inner = {}
											--: is(inner, List(Block))
											local go = blocks_in
											if go then go(number, cell, inner) end
											local own = { blocks = inner, is_heading = is_heading, columns = width, rows = 1 }
											--: is(own, documents.Cell)
											cells[#cells + 1], covering[column] = own, own
										end
										column = column + width
									end
								end
								rows[#rows + 1] = cells
							elseif row.name == "sdt" or row.name == "sdtContent" then rows_in(row) end
						end
					end
					--: is_function(rows_in, { Element }, {})
					rows_in(one)
					local block = { is = "table", rows = rows }
					--: is(block, Block)
					out[#out + 1] = block
					reading.blocks_at[block] = at
				elseif one.name == "sdt" then
					local inner = child(one, "sdtContent")
					if inner then one_by_one(inner) end
				elseif one.name == "ins" or one.name == "customXml" then one_by_one(one)
				elseif one.name == "altChunk" then out[#out + 1] = { is = "unknown", what = "a document of another kind in it" } end
			end
		end
		--: is_function(one_by_one, { Element }, {})
		one_by_one(element)
	end
	local body = child(part(BODY), "body")
	if not body then return nil, "there is no body" end
	reading.begin_at = { part = BODY, from_source = body.inner_from, to_source = body.inner_from, before = "" }
	local go = blocks_in
	if go then go(BODY, body, reading.blocks) end
	return reading, nil
end
--: is_function(read, { List(String) }, { Optional(Reading), Optional(String) })

-- Writing

local function plain(text)
	--: is(text, String)
	-- XML can't hold the others at all.
	return tags.escaped((text:gsub("[%z\1-\8\11\12\14-\31]", "")))
end
-- The inside of a <w:t>, which it leaves for line breaks and tabs.
local function in_text(text, name)
	--: is(text, String); is(name, String)
	return (plain(text):gsub("[\n\t]", function(one) return "</w:" .. name .. "><w:" .. (one == "\n" and "br" or "tab") .. "/><w:" .. name .. ' xml:space="preserve">' end))
end
--: is_function(in_text, { String, String }, { String })
local function in_run(text) return '<w:t xml:space="preserve">' .. in_text(text, "t") .. "</w:t>" end
--: is_function(in_run, { String }, { String })

-- The properties of a run with one more look, or without one.
local function properties_with(old, look, is_wanted)
	--: is(old, String); is(look, String); is(is_wanted, Boolean)
	local tree = old ~= "" and tags.read(old, false, false) or nil
	local element = tree and children(tree, nil)[1]
	local list, gone = {}, " " .. (SAYS[look] or "") .. " "
	--: is(list, List({ order = Number, text = String }))
	for i, one in ipairs(element and children(element, nil) or {}) do
		if not gone:find(" " .. one.name .. " ", 1, true) then list[#list + 1] = { order = (ORDER[one.name] or 100) + i / 1000, text = old:sub(one.from + 1, one.to) } end
	end
	if is_wanted then list[#list + 1] = { order = ORDER[(SAYS[look] or ""):match("%S+") or ""] or 100, text = WRITTEN[look] or "" } end
	table.sort(list, function(a, b) return a.order < b.order end)
	local texts = {}
	--: is(texts, List(String))
	for i, one in ipairs(list) do texts[i] = one.text end
	return #texts > 0 and "<w:rPr>" .. table.concat(texts) .. "</w:rPr>" or ""
end
--: is_function(properties_with, { String, String, Boolean }, { String })

--: Range = { part = Number, from = Number, to = Number, how = String, properties = String }
-- The parts of the source that a passage comes from, one for each stretch of a run; nil if something in it can't be split.
local function ranges_of(parts, place, from_byte, to_byte)
	--: is(parts, List(String)); is(place, source.TextPlace); is(from_byte, Number); is(to_byte, Number)
	local ranges, last_run = {}, ""
	--: is(ranges, List(Range))
	for _, piece in ipairs(source.covered(place, from_byte, to_byte)) do
		local how, from, to = piece.run:match("^(%a+):(%d+):(%d+)$")
		if not how or not from or not to then return nil end
		local last = ranges[#ranges]
		if last and last_run == piece.run and last.to == piece.from_source then last.to = piece.to_source
		else ranges[#ranges + 1] = { part = piece.part, from = piece.from_source, to = piece.to_source, how = how, properties = (parts[piece.part] or ""):sub((tonumber(from) or 0) + 1, tonumber(to) or 0) } end
		last_run = piece.run
	end
	return ranges
end
--: is_function(ranges_of, { List(String), source.TextPlace, Number, Number }, { Optional(List(Range)) })
-- What ends the run at a place in it, and what begins it again.
local function ends(range) return range.how == "element" and "</w:r>" or "</w:" .. range.how .. "></w:r>" end
--: is_function(ends, { Range }, { String })
local function begins(range, properties) return "<w:r>" .. properties .. (range.how == "element" and "" or "<w:" .. range.how .. ' xml:space="preserve">') end
--: is_function(begins, { Range, String }, { String })

local function free_number(parts, pattern)
	--: is(parts, List(String)); is(pattern, String)
	local most = 0
	for number = BODY, COMMENTS do for one in (parts[number] or ""):gmatch(pattern) do if type(one) == "string" then most = math.max(most, tonumber(one) or 0) end end end
	return most + 1
end
local function person(by, at_unix_seconds)
	--: is(by, Optional(String)); is(at_unix_seconds, Optional(Number))
	return ' w:author="' .. plain(by or "") .. '"' .. (at_unix_seconds and ' w:date="' .. dates.write(at_unix_seconds) .. '"' or "")
end

-- Puts something around a passage that can hold runs. opening, closing: around it. is_deleted: whether its text is written as one that is deleted
local function wrapped(parts, place, from_byte, to_byte, opening, closing, is_deleted, last_closing)
	--: is(parts, List(String)); is(place, source.TextPlace); is(from_byte, Number); is(to_byte, Number); is(opening, String); is(closing, String); is(is_deleted, Boolean); is(last_closing, String)
	local ranges, edits = ranges_of(parts, place, from_byte, to_byte), {}
	--: is(edits, List(Edit))
	if not ranges or #ranges == 0 then return nil, "a part of this is calculated, or isn't text" end
	for i, range in ipairs(ranges) do
		if range.how == "delText" then return nil, "a part of this is deleted already" end
		local text = (parts[range.part] or ""):sub(range.from + 1, range.to)
		local inner = begins(range, range.properties) .. text .. ends(range)
		if is_deleted and range.how == "t" then inner = "<w:r>" .. range.properties .. '<w:delText xml:space="preserve">' .. text .. "</w:delText></w:r>" end
		edits[#edits + 1] = { part = range.part, from_source = range.from, to_source = range.to, text = ends(range) .. opening .. inner .. closing .. (i == #ranges and last_closing or "") .. begins(range, range.properties), kind = "run" }
	end
	return edits, nil
end
--: is_function(wrapped, { List(String), source.TextPlace, Number, Number, String, String, Boolean, String }, { Optional(List(Edit)), Optional(String) })

-- Puts runs or the like at a place in a text.
local function put_at(parts, place, at_byte, text)
	--: is(parts, List(String)); is(place, source.TextPlace); is(at_byte, Number); is(text, String)
	local at, piece = source.where(place, at_byte)
	if not at or not piece then
		local empty_at = place.empty_at
		if not empty_at or #place.pieces > 0 then return nil, "nothing can be inserted there" end
		return { { part = place.part, from_source = empty_at, to_source = empty_at, text = text, kind = "run" } }, nil
	end
	local how, from, to = piece.run:match("^(%a+):(%d+):(%d+)$")
	if not how or not from or not to then return nil, "nothing can be inserted there, because the text is calculated" end
	local range = { part = piece.part, from = at, to = at, how = how, properties = (parts[piece.part] or ""):sub((tonumber(from) or 0) + 1, tonumber(to) or 0) }
	--: is(range, Range)
	return { { part = piece.part, from_source = at, to_source = at, text = ends(range) .. text .. begins(range, range.properties), kind = "run" } }, nil
end
--: is_function(put_at, { List(String), source.TextPlace, Number, String }, { Optional(List(Edit)), Optional(String) })

local function style_named(parts, name)
	--: is(parts, List(String)); is(name, String)
	local tree = tags.read(parts[STYLES] or "", false, false)
	local top = tree and children(tree, nil)[1]
	for _, one in ipairs(top and children(top, "style") or {}) do
		if (value_of(one, "name") or ""):lower() == name then return tags.attribute(one, "styleId") end
	end
	return nil
end
--: is_function(style_named, { List(String), String }, { Optional(String) })

local function runs_of(block)
	--: is(block, TextBlock)
	local cuts, seen = {}, {}
	--: is(cuts, List(Number)); is(seen, Set(Number))
	local function cut(at)
		--: is(at, Number)
		if not seen[at] then
			seen[at] = true
			cuts[#cuts + 1] = at
		end
	end
	cut(0)
	cut(#block.text)
	for _, mark in ipairs(block.marks) do
		cut(mark.from_byte)
		cut(mark.to_byte)
		if mark.is ~= "look" and mark.is ~= "code" and mark.is ~= "link" then return nil, mark.is .. ": this can only be added once the text is there" end
	end
	table.sort(cuts)
	local out = {}
	--: is(out, List(String))
	for i = 1, #cuts - 1 do
		local from, to = cuts[i] or 0, cuts[i + 1] or 0
		local properties, address = "", nil
		--: is(address, Optional(String))
		for _, mark in ipairs(block.marks) do
			if mark.from_byte <= from and mark.to_byte >= to then
				if mark.is == "look" then properties = properties_with(properties, mark.look, true) elseif mark.is == "code" then properties = properties_with(properties, "code", true) elseif mark.is == "link" then address = mark.address else continue end
			end
		end
		local run = "<w:r>" .. properties .. in_run(block.text:sub(from + 1, to)) .. "</w:r>"
		out[#out + 1] = address and '<w:fldSimple w:instr=" HYPERLINK &quot;' .. plain(address:gsub('"', "%%22")) .. '&quot; ">' .. run .. "</w:fldSimple>" or run
	end
	return table.concat(out), nil
end
--: is_function(runs_of, { TextBlock }, { Optional(String), Optional(String) })

local function blocks_written(parts, blocks, properties)
	--: is(parts, List(String)); is(blocks, List(Block)); is(properties, String)
	local out = {}
	--: is(out, List(String))
	for _, block in ipairs(blocks) do
		local own = documents.text_block(block)
		if own then
			local text, why = runs_of(own)
			if not text then return nil, why end
			local its = properties
			if own.is == "heading" then
				local id = style_named(parts, "heading " .. own.level)
				its = (id and '<w:pStyle w:val="' .. plain(id) .. '"/>' or "") .. '<w:outlineLvl w:val="' .. own.level - 1 .. '"/>'
			elseif own.is == "code" then
				local id = style_named(parts, "source code") or style_named(parts, "html preformatted") or style_named(parts, "preformatted text")
				if not id then return nil, "this document has no style for code" end
				its = '<w:pStyle w:val="' .. plain(id) .. '"/>'
			else its = properties end
			out[#out + 1] = "<w:p>" .. (its ~= "" and "<w:pPr>" .. its .. "</w:pPr>" or "") .. text .. "</w:p>"
		elseif block.is == "quote" then
			local id = style_named(parts, "quote") or style_named(parts, "block text") or style_named(parts, "quotations")
			if not id then return nil, "this document has no style for quotes" end
			local text, why = blocks_written(parts, block.blocks, '<w:pStyle w:val="' .. plain(id) .. '"/>')
			if not text then return nil, why end
			out[#out + 1] = text
		elseif block.is == "table" then
			local columns = 0
			for _, row in ipairs(block.rows) do columns = math.max(columns, #row) end
			out[#out + 1] = '<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/></w:tblPr><w:tblGrid>' .. ('<w:gridCol w:w="2400"/>'):rep(columns) .. "</w:tblGrid>"
			for _, row in ipairs(block.rows) do
				local first = row[1]
				out[#out + 1] = "<w:tr>" .. (first and first.is_heading and "<w:trPr><w:tblHeader/></w:trPr>" or "")
				for _, cell in ipairs(row) do
					if cell.rows > 1 then return nil, "a cell over several rows isn't written here" end
					local text, why = blocks_written(parts, cell.blocks, "")
					if not text then return nil, why end
					out[#out + 1] = "<w:tc><w:tcPr>" .. (cell.columns > 1 and '<w:gridSpan w:val="' .. cell.columns .. '"/>' or "") .. "</w:tcPr>" .. (text ~= "" and text or "<w:p></w:p>") .. "</w:tc>"
				end
				out[#out + 1] = "</w:tr>"
			end
			out[#out + 1] = "</w:tbl>"
		elseif block.is == "list" then
			-- One that the document has already, as each has its own numbers.
			local tree, reading = tags.read(parts[NUMBERING] or "", false, false), nil
			--: is(reading, Optional(String))
			local top = tree and children(tree, nil)[1]
			for _, one in ipairs(top and children(top, "num") or {}) do
				for _, other in ipairs(top and children(top, "abstractNum") or {}) do
					local level = child(other, "lvl")
					if tags.attribute(other, "abstractNumId") == value_of(one, "abstractNumId") and level and ((value_of(level, "numFmt") or "") == "decimal") == block.is_numbered then reading = tags.attribute(one, "numId") end
				end
			end
			if not reading then return nil, "this document has no such list whose signs could be used" end
			for _, item in ipairs(block.items) do
				if #item.blocks ~= 1 or item.is_checked ~= nil then return nil, "only items with one paragraph are written here" end
				local text, why = blocks_written(parts, item.blocks, '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="' .. plain(reading) .. '"/></w:numPr>')
				if not text then return nil, why end
				out[#out + 1] = text
			end
		else return nil, block.is .. ": this isn't written here" end
	end
	return table.concat(out), nil
end
--: is_function(blocks_written, { List(String), List(Block), String }, { Optional(String), Optional(String) })

-- What says that a part is there, if it wasn't.
local function introduced(parts, number, edits)
	--: is(parts, List(String)); is(number, Number); is(edits, List(Edit))
	local kind, links, types = KINDS[number] or "", parts[LINKS] or "", parts[TYPES] or ""
	if links:find("/" .. kind .. '"', 1, true) then return end
	local ends_at, types_at = links:find("</[%w:]*Relationships>"), types:find("</[%w:]*Types>")
	if not ends_at or not types_at then return end
	edits[#edits + 1] = { part = LINKS, from_source = ends_at - 1, to_source = ends_at - 1, text = '<Relationship Id="rIdOur' .. kind .. '" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/' .. kind .. '" Target="' .. kind .. '.xml"/>' }
	edits[#edits + 1] = { part = TYPES, from_source = types_at - 1, to_source = types_at - 1, text = '<Override PartName="/word/' .. kind .. '.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.' .. kind .. '+xml"/>' }
end

local function language_of()
	local held = {}
	--: is(held, List(List(String)))
	local own = { read = function(parts)
		held[1] = parts
		return read(parts)
	end, escape = function(text, _, piece)
		local how = piece.run:match("^(%a+):")
		if not how then return nil, piece.run == "field" and "a program calculates this text" or "this can only be changed as a whole: take the " .. piece.run .. " away and add another" end
		if how == "element" and piece.is_exact == false then return text ~= "" and in_run(text) or "", nil end
		return in_text(text, how), nil
	end, fresh = function(text) return "<w:r>" .. in_run(text) .. "</w:r>", nil end, mark = function(parts, _, place, mark)
		local from_byte, to_byte = mark.from_byte, mark.to_byte
		if mark.is == "look" or mark.is == "code" then
			local look = mark.is == "look" and mark.look or "code"
			local ranges, edits = ranges_of(parts, place, from_byte, to_byte), {}
			--: is(edits, List(Edit))
			if not ranges or #ranges == 0 then return nil, "a part of this is calculated, or isn't text" end
			for _, range in ipairs(ranges) do
				edits[#edits + 1] = { part = range.part, from_source = range.from, to_source = range.from, text = ends(range) .. begins(range, properties_with(range.properties, look, true)), kind = "run" }
				edits[#edits + 1] = { part = range.part, from_source = range.to, to_source = range.to, text = ends(range) .. begins(range, range.properties), kind = "run" }
			end
			return edits, nil
		elseif mark.is == "link" then return wrapped(parts, place, from_byte, to_byte, '<w:fldSimple w:instr=" HYPERLINK &quot;' .. plain(mark.address:gsub('"', "%%22")) .. '&quot; ">', "</w:fldSimple>", false, "")
		elseif mark.is == "insertion" then return wrapped(parts, place, from_byte, to_byte, '<w:ins w:id="' .. free_number(parts, 'w:id="(%d+)"') .. '"' .. person(mark.by, mark.at_unix_seconds) .. ">", "</w:ins>", false, "")
		elseif mark.is == "deletion" then return wrapped(parts, place, from_byte, to_byte, '<w:del w:id="' .. free_number(parts, 'w:id="(%d+)"') .. '"' .. person(mark.by, mark.at_unix_seconds) .. ">", "</w:del>", true, "")
		elseif mark.is == "note" then
			if from_byte < to_byte then return nil, "a note is at a place, and not on a text" end
			local number = free_number(parts, 'w:id="(%d+)"')
			local text, why = blocks_written(parts, mark.blocks, "")
			if not text then return nil, why end
			local edits, trouble = put_at(parts, place, from_byte, '<w:r><w:rPr><w:vertAlign w:val="superscript"/></w:rPr><w:footnoteReference w:id="' .. number .. '"/></w:r>')
			if not edits then return nil, trouble end
			local ends_at = (parts[NOTES] or ""):find("</w:footnotes>", 1, true)
			if not ends_at then return nil, "its notes are written in a way that isn't known here" end
			-- The number of the note stands before its text.
			text = text:gsub("^(<w:p>)", '%1<w:r><w:rPr><w:vertAlign w:val="superscript"/></w:rPr><w:footnoteRef/></w:r>'):gsub("^(<w:p><w:r>.-</w:r>)(<w:pPr>.-</w:pPr>)", "<w:p>%2")
			edits[#edits + 1] = { part = NOTES, from_source = ends_at - 1, to_source = ends_at - 1, text = '<w:footnote w:id="' .. number .. '">' .. text .. "</w:footnote>" }
			introduced(parts, NOTES, edits)
			return edits, nil
		elseif mark.is == "comment" then
			if from_byte == to_byte then return nil, "a comment here is on a text, and not only at a place" end
			local number = free_number(parts, 'w:id="(%d+)"')
			local edits, why = put_at(parts, place, from_byte, '<w:commentRangeStart w:id="' .. number .. '"/>')
			local after = put_at(parts, place, to_byte, '<w:commentRangeEnd w:id="' .. number .. '"/><w:r><w:commentReference w:id="' .. number .. '"/></w:r>')
			local ends_at = (parts[COMMENTS] or ""):find("</w:comments>", 1, true)
			if not edits or not after or not ends_at then return nil, why or "a comment can't be put there" end
			for _, one in ipairs(after) do edits[#edits + 1] = one end
			local added = { part = COMMENTS, from_source = ends_at - 1, to_source = ends_at - 1, text = '<w:comment w:id="' .. number .. '"' .. person(mark.by, nil) .. "><w:p><w:r>" .. in_run(mark.text) .. "</w:r></w:p></w:comment>" }
			--: is(added, Edit)
			edits[#edits + 1] = added
			introduced(parts, COMMENTS, edits)
			return edits, nil
		elseif mark.is == "formula" then
			if mark.notation ~= "Office" then return nil, "Word has its own notation for formulas" end
			return put_at(parts, place, from_byte, mark.source)
		else return nil, mark.is .. ": this can't be added here" end
	end, unmark = function(parts, block, place, mark, reading, has_text_kept)
		if mark.is == "look" or mark.is == "code" then
			local look = mark.is == "look" and mark.look or "code"
			local ranges, edits = ranges_of(parts, place, mark.from_byte, mark.to_byte), {}
			--: is(edits, List(Edit))
			if not ranges or #ranges == 0 then return nil, "a part of this is calculated, or isn't text" end
			for _, range in ipairs(ranges) do
				if range.properties == "" then return nil, "this look comes from the style of the paragraph" end
				edits[#edits + 1] = { part = range.part, from_source = range.from, to_source = range.from, text = ends(range) .. begins(range, properties_with(range.properties, look, false)), kind = "run" }
				edits[#edits + 1] = { part = range.part, from_source = range.to, to_source = range.to, text = ends(range) .. begins(range, range.properties), kind = "run" }
			end
			return edits, nil
		end
		local at = reading.marks[mark]
		if mark.is == "picture" and at and has_text_kept then
			return { { part = at.part, from_source = at.from_source, to_source = at.to_source, text = "<w:r>" .. in_run(block.text:sub(mark.from_byte + 1, mark.to_byte)) .. "</w:r>" } }, nil
		end
		local edits, why = source.unwrapped(parts, block, place, mark, reading, has_text_kept)
		if not edits then return nil, why end
		local is_deletion = mark.is == "deletion"
		if is_deletion and at and has_text_kept then
			-- What isn't deleted any more is a usual text.
			local text, from = parts[at.part] or "", at.inner_from + 1
			while true do
				local first, last, slash = text:find("<(/?)w:delText", from)
				if not first or not last or first > at.inner_to then break end
				edits[#edits + 1] = { part = at.part, from_source = first - 1, to_source = last, text = "<" .. (slash or "") .. "w:t" }
				from = last + 1
			end
		end
		return edits, nil
	end, blocks = function(blocks, _)
		return blocks_written(held[1] or {}, blocks, "")
	end, suggest = function(parts, _, place, new, suggestion)
		local who, number = person(suggestion.by, suggestion.at_unix_seconds), free_number(parts, 'w:id="(%d+)"')
		local function inserted(properties) return new.text ~= "" and '<w:ins w:id="' .. number + 1 .. '"' .. who .. "><w:r>" .. properties .. in_run(new.text) .. "</w:r></w:ins>" or "" end
		--: is_function(inserted, { String }, { String })
		if new.from_byte == new.to_byte then
			local _, piece = source.where(place, new.from_byte)
			local from, to = (piece and piece.run or ""):match("^%a+:(%d+):(%d+)$")
			return put_at(parts, place, new.from_byte, inserted(piece and from and to and (parts[piece.part] or ""):sub((tonumber(from) or 0) + 1, tonumber(to) or 0) or ""))
		end
		local ranges = ranges_of(parts, place, new.from_byte, new.to_byte)
		local first = ranges and ranges[1]
		return wrapped(parts, place, new.from_byte, new.to_byte, '<w:del w:id="' .. number .. '"' .. who .. ">", "</w:del>", true, inserted(first and first.properties or ""))
	end, mend = function(parts, edits)
		-- Without this, Word leaves out spaces at both ends of what is in the tag.
		local all, done = {}, {}
		--: is(all, List(Edit)); is(done, Map(Number, Set(Number)))
		for i, edit in ipairs(edits) do
			all[i] = edit
			local text = parts[edit.part] or ""
			if edit.kind then
				local open = edit.from_source
				while open > 0 and text:sub(open, open) ~= "<" do open = open - 1 end
				local close = text:match("^<w:t()>", open)
				local seen = done[edit.part] or {}
				done[edit.part] = seen
				if close and not seen[close] then
					seen[close] = true
					all[#all + 1] = { part = edit.part, from_source = close - 1, to_source = close - 1, text = ' xml:space="preserve"' }
				end
			end
		end
		return all
	end }
	--: is(own, source.Language)
	return own
end
--: is_function(language_of, {}, { source.Language })

function M.reader(tools)
	--: is(tools, zips.Tools)
	return { formats = { M.FORMAT }, read = function(original, told)
		--: is(original, documents.Original)
		--: is(told, results.Told(results.WithLosses(documents.Document)))
		local steps = results.steps()
		steps.now(archives.open(tools, original.content, function(opened)
			if opened.is ~= "done" then return told(opened) end
			local archive = opened.value
			local paths, parts = { [LINKS] = "", [TYPES] = "[Content_Types].xml" }, {}
			--: is(paths, Map(Number, String)); is(parts, List(String))
			local function whole(document_path)
				--: is(document_path, String)
				local folder = document_path:match("^(.*/)") or ""
				local function finish()
					local language, none = language_of(), {}
					--: is(none, List(results.Loss))
					local ok, reading, why = attempt(function()
						local own, trouble = language.read(parts)
						return { reading = own, why = trouble }
					end)
					local got = ok and ok.reading
					if not got then return told(results.failed("this isn't a document of Word that can be read: " .. (ok and ok.why or reading or ""))) end
					local function packing(of)
						--: is(of, archives.Archive)
						return function(new_parts, changed, heard)
							--: is(new_parts, List(String)); is(changed, Set(Number)); is(heard, results.Told(String))
							local files = {}
							--: is(files, Map(String, String))
							-- All that is other than in the archive that was opened, as one change follows the other.
							for number, text in ipairs(new_parts) do
								if text ~= parts[number] then files[paths[number] or folder .. (KINDS[number] or "") .. ".xml"] = text end
							end
							return of.write(files, heard)
						end
					end
					--: is_function(packing, { archives.Archive }, { source.Pack })
					local own_pack = packing(archive)
					told(results.with_losses(source.document(tools, M.FORMAT, language, { content = original.content, parts = parts, reading = got, pack = own_pack, is_text = false, finish = function(document, its)
						document.leads_to = source.leads_to(its, source.place_here)
						document.read_picture = function(picture, heard)
							local address = picture.address:gsub("^/", "")
							return archive.read(archive.files[folder .. address] and folder .. address or address, heard)
						end
					end }), none))
				end
				local function read_next(number)
					--: is(number, Number)
					if number > TYPES then return finish() end
					local path = paths[number]
					local usual = EMPTY[number] or "<none></none>"
					if not path or not archive.files[path] then
						if number == BODY then return told(results.failed("there is no text in it")) end
						parts[number] = usual
						return read_next(number + 1)
					end
					steps.now(archive.read(path, function(text)
						if text.is ~= "done" then return told(text) end
						parts[number] = text.value
						if number == LINKS then
							local tree = tags.read(text.value, false, false)
							local top = tree and children(tree, nil)[1]
							for _, one in ipairs(top and children(top, nil) or {}) do
								local kind, target = (tags.attribute(one, "Type") or ""):match("([^/]+)$"), tags.attribute(one, "Target") or ""
								for which, name in pairs(KINDS) do if name == kind then paths[which] = target:find("^/") and target:sub(2) or folder .. target end end
							end
						end
						read_next(number + 1)
					end))
				end
				--: is_function(read_next, { Number }, {})
				-- What belongs to it is known first.
				paths[BODY], paths[LINKS], paths[ABOUT] = document_path, folder .. "_rels/" .. (document_path:match("[^/]*$") or "") .. ".rels", "docProps/core.xml"
				if not archive.files[paths[LINKS] or ""] then return read_next(BODY) end
				steps.now(archive.read(paths[LINKS] or "", function(text)
					if text.is ~= "done" then return told(text) end
					local tree = tags.read(text.value, false, false)
					local top = tree and children(tree, nil)[1]
					for _, one in ipairs(top and children(top, nil) or {}) do
						local kind, target = (tags.attribute(one, "Type") or ""):match("([^/]+)$"), tags.attribute(one, "Target") or ""
						for which, name in pairs(KINDS) do if name == kind then paths[which] = target:find("^/") and target:sub(2) or folder .. target end end
					end
					read_next(BODY)
				end))
			end
			steps.now(archive.read("_rels/.rels", function(text)
				if text.is ~= "done" then return told(results.failed("this isn't a document of Word")) end
				local tree = tags.read(text.value, false, false)
				local top = tree and children(tree, nil)[1]
				for _, one in ipairs(top and children(top, nil) or {}) do
					if (tags.attribute(one, "Type") or ""):find("/officeDocument$") then return whole(((tags.attribute(one, "Target") or ""):gsub("^/", ""))) end
				end
				told(results.failed("this isn't a document of Word"))
			end))
		end))
		return steps.running
	end }
end
--: is_function(M.reader, { zips.Tools }, { documents.Reader })

return M
