-- The documents of LibreOffice and others (OpenDocument 1.3, part 3), which are only read. libreoffice.lua and pandoc.lua write them.
--
--   odt.reader(tools) -> a Reader. tools: those of files.formats.zip. odt.FORMAT
--
-- What a program calculates, such as a table of contents or a page number, is in the text. A text in a frame comes after the paragraph that has the frame. Headers, footers, drawings and charts aren't told, but the
-- picture of a chart that is in the file is.
local archives = require("documents.archive")
local dates = require("documents.dates")
local documents = require("documents.document")
local percent = require("web.percent")
local results = require("results")
local source = require("documents.source")
local tags = require("documents.tags")
local zips = require("files.formats.zip")

local M = {}

--: local Block = documents.Block
--: local Element = tags.Element
--: local Reading = source.Reading
-- Of a style: what it says itself. looks: true or false for each look that it says something of; is_named: a person can choose it, instead of being made by a program for how one text looks.
--: Style = { name = String, above = Optional(String), is_named = Boolean, looks = Map(String, Boolean), list = Optional(String), level = Optional(Number) }
--: Level = { is_numbered = Boolean, first = Number }
--: Changed = { is_deletion = Boolean, by = Optional(String), at_unix_seconds = Optional(Number), element = Element }
-- What is read: content.xml, styles.xml and meta.xml; objects: content.xml of each object in it, by its folder
--: Parts = { content = String, styles = Optional(String), about = Optional(String), objects = Map(String, String) }

M.FORMAT = { name = "OpenDocument text (odt)", file_extension = "odt" } --: is(M.FORMAT, documents.Format)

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

local child, children, attribute = tags.child, tags.children, tags.attribute

-- 19.498: names can have other letters than XML allows, as "_20_" for a space.
local function shown_name(name)
	--: is(name, String)
	return name:gsub("_(%x%x?)_", function(code) return string.char(tonumber(code, 16) or 32) end):lower()
end
--: is_function(shown_name, { String }, { String })

local function number_of(element, name)
	--: is(element, Element); is(name, String)
	local text = attribute(element, name)
	return text and tonumber(text:match("^%d+$") or "") or nil
end
--: is_function(number_of, { Element, String }, { Optional(Number) })

local function root_of(text, name)
	--: is(text, String); is(name, String)
	local tree, why = tags.read(text, false, false)
	local root = tree and child(tree, name)
	return root, why or not root and "there is no " .. name .. " in it" or nil
end
--: is_function(root_of, { String, String }, { Optional(Element), Optional(String) })

local function looks_of(properties, fixed)
	--: is(properties, Optional(Element)); is(fixed, Set(String))
	local looks = {} --: is(looks, Map(String, Boolean))
	if not properties then return looks end
	local function say(look, name, is_on)
		--: is(look, String); is(name, String); is(is_on, Function({ String }, { Boolean }))
		local value = attribute(properties, name)
		if value then looks[look] = is_on(value) end
	end
	--: is_function(say, { String, String, Function({ String }, { Boolean }) }, {})
	local function is_some(value) return value ~= "none" and value ~= "transparent" end
	--: is_function(is_some, { String }, { Boolean })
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
--: is_function(looks_of, { Optional(Element), Set(String) }, { Map(String, Boolean) })

local function read(parts)
	--: is(parts, Parts)
	local text, reading, content, trouble = parts.content, source.reading(), root_of(parts.content, "document-content")
	if not content then return nil, trouble end
	local styles, lists, fixed = {}, {}, {} --: is(styles, Map(String, Style)); is(lists, Map(String, Map(Number, Level))); is(fixed, Set(String))
	local changed = {} --: is(changed, Map(String, Changed))

	local function add_styles(root)
		--: is(root, Element)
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
	--: is_function(add_styles, { Element }, {})
	local others = parts.styles and root_of(parts.styles, "document-styles")
	if others then add_styles(others) end
	add_styles(content)

	-- A style and those that it's based on, from the nearest.
	local function each_style(family, name, use)
		--: is(family, String); is(name, Optional(String)); is(use, Function({ Style }, { Boolean }))
		local style, count = name and styles[family .. ":" .. name], 0
		while style and count < MOST_ABOVE and use(style) do style, count = style.above and styles[style.above] or nil, count + 1 end
	end
	--: is_function(each_style, { String, Optional(String), Function({ Style }, { Boolean }) }, {})

	local about = parts.about and root_of(parts.about, "document-meta")
	local author, first_author = nil, nil --: is(author, Optional(String)); is(first_author, Optional(String))
	for _, one in ipairs(about and children(child(about, "meta") or about, nil) or {}) do
		local said = tags.plain(parts.about or "", one, false):match("^%s*(.-)%s*$") or ""
		if said ~= "" then
			if one.name == "title" then reading.title = said elseif one.name == "creator" then author = said elseif one.name == "initial-creator" then first_author = said end
		end
	end
	reading.author_names[1] = first_author or author

	local body = child(child(content, "body") or content, "text")
	if not body then return nil, "it has no text content" end
	local ids = {} --: is(ids, Map(String, Number))
	reading.ids[1] = ids

	-- Several paragraphs as one text, as for a comment or what was deleted.
	local function plain_of(element)
		--: is(element, Element)
		local lines = {} --: is(lines, List(String))
		for _, one in ipairs(children(element, nil)) do
			if one.name == "p" or one.name == "h" then lines[#lines + 1] = tags.plain(text, one, false) elseif one.name == "list" or one.name == "list-item" then lines[#lines + 1] = plain_of(one) end
		end
		return table.concat(lines, "\n")
	end
	--: is_function(plain_of, { Element }, { String })
	local function said_in(element, name)
		--: is(element, Element); is(name, String)
		local one = child(element, name)
		return one and tags.plain(text, one, false) or nil
	end
	--: is_function(said_in, { Element, String }, { Optional(String) })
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
		--: is(own, source.Builder); is(element, Element); is(usual, Set(String)); is(after, List(Block))
		local looks_now, is_after_space, name = source.looks(own), true, nil --: is(is_after_space, Boolean); is(name, Optional(String))
		local commented = {} --: is(commented, Map(String, { from_byte = Number, element = Element }))
		for id in pairs(inserted) do inserted[id] = own.length() end
		local function end_insertion(id, at)
			--: is(id, String); is(at, Element)
			local from_byte, change = inserted[id], changed[id]
			if from_byte and change and own.length() > from_byte then
				own.mark({ is = "insertion", from_byte = from_byte, to_byte = own.length(), by = change.by, at_unix_seconds = change.at_unix_seconds }, at.from, at.from, at.to, at.to)
			end
		end
		--: is_function(end_insertion, { String, Element }, {})
		local function picture_of(frame, looks)
			--: is(frame, Element); is(looks, Set(String))
			local object, picture = child(frame, "object"), child(frame, "image")
			local from_byte = own.length()
			local folder = object and (attribute(object, "href") or ""):gsub("^%./", "") or ""
			local formula = object and (parts.objects[folder] or child(object, "math") and text) or nil
			local top = formula and (formula == text and object and child(object, "math") or root_of(formula, "math")) or nil
			looks_now(looks)
			if top and formula then
				local semantics = child(top, "semantics")
				local shown = semantics and children(semantics, nil)[1] or top
				own.add(tags.plain(formula, shown, false):gsub("%s+", " "), frame.from, frame.to, false, "formula")
				own.mark({ is = "formula", from_byte = from_byte, to_byte = own.length(), notation = "MathML", source = formula:sub(top.from + 1, top.to), is_alone = false }, frame.from, frame.to, frame.to, frame.to)
			elseif picture then
				own.add(said_in(frame, "desc") or said_in(frame, "title") or "", frame.from, frame.to, false, "picture")
				own.mark({ is = "picture", from_byte = from_byte, to_byte = own.length(), address = (attribute(picture, "href") or ""):gsub("^%./", ""), title = nil }, frame.from, frame.to, frame.to, frame.to)
			else return false end
			is_after_space = false
			return true
		end
		--: is_function(picture_of, { Element, Set(String) }, { Boolean })
		local function inside(within, looks)
			--: is(within, Element); is(looks, Set(String))
			for _, node in ipairs(within.nodes) do
				if node.is == "text" then
					tags.decoded(text, node.from, node.to, false, function(said, from, to)
						-- 6.1.2
						local collapsed = said:gsub("[ \t\r\n]+", " ")
						if is_after_space then collapsed = collapsed:gsub("^ ", "") end
						if collapsed == "" then return end
						is_after_space = collapsed:sub(-1) == " "
						looks_now(looks)
						own.add(collapsed, from, to, false, "")
					end)
					continue
				end
				local one, from_byte = node, own.length() --: is(one, Element)
				local kind = one.name
				local function put(said)
					--: is(said, String)
					looks_now(looks)
					own.add(said, one.from, one.to, false, "")
					is_after_space = said == "\n"
				end
				--: is_function(put, { String }, {})
				local function mark(what) own.mark(what, one.from, one.inner_from, one.inner_to, one.to) end
				--: is_function(mark, { documents.Mark }, {})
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
					mark({ is = "link", from_byte = from_byte, to_byte = own.length(), address = attribute(one, "href") or "", title = attribute(one, "title") })
				elseif kind == "bookmark" or kind == "bookmark-start" or kind == "reference-mark" or kind == "reference-mark-start" then
					local own_name = attribute(one, "name")
					name = name or own_name
					if own_name then ids[own_name] = one.from end
				elseif kind == "note" then
					local noted, go, note = {}, blocks_in, child(one, "note-body") --: is(noted, List(Block))
					if note and go then go(note, noted, nil, 0) end
					own.mark({ is = "note", from_byte = from_byte, to_byte = from_byte, blocks = noted }, one.from, one.to, one.to, one.to)
				elseif kind == "annotation" then
					local id = attribute(one, "name")
					if id then commented[id] = { from_byte = from_byte, element = one }
					else mark({ is = "comment", from_byte = from_byte, to_byte = from_byte, by = said_in(one, "creator"), text = plain_of(one) }) end
				elseif kind == "annotation-end" then
					local id = attribute(one, "name") or ""
					local begun = commented[id]
					if begun then
						commented[id] = nil
						own.mark({ is = "comment", from_byte = begun.from_byte, to_byte = from_byte, by = said_in(begun.element, "creator"), text = plain_of(begun.element) }, begun.element.from, begun.element.to, one.from, one.to)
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
						mark({ is = "deletion", from_byte = from_byte, to_byte = own.length(), by = change.by, at_unix_seconds = change.at_unix_seconds })
					end
				elseif kind == "bibliography-mark" then
					inside(one, looks)
					mark({ is = "citation", from_byte = from_byte, to_byte = own.length(), cited = { { key = attribute(one, "identifier") or "", before = "", after = "" } } })
				elseif kind == "frame" then
					local go = blocks_in
					if not picture_of(one, looks) and go then go(one, after, nil, 0) end
				elseif kind == "custom-shape" or kind == "g" or kind == "rect" or kind == "ellipse" then
					local go = blocks_in
					if go then go(one, after, nil, 0) end
				elseif not APART[kind] then inside(one, looks) end
			end
		end
		--: is_function(inside, { Element, Set(String) }, {})
		inside(element, usual)
		looks_now({})
		for _, id in ipairs((function()
			local all = {} --: is(all, List(String))
			for id in pairs(inserted) do all[#all + 1] = id end
			table.sort(all)
			return all
		end)()) do end_insertion(id, element) end
		for _, begun in pairs(commented) do
			own.mark({ is = "comment", from_byte = begun.from_byte, to_byte = begun.from_byte, by = said_in(begun.element, "creator"), text = plain_of(begun.element) }, begun.element.from, begun.element.from, begun.element.to, begun.element.to)
		end
		own.trim(" ")
		return name
	end
	--: is_function(say, { source.Builder, Element, Set(String), List(Block) }, { Optional(String) })

	-- What a paragraph is, by its style and those above it.
	--: Kind = { is_quote = Boolean, is_code = Boolean, is_title = Boolean, is_line = Boolean, level = Optional(Number), looks = Set(String) }
	-- Code that goes on, with what gathers its text.
	--: OpenCode = { open_block = documents.Code, gathered_text = source.Builder }
	local function kind_of(name)
		--: is(name, Optional(String))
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
	--: is_function(kind_of, { Optional(String) }, { Kind })

	local function has_heading(list)
		--: is(list, Element)
		for _, item in ipairs(children(list, nil)) do for _, one in ipairs(children(item, nil)) do if one.name == "h" or one.name == "list" and has_heading(one) then return true end end end
		return false
	end
	--: is_function(has_heading, { Element }, { Boolean })

	-- list: the style of the list that this is in, and how deep that is.
	blocks_in = function(element, out, list, depth)
		--: is(element, Element); is(out, List(Block)); is(list, Optional(String)); is(depth, Number)
		local go = blocks_in
		if not go then return end
		-- Each line of code is a paragraph of its own. The one that is still open:
		local code = nil --: is(code, Optional(OpenCode))
		-- Where the quote is that goes on.
		local quote = nil --: is(quote, Optional(Number))
		local function table_of(whole)
			--: is(whole, Element)
			local rows = {} --: is(rows, List(List(documents.Cell)))
			local function rows_in(within, is_heading)
				--: is(within, Element); is(is_heading, Boolean)
				for _, row in ipairs(children(within, nil)) do
					if row.name == "table-row" then
						local cells = {} --: is(cells, List(documents.Cell))
						for _, cell in ipairs(children(row, "table-cell")) do
							for _ = 1, math.min(number_of(cell, "number-columns-repeated") or 1, MOST_REPEATED) do
								local inner = {} --: is(inner, List(Block))
								go(cell, inner, nil, 0)
								cells[#cells + 1] = { blocks = inner, is_heading = is_heading, columns = number_of(cell, "number-columns-spanned") or 1, rows = number_of(cell, "number-rows-spanned") or 1 }
							end
						end
						for _ = 1, math.min(number_of(row, "number-rows-repeated") or 1, MOST_REPEATED) do rows[#rows + 1] = cells end
					elseif row.name == "table-header-rows" then rows_in(row, true)
					elseif row.name == "table-rows" or row.name == "table-row-group" then rows_in(row, is_heading) end
				end
			end
			--: is_function(rows_in, { Element, Boolean }, {})
			rows_in(whole, false)
			return { is = "table", rows = rows }
		end
		--: is_function(table_of, { Element }, { documents.TableBlock })
		local function list_of(whole)
			--: is(whole, Element)
			local style = attribute(whole, "style-name") or list
			if has_heading(whole) then
				-- The numbers of headings.
				for _, item in ipairs(children(whole, nil)) do go(item, out, style, depth + 1) end
				return
			end
			local level = (lists[style or ""] or {})[depth + 1]
			local made, key = { is = "list", items = {}, is_numbered = level ~= nil and level.is_numbered, first_number = level and level.first or 1 }, (style or "") .. " " .. depth --: is(made, documents.ListBlock)
			local goes_on = attribute(whole, "continue-numbering") == "true" or attribute(whole, "continue-list") ~= nil
			if goes_on then made.first_number = made.first_number + (counted[key] or 0) end
			for _, item in ipairs(children(whole, nil)) do
				if item.name == "list-item" or item.name == "list-header" then
					local inner = {} --: is(inner, List(Block))
					if #made.items == 0 then made.first_number = number_of(item, "start-value") or made.first_number end
					go(item, inner, style, depth + 1)
					made.items[#made.items + 1] = { blocks = inner, is_checked = nil }
				end
			end
			counted[key] = (goes_on and counted[key] or 0) + #made.items
			out[#out + 1] = made
		end
		--: is_function(list_of, { Element }, {})
		for _, one in ipairs(children(element, nil)) do
			if one.name == "p" or one.name == "h" then
				local kind, after = kind_of(attribute(one, "style-name")), {} --: is(after, List(Block))
				local level = one.name == "h" and (number_of(one, "outline-level") or 1) or kind.is_title and 1 or kind.level
				local open = code
				if kind.is_code and not level and open then
					open.gathered_text.add("\n", one.from, one.from, false, "")
					say(open.gathered_text, one, {}, after)
					open.open_block.text = open.gathered_text.text()
				else
					code = nil
					local own = source.texts(1, reading.marks)
					local name = say(own, one, level and {} or kind.looks, after)
					local block = { is = "paragraph", text = own.text(), marks = own.marks } --: is(block, documents.TextBlock)
					if level then
						block = { is = "heading", text = own.text(), marks = own.marks, level = level, name = name }
						-- As LibreOffice names them in links.
						ids[own.text() .. "|outline"] = one.from
					elseif kind.is_code then
						local new = { is = "code", text = own.text(), marks = own.marks, language = nil } --: is(new, documents.Code)
						block, code = new, { open_block = new, gathered_text = own }
					end
					reading.texts[block] = own.place("text", not one.is_single and one.inner_to or nil, "")
					local is_empty = own.length() == 0 and #own.marks == 0
					if is_empty and kind.is_line then out[#out + 1] = { is = "line" }
					elseif is_empty and #after > 0 then -- It only holds what comes now.
					elseif kind.is_quote and not level then
						local known = quote and out[quote]
						if known and known.is == "quote" then known.blocks[#known.blocks + 1] = block
						else
							quote = #out + 1
							out[quote] = { is = "quote", blocks = { block } }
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
					local own, after = source.texts(1, reading.marks), {} --: is(after, List(Block))
					local holder = { is = "element", name = "p", prefix = "", attributes = {}, nodes = { one }, from = one.from, inner_from = one.from, inner_to = one.to, to = one.to, is_single = false } --: is(holder, Element)
					say(own, holder, {}, after)
					if #own.marks > 0 then
						local block = { is = "paragraph", text = own.text(), marks = own.marks } --: is(block, documents.Paragraph)
						reading.texts[block] = own.place("text", one.to, "")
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
--: is_function(read, { Parts }, { Optional(Reading), Optional(String) })

-- "#3.1.Name|outline" leads to a heading by its text, with its number if it has one; "#Name" to a bookmark.
local function place_of(ids)
	--: is(ids, Map(String, Number))
	return function(part, address)
		--: is(part, Number); is(address, String)
		local name = address:match("^#(.+)$")
		if not name then return nil, nil end
		name = percent.decoded(name)
		if not ids[name] then name = name:gsub("^[%d.]+%s*", "") end
		return part, name
	end
end
--: is_function(place_of, { Map(String, Number) }, { Function({ Number, String }, { Optional(Number), Optional(String) }) })

function M.reader(tools)
	--: is(tools, zips.Tools)
	return { formats = { M.FORMAT }, read = function(original, told)
		--: is(original, documents.Original)
		--: is(told, results.Told(results.WithLosses(documents.Document)))
		local steps, none = results.steps(), {} --: is(none, List(results.Loss))
		steps.now(archives.open(tools, original.content, function(opened)
			if opened.is ~= "done" then return told(opened) end
			local archive, found = opened.value, {} --: is(found, Map(String, String))
			local function finish()
				local objects = {} --: is(objects, Map(String, String))
				for path, text in pairs(found) do
					local folder = path:match("^(.+)/content%.xml$")
					if folder then objects[folder] = text end
				end
				local ok, reading, why = attempt(function()
					local own, trouble = read({ content = found["content.xml"] or "", styles = found["styles.xml"], about = found["meta.xml"], objects = objects })
					return { reading = own, why = trouble }
				end)
				local got = ok and ok.reading
				if not got then return told(results.failed("it isn't a readable OpenDocument text: " .. (ok and ok.why or reading or why or ""))) end
				local document = { format = M.FORMAT, content = original.content, title = got.title, author_names = got.author_names, blocks = got.blocks, change = nil, suggest = nil, read_picture = function(picture, heard)
					return archive.read(percent.decoded(picture.address), heard)
				end, find_in_source = nil, leads_to = source.leads_to(got, place_of(got.ids[1] or {})) } --: is(document, documents.Document)
				told(results.with_losses(document, none))
			end
			--: is_function(finish, {}, {})
			local wanted = { "META-INF/manifest.xml", "content.xml", "styles.xml", "meta.xml" } --: is(wanted, List(String))
			local function read_next(number)
				--: is(number, Number)
				local path = wanted[number]
				if not path then return finish() end
				if not archive.files[path] then
					if path == "content.xml" then return told(results.failed("it has no text content")) end
					return read_next(number + 1)
				end
				steps.now(archive.read(path, function(text)
					if text.is ~= "done" then return told(text) end
					found[path] = text.value
					if number == 1 and text.value:find("encryption-data", 1, true) then return told(results.failed("it's password-protected")) end
					if path == "content.xml" then
						-- Formulas are documents of their own.
						local known = {} --: is(known, Set(String))
						for object in text.value:gmatch("<draw:object%s[^>]*xlink:href=\"%.?/?([^\"]+)\"") do
							if not known[object] then
								known[object] = true
								wanted[#wanted + 1] = tags.said(object, false) .. "/content.xml"
							end
						end
					end
					read_next(number + 1)
				end))
			end
			--: is_function(read_next, { Number }, {})
			read_next(1)
		end))
		return steps.running
	end }
end
--: is_function(M.reader, { zips.Tools }, { documents.Reader })

return M
