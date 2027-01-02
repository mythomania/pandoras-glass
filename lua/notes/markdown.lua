-- What notes in Markdown have beyond documents.markdown, for the notations of apps. Each of these is a rule that a notation puts into its list or doesn't.
--
--   markdown.wikilink: [[Note#Part|text]] and ![[Note]]. The mark is a link, or an image for what looks like one, or "embed"; its destination is with the brackets, "[[Note#Part]]",
--     so that it can be told from a usual link to something with this name. text: what is behind "|", or all of it
--   markdown.highlight(sign): ==text==. comment: %%text%%. formula: also $a$ right before a digit isn't one, as in documents.markdown
--   markdown.tag(pattern): "#" and what the pattern takes, after a space or at the beginning. name(text): what the tag is called; nil: this isn't one
--   markdown.block_name: " ^name" at the end of a text isn't a part of what it says. markdown.block_names(content, reading) -> them
--   markdown.comment_block: lines between two of "%%"
--   markdown.parts(blocks, spans, own, has_front) -> Parts of documents.markdown, with these before all others
--   markdown.around: how these marks are written
--
--   markdown.open(create_nested_markup_writer, html_serializer, tools, content, parts) -> a Document and its Reading, or nil, nil and why
--   markdown.links(document, reading) -> RawLinks. markdown.tags(document) -> names
--   markdown.line(content, at) -> where the line begins and ends that has this byte, without its end. 0 is the first byte
--   markdown.parse(written) -> a Form of a link as it's written: is_embedded, is_wiki, target, part, text (with what is before it), tail. nil if it's another
--   markdown.decoded(address), markdown.encoded(address): "%20" and the like
--   markdown.blocks_typed(text), markdown.typed(text, own) -> it as paragraphs, and as a text in Markdown. markdown.appended(content, text)
--   markdown.tasks(document, reading, content) -> each item with a box: { block, is_done, from_source, to_source, text: of its line, without the box }
local documents = require("documents.document")
local hash = require("web.hash")
local keepings = require("notes.notebook_backend")
local markdown = require("documents.markdown")
local property = require("search.property")
local results = require("results")
local source = require("documents.source_mapped_document")
local html_serializers = require("documents.html_serializer")
local nested_markup = require("documents.nested_markup")

local M = {}

--: local SpanRule = markdown.InlineRule
--: local BlockRule = markdown.BlockRule
--: Form = { is_embedded = Boolean, is_wiki = Boolean, target = String, part = Optional(String), text = Optional(String), tail = String }
--: Box = { block = documents.DocumentBlock, is_done = Boolean, from_source = Number, to_source = Number, text = String, before = String }

local PICTURES = { png = true, jpg = true, jpeg = true, gif = true, bmp = true, svg = true, webp = true, avif = true }
--: is(PICTURES, Set(String))

local function read_wikilink(text, at, run)
	--: is(text, String); is(run, markdown.InlineParser)
	--: returns(Optional(Number))
	local is_embedded = text:sub(at, at) == "!"
	local open = is_embedded and at + 1 or at
	local ends = text:sub(open, open + 1) == "[[" and text:find("]]", open + 2, true)
	if not ends then return nil end
	local inner = text:sub(open + 2, ends - 1)
	if inner == "" or inner:find("[%[%]\n]") then return nil end
	-- In a table "\|" stands for it.
	local bar, after_bar = inner:match("()\\?|()")
	local target = bar and inner:sub(1, bar - 1) or inner
	if not target:find("%S") then return nil end
	local from, to = open + 2, ends
	if after_bar and open + 1 + after_bar < ends then from = open + 1 + after_bar end
	local address = "[[" .. target .. "]]"
	local ending = (target:match("^[^#]*") or ""):match("%.(%w+)%s*$")
	local is_picture = is_embedded and ending ~= nil and PICTURES[ending:lower()] == true
	run.add_inline_mark(function(from_byte, to_byte)
		if is_picture then return { discriminator = "image", start_byte = from_byte, end_byte = to_byte, destination = address, title = nil }
		elseif is_embedded then return { discriminator = "embed", start_byte = from_byte, end_byte = to_byte, destination = address }
		else return { discriminator = "link", start_byte = from_byte, end_byte = to_byte, destination = address, title = nil } end
	end, at, from, to, ends + 2)
	run.add_inline_text(text:sub(from, to - 1), from, to, true, "wiki")
	return ends + 2
end
M.wikilink = { trigger_characters = "[!", parse = read_wikilink } --: is(M.wikilink, SpanRule)

function M.highlight(sign)
	--: is(sign, String)
	--: returns(SpanRule)
	return { trigger_characters = sign:sub(1, 1), parse = function(text, at, run)
		if text:sub(at, at + #sign - 1) ~= sign or text:find("^%s", at + #sign) or text:sub(at + #sign, at + #sign) == sign:sub(1, 1) then return nil end
		local ends = text:find(sign, at + #sign + 1, true)
		if not ends or text:sub(ends - 1, ends - 1):find("%s") then return nil end
		run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "style", start_byte = from_byte, end_byte = to_byte, text_style = "highlighted" } end, at, at + #sign, ends, ends + #sign)
		return ends + #sign
	end }
end

M.comment = { trigger_characters = "%", parse = function(text, at, run)
	local inner, ends = text:match("^%%%%(.-)%%%%()", at)
	if not inner or not ends then return nil end
	run.add_inline_mark(function(from_byte) return { discriminator = "comment", start_byte = from_byte, end_byte = from_byte, author_name = nil, text = inner:match("^%s*(.-)%s*$") or "" } end, at, ends, ends, ends)
	return ends
end } --: is(M.comment, SpanRule)

function M.tag(take)
	--: is(take, Function({ String, Number }, { Optional(String), Optional(Number) }))
	--: returns(SpanRule)
	return { trigger_characters = "#", parse = function(text, at, run)
		if at > 1 and not text:find("^[%s(]", at - 1) then return nil end
		local name, ends = take(text, at + 1)
		if not name or not ends then return nil end
		local own = name
		run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "tag", start_byte = from_byte, end_byte = to_byte, name = own } end, at, at, ends, ends)
		run.add_inline_text(text:sub(at, ends - 1), at, ends, true, "tag")
		return ends
	end }
end

M.block_name = { trigger_characters = " \n^", parse = function(text, at, run)
	local ends = text:match("^[ \n]*%^[%w%-]+[ \t]*()$", at) or text:match("^ *%^[%w%-]+[ \t]*()\n", at)
	if not ends or at > 1 and text:sub(at, at) == "^" and not text:find("^%]%]", at - 2) then return nil end
	-- Nothing of it is said, but the rule has done something.
	run.add_inline_mark(function() return nil end, at, ends, ends, ends)
	return ends
end } --: is(M.block_name, SpanRule)

local function never()
	--: returns(Boolean)
	return false
end
M.comment_block = { parse = function(lines, number)
	local line = lines[number]
	if not line or not line.text:find("^%%%%") or line.text:find("%%%%", 3) then return nil end
	local last = number + 1
	while true do
		local own = lines[last]
		if not own or own.text:find("%%%%") then return last + 1 end
		last = last + 1
	end
end, ends_paragraph = never } --: is(M.comment_block, BlockRule)

local function around(mark, under, _, lose)
	if mark.discriminator == "style" then
		if mark.text_style ~= "highlighted" or under:find("^%s") or under:find("%s$") or under:find("==", 1, true) then return nil end
		return { opening = "==", closing = "==", replacement = nil }
	elseif mark.discriminator == "tag" then return { opening = "", closing = "", replacement = under }
	elseif mark.discriminator == "embed" or mark.discriminator == "link" or mark.discriminator == "image" then
		local target = mark.destination:match("^%[%[(.*)%]%]$")
		if not target then
			if mark.discriminator ~= "embed" then return nil end
			lose("the embedded content of " .. mark.destination, "it isn't a note here")
			return { opening = "", closing = "", replacement = nil }
		end
		local text = under ~= target and under ~= "" and "|" .. under:gsub("[|%[%]\n]", " ") or ""
		return { opening = (mark.discriminator == "link" and "" or "!") .. "[[" .. target .. text .. "]]", closing = "", replacement = "" }
	else return nil end
end
--: is(around, markdown.MarkSerializer)
M.delimiters_from_mark = around

function M.create_syntax_rules(blocks, spans, own_signs, has_front)
	--: is(blocks, List(BlockRule)); is(spans, List(SpanRule)); is(own_signs, markdown.MarkdownSerializerExtension); is(has_front, Boolean)
	--: returns(markdown.MarkdownSyntax)
	local own = { block_rules = {}, inline_rules = {}, serializer_extension = own_signs, is_front_matter_certain = has_front } --: is(own, markdown.MarkdownSyntax)
	for _, one in ipairs(blocks) do own.block_rules[#own.block_rules + 1] = one end
	for _, one in ipairs(markdown.default_syntax.block_rules) do own.block_rules[#own.block_rules + 1] = one end
	for _, one in ipairs(spans) do own.inline_rules[#own.inline_rules + 1] = one end
	for _, one in ipairs(markdown.default_syntax.inline_rules) do own.inline_rules[#own.inline_rules + 1] = one end
	return own
end

function M.open(create_nested_markup_writer, html_serializer, tools, content, parts)
	--: is(create_nested_markup_writer, nested_markup.NestedMarkupWriterConstructor)
	--: is(html_serializer, html_serializers.HtmlSerializer)
	--: is(tools, results.EventLoop); is(content, String); is(parts, markdown.MarkdownSyntax)
	--: returns(Optional(documents.Document), Optional(source.ParsedDocument), Optional(String))
	local language = markdown.create_syntax(create_nested_markup_writer, html_serializer, parts)
	local reading, why = language.parse({ content })
	if not reading then return nil, nil, why end
	return source.create_document(tools, markdown.FORMAT, language, { content = content, part_texts = { content }, parsed_document = reading, pack_parts = source.pack_text(tools), add_format_functions = function() end, is_text = true }), reading, nil
end

function M.links(document, reading)
	--: is(document, documents.Document); is(reading, source.ParsedDocument)
	--: returns(List(keepings.RawLink))
	local all = {}
	--: is(all, List(keepings.RawLink))
	for _, block in ipairs(documents.list_text_blocks(document.blocks)) do
		for _, mark in ipairs(block.marks) do
			local address = nil
			--: is(address, Optional(String))
			if mark.discriminator == "link" then address = mark.destination elseif mark.discriminator == "image" then address = mark.destination elseif mark.discriminator == "embed" then address = mark.destination else continue end
			local at = reading.mark_places[mark]
			if address and at then
				all[#all + 1] = { block = block, from_byte = mark.start_byte, to_byte = mark.end_byte, property_name = nil, is_embedded = mark.discriminator ~= "link", address = address, from_source = at.source_start_byte, to_source = at.source_end_byte }
			end
		end
	end
	return all
end

function M.tags(document)
	--: is(document, documents.Document)
	--: returns(List(String))
	local all, known = {}, {}
	--: is(all, List(String)); is(known, Set(String))
	for _, block in ipairs(documents.list_text_blocks(document.blocks)) do
		for _, mark in ipairs(block.marks) do
			if mark.discriminator ~= "tag" then continue end
			if not known[mark.name] then all[#all + 1], known[mark.name] = mark.name, true end
		end
	end
	return all
end

-- Those that are said before the text, and those in it that aren't there yet.
function M.with_tags(properties, document)
	--: is(properties, List(property.Property)); is(document, documents.Document)
	--: returns(List(property.Property))
	local known = {}
	--: is(known, Set(String))
	for _, one in ipairs(property.list_texts(properties, property.names.tag)) do known[one] = true end
	for _, one in ipairs(M.tags(document)) do if not known[one] then properties[#properties + 1] = property.create_tag_property(one) end end
	return properties
end

function M.line(content, at)
	--: is(content, String); is(at, Number)
	--: returns(Number, Number)
	local from = at
	while from > 0 and content:sub(from, from) ~= "\n" do from = from - 1 end
	local ends = content:find("\r?\n", at + 1) or #content + 1
	return from, ends - 1
end

function M.parse(written)
	--: is(written, String)
	--: returns(Optional(Form))
	local is_embedded = written:sub(1, 1) == "!"
	local rest = is_embedded and written:sub(2) or written
	local inner = rest:match("^%[%[(.*)%]%]$")
	if inner then
		local target, bar, text = inner:match("^(.-)(\\?|)(.*)$")
		target = target or inner
		return { is_embedded = is_embedded, is_wiki = true, target = target:match("^[^#]*") or "", part = target:match("#(.*)$"), text = text, tail = bar or "" }
	end
	-- The last "](" is the one, unless there is one in the address, which isn't written like that by anybody.
	local text, address, tail = rest:match("^%[(.*)%]%(%s*<([^<>]*)>(.*)%)$")
	if not text then text, address, tail = rest:match("^%[(.*)%]%(%s*([^%s]*)(.*)%)$") end
	if not text or not address or not tail then return nil end
	return { is_embedded = is_embedded, is_wiki = false, target = address:match("^[^#]*") or "", part = address:match("#(.*)$"), text = text, tail = tail }
end

function M.decoded(address)
	--: is(address, String)
	--: returns(String)
	return (address:gsub("%%(%x%x)", function(digits)
		--: is(digits, String)
		return string.char(tonumber(digits, 16) or 0)
	end))
end
function M.encoded(address)
	--: is(address, String)
	--: returns(String)
	return (address:gsub("[%c %%()<>\"\\%[%]?|^`{}]", function(sign)
		--: is(sign, String)
		return ("%%%02X"):format(sign:byte() or 0)
	end))
end

-- An address that isn't one of a note, as what is between the brackets of a link.
function M.percent_encode_external_url(address)
	--: is(address, String)
	--: returns(String)
	return (address:gsub("[%s()<>\\]", function(sign)
		--: is(sign, String)
		return ("%%%02X"):format(sign:byte() or 0)
	end))
end
-- What a line of Markdown says.
function M.plain_text_from_line(line, parts)
	--: is(line, String); is(parts, markdown.MarkdownSyntax)
	--: returns(String)
	local reading = markdown.create_markdown_parser(parts)({ line })
	local first = reading and documents.list_text_blocks(reading.blocks)[1]
	return first and first.text or line
end

-- As it's written for a form.
function M.serialize_link(form)
	--: is(form, Form)
	--: returns(String)
	local part = form.part and "#" .. form.part or ""
	local sign = form.is_embedded and "!" or ""
	if form.is_wiki then return sign .. "[[" .. form.target .. part .. (form.text and (form.tail ~= "" and form.tail or "|") .. form.text or "") .. "]]" end
	return sign .. "[" .. (form.text or "") .. "](" .. form.target .. part .. form.tail .. ")"
end

function M.tasks(document, reading, content)
	--: is(document, documents.Document); is(reading, source.ParsedDocument); is(content, String)
	--: returns(List(Box))
	local all = {}
	--: is(all, List(Box))
	local look
	local function look_in(block)
		--: is(block, documents.DocumentBlock)
		--: returns()
		if block.discriminator == "list" then
			for _, item in ipairs(block.items) do
				local first = item.blocks[1]
				local own = first and documents.text_block_from_block(first)
				local place = own and reading.text_places[own]
				local piece = place and place.source_segments[1]
				local is_checked = item.is_checked
				if is_checked ~= nil and first and piece then
					local from, to = M.line(content, piece.source_start_byte)
					local before, text = content:sub(from + 1, to):match("^(.-%[[ xX]%][ \t]+)(.*)$")
					if before and text then all[#all + 1] = { block = first, is_done = is_checked, from_source = from, to_source = to, text = text, before = before } end
				end
				look(item.blocks)
			end
		else look(documents.list_child_blocks(block)) end
	end
	look = function(blocks)
		--: is(blocks, List(documents.DocumentBlock))
		--: returns()
		for _, block in ipairs(blocks) do look_in(block) end
	end
	look(document.blocks)
	return all
end

-- What somebody typed, so that it's a text and nothing else. Lines stay lines, and an empty one ends a paragraph.
function M.blocks_typed(text)
	--: is(text, String)
	--: returns(List(documents.DocumentBlock))
	local blocks = {}
	--: is(blocks, List(documents.DocumentBlock))
	for part in (text:gsub("\r\n?", "\n"):gsub("\n[ \t]*\n%s*", "\0") .. "\0"):gmatch("(.-)%z") do
		local own = part:match("^%s*(.-)%s*$") or ""
		if own ~= "" then blocks[#blocks + 1] = { discriminator = "paragraph", text = own:gsub("[ \t]*\n[ \t]*", "\n"), marks = {} } end
	end
	return blocks
end
function M.markdown_from_plain_text(create_nested_markup_writer, html_serializer, text, own)
	--: is(create_nested_markup_writer, nested_markup.NestedMarkupWriterConstructor)
	--: is(html_serializer, html_serializers.HtmlSerializer)
	--: is(text, String); is(own, markdown.MarkdownSerializerExtension)
	--: returns(String)
	return markdown.serialize(create_nested_markup_writer, html_serializer, M.blocks_typed(text), function() end, 1, own)
end

-- Behind all that is there, as a paragraph of its own.
function M.appended(content, text)
	--: is(content, String); is(text, String)
	--: returns(String)
	local break_ = content:match("\r?\n") or "\n"
	text = text:gsub("\n", break_)
	if content == "" then return text .. break_ end
	local gap = content:find("\n\r?\n$") and "" or content:find("\n$") and break_ or break_ .. break_
	return content .. gap .. text .. break_
end

-- By their names, with the blocks that these are of. One that stands alone is that of what is before it, and one below a quote, without its sign, is that of the quote.
function M.block_names(content, document, reading)
	--: is(content, String); is(document, documents.Document); is(reading, source.ParsedDocument)
	--: returns(Map(String, documents.DocumentBlock))
	local names, previous = {}, nil
	--: is(names, Map(String, documents.DocumentBlock)); is(previous, Optional(documents.DocumentBlock))
	local function look(blocks, quote)
		--: is(blocks, List(documents.DocumentBlock)); is(quote, Optional(documents.DocumentBlock))
		--: returns()
		for _, block in ipairs(blocks) do
			local own = documents.text_block_from_block(block)
			if own then
				local place = reading.text_places[own]
				local last = place and place.source_segments[#place.source_segments]
				local at = last and last.source_end_byte or place and place.insertion_byte
				local can_have = true
				if own.discriminator == "code" then can_have = false else can_have = true end
				if can_have and place and at then
					local from, to = M.line(content, at)
					local name = (" " .. content:sub(from + 1, to)):match("[%s%]]%^([%w%-]+)%s*$")
					local below = content:match("^[^\n]*\n%^([%w%-]+)[ \t]*\r?\n", from + 1) or content:match("^[^\n]*\n%^([%w%-]+)[ \t]*$", from + 1)
					if below and own.text ~= "" then names[below] = names[below] or quote or block
					elseif name and own.text ~= "" then names[name] = names[name] or block
					elseif name and content:sub(from + 1, to):find("^[%s>]*%^[%w%-]+%s*$") then
						local before = previous
						if before then names[name] = names[name] or before end
					end
				end
			else
				local go = look
				go(documents.list_child_blocks(block), quote or block.discriminator == "quote" and block or nil)
			end
			if not own or own.text ~= "" then previous = block end
		end
	end
	look(document.blocks, nil)
	return names
end

-- The name that a link has for a block, and the content in which it has it.
function M.name_block(content, read_, block)
	--: is(content, String); is(read_, keepings.Read); is(block, documents.DocumentBlock)
	--: returns(Optional(String), Optional(String), Optional(String))
	local names_there = M.block_names(content, read_.document, read_.reading)
	for name, one in pairs(names_there) do if one == block then return name, content, nil end end
	local at = read_.reading.block_places[block]
	local own = documents.text_block_from_block(block)
	local place = own and read_.reading.text_places[own]
	local last = place and place.source_segments[#place.source_segments]
	if not at then return nil, nil, "links can't point to this" end
	local name = hash.hex_from_bytes(hash.sha1(content .. at.source_start_byte)):sub(1, 6)
	while names_there[name] do name = hash.hex_from_bytes(hash.sha1(name)):sub(1, 6) end
	if (block.discriminator == "paragraph" or block.discriminator == "heading") and last then
		local _, ends = M.line(content, last.source_end_byte)
		local stop = ends
		while stop > last.source_end_byte and content:sub(stop, stop):find("[ \t]") do stop = stop - 1 end
		return name, content:sub(1, stop) .. " ^" .. name .. content:sub(ends + 1), nil
	end
	local break_ = content:find("\r\n", 1, true) and "\r\n" or "\n"
	return name, content:sub(1, at.source_end_byte) .. break_ .. break_ .. at.line_prefix .. "^" .. name .. content:sub(at.source_end_byte + 1), nil
end

return M
