-- The documents of Word (docx; ECMA-376, part 1), which are changed in place: only what is around the change in its XML is written anew.
--
--   docx.reader(tools) -> a Reader. tools: those of files.formats.zip. docx.FORMAT
--
-- What a program calculates, such as a table of contents or a page number, is in the text, and can't be changed. Suggestions are Word's tracked changes. Those about the look of something, or about whole
-- paragraphs and rows, aren't told.
-- What can't be added here: pictures, citations, formulas in TeX, and lists, if the document has no numbering for them. New documents: another Writer, such as documents.pandoc.
local archives = require("documents.archive")
local dates = require("documents.timestamps")
local documents = require("documents.document")
local json = require("web.json")
local results = require("results")
local source = require("documents.source_mapped_document")
local tags = require("documents.source_mapped_xml")
local schema = require("net.schema")
local zips = require("files.formats.zip")

local M = {}

--: local Block = documents.DocumentBlock
--: local TextBlock = documents.TextBlock
--: local Mark = documents.InlineMark
--: local Element = tags.SourceElement
--: local Reading = source.ParsedDocument
--: local Edit = source.SourceEdit

M.FORMAT = { name = "Word (docx)", file_extension = "docx" } --: is(M.FORMAT, documents.DocumentFormat)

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
local child, children = tags.find_child_element, tags.list_child_elements
local function value_of(element, name)
	--: is(element, Optional(Element)); is(name, String)
	--: returns(Optional(String))
	local own = element and child(element, name)
	return own and tags.find_attribute_by_local_name(own, "val")
end
local function is_on(element, name)
	--: is(element, Optional(Element)); is(name, String)
	--: returns(Boolean)
	local own = element and child(element, name)
	if not own then return false end
	local value = tags.find_attribute_by_local_name(own, "val")
	return value ~= "0" and value ~= "false" and value ~= "none" and value ~= "off"
end

--: Style = { name = String, based_on = Optional(String), level = Optional(Number), list = Optional(String), list_level = Number, looks = Set(String) }
--: Level = { is_numbered = Boolean, first = Number }
--: Field = { code = String, is_result = Boolean, from_byte = Number, from = Number, inner_from = Number }

local function looks_of(properties, looks)
	--: is(properties, Optional(Element)); is(looks, Set(String))
	--: returns()
	for _, one in ipairs({ { "i", "emphasized" }, { "b", "strong" }, { "strike", "struck" }, { "dstrike", "struck" }, { "u", "underlined" }, { "highlight", "highlighted" } }) do
		local name, look = one[1] or "", one[2] or ""
		if properties and child(properties, name) then
			if is_on(properties, name) then looks[look] = true else looks[look] = nil end
		end
	end
	local raised = value_of(properties, "vertAlign")
	if raised == "superscript" then looks.raised = true elseif raised == "subscript" then looks.lowered = true end
	local fonts = properties and child(properties, "rFonts")
	if fonts and FONTS[tags.find_attribute_by_local_name(fonts, "ascii") or ""] then looks.code = true end
end

local function read(parts)
	--: is(parts, List(String))
	--: returns(Optional(Reading), Optional(String))
	local reading = source.create_parsed_document()
	local trees = {}
	--: is(trees, List(Element))
	for number, text in ipairs(parts) do
		local tree, why = tags.parse(text, false, false)
		if not tree then return nil, why end
		trees[number] = children(tree, nil)[1] or tree
	end
	local function part(number)
		--: is(number, Number)
		--: returns(Element)
		return trees[number] or error("a part is missing", 0)
	end

	local styles, links, bullets = {}, {}, {}
	--: is(styles, Map(String, Style)); is(links, Map(String, String)); is(bullets, Map(String, Map(String, Level)))
	local usual = nil
	--: is(usual, Optional(String))
	for _, one in ipairs(children(part(STYLES), "style")) do
		local id, paragraph = tags.find_attribute_by_local_name(one, "styleId") or "", child(one, "pPr")
		local numbers = paragraph and child(paragraph, "numPr")
		local looks = {}
		--: is(looks, Set(String))
		looks_of(child(one, "rPr"), looks)
		local name, level = value_of(one, "name") or id, value_of(paragraph, "outlineLvl")
		styles[id] = { name = name, based_on = value_of(one, "basedOn"), level = tonumber(name:lower():match("^heading (%d)$") or "") or level and (tonumber(level) or 9) < 9 and (tonumber(level) or 0) + 1 or nil,
			list = value_of(numbers, "numId"), list_level = tonumber(value_of(numbers, "ilvl") or "") or 0, looks = looks }
		if tags.find_attribute_by_local_name(one, "default") and tags.find_attribute_by_local_name(one, "type") == "paragraph" then usual = id end
	end
	-- What a style has by itself or from those that it's based on.
	local function from_styles(id, get)
		--: is(id, Optional(String)); is(get, Function({ Style }, { Optional(T) }))
		--: returns(Optional(T))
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
	for _, one in ipairs(children(part(LINKS), nil)) do links[tags.find_attribute_by_local_name(one, "Id") or ""] = tags.find_attribute_by_local_name(one, "Target") end
	do
		local abstract = {}
		--: is(abstract, Map(String, Map(String, Level)))
		for _, one in ipairs(children(part(NUMBERING), "abstractNum")) do
			local levels = {}
			--: is(levels, Map(String, Level))
			for _, level in ipairs(children(one, "lvl")) do
				levels[tags.find_attribute_by_local_name(level, "ilvl") or "0"] = { is_numbered = (value_of(level, "numFmt") or "decimal") ~= "bullet" and value_of(level, "numFmt") ~= "none", first = tonumber(value_of(level, "start") or "") or 1 }
			end
			abstract[tags.find_attribute_by_local_name(one, "abstractNumId") or ""] = levels
		end
		for _, one in ipairs(children(part(NUMBERING), "num")) do
			local levels = {}
			--: is(levels, Map(String, Level))
			for level, own in pairs(abstract[value_of(one, "abstractNumId") or ""] or {}) do levels[level] = own end
			for _, other in ipairs(children(one, "lvlOverride")) do
				local level = tags.find_attribute_by_local_name(other, "ilvl") or "0"
				local start, own = tonumber(value_of(other, "startOverride") or ""), levels[level]
				if start then levels[level] = { is_numbered = not own or own.is_numbered, first = start } end
			end
			bullets[tags.find_attribute_by_local_name(one, "numId") or ""] = levels
		end
	end
	for _, one in ipairs(children(part(ABOUT), nil)) do
		local said = tags.get_text_content(parts[ABOUT] or "", one, false)
		if one.name == "title" and said ~= "" then reading.title = said end
		if one.name == "creator" then for name in said:gmatch("[^;]+") do reading.author_names[#reading.author_names + 1] = name:match("^%s*(.-)%s*$") end end
	end
	local notes, comments = {}, {}
	--: is(notes, Map(String, { part = Number, element = Element })); is(comments, Map(String, Element))
	for number, name in pairs({ [NOTES] = "footnote", [ENDNOTES] = "endnote" }) do
		for _, one in ipairs(children(part(number), name)) do notes[name .. (tags.find_attribute_by_local_name(one, "id") or "")] = { part = number, element = one } end
	end
	for _, one in ipairs(children(part(COMMENTS), "comment")) do comments[tags.find_attribute_by_local_name(one, "id") or ""] = one end

	local blocks_in = nil
	--: is(blocks_in, Optional(Function({ Number, Element, List(Block) }, {})))

	--: Open = { list = documents.ListBlock, id = String, level = Number, at = source.BlockPlace }
	-- What a paragraph says. list: in which one it is, and how deep
	--: Paragraph = { block = Block, list = Optional(String), level = Number, is_quote = Boolean }
	local function paragraph(number, element)
		--: is(number, Number); is(element, Element)
		--: returns(Paragraph)
		local text, own = parts[number] or "", source.create_text_builder(number, reading.mark_places)
		local properties = child(element, "pPr")
		local style = value_of(properties, "pStyle") or usual
		local looks_now, name, is_line = source.create_style_tracker(own), nil, false
		--: is(name, Optional(String))
		local fields, comment_from = {}, {}
		--: is(fields, List(Field)); is(comment_from, Map(String, Element)); 
		local begun = {}
		--: is(begun, Map(String, Number))

		local function end_field(field, from, to)
			--: is(field, Field); is(from, Number); is(to, Number)
			--: returns()
			local code = field.code:match("^%s*(.-)%s*$") or ""
			local kind, rest = code:match("^(%S*)%s*(.*)$")
			rest = rest or ""
			local function mark(one)
				--: is(one, Mark)
				--: returns()
				own.add_mark(one, field.from, field.inner_from, from, to)
			end
			local from_byte, to_byte = field.from_byte, own.get_byte_length()
			if kind == "HYPERLINK" then
				local anchor = rest:match('\\l%s+"([^"]*)"')
				local address = rest:match('^"([^"]*)"') or not anchor and rest:match("^(%S+)") or ""
				return mark({ discriminator = "link", start_byte = from_byte, end_byte = to_byte, destination = address .. (anchor and "#" .. anchor or ""), title = rest:match('\\o%s+"([^"]*)"') })
			end
			local cited = {}
			--: is(cited, List(documents.CitedSource))
			if kind == "CITATION" then
				cited[1] = { key = rest:match("^(%S+)") or "", prefix = rest:match('\\f%s+"([^"]*)"') or "", suffix = rest:match('\\s%s+"([^"]*)"') or (rest:match("\\p%s+(%S+)") and "p. " .. (rest:match("\\p%s+(%S+)") or "")) or "" }
				for key in rest:gmatch("\\m%s+(%S+)") do cited[#cited + 1] = { key = key, prefix = "", suffix = "" } end
			elseif code:find("CSL_CITATION", 1, true) then
				-- Zotero and Mendeley keep it as JSON.
				local top = schema.fields(json.parse(code:match("(%{.*%})") or "", 50)) or NONE
				for _, one in ipairs(schema.items(top.citationItems) or {}) do
					local item = schema.fields(one) or NONE
					local inner = schema.fields(item.itemData) or NONE
					local key, locator = inner["citation-key"] or inner.id or item.id, schema.text(item.locator)
					cited[#cited + 1] = { key = (type(key) == "string" or type(key) == "number") and tostring(key) or "?", prefix = schema.text(item.prefix) or "", suffix = (locator and "p. " .. locator or "") .. (schema.text(item.suffix) or "") }
				end
			end
			if #cited > 0 then return mark({ discriminator = "citation", start_byte = from_byte, end_byte = to_byte, cited_sources = cited }) end
			mark({ discriminator = "unknown", start_byte = from_byte, end_byte = to_byte, description = "field " .. (kind or "") })
		end

		-- How the text here has to be written: "" if it can't be, or where the properties of its run are and how it is in it.
		local function run_of(run, how)
			--: is(run, Element); is(how, String)
			--: returns(String)
			for _, field in ipairs(fields) do
				if field.is_result and not field.code:find("^%s*HYPERLINK") then return "field" end
			end
			local its = child(run, "rPr")
			return ("%s:%d:%d"):format(how, its and its.start_byte or run.inner_start_byte, its and its.end_byte or run.inner_start_byte)
		end

		local content = nil
		--: is(content, Optional(Function({ Element, Set(String) }, {})))
		local function run(element_)
			--: is(element_, Element)
			--: returns()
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
				local from_byte = own.get_byte_length()
				if one.name == "t" or one.name == "delText" then
					local is_hidden = false
					for _, field in ipairs(fields) do is_hidden = is_hidden or not field.is_result end
					if not is_hidden then
						for _, node in ipairs(one.child_nodes) do
							if node.discriminator == "text" then
								tags.decode_text_segments(text, node.start_byte, node.end_byte, false, function(said, from, to, is_exact) own.add_text(said, from, to, is_exact, run_of(element_, one.name)) end)
							else continue end
						end
					end
				elseif one.name == "tab" or one.name == "ptab" then own.add_text("\t", one.start_byte, one.end_byte, false, run_of(element_, "element"))
				elseif one.name == "br" or one.name == "cr" then
					if (tags.find_attribute_by_local_name(one, "type") or "") ~= "page" then own.add_text("\n", one.start_byte, one.end_byte, false, run_of(element_, "element")) end
				elseif one.name == "noBreakHyphen" then own.add_text("\226\128\145", one.start_byte, one.end_byte, false, run_of(element_, "element"))
				elseif one.name == "fldChar" then
					local kind, field = tags.find_attribute_by_local_name(one, "fldCharType"), fields[#fields]
					if kind == "begin" then fields[#fields + 1] = { code = "", is_result = false, from_byte = from_byte, from = element_.start_byte, inner_from = element_.end_byte }
					elseif kind == "separate" and field then field.is_result, field.from_byte, field.inner_from = true, from_byte, element_.end_byte
					elseif kind == "end" and field then
						table.remove(fields)
						end_field(field, element_.start_byte, element_.end_byte)
					end
				elseif one.name == "instrText" then
					local field = fields[#fields]
					if field then field.code = field.code .. tags.get_text_content(text, one, false) end
				elseif one.name == "footnoteReference" or one.name == "endnoteReference" then
					local note = notes[one.name:gsub("Reference$", "") .. (tags.find_attribute_by_local_name(one, "id") or "")]
					local go = blocks_in
					if note and go then
						local inner = {}
						--: is(inner, List(Block))
						go(note.part, note.element, inner)
						local mark = { discriminator = "footnote", start_byte = from_byte, end_byte = from_byte, blocks = inner }
						--: is(mark, Mark)
						own.add_mark(mark, element_.start_byte, element_.end_byte, element_.end_byte, element_.end_byte)
						reading.dependent_places[mark] = { { part_index = note.part, source_start_byte = note.element.start_byte, inner_start_byte = note.element.start_byte, inner_end_byte = note.element.end_byte, source_end_byte = note.element.end_byte } }
					end
				elseif one.name == "drawing" or one.name == "pict" or one.name == "object" then
					local address, said, is_rule = "", nil, false
					--: is(said, Optional(String))
					local function look(inner)
						--: is(inner, Element)
						--: returns()
						for _, other in ipairs(children(inner, nil)) do
							if other.name == "blip" or other.name == "imagedata" then address = links[tags.find_attribute_by_local_name(other, "embed") or tags.find_attribute_by_local_name(other, "id") or tags.find_attribute_by_local_name(other, "link") or ""] or address end
							if other.name == "docPr" then said = said or tags.find_attribute_by_local_name(other, "descr") end
							if tags.find_attribute_by_local_name(other, "hr") == "t" then is_rule = true end
							look(other)
						end
					end
					look(one)
					if is_rule then is_line = true
					elseif address == "" then own.add_mark({ discriminator = "unknown", start_byte = from_byte, end_byte = from_byte, description = one.name }, element_.start_byte, element_.end_byte, element_.end_byte, element_.end_byte)
					else
						own.add_text(said or "", one.start_byte, one.end_byte, false, "picture")
						own.add_mark({ discriminator = "image", start_byte = from_byte, end_byte = own.get_byte_length(), destination = address, title = nil }, element_.start_byte, element_.end_byte, element_.end_byte, element_.end_byte)
					end
				elseif one.name == "sym" then own.add_mark({ discriminator = "unknown", start_byte = from_byte, end_byte = from_byte, description = "a letter of the font " .. (tags.find_attribute_by_local_name(one, "font") or "") }, one.start_byte, one.end_byte, one.end_byte, one.end_byte) end
			end
		end

		content = function(inside, _)
			--: is(inside, Element)
			--: returns()
			local go = content
			for _, one in ipairs(children(inside, nil)) do
				local from_byte = own.get_byte_length()
				local function mark(what)
					--: is(what, Mark)
					--: returns()
					own.add_mark(what, one.start_byte, one.inner_start_byte, one.inner_end_byte, one.end_byte)
				end
				if one.name == "r" then run(one)
				elseif one.name == "hyperlink" then
					local anchor, address = tags.find_attribute_by_local_name(one, "anchor"), links[tags.find_attribute_by_local_name(one, "id") or ""] or ""
					if go then go(one, {}) end
					mark({ discriminator = "link", start_byte = from_byte, end_byte = own.get_byte_length(), destination = address .. (anchor and "#" .. anchor or ""), title = tags.find_attribute_by_local_name(one, "tooltip") })
				elseif one.name == "ins" or one.name == "moveTo" then
					if go then go(one, {}) end
					mark({ discriminator = "insertion", start_byte = from_byte, end_byte = own.get_byte_length(), author_name = tags.find_attribute_by_local_name(one, "author"), suggested_at_unix_seconds = dates.read(tags.find_attribute_by_local_name(one, "date") or "") })
				elseif one.name == "del" or one.name == "moveFrom" then
					if go then go(one, {}) end
					mark({ discriminator = "deletion", start_byte = from_byte, end_byte = own.get_byte_length(), author_name = tags.find_attribute_by_local_name(one, "author"), suggested_at_unix_seconds = dates.read(tags.find_attribute_by_local_name(one, "date") or "") })
				elseif one.name == "fldSimple" then
					local field = { code = tags.find_attribute_by_local_name(one, "instr") or "", is_result = true, from_byte = from_byte, from = one.start_byte, inner_from = one.inner_start_byte }
					--: is(field, Field)
					fields[#fields + 1] = field
					if go then go(one, {}) end
					table.remove(fields)
					end_field(field, one.inner_end_byte, one.end_byte)
				elseif one.name == "oMath" or one.name == "oMathPara" then
					own.add_text(tags.get_text_content(text, one, false), one.start_byte, one.end_byte, false, "formula")
					mark({ discriminator = "formula", start_byte = from_byte, end_byte = own.get_byte_length(), notation = "Office", source = text:sub(one.start_byte + 1, one.end_byte), is_display = one.name == "oMathPara" })
				elseif one.name == "commentRangeStart" then
					local id = tags.find_attribute_by_local_name(one, "id") or ""
					comment_from[id], begun[id] = one, from_byte
				elseif one.name == "commentRangeEnd" then
					local id = tags.find_attribute_by_local_name(one, "id") or ""
					local comment, start = comments[id], comment_from[id]
					if comment and start then
						local what = { discriminator = "comment", start_byte = begun[id] or from_byte, end_byte = from_byte, author_name = tags.find_attribute_by_local_name(comment, "author"), text = tags.get_text_content(parts[COMMENTS] or "", comment, false) }
						--: is(what, Mark)
						own.add_mark(what, start.start_byte, start.end_byte, one.start_byte, one.end_byte)
						local places = { { part_index = COMMENTS, source_start_byte = comment.start_byte, inner_start_byte = comment.start_byte, inner_end_byte = comment.end_byte, source_end_byte = comment.end_byte } }
						--: is(places, List(source.MarkPlace))
						for _, other in ipairs(children(inside, "r")) do
							local reference = child(other, "commentReference")
							if reference and tags.find_attribute_by_local_name(reference, "id") == id then places[#places + 1] = { part_index = number, source_start_byte = other.start_byte, inner_start_byte = other.start_byte, inner_end_byte = other.end_byte, source_end_byte = other.end_byte } end
						end
						reading.dependent_places[what] = places
					end
				elseif one.name == "bookmarkStart" then
					local own_name, ids = tags.find_attribute_by_local_name(one, "name"), reading.id_positions[number] or {}
					name = name or own_name
					if own_name then ids[own_name] = one.start_byte end
					reading.id_positions[number] = ids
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
			if field then own.marks[#own.marks + 1] = { discriminator = "unknown", start_byte = field.from_byte, end_byte = own.get_byte_length(), description = "field " .. (field.code:match("%S+") or "") } end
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
		if is_line and own.get_byte_length() == 0 then return { block = { discriminator = "thematic break" }, list = nil, level = 0, is_quote = false } end
		local block = { discriminator = "paragraph", text = own.get_text(), marks = own.marks }
		--: is(block, TextBlock)
		if heading then block = { discriminator = "heading", text = own.get_text(), marks = own.marks, level = heading, name = name }
		elseif style_name == "source code" or style_name == "html preformatted" or style_name == "preformatted text" or style_name == "code" then
			-- All of it is code already.
			local marks = {}
			--: is(marks, List(Mark))
			for _, one in ipairs(own.marks) do if one.discriminator == "code" then continue else marks[#marks + 1] = one end end
			block = { discriminator = "code", text = own.get_text(), marks = marks, language = nil }
		end
		reading.text_places[block] = own.create_text_place("text", not element.is_single_tag and element.inner_end_byte or nil, "")
		local is_quote = style_name == "block text" or style_name == "quote" or style_name == "intense quote" or style_name == "quotations" or style_name == "block quotation"
		return { block = block, list = list, level = list_level or 0, is_quote = is_quote }
	end

	blocks_in = function(number, element, out)
		--: is(number, Number); is(element, Element); is(out, List(Block))
		--: returns()
		-- The lists that are open, from the outermost.
		local open = {}
		--: is(open, List(Open))
		-- Where the quote is that goes on.
		local quote = nil --: is(quote, Optional(Number))
		local function one_by_one(inside)
			--: is(inside, Element)
			--: returns()
			for _, one in ipairs(children(inside, nil)) do
				local at = { part_index = number, source_start_byte = one.start_byte, source_end_byte = one.end_byte, line_prefix = "" }
				--: is(at, source.BlockPlace)
				if one.name == "p" then
					local own = paragraph(number, one)
					local id = own.list
					reading.block_places[own.block] = at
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
							local list = { discriminator = "list", items = {}, is_ordered = kind ~= nil and kind.is_numbered, first_item_number = kind and kind.first or 1 }
							--: is(list, documents.ListBlock)
							local above = last and last.list.items[#last.list.items]
							if above then above.blocks[#above.blocks + 1] = list else out[#out + 1] = list end
							local whole = { part_index = number, source_start_byte = one.start_byte, source_end_byte = one.end_byte, line_prefix = "" }
							--: is(whole, source.BlockPlace)
							reading.block_places[list] = whole
							local new = { list = list, id = id, level = own.level, at = whole } --: is(new, Open)
							local place = #open + 1
							open[place] = new
							last = open[place]
						end
						for _, each in ipairs(open) do each.at.source_end_byte = one.end_byte end
						last.list.items[#last.list.items + 1] = { blocks = { own.block }, is_checked = nil }
					else
						open = {}
						if own.is_quote then
							local known = quote and out[quote]
							if known and known.discriminator == "quote" then
								local whole = reading.block_places[known]
								if whole then whole.source_end_byte = one.end_byte end
								known.blocks[#known.blocks + 1] = own.block
							else
								local new = { discriminator = "quote", blocks = { own.block } } --: is(new, documents.QuoteBlock)
								local whole = { part_index = number, source_start_byte = one.start_byte, source_end_byte = one.end_byte, line_prefix = "" } --: is(whole, source.BlockPlace)
								quote = #out + 1
								out[quote], reading.block_places[new] = new, whole
							end
						else
							quote = nil
							out[#out + 1] = own.block
						end
					end
				elseif one.name == "tbl" then
					open, quote = {}, nil
					local rows = {}
					--: is(rows, List(List(documents.DocumentTableCell)))
					local covering = {}
					--: is(covering, Map(Number, documents.DocumentTableCell))
					local function rows_in(table_)
						--: is(table_, Element)
						--: returns()
						for _, row in ipairs(children(table_, nil)) do
							if row.name == "tr" then
								local cells, is_heading, column = {}, is_on(child(row, "trPr"), "tblHeader"), 0
								--: is(cells, List(documents.DocumentTableCell))
								for _, cell in ipairs(children(row, nil)) do
									local inner_cell = cell.name == "sdt" and child(cell, "sdtContent")
									cell = inner_cell and child(inner_cell, "tc") or cell
									if cell.name == "tc" then
										local its = child(cell, "tcPr")
										local width = tonumber(value_of(its, "gridSpan") or "") or 1
										local merge = its and child(its, "vMerge")
										local above = covering[column]
										if merge and (tags.find_attribute_by_local_name(merge, "val") or "continue") == "continue" and above then above.row_span = above.row_span + 1
										else
											local inner = {}
											--: is(inner, List(Block))
											local go = blocks_in
											if go then go(number, cell, inner) end
											local own = { blocks = inner, is_header = is_heading, column_span = width, row_span = 1 }
											--: is(own, documents.DocumentTableCell)
											cells[#cells + 1], covering[column] = own, own
										end
										column = column + width
									end
								end
								rows[#rows + 1] = cells
							elseif row.name == "sdt" or row.name == "sdtContent" then rows_in(row) end
						end
					end
					rows_in(one)
					local block = { discriminator = "table", rows = rows }
					--: is(block, Block)
					out[#out + 1] = block
					reading.block_places[block] = at
				elseif one.name == "sdt" then
					local inner = child(one, "sdtContent")
					if inner then one_by_one(inner) end
				elseif one.name == "ins" or one.name == "customXml" then one_by_one(one)
				elseif one.name == "altChunk" then out[#out + 1] = { discriminator = "unknown", description = "an embedded document" } end
			end
		end
		one_by_one(element)
	end
	local body = child(part(BODY), "body")
	if not body then return nil, "it has no document body" end
	reading.start_place = { part_index = BODY, source_start_byte = body.inner_start_byte, source_end_byte = body.inner_start_byte, line_prefix = "" }
	local go = blocks_in
	if go then go(BODY, body, reading.blocks) end
	return reading, nil
end

-- Writing

local function plain(text)
	--: is(text, String)
	--: returns(String)
	-- XML can't hold the others at all.
	return tags.escape_text((text:gsub("[%z\1-\8\11\12\14-\31]", "")))
end
-- The inside of a <w:t>, which it leaves for line breaks and tabs.
local function in_text(text, name)
	--: is(text, String); is(name, String)
	--: returns(String)
	return (plain(text):gsub("[\n\t]", function(one) return "</w:" .. name .. "><w:" .. (one == "\n" and "br" or "tab") .. "/><w:" .. name .. ' xml:space="preserve">' end))
end
local function in_run(text)
	--: is(text, String)
	--: returns(String)
	return '<w:t xml:space="preserve">' .. in_text(text, "t") .. "</w:t>"
end

-- The properties of a run with one more look, or without one.
local function properties_with(old, look, is_wanted)
	--: is(old, String); is(look, String); is(is_wanted, Boolean)
	--: returns(String)
	local tree = old ~= "" and tags.parse(old, false, false) or nil
	local element = tree and children(tree, nil)[1]
	local list, gone = {}, " " .. (SAYS[look] or "") .. " "
	--: is(list, List({ order = Number, text = String }))
	for i, one in ipairs(element and children(element, nil) or {}) do
		if not gone:find(" " .. one.name .. " ", 1, true) then list[#list + 1] = { order = (ORDER[one.name] or 100) + i / 1000, text = old:sub(one.start_byte + 1, one.end_byte) } end
	end
	if is_wanted then list[#list + 1] = { order = ORDER[(SAYS[look] or ""):match("%S+") or ""] or 100, text = WRITTEN[look] or "" } end
	table.sort(list, function(a, b) return a.order < b.order end)
	local texts = {}
	--: is(texts, List(String))
	for i, one in ipairs(list) do texts[i] = one.text end
	return #texts > 0 and "<w:rPr>" .. table.concat(texts) .. "</w:rPr>" or ""
end

--: Range = { part = Number, from = Number, to = Number, how = String, properties = String }
-- The parts of the source that a passage comes from, one for each stretch of a run; nil if something in it can't be split.
local function ranges_of(parts, place, from_byte, to_byte)
	--: is(parts, List(String)); is(place, source.TextPlace); is(from_byte, Number); is(to_byte, Number)
	--: returns(Optional(List(Range)))
	local ranges, last_run = {}, ""
	--: is(ranges, List(Range))
	for _, piece in ipairs(source.list_source_segments(place, from_byte, to_byte)) do
		local how, from, to = piece.segment_context:match("^(%a+):(%d+):(%d+)$")
		if not how or not from or not to then return nil end
		local last = ranges[#ranges]
		if last and last_run == piece.segment_context and last.to == piece.source_start_byte then last.to = piece.source_end_byte
		else ranges[#ranges + 1] = { part = piece.part_index, from = piece.source_start_byte, to = piece.source_end_byte, how = how, properties = (parts[piece.part_index] or ""):sub((tonumber(from) or 0) + 1, tonumber(to) or 0) } end
		last_run = piece.segment_context
	end
	return ranges
end
-- What ends the run at a place in it, and what begins it again.
local function ends(range)
	--: is(range, Range)
	--: returns(String)
	return range.how == "element" and "</w:r>" or "</w:" .. range.how .. "></w:r>"
end
local function begins(range, properties)
	--: is(range, Range); is(properties, String)
	--: returns(String)
	return "<w:r>" .. properties .. (range.how == "element" and "" or "<w:" .. range.how .. ' xml:space="preserve">')
end

local function free_number(parts, pattern)
	--: is(parts, List(String)); is(pattern, String)
	--: returns(Number)
	local most = 0
	for number = BODY, COMMENTS do for one in (parts[number] or ""):gmatch(pattern) do if type(one) == "string" then most = math.max(most, tonumber(one) or 0) end end end
	return most + 1
end
local function person(by, at_unix_seconds)
	--: is(by, Optional(String)); is(at_unix_seconds, Optional(Number))
	--: returns(String)
	return ' w:author="' .. plain(by or "") .. '"' .. (at_unix_seconds and ' w:date="' .. dates.write(at_unix_seconds) .. '"' or "")
end

-- Puts something around a passage that can hold runs. opening, closing: around it. is_deleted: whether its text is written as one that is deleted
local function wrapped(parts, place, from_byte, to_byte, opening, closing, is_deleted, last_closing)
	--: is(parts, List(String)); is(place, source.TextPlace); is(from_byte, Number); is(to_byte, Number); is(opening, String); is(closing, String); is(is_deleted, Boolean); is(last_closing, String)
	--: returns(Optional(List(Edit)), Optional(String))
	local ranges, edits = ranges_of(parts, place, from_byte, to_byte), {}
	--: is(edits, List(Edit))
	if not ranges or #ranges == 0 then return nil, "a part of this is calculated, or isn't text" end
	for i, range in ipairs(ranges) do
		if range.how == "delText" then return nil, "a part of this is deleted already" end
		local text = (parts[range.part] or ""):sub(range.from + 1, range.to)
		local inner = begins(range, range.properties) .. text .. ends(range)
		if is_deleted and range.how == "t" then inner = "<w:r>" .. range.properties .. '<w:delText xml:space="preserve">' .. text .. "</w:delText></w:r>" end
		edits[#edits + 1] = { part_index = range.part, source_start_byte = range.from, source_end_byte = range.to, text = ends(range) .. opening .. inner .. closing .. (i == #ranges and last_closing or "") .. begins(range, range.properties), syntax_context = "run" }
	end
	return edits, nil
end

-- Puts runs or the like at a place in a text.
local function put_at(parts, place, at_byte, text)
	--: is(parts, List(String)); is(place, source.TextPlace); is(at_byte, Number); is(text, String)
	--: returns(Optional(List(Edit)), Optional(String))
	local at, piece = source.find_source_position(place, at_byte)
	if not at or not piece then
		local empty_at = place.insertion_byte
		if not empty_at or #place.source_segments > 0 then return nil, "nothing can be inserted there" end
		return { { part_index = place.part_index, source_start_byte = empty_at, source_end_byte = empty_at, text = text, syntax_context = "run" } }, nil
	end
	local how, from, to = piece.segment_context:match("^(%a+):(%d+):(%d+)$")
	if not how or not from or not to then return nil, "nothing can be inserted there, because the text is calculated" end
	local range = { part = piece.part_index, from = at, to = at, how = how, properties = (parts[piece.part_index] or ""):sub((tonumber(from) or 0) + 1, tonumber(to) or 0) }
	--: is(range, Range)
	return { { part_index = piece.part_index, source_start_byte = at, source_end_byte = at, text = ends(range) .. text .. begins(range, range.properties), syntax_context = "run" } }, nil
end

local function style_named(parts, name)
	--: is(parts, List(String)); is(name, String)
	--: returns(Optional(String))
	local tree = tags.parse(parts[STYLES] or "", false, false)
	local top = tree and children(tree, nil)[1]
	for _, one in ipairs(top and children(top, "style") or {}) do
		if (value_of(one, "name") or ""):lower() == name then return tags.find_attribute_by_local_name(one, "styleId") end
	end
	return nil
end

local function runs_of(block)
	--: is(block, TextBlock)
	--: returns(Optional(String), Optional(String))
	local cuts, seen = {}, {}
	--: is(cuts, List(Number)); is(seen, Set(Number))
	local function cut(at)
		--: is(at, Number)
		--: returns()
		if not seen[at] then
			seen[at] = true
			cuts[#cuts + 1] = at
		end
	end
	cut(0)
	cut(#block.text)
	for _, mark in ipairs(block.marks) do
		cut(mark.start_byte)
		cut(mark.end_byte)
		if mark.discriminator ~= "style" and mark.discriminator ~= "code" and mark.discriminator ~= "link" then return nil, documents.get_type_label(mark.discriminator) .. ": this can only be added once the text is there" end
	end
	table.sort(cuts)
	local out = {}
	--: is(out, List(String))
	for i = 1, #cuts - 1 do
		local from, to = cuts[i] or 0, cuts[i + 1] or 0
		local properties, address = "", nil
		--: is(address, Optional(String))
		for _, mark in ipairs(block.marks) do
			if mark.start_byte <= from and mark.end_byte >= to then
				if mark.discriminator == "style" then properties = properties_with(properties, mark.text_style, true) elseif mark.discriminator == "code" then properties = properties_with(properties, "code", true) elseif mark.discriminator == "link" then address = mark.destination else continue end
			end
		end
		local run = "<w:r>" .. properties .. in_run(block.text:sub(from + 1, to)) .. "</w:r>"
		out[#out + 1] = address and '<w:fldSimple w:instr=" HYPERLINK &quot;' .. plain(address:gsub('"', "%%22")) .. '&quot; ">' .. run .. "</w:fldSimple>" or run
	end
	return table.concat(out), nil
end

local function blocks_written(parts, blocks, properties)
	--: is(parts, List(String)); is(blocks, List(Block)); is(properties, String)
	--: returns(Optional(String), Optional(String))
	local out = {}
	--: is(out, List(String))
	for _, block in ipairs(blocks) do
		local own = documents.text_block_from_block(block)
		if own then
			local text, why = runs_of(own)
			if not text then return nil, why end
			local its = properties
			if own.discriminator == "heading" then
				local id = style_named(parts, "heading " .. own.level)
				its = (id and '<w:pStyle w:val="' .. plain(id) .. '"/>' or "") .. '<w:outlineLvl w:val="' .. own.level - 1 .. '"/>'
			elseif own.discriminator == "code" then
				local id = style_named(parts, "source code") or style_named(parts, "html preformatted") or style_named(parts, "preformatted text")
				if not id then return nil, "this document has no style for code" end
				its = '<w:pStyle w:val="' .. plain(id) .. '"/>'
			else its = properties end
			out[#out + 1] = "<w:p>" .. (its ~= "" and "<w:pPr>" .. its .. "</w:pPr>" or "") .. text .. "</w:p>"
		elseif block.discriminator == "quote" then
			local id = style_named(parts, "quote") or style_named(parts, "block text") or style_named(parts, "quotations")
			if not id then return nil, "this document has no style for quotes" end
			local text, why = blocks_written(parts, block.blocks, '<w:pStyle w:val="' .. plain(id) .. '"/>')
			if not text then return nil, why end
			out[#out + 1] = text
		elseif block.discriminator == "table" then
			local columns = 0
			for _, row in ipairs(block.rows) do columns = math.max(columns, #row) end
			out[#out + 1] = '<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/></w:tblPr><w:tblGrid>' .. ('<w:gridCol w:w="2400"/>'):rep(columns) .. "</w:tblGrid>"
			for _, row in ipairs(block.rows) do
				local first = row[1]
				out[#out + 1] = "<w:tr>" .. (first and first.is_header and "<w:trPr><w:tblHeader/></w:trPr>" or "")
				for _, cell in ipairs(row) do
					if cell.row_span > 1 then return nil, "a cell over several rows isn't written here" end
					local text, why = blocks_written(parts, cell.blocks, "")
					if not text then return nil, why end
					out[#out + 1] = "<w:tc><w:tcPr>" .. (cell.column_span > 1 and '<w:gridSpan w:val="' .. cell.column_span .. '"/>' or "") .. "</w:tcPr>" .. (text ~= "" and text or "<w:p></w:p>") .. "</w:tc>"
				end
				out[#out + 1] = "</w:tr>"
			end
			out[#out + 1] = "</w:tbl>"
		elseif block.discriminator == "list" then
			-- One that the document has already, as each has its own numbers.
			local tree, reading = tags.parse(parts[NUMBERING] or "", false, false), nil
			--: is(reading, Optional(String))
			local top = tree and children(tree, nil)[1]
			for _, one in ipairs(top and children(top, "num") or {}) do
				for _, other in ipairs(top and children(top, "abstractNum") or {}) do
					local level = child(other, "lvl")
					if tags.find_attribute_by_local_name(other, "abstractNumId") == value_of(one, "abstractNumId") and level and ((value_of(level, "numFmt") or "") == "decimal") == block.is_ordered then reading = tags.find_attribute_by_local_name(one, "numId") end
				end
			end
			if not reading then return nil, "this document has no such list whose signs could be used" end
			for _, item in ipairs(block.items) do
				if #item.blocks ~= 1 or item.is_checked ~= nil then return nil, "only items with one paragraph are written here" end
				local text, why = blocks_written(parts, item.blocks, '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="' .. plain(reading) .. '"/></w:numPr>')
				if not text then return nil, why end
				out[#out + 1] = text
			end
		else return nil, documents.get_type_label(block.discriminator) .. ": this isn't written here" end
	end
	return table.concat(out), nil
end

-- What says that a part is there, if it wasn't.
local function introduced(parts, number, edits)
	--: is(parts, List(String)); is(number, Number); is(edits, List(Edit))
	--: returns()
	local kind, links, types = KINDS[number] or "", parts[LINKS] or "", parts[TYPES] or ""
	if links:find("/" .. kind .. '"', 1, true) then return end
	local ends_at, types_at = links:find("</[%w:]*Relationships>"), types:find("</[%w:]*Types>")
	if not ends_at or not types_at then return end
	edits[#edits + 1] = { part_index = LINKS, source_start_byte = ends_at - 1, source_end_byte = ends_at - 1, text = '<Relationship Id="rIdOur' .. kind .. '" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/' .. kind .. '" Target="' .. kind .. '.xml"/>' }
	edits[#edits + 1] = { part_index = TYPES, source_start_byte = types_at - 1, source_end_byte = types_at - 1, text = '<Override PartName="/word/' .. kind .. '.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.' .. kind .. '+xml"/>' }
end

local function language_of()
	--: returns(source.DocumentSyntax)
	local held = {}
	--: is(held, List(List(String)))
	local own = { parse = function(parts)
		held[1] = parts
		return read(parts)
	end, escape_text = function(text, _, piece)
		local how = piece.segment_context:match("^(%a+):")
		if not how then return nil, piece.segment_context == "field" and "a program calculates this text" or "this can only be changed as a whole: take the " .. piece.segment_context .. " away and add another" end
		if how == "element" and piece.is_exact == false then return text ~= "" and in_run(text) or "", nil end
		return in_text(text, how), nil
	end, escape_first_text = function(text) return "<w:r>" .. in_run(text) .. "</w:r>", nil end, create_mark_edits = function(parts, _, place, mark)
		local from_byte, to_byte = mark.start_byte, mark.end_byte
		if mark.discriminator == "style" or mark.discriminator == "code" then
			local look = mark.discriminator == "style" and mark.text_style or "code"
			local ranges, edits = ranges_of(parts, place, from_byte, to_byte), {}
			--: is(edits, List(Edit))
			if not ranges or #ranges == 0 then return nil, "a part of this is calculated, or isn't text" end
			for _, range in ipairs(ranges) do
				edits[#edits + 1] = { part_index = range.part, source_start_byte = range.from, source_end_byte = range.from, text = ends(range) .. begins(range, properties_with(range.properties, look, true)), syntax_context = "run" }
				edits[#edits + 1] = { part_index = range.part, source_start_byte = range.to, source_end_byte = range.to, text = ends(range) .. begins(range, range.properties), syntax_context = "run" }
			end
			return edits, nil
		elseif mark.discriminator == "link" then return wrapped(parts, place, from_byte, to_byte, '<w:fldSimple w:instr=" HYPERLINK &quot;' .. plain(mark.destination:gsub('"', "%%22")) .. '&quot; ">', "</w:fldSimple>", false, "")
		elseif mark.discriminator == "insertion" then return wrapped(parts, place, from_byte, to_byte, '<w:ins w:id="' .. free_number(parts, 'w:id="(%d+)"') .. '"' .. person(mark.author_name, mark.suggested_at_unix_seconds) .. ">", "</w:ins>", false, "")
		elseif mark.discriminator == "deletion" then return wrapped(parts, place, from_byte, to_byte, '<w:del w:id="' .. free_number(parts, 'w:id="(%d+)"') .. '"' .. person(mark.author_name, mark.suggested_at_unix_seconds) .. ">", "</w:del>", true, "")
		elseif mark.discriminator == "footnote" then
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
			edits[#edits + 1] = { part_index = NOTES, source_start_byte = ends_at - 1, source_end_byte = ends_at - 1, text = '<w:footnote w:id="' .. number .. '">' .. text .. "</w:footnote>" }
			introduced(parts, NOTES, edits)
			return edits, nil
		elseif mark.discriminator == "comment" then
			if from_byte == to_byte then return nil, "a comment here is on a text, and not only at a place" end
			local number = free_number(parts, 'w:id="(%d+)"')
			local edits, why = put_at(parts, place, from_byte, '<w:commentRangeStart w:id="' .. number .. '"/>')
			local after = put_at(parts, place, to_byte, '<w:commentRangeEnd w:id="' .. number .. '"/><w:r><w:commentReference w:id="' .. number .. '"/></w:r>')
			local ends_at = (parts[COMMENTS] or ""):find("</w:comments>", 1, true)
			if not edits or not after or not ends_at then return nil, why or "a comment can't be put there" end
			for _, one in ipairs(after) do edits[#edits + 1] = one end
			local added = { part_index = COMMENTS, source_start_byte = ends_at - 1, source_end_byte = ends_at - 1, text = '<w:comment w:id="' .. number .. '"' .. person(mark.author_name, nil) .. "><w:p><w:r>" .. in_run(mark.text) .. "</w:r></w:p></w:comment>" }
			--: is(added, Edit)
			edits[#edits + 1] = added
			introduced(parts, COMMENTS, edits)
			return edits, nil
		elseif mark.discriminator == "formula" then
			if mark.notation ~= "Office" then return nil, "Word has its own notation for formulas" end
			return put_at(parts, place, from_byte, mark.source)
		else return nil, documents.get_type_label(mark.discriminator) .. ": this can't be added here" end
	end, create_unmark_edits = function(parts, block, place, mark, reading, has_text_kept)
		if mark.discriminator == "style" or mark.discriminator == "code" then
			local look = mark.discriminator == "style" and mark.text_style or "code"
			local ranges, edits = ranges_of(parts, place, mark.start_byte, mark.end_byte), {}
			--: is(edits, List(Edit))
			if not ranges or #ranges == 0 then return nil, "a part of this is calculated, or isn't text" end
			for _, range in ipairs(ranges) do
				if range.properties == "" then return nil, "this look comes from the style of the paragraph" end
				edits[#edits + 1] = { part_index = range.part, source_start_byte = range.from, source_end_byte = range.from, text = ends(range) .. begins(range, properties_with(range.properties, look, false)), syntax_context = "run" }
				edits[#edits + 1] = { part_index = range.part, source_start_byte = range.to, source_end_byte = range.to, text = ends(range) .. begins(range, range.properties), syntax_context = "run" }
			end
			return edits, nil
		end
		local at = reading.mark_places[mark]
		if mark.discriminator == "image" and at and has_text_kept then
			return { { part_index = at.part_index, source_start_byte = at.source_start_byte, source_end_byte = at.source_end_byte, text = "<w:r>" .. in_run(block.text:sub(mark.start_byte + 1, mark.end_byte)) .. "</w:r>" } }, nil
		end
		local edits, why = source.create_unwrapping_edits(parts, block, place, mark, reading, has_text_kept)
		if not edits then return nil, why end
		local is_deletion = mark.discriminator == "deletion"
		if is_deletion and at and has_text_kept then
			-- What isn't deleted any more is a usual text.
			local text, from = parts[at.part_index] or "", at.inner_start_byte + 1
			while true do
				local first, last, slash = text:find("<(/?)w:delText", from)
				if not first or not last or first > at.inner_end_byte then break end
				edits[#edits + 1] = { part_index = at.part_index, source_start_byte = first - 1, source_end_byte = last, text = "<" .. (slash or "") .. "w:t" }
				from = last + 1
			end
		end
		return edits, nil
	end, serialize_blocks = function(blocks, _)
		return blocks_written(held[1] or {}, blocks, "")
	end, create_suggestion_edits = function(parts, _, place, new, suggestion)
		local who, number = person(suggestion.author_name, suggestion.suggested_at_unix_seconds), free_number(parts, 'w:id="(%d+)"')
		local function inserted(properties)
			--: is(properties, String)
			--: returns(String)
			return new.replacement_text ~= "" and '<w:ins w:id="' .. number + 1 .. '"' .. who .. "><w:r>" .. properties .. in_run(new.replacement_text) .. "</w:r></w:ins>" or ""
		end
		if new.start_byte == new.end_byte then
			local _, piece = source.find_source_position(place, new.start_byte)
			local from, to = (piece and piece.segment_context or ""):match("^%a+:(%d+):(%d+)$")
			return put_at(parts, place, new.start_byte, inserted(piece and from and to and (parts[piece.part_index] or ""):sub((tonumber(from) or 0) + 1, tonumber(to) or 0) or ""))
		end
		local ranges = ranges_of(parts, place, new.start_byte, new.end_byte)
		local first = ranges and ranges[1]
		return wrapped(parts, place, new.start_byte, new.end_byte, '<w:del w:id="' .. number .. '"' .. who .. ">", "</w:del>", true, inserted(first and first.properties or ""))
	end, complete_edits = function(parts, edits)
		-- Without this, Word leaves out spaces at both ends of what is in the tag.
		local all, done = {}, {}
		--: is(all, List(Edit)); is(done, Map(Number, Set(Number)))
		for i, edit in ipairs(edits) do
			all[i] = edit
			local text = parts[edit.part_index] or ""
			if edit.syntax_context then
				local open = edit.source_start_byte
				while open > 0 and text:sub(open, open) ~= "<" do open = open - 1 end
				local close = text:match("^<w:t()>", open)
				local seen = done[edit.part_index] or {}
				if close and not seen[close] then
					seen[close] = true
					done[edit.part_index] = seen
					all[#all + 1] = { part_index = edit.part_index, source_start_byte = close - 1, source_end_byte = close - 1, text = ' xml:space="preserve"' }
				end
			end
		end
		return all
	end }
	--: is(own, source.DocumentSyntax)
	return own
end

function M.reader(tools)
	--: is(tools, zips.ZipFormatDependencies)
	--: returns(documents.DocumentReader)
	return { supported_formats = { M.FORMAT }, read_document = function(original, told)
		--: is(original, documents.SerializedDocument)
		--: is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		local steps = results.create_operation_sequence()
		steps.set_current_operation(archives.open(tools, original.content, function(opened)
			if opened.discriminator ~= "done" then return told(opened) end
			local archive = opened.value
			local paths, parts = { [LINKS] = "", [TYPES] = "[Content_Types].xml" }, {}
			--: is(paths, Map(Number, String)); is(parts, List(String))
			local function whole(document_path)
				--: is(document_path, String)
				--: returns()
				local folder = document_path:match("^(.*/)") or ""
				local function finish()
					local language, none = language_of(), {}
					--: is(none, List(results.DataLoss))
					local worked, read_or_why = pcall(function()
						local own, trouble = language.parse(parts)
						return { reading = own, why = trouble }
					end)
					if not worked then return told(results.failed("it isn't a readable Word document: " .. read_or_why)) end
					local got = read_or_why.reading
					if not got then return told(results.failed("it isn't a readable Word document: " .. (read_or_why.why or ""))) end
					local function packing(of)
						--: is(of, archives.Archive)
						--: returns(source.PackParts)
						return function(new_parts, changed, heard)
							--: is(new_parts, List(String)); is(changed, Set(Number)); is(heard, results.ResultCallback(String))
							local files = {}
							--: is(files, Map(String, String))
							-- All that is other than in the archive that was opened, as one change follows the other.
							for number, text in ipairs(new_parts) do
								if text ~= parts[number] then files[paths[number] or folder .. (KINDS[number] or "") .. ".xml"] = text end
							end
							return of.write(files, heard)
						end
					end
					local own_pack = packing(archive)
					told(results.success_with_data_losses(source.create_document(tools, M.FORMAT, language, { content = original.content, part_texts = parts, parsed_document = got, pack_parts = own_pack, is_text = false, add_format_functions = function(document, its)
						document.link_targets = source.find_link_targets(its, source.resolve_fragment)
						document.read_embedded_image = function(picture, heard)
							local address = picture.destination:gsub("^/", "")
							return archive.read(archive.files[folder .. address] and folder .. address or address, heard)
						end
					end }), none))
				end
				local function read_next(number)
					--: is(number, Number)
					--: returns()
					if number > TYPES then return finish() end
					local path = paths[number]
					local usual = EMPTY[number] or "<none></none>"
					if not path or not archive.files[path] then
						if number == BODY then return told(results.failed("it has no document body")) end
						parts[number] = usual
						return read_next(number + 1)
					end
					steps.set_current_operation(archive.read(path, function(text)
						if text.discriminator ~= "done" then return told(text) end
						parts[number] = text.value
						if number == LINKS then
							local tree = tags.parse(text.value, false, false)
							local top = tree and children(tree, nil)[1]
							for _, one in ipairs(top and children(top, nil) or {}) do
								local kind, target = (tags.find_attribute_by_local_name(one, "Type") or ""):match("([^/]+)$"), tags.find_attribute_by_local_name(one, "Target") or ""
								for which, name in pairs(KINDS) do if name == kind then paths[which] = target:find("^/") and target:sub(2) or folder .. target end end
							end
						end
						read_next(number + 1)
					end))
				end
				-- What belongs to it is known first.
				paths[BODY], paths[LINKS], paths[ABOUT] = document_path, folder .. "_rels/" .. (document_path:match("[^/]*$") or "") .. ".rels", "docProps/core.xml"
				if not archive.files[paths[LINKS] or ""] then return read_next(BODY) end
				steps.set_current_operation(archive.read(paths[LINKS] or "", function(text)
					if text.discriminator ~= "done" then return told(text) end
					local tree = tags.parse(text.value, false, false)
					local top = tree and children(tree, nil)[1]
					for _, one in ipairs(top and children(top, nil) or {}) do
						local kind, target = (tags.find_attribute_by_local_name(one, "Type") or ""):match("([^/]+)$"), tags.find_attribute_by_local_name(one, "Target") or ""
						for which, name in pairs(KINDS) do if name == kind then paths[which] = target:find("^/") and target:sub(2) or folder .. target end end
					end
					read_next(BODY)
				end))
			end
			steps.set_current_operation(archive.read("_rels/.rels", function(text)
				if text.discriminator ~= "done" then return told(results.failed("it isn't a Word document")) end
				local tree = tags.parse(text.value, false, false)
				local top = tree and children(tree, nil)[1]
				for _, one in ipairs(top and children(top, nil) or {}) do
					if (tags.find_attribute_by_local_name(one, "Type") or ""):find("/officeDocument$") then return whole(((tags.find_attribute_by_local_name(one, "Target") or ""):gsub("^/", ""))) end
				end
				told(results.failed("it isn't a Word document"))
			end))
		end))
		return steps.operation
	end }
end

return M
