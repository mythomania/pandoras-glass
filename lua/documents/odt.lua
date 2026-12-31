-- The documents of LibreOffice and others (OpenDocument 1.3, part 3), which are only read. libreoffice.lua and pandoc.lua write them.
--
--   odt.reader(tools) -> a Reader. tools: those of files.formats.zip. odt.FORMAT
--
-- What a program calculates, such as a table of contents or a page number, is in the text. A text in a frame comes after the paragraph that has the frame. Headers, footers, drawings and charts aren't told, but the
-- picture of a chart that is in the file is.
local archives = require("documents.archive")
local dates = require("documents.timestamps")
local documents = require("documents.document")
local percent = require("web.percent_encoding")
local results = require("results")
local source = require("documents.source_mapped_document")
local tags = require("documents.source_mapped_xml")
local zips = require("files.formats.zip")

local M = {}

--: local Block = documents.DocumentBlock
--: local Element = tags.SourceElement
--: local Reading = source.ParsedDocument
-- Of a style: what it says itself. looks: true or false for each look that it says something of; is_named: a person can choose it, instead of being made by a program for how one text looks.
--: Style = { name = String, above = Optional(String), is_named = Boolean, looks = Map(String, Boolean), list = Optional(String), level = Optional(Number) }
--: Level = { is_numbered = Boolean, first = Number }
--: Changed = { is_deletion = Boolean, by = Optional(String), at_unix_seconds = Optional(Number), element = Element }
-- What is read: content.xml, styles.xml and meta.xml; objects: content.xml of each object in it, by its folder
--: Parts = { content = String, styles = Optional(String), about = Optional(String), objects = Map(String, String) }

M.FORMAT = { name = "OpenDocument text (odt)", file_extension = "odt" } --: is(M.FORMAT, documents.DocumentFormat)

-- What a cell or a row can be repeated: spreadsheets fill the rest of a sheet with it.
local MOST_REPEATED = 200
local MOST_ABOVE = 20
local QUOTES = { quotations = true, quote = true, ["block text"] = true, ["block quotation"] = true } --: is(QUOTES, Set(String))
local CODES = { ["preformatted text"] = true, ["source code"] = true, ["html preformatted"] = true } --: is(CODES, Set(String))
-- Their looks come with what they are.
local PLAIN = { ["internet link"] = true, ["visited internet link"] = true, ["footnote symbol"] = true, ["footnote anchor"] = true, ["endnote symbol"] = true, ["endnote anchor"] = true, ["index link"] = true } --: is(PLAIN, Set(String))
-- Elements that aren't a part of the text where they are.
local APART = { ["tracked-changes"] = true, ["sequence-decls"] = true, ["variable-decls"] = true, ["user-field-decls"] = true, forms = true, number = true, ["annotation-end"] = true, ["ruby-text"] = true, title = true, desc = true,
	["soft-page-break"] = true, ["event-listeners"] = true, ["bookmark-end"] = true, ["reference-mark-end"] = true, ["dde-connection-decls"] = true, ["alphabetical-index-auto-mark-file"] = true } --: is(APART, Set(String))

local child, children, attribute = tags.find_child_element, tags.list_child_elements, tags.find_attribute_by_local_name

-- 19.498: names can have other letters than XML allows, as "_20_" for a space.
local function shown_name(name)
	--: is(name, String)
	--: returns(String)
	return name:gsub("_(%x%x?)_", function(code) return string.char(tonumber(code, 16) or 32) end):lower()
end

local function number_of(element, name)
	--: is(element, Element); is(name, String)
	--: returns(Optional(Number))
	local text = attribute(element, name)
	return text and tonumber(text:match("^%d+$") or "") or nil
end

local function root_of(text, name)
	--: is(text, String); is(name, String)
	--: returns(Optional(Element), Optional(String))
	local tree, why = tags.parse(text, false, false)
	local root = tree and child(tree, name)
	return root, why or not root and "there is no " .. name .. " in it" or nil
end

local function looks_of(properties, fixed)
	--: is(properties, Optional(Element)); is(fixed, Set(String))
	--: returns(Map(String, Boolean))
	local looks = {} --: is(looks, Map(String, Boolean))
	if not properties then return looks end
	local function say(look, name, is_on)
		--: is(look, String); is(name, String); is(is_on, Function({ String }, { Boolean }))
		--: returns()
		local value = attribute(properties, name)
		if value then looks[look] = is_on(value) end
	end
	local function is_some(value)
		--: is(value, String)
		--: returns(Boolean)
		return value ~= "none" and value ~= "transparent"
	end
	say("emphasized", "font-style", function(value) return value ~= "normal" end)
	say("strong", "font-weight", function(value) return value == "bold" or (tonumber(value) or 0) >= 600 end)
	say("underlined", "text-underline-style", is_some)
	say("struck", "text-line-through-style", is_some)
	say("struck", "text-line-through-type", is_some)
	say("highlighted", "background-color", is_some)
	say("raised", "text-position", function(value) return value:find("^super") ~= nil or (tonumber(value:match("^(-?[%d.]+)%%") or "") or 0) > 0 end)
	say("lowered", "text-position", function(value) return value:find("^sub") ~= nil or (tonumber(value:match("^(-?[%d.]+)%%") or "") or 0) < 0 end)
	say("code", "font-name", function(value) return fixed[value] == true end)
	return looks
end

local function read(parts)
	--: is(parts, Parts)
	--: returns(Optional(Reading), Optional(String))
	local text, reading, content, trouble = parts.content, source.create_parsed_document(), root_of(parts.content, "document-content")
	if not content then return nil, trouble end
	local styles, lists, fixed = {}, {}, {} --: is(styles, Map(String, Style)); is(lists, Map(String, Map(Number, Level))); is(fixed, Set(String))
	local changed = {} --: is(changed, Map(String, Changed))

	local function add_styles(root)
		--: is(root, Element)
		--: returns()
		for _, one in ipairs(children(child(root, "font-face-decls") or root, "font-face")) do
			if attribute(one, "font-pitch") == "fixed" or (attribute(one, "font-family-generic") or "") == "modern" then fixed[attribute(one, "name") or ""] = true end
		end
		for _, group in ipairs(children(root, nil)) do
			-- The automatic ones of styles.xml are for headers and footers, and can have the same names as those of the content.
			local is_named = group.name == "styles"
			if not is_named and not (group.name == "automatic-styles" and root == content) then continue end
			for _, one in ipairs(children(group, nil)) do
				local name = attribute(one, "name") or ""
				if one.name == "style" then
					local family = attribute(one, "family") or ""
					local above = attribute(one, "parent-style-name")
					local style = { name = shown_name(name), above = above and family .. ":" .. above, is_named = is_named, looks = looks_of(child(one, "text-properties"), fixed), list = attribute(one, "list-style-name"),
						level = number_of(one, "default-outline-level") } --: is(style, Style)
					styles[family .. ":" .. name] = style
				elseif one.name == "list-style" then
					local levels = {} --: is(levels, Map(Number, Level))
					for _, level in ipairs(children(one, nil)) do
						levels[number_of(level, "level") or 1] = { is_numbered = level.name == "list-level-style-number" and (attribute(level, "num-format") or "") ~= "", first = number_of(level, "start-value") or 1 }
					end
					lists[name] = levels
				end
			end
		end
	end
	local others = parts.styles and root_of(parts.styles, "document-styles")
	if others then add_styles(others) end
	add_styles(content)

	-- A style and those that it's based on, from the nearest.
	local function each_style(family, name, use)
		--: is(family, String); is(name, Optional(String)); is(use, Function({ Style }, { Boolean }))
		--: returns()
		local style, count = name and styles[family .. ":" .. name], 0
		while style and count < MOST_ABOVE and use(style) do style, count = style.above and styles[style.above] or nil, count + 1 end
	end

	local about = parts.about and root_of(parts.about, "document-meta")
	local author, first_author = nil, nil --: is(author, Optional(String)); is(first_author, Optional(String))
	for _, one in ipairs(about and children(child(about, "meta") or about, nil) or {}) do
		local said = tags.get_text_content(parts.about or "", one, false):match("^%s*(.-)%s*$") or ""
		if said ~= "" then
			if one.name == "title" then reading.title = said elseif one.name == "creator" then author = said elseif one.name == "initial-creator" then first_author = said end
		end
	end
	reading.author_names[1] = first_author or author

	local body = child(child(content, "body") or content, "text")
	if not body then return nil, "it has no text content" end
	local ids = {} --: is(ids, Map(String, Number))
	reading.id_positions[1] = ids

	-- Several paragraphs as one text, as for a comment or what was deleted.
	local function plain_of(element)
		--: is(element, Element)
		--: returns(String)
		local lines = {} --: is(lines, List(String))
		for _, one in ipairs(children(element, nil)) do
			if one.name == "p" or one.name == "h" then lines[#lines + 1] = tags.get_text_content(text, one, false) elseif one.name == "list" or one.name == "list-item" then lines[#lines + 1] = plain_of(one) end
		end
		return table.concat(lines, "\n")
	end
	local function said_in(element, name)
		--: is(element, Element); is(name, String)
		--: returns(Optional(String))
		local one = child(element, name)
		return one and tags.get_text_content(text, one, false) or nil
	end
	for _, region in ipairs(children(child(body, "tracked-changes") or body, "changed-region")) do
		local what = children(region, nil)[1]
		local info = what and child(what, "change-info")
		if what and (what.name == "insertion" or what.name == "deletion") then
			changed[attribute(region, "id") or ""] = { is_deletion = what.name == "deletion", by = info and said_in(info, "creator"), at_unix_seconds = info and dates.read(said_in(info, "date") or "") or nil, element = what }
		end
	end
	-- What was inserted and goes on in the next paragraph, and where in this one it began.
	local inserted = {} --: is(inserted, Map(String, Number))
	local blocks_in = nil --: is(blocks_in, Optional(Function({ Element, List(Block), Optional(String), Number }, {})))
	-- How many items there were in lists of a style, for one that goes on.
	local counted = {} --: is(counted, Map(String, Number))

	-- Adds what a paragraph says. after: gets the blocks that are in a frame. Gives the first bookmark in it.
	local function say(own, element, usual, after)
		--: is(own, source.TextBuilder); is(element, Element); is(usual, Set(String)); is(after, List(Block))
		--: returns(Optional(String))
		local looks_now, is_after_space, name = source.create_style_tracker(own), true, nil --: is(is_after_space, Boolean); is(name, Optional(String))
		local commented = {} --: is(commented, Map(String, { from_byte = Number, element = Element }))
		for id in pairs(inserted) do inserted[id] = own.get_byte_length() end
		local function end_insertion(id, at)
			--: is(id, String); is(at, Element)
			--: returns()
			local from_byte, change = inserted[id], changed[id]
			if from_byte and change and own.get_byte_length() > from_byte then
				own.add_mark({ discriminator = "insertion", start_byte = from_byte, end_byte = own.get_byte_length(), author_name = change.by, suggested_at_unix_seconds = change.at_unix_seconds }, at.start_byte, at.start_byte, at.end_byte, at.end_byte)
			end
		end
		local function picture_of(frame, looks)
			--: is(frame, Element); is(looks, Set(String))
			--: returns(Boolean)
			local object, picture = child(frame, "object"), child(frame, "image")
			local from_byte = own.get_byte_length()
			local folder = object and (attribute(object, "href") or ""):gsub("^%./", "") or ""
			local formula = object and (parts.objects[folder] or child(object, "math") and text) or nil
			local top = formula and (formula == text and object and child(object, "math") or root_of(formula, "math")) or nil
			looks_now(looks)
			if top and formula then
				local semantics = child(top, "semantics")
				local shown = semantics and children(semantics, nil)[1] or top
				own.add_text(tags.get_text_content(formula, shown, false):gsub("%s+", " "), frame.start_byte, frame.end_byte, false, "formula")
				own.add_mark({ discriminator = "formula", start_byte = from_byte, end_byte = own.get_byte_length(), notation = "MathML", source = formula:sub(top.start_byte + 1, top.end_byte), is_display = false }, frame.start_byte, frame.end_byte, frame.end_byte, frame.end_byte)
			elseif picture then
				own.add_text(said_in(frame, "desc") or said_in(frame, "title") or "", frame.start_byte, frame.end_byte, false, "picture")
				own.add_mark({ discriminator = "image", start_byte = from_byte, end_byte = own.get_byte_length(), destination = (attribute(picture, "href") or ""):gsub("^%./", ""), title = nil }, frame.start_byte, frame.end_byte, frame.end_byte, frame.end_byte)
			else return false end
			is_after_space = false
			return true
		end
		local function inside(within, looks)
			--: is(within, Element); is(looks, Set(String))
			--: returns()
			for _, node in ipairs(within.child_nodes) do
				if node.discriminator == "text" then
					tags.decode_text_segments(text, node.start_byte, node.end_byte, false, function(said, from, to)
						-- 6.1.2
						local collapsed = said:gsub("[ \t\r\n]+", " ")
						if is_after_space then collapsed = collapsed:gsub("^ ", "") end
						if collapsed == "" then return end
						is_after_space = collapsed:sub(-1) == " "
						looks_now(looks)
						own.add_text(collapsed, from, to, false, "")
					end)
					continue
				end
				local one, from_byte = node, own.get_byte_length() --: is(one, Element)
				local kind = one.name
				local function put(said)
					--: is(said, String)
					--: returns()
					looks_now(looks)
					own.add_text(said, one.start_byte, one.end_byte, false, "")
					is_after_space = said == "\n"
				end
				local function mark(what)
					--: is(what, documents.InlineMark)
					--: returns()
					own.add_mark(what, one.start_byte, one.inner_start_byte, one.inner_end_byte, one.end_byte)
				end
				if kind == "s" then put((" "):rep(math.min(number_of(one, "c") or 1, 1000)))
				elseif kind == "tab" then put("\t")
				elseif kind == "line-break" then put("\n")
				elseif kind == "span" then
					local own_looks, known = {}, {} --: is(own_looks, Set(String)); is(known, Set(String))
					for look in pairs(looks) do own_looks[look] = true end
					each_style("text", attribute(one, "style-name"), function(style)
						if PLAIN[style.name] then return true end
						for look, is_on in pairs(style.looks) do
							if not known[look] then
								known[look] = true
								if is_on then own_looks[look] = true else own_looks[look] = nil end
							end
						end
						if style.name == "source text" then known.code, own_looks.code = true, true end
						return true
					end)
					inside(one, own_looks)
				elseif kind == "a" then
					inside(one, looks)
					mark({ discriminator = "link", start_byte = from_byte, end_byte = own.get_byte_length(), destination = attribute(one, "href") or "", title = attribute(one, "title") })
				elseif kind == "bookmark" or kind == "bookmark-start" or kind == "reference-mark" or kind == "reference-mark-start" then
					local own_name = attribute(one, "name")
					name = name or own_name
					if own_name then ids[own_name] = one.start_byte end
				elseif kind == "note" then
					local noted, go, note = {}, blocks_in, child(one, "note-body") --: is(noted, List(Block))
					if note and go then go(note, noted, nil, 0) end
					own.add_mark({ discriminator = "footnote", start_byte = from_byte, end_byte = from_byte, blocks = noted }, one.start_byte, one.end_byte, one.end_byte, one.end_byte)
				elseif kind == "annotation" then
					local id = attribute(one, "name")
					if id then commented[id] = { from_byte = from_byte, element = one }
					else mark({ discriminator = "comment", start_byte = from_byte, end_byte = from_byte, author_name = said_in(one, "creator"), text = plain_of(one) }) end
				elseif kind == "annotation-end" then
					local id = attribute(one, "name") or ""
					local begun = commented[id]
					if begun then
						commented[id] = nil
						own.add_mark({ discriminator = "comment", start_byte = begun.from_byte, end_byte = from_byte, author_name = said_in(begun.element, "creator"), text = plain_of(begun.element) }, begun.element.start_byte, begun.element.end_byte, one.start_byte, one.end_byte)
					end
				elseif kind == "change-start" then inserted[attribute(one, "change-id") or ""] = from_byte
				elseif kind == "change-end" then
					local id = attribute(one, "change-id") or ""
					end_insertion(id, one)
					inserted[id] = nil
				elseif kind == "change" then
					local change = changed[attribute(one, "change-id") or ""]
					local was = change and change.is_deletion and plain_of(change.element) or ""
					if change and was ~= "" then
						put(was)
						mark({ discriminator = "deletion", start_byte = from_byte, end_byte = own.get_byte_length(), author_name = change.by, suggested_at_unix_seconds = change.at_unix_seconds })
					end
				elseif kind == "bibliography-mark" then
					inside(one, looks)
					mark({ discriminator = "citation", start_byte = from_byte, end_byte = own.get_byte_length(), cited_sources = { { key = attribute(one, "identifier") or "", prefix = "", suffix = "" } } })
				elseif kind == "frame" then
					local go = blocks_in
					if not picture_of(one, looks) and go then go(one, after, nil, 0) end
				elseif kind == "custom-shape" or kind == "g" or kind == "rect" or kind == "ellipse" then
					local go = blocks_in
					if go then go(one, after, nil, 0) end
				elseif not APART[kind] then inside(one, looks) end
			end
		end
		inside(element, usual)
		looks_now({})
		for _, id in ipairs((function()
			local all = {} --: is(all, List(String))
			for id in pairs(inserted) do all[#all + 1] = id end
			table.sort(all)
			return all
		end)()) do end_insertion(id, element) end
		for _, begun in pairs(commented) do
			own.add_mark({ discriminator = "comment", start_byte = begun.from_byte, end_byte = begun.from_byte, author_name = said_in(begun.element, "creator"), text = plain_of(begun.element) }, begun.element.start_byte, begun.element.start_byte, begun.element.end_byte, begun.element.end_byte)
		end
		own.remove_last_character(" ")
		return name
	end

	-- What a paragraph is, by its style and those above it.
	--: Kind = { is_quote = Boolean, is_code = Boolean, is_title = Boolean, is_line = Boolean, level = Optional(Number), looks = Set(String) }
	-- Code that goes on, with what gathers its text.
	--: OpenCode = { open_block = documents.CodeBlock, gathered_text = source.TextBuilder }
	local function kind_of(name)
		--: is(name, Optional(String))
		--: returns(Kind)
		local out, is_own = { is_quote = false, is_code = false, is_title = false, is_line = false, level = nil, looks = {} }, true --: is(out, Kind); is(is_own, Boolean)
		local known = {} --: is(known, Set(String))
		each_style("paragraph", name, function(style)
			-- How a heading or a quotation looks comes with what it is, but not what somebody did to this one paragraph.
			is_own = is_own and not style.is_named
			for look, is_on in pairs(style.looks) do
				if is_own and not known[look] then
					known[look] = true
					if is_on then out.looks[look] = true end
				end
			end
			if style.is_named then
				if QUOTES[style.name] then out.is_quote = true elseif CODES[style.name] then out.is_code = true elseif style.name == "title" then out.is_title = true elseif style.name == "horizontal line" then out.is_line = true end
				out.level = out.level or tonumber(style.name:match("^heading (%d+)$") or "") or style.level
			end
			return true
		end)
		if out.is_code then out.looks.code = nil end
		return out
	end

	local function has_heading(list)
		--: is(list, Element)
		--: returns(Boolean)
		for _, item in ipairs(children(list, nil)) do for _, one in ipairs(children(item, nil)) do if one.name == "h" or one.name == "list" and has_heading(one) then return true end end end
		return false
	end

	-- list: the style of the list that this is in, and how deep that is.
	blocks_in = function(element, out, list, depth)
		--: is(element, Element); is(out, List(Block)); is(list, Optional(String)); is(depth, Number)
		--: returns()
		local go = blocks_in
		if not go then return end
		-- Each line of code is a paragraph of its own. The one that is still open:
		local code = nil --: is(code, Optional(OpenCode))
		-- Where the quote is that goes on.
		local quote = nil --: is(quote, Optional(Number))
		local function table_of(whole)
			--: is(whole, Element)
			--: returns(documents.TableBlock)
			local rows = {} --: is(rows, List(List(documents.DocumentTableCell)))
			local function rows_in(within, is_heading)
				--: is(within, Element); is(is_heading, Boolean)
				--: returns()
				for _, row in ipairs(children(within, nil)) do
					if row.name == "table-row" then
						local cells = {} --: is(cells, List(documents.DocumentTableCell))
						for _, cell in ipairs(children(row, "table-cell")) do
							for _ = 1, math.min(number_of(cell, "number-columns-repeated") or 1, MOST_REPEATED) do
								local inner = {} --: is(inner, List(Block))
								go(cell, inner, nil, 0)
								cells[#cells + 1] = { blocks = inner, is_header = is_heading, column_span = number_of(cell, "number-columns-spanned") or 1, row_span = number_of(cell, "number-rows-spanned") or 1 }
							end
						end
						for _ = 1, math.min(number_of(row, "number-rows-repeated") or 1, MOST_REPEATED) do rows[#rows + 1] = cells end
					elseif row.name == "table-header-rows" then rows_in(row, true)
					elseif row.name == "table-rows" or row.name == "table-row-group" then rows_in(row, is_heading) end
				end
			end
			rows_in(whole, false)
			return { discriminator = "table", rows = rows }
		end
		local function list_of(whole)
			--: is(whole, Element)
			--: returns()
			local style = attribute(whole, "style-name") or list
			if has_heading(whole) then
				-- The numbers of headings.
				for _, item in ipairs(children(whole, nil)) do go(item, out, style, depth + 1) end
				return
			end
			local level = (lists[style or ""] or {})[depth + 1]
			local made, key = { discriminator = "list", items = {}, is_ordered = level ~= nil and level.is_numbered, first_item_number = level and level.first or 1 }, (style or "") .. " " .. depth --: is(made, documents.ListBlock)
			local goes_on = attribute(whole, "continue-numbering") == "true" or attribute(whole, "continue-list") ~= nil
			if goes_on then made.first_item_number = made.first_item_number + (counted[key] or 0) end
			for _, item in ipairs(children(whole, nil)) do
				if item.name == "list-item" or item.name == "list-header" then
					local inner = {} --: is(inner, List(Block))
					if #made.items == 0 then made.first_item_number = number_of(item, "start-value") or made.first_item_number end
					go(item, inner, style, depth + 1)
					made.items[#made.items + 1] = { blocks = inner, is_checked = nil }
				end
			end
			counted[key] = (goes_on and counted[key] or 0) + #made.items
			out[#out + 1] = made
		end
		for _, one in ipairs(children(element, nil)) do
			if one.name == "p" or one.name == "h" then
				local kind, after = kind_of(attribute(one, "style-name")), {} --: is(after, List(Block))
				local level = one.name == "h" and (number_of(one, "outline-level") or 1) or kind.is_title and 1 or kind.level
				local open = code
				if kind.is_code and not level and open then
					open.gathered_text.add_text("\n", one.start_byte, one.start_byte, false, "")
					say(open.gathered_text, one, {}, after)
					open.open_block.text = open.gathered_text.get_text()
				else
					code = nil
					local own = source.create_text_builder(1, reading.mark_places)
					local name = say(own, one, level and {} or kind.looks, after)
					local block = { discriminator = "paragraph", text = own.get_text(), marks = own.marks } --: is(block, documents.TextBlock)
					if level then
						block = { discriminator = "heading", text = own.get_text(), marks = own.marks, level = level, name = name }
						-- As LibreOffice names them in links.
						ids[own.get_text() .. "|outline"] = one.start_byte
					elseif kind.is_code then
						local new = { discriminator = "code", text = own.get_text(), marks = own.marks, language = nil } --: is(new, documents.CodeBlock)
						block, code = new, { open_block = new, gathered_text = own }
					end
					reading.text_places[block] = own.create_text_place("text", not one.is_single_tag and one.inner_end_byte or nil, "")
					local is_empty = own.get_byte_length() == 0 and #own.marks == 0
					if is_empty and kind.is_line then out[#out + 1] = { discriminator = "thematic break" }
					elseif is_empty and #after > 0 then -- It only holds what comes now.
					elseif kind.is_quote and not level then
						local known = quote and out[quote]
						if known and known.discriminator == "quote" then known.blocks[#known.blocks + 1] = block
						else
							quote = #out + 1
							out[quote] = { discriminator = "quote", blocks = { block } }
						end
					else out[#out + 1] = block end
				end
				if #after > 0 then code = nil end
				if not kind.is_quote or #after > 0 then quote = nil end
				for _, each in ipairs(after) do out[#out + 1] = each end
			else
				if not APART[one.name] then code, quote = nil, nil end
				if one.name == "list" then list_of(one)
				elseif one.name == "table" then out[#out + 1] = table_of(one)
				elseif one.name == "frame" then
					local own, after = source.create_text_builder(1, reading.mark_places), {} --: is(after, List(Block))
					local holder = { discriminator = "element", name = "p", prefix = "", attributes = {}, child_nodes = { one }, start_byte = one.start_byte, inner_start_byte = one.start_byte, inner_end_byte = one.end_byte, end_byte = one.end_byte, is_single_tag = false } --: is(holder, Element)
					say(own, holder, {}, after)
					if #own.marks > 0 then
						local block = { discriminator = "paragraph", text = own.get_text(), marks = own.marks } --: is(block, documents.ParagraphBlock)
						reading.text_places[block] = own.create_text_place("text", one.end_byte, "")
						out[#out + 1] = block
					end
					for _, each in ipairs(after) do out[#out + 1] = each end
				elseif one.name == "change-start" then inserted[attribute(one, "change-id") or ""] = 0
				elseif one.name == "change-end" then inserted[attribute(one, "change-id") or ""] = nil
				elseif one.name == "section" or one.name == "index-body" or one.name == "index-title" or one.name == "text-box" or one.name == "numbered-paragraph" or one.name == "page-sequence" or one.name == "custom-shape" or one.name == "g" then go(one, out, list, depth)
				elseif child(one, "index-body") then go(one, out, list, depth) end
			end
		end
	end
	blocks_in(body, reading.blocks, nil, 0)
	return reading, nil
end

-- "#3.1.Name|outline" leads to a heading by its text, with its number if it has one; "#Name" to a bookmark.
local function place_of(ids)
	--: is(ids, Map(String, Number))
	--: returns(Function({ Number, String }, { Optional(Number), Optional(String) }))
	return function(part, address)
		--: is(part, Number); is(address, String)
		local name = address:match("^#(.+)$")
		if not name then return nil, nil end
		name = percent.decode(name)
		if not ids[name] then name = name:gsub("^[%d.]+%s*", "") end
		return part, name
	end
end

function M.reader(tools)
	--: is(tools, zips.ZipFormatDependencies)
	--: returns(documents.DocumentReader)
	return { supported_formats = { M.FORMAT }, read_document = function(original, told)
		--: is(original, documents.SerializedDocument)
		--: is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		local steps, none = results.create_operation_sequence(), {} --: is(none, List(results.DataLoss))
		steps.set_current_operation(archives.open(tools, original.content, function(opened)
			if opened.discriminator ~= "done" then return told(opened) end
			local archive, found = opened.value, {} --: is(found, Map(String, String))
			local function finish()
				--: returns()
				local objects = {} --: is(objects, Map(String, String))
				for path, text in pairs(found) do
					local folder = path:match("^(.+)/content%.xml$")
					if folder then objects[folder] = text end
				end
				local worked, read_or_why = pcall(function()
					local own, trouble = read({ content = found["content.xml"] or "", styles = found["styles.xml"], about = found["meta.xml"], objects = objects })
					return { reading = own, why = trouble }
				end)
				if not worked then return told(results.failed("it isn't a readable OpenDocument text: " .. read_or_why)) end
				local got = read_or_why.reading
				if not got then return told(results.failed("it isn't a readable OpenDocument text: " .. (read_or_why.why or ""))) end
				local document = { format = M.FORMAT, content = original.content, title = got.title, author_names = got.author_names, blocks = got.blocks, create_changed_document = nil, suggest_changes = nil, read_embedded_image = function(picture, heard)
					return archive.read(percent.decode(picture.destination), heard)
				end, find_source_range = nil, link_targets = source.find_link_targets(got, place_of(got.id_positions[1] or {})) } --: is(document, documents.Document)
				told(results.success_with_data_losses(document, none))
			end
			local wanted = { "META-INF/manifest.xml", "content.xml", "styles.xml", "meta.xml" } --: is(wanted, List(String))
			local function read_next(number)
				--: is(number, Number)
				--: returns()
				local path = wanted[number]
				if not path then return finish() end
				if not archive.files[path] then
					if path == "content.xml" then return told(results.failed("it has no text content")) end
					return read_next(number + 1)
				end
				steps.set_current_operation(archive.read(path, function(text)
					if text.discriminator ~= "done" then return told(text) end
					found[path] = text.value
					if number == 1 and text.value:find("encryption-data", 1, true) then return told(results.failed("it's password-protected")) end
					if path == "content.xml" then
						-- Formulas are documents of their own.
						local known = {} --: is(known, Set(String))
						for object in text.value:gmatch("<draw:object%s[^>]*xlink:href=\"%.?/?([^\"]+)\"") do
							if not known[object] then
								known[object] = true
								wanted[#wanted + 1] = tags.decode_character_references(object, false) .. "/content.xml"
							end
						end
					end
					read_next(number + 1)
				end))
			end
			read_next(1)
		end))
		return steps.operation
	end }
end

return M
