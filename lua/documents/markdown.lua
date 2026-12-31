-- Markdown (CommonMark 0.31.2), with what GitHub and pandoc add: tables, boxes to check, struck text, notes, citations, formulas, who wrote it.
--
--   markdown.reader(tools, parts) -> a Reader whose Documents can be changed in place. parts: a Parts, or nil for markdown.usual
--   markdown.writer(tools) -> a Writer. markdown.FORMAT
--   markdown.written(blocks, lose, first_note, own) -> the blocks as Markdown. own: that of the Parts, or nil
--
-- Parts: what this Markdown consists of. Whoever wants another one makes another list, from these functions and own ones:
--   blocks: a list of BlockRules, tried in this order at each line where a block can begin. The last has to take any line
--     read(lines, number, inside) -> the number of the line after what it read, or nil if nothing of its kind begins there
--     ends_paragraph(line) -> whether a paragraph ends where this begins, without an empty line
--   spans: a list of SpanRules, tried in this order at each byte that is in `first`
--     read(text, at, run, inside) -> where it goes on in text, or nil
--   own: what this Markdown has and others don't, or nil. around(mark, under, text, lose): how a mark is written, or nil: as in others. guard(text): a text that is escaped as in others, so that nothing
--     in it is a sign of these
--   is_front_certain: whether what is between two lines of "---" at the beginning is never text, whatever it looks like
--   Lines are without what is around them, such as "> ", and know where they come from.
--   Inside is what a BlockRule may use: put(block, from_line, to_line), fill(block, lines): with a text, once all links are known; blocks(lines, before) -> what is in them;
--     reading, source, links, notes, before
--   Run is what a SpanRule may use: say(text, from, to, is_exact, kind): text, and which bytes of the run's text it stands for. kind: nil for a usual text; "code"; others can't be changed by a
--     letter, such as "formula". mark(make, from, inner_from, inner_to, to): what is between
--     inner_from and inner_to is read, and gets the mark. delimiter(from, to, can_open, can_close): of "*" and the like, paired at the end by markdown.pair. text: whole. first, last: what is read of it now:
--     all of it, or what is in a mark
--
-- In the text a line break in the source is a space, and one that is to be seen is a line break. What isn't in it: HTML other than for looks, which is an "unknown" mark.
-- Tabs in the middle of what they indent, and letters beyond ASCII that are punctuation, aren't read as CommonMark has them in all cases.
local bit = require("bit")
local documents = require("documents.document")
local html = require("documents.html")
local nesting = require("documents.nested_markup")
local results = require("results")
local source = require("documents.source_mapped_document")
local tags = require("documents.source_mapped_xml")

local M = {}

--: local Block = documents.DocumentBlock
--: local TextBlock = documents.TextBlock
--: local Mark = documents.InlineMark
--: local Reading = source.ParsedDocument
-- from: of its text in the source. pad: how many spaces its text begins with that aren't there, as they are a part of a tab. to: where the line ends in the source
-- is_lazy: it goes on with a paragraph of something that it isn't marked as a part of
--: Line = { text = String, text_start_byte = Number, pad = Number, to = Number, is_lazy = Optional(Boolean) }
--: LinkTo = { address = String, title = Optional(String) }
--: NoteText = { lines = List(Line), from = Number, to = Number, is_used = Boolean }
--: Inside = { put = Function({ Block, Number, Number }, {}), fill = Function({ TextBlock, List(Line), String }, {}), blocks = Function({ List(Line), String }, { List(Block) }), reading = Reading, source = String, links = Map(String, LinkTo), notes = Map(String, NoteText), before = String, ends_paragraph = Function({ Line }, { Boolean }) }
--: BlockRule = { read = Function({ List(Line), Number, Inside }, { Optional(Number) }), ends_paragraph = Function({ Line }, { Boolean }) }
--: MarkFactory = Function({ Number, Number, String }, { Optional(Mark) })
--: InlineParser = { text = String, add_inline_text = Function({ String, Number, Number, Boolean, Optional(String) }, {}), add_inline_mark = Function({ MarkFactory, Number, Number, Number, Number }, {}), delimiter = Function({ Number, Number, Boolean, Boolean }, {}), at = Function({ Number }, { Number }), first = Number, last = Number, inside = Inside, can_link = Boolean }
--: SpanRule = { trigger_characters = String, read = Function({ String, Number, InlineParser }, { Optional(Number) }) }
--: MarkSerializer = Function({ Mark, String, String, html.DataLossCallback }, { Optional(nesting.Written) })
--: MarkdownSerializerExtension = { serialize_mark = MarkSerializer, guard = Function({ String }, { String }) }
--: Parts = { blocks = List(BlockRule), inline_rules = List(SpanRule), serializer_extension = Optional(MarkdownSerializerExtension), is_front_certain = Optional(Boolean) }

M.FORMAT = { name = "Markdown", file_extension = "md" } --: is(M.FORMAT, documents.DocumentFormat)

local PUNCTUATION = "[!-/:-@%[\\%]^_`{-~]"

local function is_blank(line)
	--: is(line, Optional(Line))
	--: returns(Boolean)
	return not line or not line.text:find("[^ \t]")
end
local function indent_of(text)
	--: is(text, String)
	--: returns(Number)
	local columns = 0
	for one in text:gmatch("[ \t]") do
		if text:sub(1, 1) ~= " " and text:sub(1, 1) ~= "\t" then break end
		columns = one == "\t" and columns + 4 - columns % 4 or columns + 1
		text = text:sub(2)
	end
	return columns
end
-- The line without so many columns of its indentation.
local function without(line, columns)
	--: is(line, Line); is(columns, Number)
	--: returns(Line)
	local text, from, pad, taken = line.text, line.text_start_byte, line.pad, 0
	while taken < columns do
		local first = text:sub(1, 1)
		if first == " " then
			text, taken = text:sub(2), taken + 1
			if pad > 0 then pad = pad - 1 else from = from + 1 end
		elseif first == "\t" then
			local width = 4 - taken % 4
			text, from, pad = (" "):rep(width) .. text:sub(2), from + 1, width
		else break end
	end
	return { text = text, text_start_byte = from, pad = pad, to = line.to }
end
-- The line from this byte of its text on (1 is the first).
local function after(line, at)
	--: is(line, Line); is(at, Number)
	--: returns(Line)
	return { text = line.text:sub(at), text_start_byte = line.text_start_byte + math.max(0, at - 1 - line.pad), pad = math.max(0, line.pad - at + 1), to = line.to }
end
local function trimmed(line)
	--: is(line, Line)
	--: returns(Line)
	local start = line.text:find("[^ \t]") or #line.text + 1
	local own = after(line, start)
	own.text = own.text:match("^(.-)[ \t]*$") or ""
	return own
end
-- What is left of a line without the signs of all that it's in.
local function innermost(line)
	--: is(line, Line)
	--: returns(Line)
	local text, before = line.text, nil
	--: is(before, Optional(String))
	while text ~= before do
		before = text
		text = text:gsub("^ ? ? ?> ?", "")
		if not text:find("^ ? ? ?[*_%-][ *_%-]*$") then text = text:gsub("^ ? ? ?[%-+*]%s", ""):gsub("^ ? ? ?%d+[.)]%s", "") end
	end
	return { text = text, text_start_byte = line.text_start_byte, pad = 0, to = line.to }
end
local function lazy(line)
	--: is(line, Line)
	--: returns(Line)
	local own = trimmed(line)
	own.is_lazy = true
	return own
end
local function never()
	--: returns(Boolean)
	return false
end

local function label_of(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%s+", " "):match("^ ?(.-) ?$") or ""):lower()
end

local function unescaped(text)
	--: is(text, String)
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	-- An escaped "&" begins no entity.
	local at = 1
	while at <= #text do
		local found = text:find("[\\&]", at)
		if not found then break end
		parts[#parts + 1] = text:sub(at, found - 1)
		local said, stop = nil, found
		if text:sub(found, found) == "&" then said, stop = tags.decode_character_reference(text, found, true) end
		if said then parts[#parts + 1], at = said, stop
		elseif text:find("^\\" .. PUNCTUATION, found) then parts[#parts + 1], at = text:sub(found + 1, found + 1), found + 2
		else parts[#parts + 1], at = text:sub(found, found), found + 1 end
	end
	parts[#parts + 1] = text:sub(at)
	return table.concat(parts)
end

-- Where the bracket that begins at `at` ends, past code and escaped ones.
local function closing(text, at)
	--: is(text, String); is(at, Number)
	--: returns(Optional(Number))
	local depth, place = 0, at
	while true do
		local found = text:find("[%[%]\\`<]", place)
		if not found then return nil end
		local sign = text:sub(found, found)
		if sign == "\\" then place = found + 2
		elseif sign == "`" then
			local signs = text:match("^`+", found) or "`"
			local where = found + #signs
			local stop = nil
			--: is(stop, Optional(Number))
			while not stop do
				local first, last = text:find("`+", where)
				if not first or not last then break end
				if last - first + 1 == #signs then stop = last + 1 end
				where = last + 1
			end
			place = stop or found + #signs
		elseif sign == "<" then place = text:match("^<%a[%w+.%-]*:?[^<>]*>()", found) or found + 1
		else
			depth = depth + (sign == "[" and 1 or -1)
			if depth == 0 then return found end
			place = found + 1
		end
	end
end

-- Blocks

local RULES = {}
--: is(RULES, Map(String, BlockRule))

function M.heading(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local line = lines[number]
	if not line then return nil end
	local signs, at = line.text:match("^ ? ? ?(#+)()")
	if not signs or not at or #signs > 6 or not line.text:find("^[ \t]", at) and at <= #line.text then return nil end
	local own = trimmed(after(line, at))
	own.text = own.text:gsub("[ \t]+#+$", ""):gsub("^#+$", "")
	local name, start = own.text:match("%s*{#([%w_:.%-]+)[^{}]*}$"), own.text:find("%s*{#[%w_:.%-]+[^{}]*}$")
	if name and start then own.text = own.text:sub(1, start - 1) end
	local block = { discriminator = "heading", text = "", marks = {}, level = #signs, name = name }
	--: is(block, TextBlock)
	inside.fill(block, { own }, "heading")
	inside.put(block, number, number)
	return number + 1
end
RULES.heading = { read = M.heading, ends_paragraph = function(line)
	local signs, at = line.text:match("^ ? ? ?(#+)()")
	return signs ~= nil and at ~= nil and #signs <= 6 and (at > #line.text or line.text:find("^[ \t]", at) ~= nil)
end }

local function is_line(text)
	--: is(text, String)
	--: returns(Boolean)
	local first = text:match("^ ? ? ?([*_%-])")
	if not first then return false end
	local count = 0
	for one in text:gmatch("[^ \t]") do
		if one ~= first then return false end
		count = count + 1
	end
	return count >= 3
end
function M.line(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local line = lines[number]
	if not line or not is_line(line.text) then return nil end
	inside.put({ discriminator = "thematic break" }, number, number)
	return number + 1
end
RULES.line = { read = M.line, ends_paragraph = function(line) return is_line(line.text) end }

local function fence_of(text)
	--: is(text, String)
	local spaces, fence, info = text:match("^( ? ? ?)([`~]+)(.*)$")
	if not spaces or not fence or not info or #fence < 3 or fence:find("`~", 1, true) or fence:find("~`", 1, true) then return nil end
	if fence:sub(1, 1) == "`" and info:find("`", 1, true) then return nil end
	return #spaces, fence, info
end
-- A block of code whose text are these lines; each keeps its line break.
local function code_of(lines, first, last, language, inside, columns)
	--: is(lines, List(Line)); is(first, Number); is(last, Number); is(language, Optional(String)); is(inside, Inside); is(columns, Number)
	--: returns(TextBlock)
	local own = source.create_text_builder(1, inside.reading.mark_places)
	local start = lines[first - 1]
	local empty_at = start and start.to or 0
	for i = first, last do
		local line = lines[i]
		if line then
			line = without(line, columns)
			if line.pad > 0 then own.add_text((" "):rep(line.pad), line.text_start_byte - 1, line.text_start_byte, false, "tab") end
			own.add_text(line.text:sub(line.pad + 1), line.text_start_byte, line.text_start_byte + #line.text - line.pad, true, "code")
			local following = lines[i + 1]
			if i < last and following then
				local next_ = without(following, columns)
				own.add_text("\n", line.to, next_.text_start_byte - (next_.pad > 0 and 1 or 0), next_.text_start_byte == line.to + 1 and next_.pad == 0, "code")
			end
		end
	end
	local block = { discriminator = "code", text = own.get_text(), marks = own.marks, language = language }
	--: is(block, TextBlock)
	inside.reading.text_places[block] = own.create_text_place("fenced", first > last and empty_at or nil, inside.before)
	return block
end
function M.fenced_code(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local line = lines[number]
	if not line then return nil end
	local columns, fence, info = fence_of(line.text)
	if not columns or not fence or not info then return nil end
	local last = number
	while true do
		last = last + 1
		local own = lines[last]
		if not own then break end
		local close = own.text:match("^ ? ? ?([`~]+)[ \t]*$")
		if close and #close >= #fence and close == fence:sub(1, 1):rep(#close) then break end
	end
	local language = unescaped(info:match("^%s*(%S*)") or "")
	local braced = info:match("^%s*{%s*%.([%w_%-+]+)")
	inside.put(code_of(lines, number + 1, math.min(last - 1, #lines), braced or language ~= "" and language or nil, inside, columns), number, math.min(last, #lines))
	return last + 1
end
RULES.fenced_code = { read = M.fenced_code, ends_paragraph = function(line) return fence_of(line.text) ~= nil end }

function M.formula(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local line = lines[number]
	if not line or not line.text:find("^ ? ? ?%$%$[ \t]*$") then return nil end
	local last = number + 1
	while true do
		local own = lines[last]
		if not own or is_blank(own) then return nil end
		if own.text:find("^ ? ? ?%$%$[ \t]*$") then break end
		last = last + 1
	end
	local first, ends = lines[number], lines[last]
	if not first or not ends then return nil end
	local texts = {}
	--: is(texts, List(String))
	for i = number + 1, last - 1 do texts[#texts + 1] = (lines[i] or line).text end
	local said = table.concat(texts, "\n")
	local own = source.create_text_builder(1, inside.reading.mark_places)
	own.add_text(said, first.text_start_byte, ends.to, false, "formula")
	own.add_mark({ discriminator = "formula", start_byte = 0, end_byte = #said, notation = "TeX", source = said, is_display = true }, first.text_start_byte, ends.to, ends.to, ends.to)
	local block = { discriminator = "paragraph", text = said, marks = own.marks }
	--: is(block, TextBlock)
	inside.reading.text_places[block] = own.create_text_place("paragraph", nil, inside.before)
	inside.put(block, number, last)
	return last + 1
end
RULES.formula = { read = M.formula, ends_paragraph = function(line) return line.text:find("^ ? ? ?%$%$[ \t]*$") ~= nil end }

function M.quote(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local inner, at = {}, number
	--: is(inner, List(Line))
	while true do
		local line = lines[at]
		if not line then break end
		local start = line.text:match("^ ? ? ?>()")
		if start then
			local own = after(line, start)
			if own.text:find("^[ \t]") then own = without(own, 1) end
			inner[#inner + 1] = own
		else
			-- What goes on without the sign belongs to it if it goes on with a paragraph.
			local previous = inner[#inner]
			if is_blank(line) or not previous or inside.ends_paragraph(line) then break end
			previous = innermost(previous)
			if is_blank(previous) or inside.ends_paragraph(previous) or indent_of(previous.text) >= 4 then break end
			inner[#inner + 1] = lazy(line)
		end
		at = at + 1
	end
	if at == number then return nil end
	inside.put({ discriminator = "quote", blocks = inside.blocks(inner, inside.before .. "> ") }, number, at - 1)
	return at
end
RULES.quote = { read = M.quote, ends_paragraph = function(line) return line.text:find("^ ? ? ?>") ~= nil end }

--: Marker = { sign = String, number = Optional(Number), width = Number, is_empty = Boolean }
local function marker_of(text)
	--: is(text, String)
	--: returns(Optional(Marker))
	local spaces, digits, sign, at = text:match("^( ? ? ?)(%d*)([%-+*.)])()")
	if not spaces or not digits or not sign or not at then return nil end
	if (digits == "") == (sign == "." or sign == ")") or #digits > 9 then return nil end
	local rest = text:sub(at)
	if rest ~= "" and not rest:find("^[ \t]") or is_line(text) then return nil end
	local is_empty = not rest:find("[^ \t]")
	local gap = indent_of(rest)
	if is_empty or gap > 4 then gap = 1 end
	return { sign = sign, number = tonumber(digits), width = #spaces + #digits + 1 + gap, is_empty = is_empty }
end
function M.list(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local first = lines[number]
	local begins = first and marker_of(first.text)
	if not first or not begins or first.is_lazy then return nil end
	local items, at, last_line = {}, number, number
	--: is(items, List(documents.ListItem))
	while true do
		local line = lines[at]
		local marker = line and marker_of(line.text)
		if not line or not marker or marker.sign ~= begins.sign then break end
		local start = line.text:match("^ ? ? ?%d*[%-+*.)]()")
		local head = after(line, start or 1)
		if head.text:find("[^ \t]") then head = without(head, marker.width - (start or 1) + 1) else
			local empty = { text = "", text_start_byte = line.to, pad = 0, to = line.to } --: is(empty, Line)
			head = empty
		end
		local inner = { head }
		--: is(inner, List(Line))
		at, last_line = at + 1, at
		local are_blank = 0
		while true do
			local own = lines[at]
			if not own then break end
			if is_blank(own) then
				-- An item that begins with an empty line ends with the next one.
				if marker.is_empty and #inner == 1 then
					while lines[at] and is_blank(lines[at]) do at = at + 1 end
					break
				end
				are_blank = are_blank + 1
				inner[#inner + 1] = { text = "", text_start_byte = own.to, pad = 0, to = own.to }
			elseif indent_of(own.text) >= marker.width then
				inner[#inner + 1] = without(own, marker.width)
				are_blank, last_line = 0, at
			else
				local previous = inner[#inner]
				if are_blank > 0 or not previous or marker_of(own.text) and not own.is_lazy or inside.ends_paragraph(own) then break end
				previous = innermost(previous)
				if is_blank(previous) or inside.ends_paragraph(previous) or indent_of(previous.text) >= 4 then break end
				inner[#inner + 1] = lazy(own)
				last_line = at
			end
			at = at + 1
		end
		for _ = 1, are_blank do table.remove(inner) end
		local is_checked, first_inner = nil, inner[1]
		--: is(is_checked, Optional(Boolean))
		if first_inner then
			local box = first_inner.text:match("^%[([ xX])%][ \t]")
			if box then
				is_checked = box ~= " "
				inner[1] = after(first_inner, 5)
			end
		end
		items[#items + 1] = { blocks = inside.blocks(inner, inside.before .. (" "):rep(marker.width)), is_checked = is_checked }
	end
	inside.put({ discriminator = "list", items = items, is_ordered = begins.number ~= nil, first_item_number = begins.number or 1 }, number, last_line)
	return last_line + 1
end
RULES.list = { read = M.list, ends_paragraph = function(line)
	local marker = marker_of(line.text)
	return marker ~= nil and not marker.is_empty and (marker.number or 1) == 1
end }

function M.indented_code(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local line = lines[number]
	if not line or is_blank(line) or indent_of(line.text) < 4 then return nil end
	local last, at = number, number + 1
	while true do
		local own = lines[at]
		if not own then break end
		if indent_of(own.text) >= 4 and not is_blank(own) then last = at elseif not is_blank(own) then break end
		at = at + 1
	end
	inside.put(code_of(lines, number, last, nil, inside, 4), number, last)
	return last + 1
end
RULES.indented_code = { read = M.indented_code, ends_paragraph = never }

local HTML_BLOCKS = {}
--: is(HTML_BLOCKS, Set(String))
for one in ("address article aside base basefont blockquote body caption center col colgroup dd details dialog dir div dl dt fieldset figcaption figure footer form frame frameset h1 h2 h3 h4 h5 h6 head header hr html iframe legend li link main menu menuitem " ..
	"nav noframes ol optgroup option p param search section summary table tbody td tfoot th thead title tr track ul"):gmatch("%S+") do HTML_BLOCKS[one] = true end
-- What ends it: a pattern, or "" for an empty line. CommonMark, 4.6
local function html_end(text)
	--: is(text, String)
	--: returns(Optional(String), Boolean)
	local own = text:match("^ ? ? ?(<.*)$")
	if not own then return nil, false end
	local low = own:lower()
	local raw = low:match("^<(%a+)[%s>]") or low:match("^<(%a+)$")
	if raw and (raw == "script" or raw == "pre" or raw == "style" or raw == "textarea") then return "</" .. raw .. ">", true end
	if own:find("^<!%-%-") then return "%-%->", true end
	if own:find("^<%?") then return "%?>", true end
	if own:find("^<!%a") then return ">", true end
	if own:find("^<!%[CDATA%[") then return "%]%]>", true end
	local name = low:match("^</?([%a][%w%-]*)[%s/>]") or low:match("^</?([%a][%w%-]*)$")
	if name and HTML_BLOCKS[name] then return "", true end
	if own:find("^<%a[%w%-]*[^<>]*>[ \t]*$") or own:find("^</%a[%w%-]*%s*>[ \t]*$") then
		if own:find("^<%a[%w%-]*%s*/?>") or own:find("^</") or own:find("^<%a[%w%-]*%s+[%a_:][^<>]*>") then return "", false end
	end
	return nil, false
end
function M.html(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local line = lines[number]
	local pattern = line and html_end(line.text)
	if not line or not pattern then return nil end
	local last = number
	while true do
		local own = lines[last]
		if not own then last = last - 1 break end
		if pattern == "" and is_blank(own) then last = last - 1 break end
		if pattern ~= "" and own.text:lower():find(pattern) then break end
		last = last + 1
	end
	local ends = lines[last]
	if not ends then return number + 1 end
	local text = inside.source:sub(line.text_start_byte + 1, ends.to)
	if text:find("^%s*<!%-%-.*%-%->%s*$") then return last + 1 end
	-- In a quote, the sign stands between what belongs together.
	if inside.before:find(">", 1, true) and last > number then
		inside.put({ discriminator = "unknown", description = "HTML" }, number, last)
		return last + 1
	end
	local reading = source.create_parsed_document()
	html.add_page(reading, 1, (" "):rep(line.text_start_byte) .. text, false)
	local own = inside.reading
	for block, at in pairs(reading.text_places) do own.text_places[block] = at end
	for mark, at in pairs(reading.mark_places) do own.mark_places[mark] = at end
	for block, at in pairs(reading.block_places) do own.block_places[block] = at end
	if #reading.blocks == 1 and reading.blocks[1] then inside.put(reading.blocks[1], number, last)
	elseif #reading.blocks > 1 then inside.put({ discriminator = "group", group_role = "HTML", blocks = reading.blocks }, number, last) end
	return last + 1
end
RULES.html = { read = M.html, ends_paragraph = function(line)
	local _, ends = html_end(line.text)
	return ends
end }

-- What is in quotes or parentheses, if that is all of it.
local function quoted(text)
	--: is(text, String)
	--: returns(Optional(String))
	local first, inner, last = text:match("^([\"'(])(.*)([\"')])$")
	if not first or not inner or not last or last ~= (first == "(" and ")" or first) or inner:gsub("\\.", ""):find(last, 1, true) then return nil end
	return inner
end

-- [label]: address "title"
function M.link_target(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local line = lines[number]
	if not line then return nil end
	local start = line.text:match("^ ? ? ?()%[")
	local ends = start and closing(line.text, start)
	if not start or not ends then return nil end
	local label, rest = line.text:sub(start + 1, ends - 1), line.text:match("^:[ \t]*(.-)[ \t]*$", ends + 1)
	if not rest or not label:find("%S") or label:find("^%^") then return nil end
	local following = lines[number + 1]
	local last = number
	if rest == "" and following and not is_blank(following) then rest, last = trimmed(following).text, number + 1 end
	local address, tail = rest:match("^<([^<>]*)>(.*)$")
	if not address then address, tail = rest:match("^(%S+)(.*)$") end
	if not address or not tail then return nil end
	local title = quoted(tail:match("^%s+(.*)$") or "")
	if tail ~= "" and not title then return nil end
	following = lines[last + 1]
	if tail == "" and following then
		title = quoted(trimmed(following).text)
		if title then last = last + 1 end
	end
	local key = label_of(label)
	if not inside.links[key] then inside.links[key] = { address = unescaped(address), title = title and unescaped(title) } end
	return last + 1
end
RULES.link_target = { read = M.link_target, ends_paragraph = never }

function M.note_text(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local line = lines[number]
	local label, start = (line and line.text or ""):match("^ ? ? ?%[%^([^%]%s]+)%]:[ \t]*()")
	if not line or not label or not start then return nil end
	local inner, at, last = { after(line, start) }, number + 1, number
	--: is(inner, List(Line))
	while true do
		local own = lines[at]
		if not own then break end
		if is_blank(own) then inner[#inner + 1] = { text = "", text_start_byte = own.to, pad = 0, to = own.to }
		elseif indent_of(own.text) >= 4 then
			inner[#inner + 1] = without(own, 4)
			last = at
		elseif is_blank(lines[at - 1]) or inside.ends_paragraph(own) or own.text:find("^ ? ? ?%[%^?[^%]]+%]:") then break
		else
			inner[#inner + 1] = trimmed(own)
			last = at
		end
		at = at + 1
	end
	while #inner > last - number + 1 do table.remove(inner) end
	local ends = lines[last]
	local from = line.text_start_byte
	-- What separates it from what is before belongs to it.
	while from > 0 and inside.source:find("^%s", from) do from = from - 1 end
	if not inside.notes[label] then inside.notes[label] = { lines = inner, from = from, to = ends and ends.to or line.to, is_used = false } end
	return last + 1
end
RULES.note_text = { read = M.note_text, ends_paragraph = function(line) return line.text:find("^ ? ? ?%[%^[^%]%s]+%]:") ~= nil end }

-- The cells of a line of a table.
local function cells_of(line)
	--: is(line, Line)
	--: returns(List(Line))
	local own, cells = trimmed(line), {}
	--: is(cells, List(Line))
	if own.text:sub(1, 1) == "|" then own = after(own, 2) end
	local from, at = 1, 1
	while true do
		local found = own.text:find("[|\\]", at)
		if not found then break end
		if own.text:sub(found, found) == "\\" then at = found + 2
		else
			local cell = after(own, from)
			cell.text = cell.text:sub(1, found - from)
			cells[#cells + 1] = trimmed(cell)
			from, at = found + 1, found + 1
		end
	end
	if from <= #own.text then cells[#cells + 1] = trimmed(after(own, from)) end
	return cells
end
function M.table(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Optional(Number))
	local head, under = lines[number], lines[number + 1]
	if not head or not under or not head.text:find("|", 1, true) or not under.text:find("^[ \t|:%-]+$") or not under.text:find("-", 1, true) then return nil end
	local columns = #cells_of(head)
	local rulers = cells_of(under)
	if #rulers ~= columns then return nil end
	local aligns = {} --: is(aligns, Map(Number, String))
	for i, one in ipairs(rulers) do
		if not one.text:find("^:?%-+:?$") then return nil end
		local is_left, is_right = one.text:sub(1, 1) == ":", one.text:sub(-1) == ":"
		aligns[i] = is_left and is_right and "center" or is_left and "left" or is_right and "right" or nil
	end
	local rows, at = {}, number
	--: is(rows, List(List(documents.DocumentTableCell)))
	while true do
		local line = lines[at]
		if not line or is_blank(line) or at > number and inside.ends_paragraph(line) then break end
		if at ~= number + 1 then
			local found, row = cells_of(line), {}
			--: is(row, List(documents.DocumentTableCell))
			for i = 1, columns do
				local block = { discriminator = "paragraph", text = "", marks = {} }
				--: is(block, TextBlock)
				local own = found[i]
				if own then inside.fill(block, { own }, "cell") end
				row[i] = { blocks = own and own.text ~= "" and { block } or {}, is_header = at == number, align = aligns[i], column_span = 1, row_span = 1 }
			end
			rows[#rows + 1] = row
		end
		at = at + 1
	end
	inside.put({ discriminator = "table", rows = rows }, number, at - 1)
	return at
end
RULES.table = { read = M.table, ends_paragraph = never }

function M.paragraph(lines, number, inside)
	--: is(lines, List(Line)); is(inside, Inside)
	--: returns(Number)
	local own, at, level = {}, number, nil
	--: is(own, List(Line)); is(level, Optional(Number))
	while true do
		local line = lines[at]
		if not line or is_blank(line) then break end
		if at > number and not line.is_lazy then
			local under = line.text:match("^ ? ? ?([=%-])[=%-]*[ \t]*$")
			if under and line.text:find("^ ? ? ?" .. (under == "=" and "=+" or "%-+") .. "[ \t]*$") then
				level = under == "=" and 1 or 2
				at = at + 1
				break
			end
			if inside.ends_paragraph(line) then break end
		end
		local text = after(line, line.text:find("[^ \t]") or 1)
		own[#own + 1] = text
		at = at + 1
	end
	local last = own[#own]
	if last then last.text = last.text:match("^(.-)[ \t]*$") or "" end
	local block = { discriminator = "paragraph", text = "", marks = {} }
	--: is(block, TextBlock)
	if level then block = { discriminator = "heading", text = "", marks = {}, level = level, name = nil } end
	inside.fill(block, own, level and "heading" or "paragraph")
	inside.put(block, number, at - 1)
	return at
end
RULES.paragraph = { read = M.paragraph, ends_paragraph = never }

-- Texts

local function is_letter(byte)
	--: is(byte, String)
	--: returns(Boolean)
	return byte ~= "" and not byte:find("%s") and not byte:find("^" .. PUNCTUATION)
end

function M.escape_sign(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Optional(Number))
	local follows = text:sub(at + 1, at + 1)
	if follows == "\n" then
		local next_at = text:match("^[ ]*()", at + 2) or at + 2
		run.add_inline_text("\n", at, next_at, false)
		return next_at
	end
	if not follows:find("^" .. PUNCTUATION) then return nil end
	run.add_inline_text(follows, at, at + 2, false)
	return at + 2
end

function M.line_break(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Optional(Number))
	-- Two spaces before it say that it's to be seen.
	local start, next_at = text:match("^()[ ]*\n[ ]*()", at)
	if not start or not next_at then return nil end
	run.add_inline_text(text:find("^  +\n", at) and "\n" or " ", at, next_at, false)
	return next_at
end

function M.entity(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Optional(Number))
	local said, next_at = tags.decode_character_reference(text, at, true)
	if not said then return nil end
	run.add_inline_text(said, at, next_at, false)
	return next_at
end

function M.code(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Number)
	local signs = text:match("^`+", at) or ""
	local from, ends = at + #signs, at + #signs
	while true do
		local first, last = text:find("`+", ends)
		if not first or not last then
			run.add_inline_text(signs, at, at + #signs, true)
			return at + #signs
		end
		if last - first + 1 == #signs then
			local to = first
			local inner = text:sub(from, to - 1)
			if inner:find("^[ \n]") and inner:find("[ \n]$") and inner:find("[^ \n]") then from, to = from + 1, to - 1 end
			run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "code", start_byte = from_byte, end_byte = to_byte } end, at, from, to, last + 1)
			-- What is said between belongs to the mark that was just begun.
			local where = from
			while where < to do
				local newline = text:find("\n", where, true)
				if not newline or newline >= to then newline = to end
				if newline > where then run.add_inline_text(text:sub(where, newline - 1), where, newline, true, "code") end
				if newline < to then run.add_inline_text(" ", newline, newline + 1, false) end
				where = newline + 1
			end
			return last + 1
		end
		ends = last + 1
	end
end

function M.address(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Optional(Number))
	local inner = text:match("^<(%a[%w+.%-]+:[^%s<>]*)>", at)
	local mail = not inner and text:match("^<([%w.!#$%%&'*+/=?^_`{|}~%-]+@[%w.%-]+)>", at)
	local address = inner or mail
	if not address then return nil end
	run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "link", start_byte = from_byte, end_byte = to_byte, destination = (mail and "mailto:" or "") .. address, title = nil } end, at, at + 1, at + 1 + #address, at + #address + 2)
	run.add_inline_text(address, at + 1, at + 1 + #address, true, "address")
	return at + #address + 2
end

-- A comment of HTML is one here, too.
function M.html_span(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Optional(Number))
	local comment, ends = text:match("^<!%-%-(.-)%-%->()", at)
	if comment and ends then
		run.add_inline_mark(function(from_byte) return { discriminator = "comment", start_byte = from_byte, end_byte = from_byte, author_name = nil, text = comment:match("^%s*(.-)%s*$") or "" } end, at, ends, ends, ends)
		return ends
	end
	local name, next_at = text:match("^<(%a[%w%-]*)%s*/?>()", at)
	if not name then
		-- With attributes, whose texts can have ">" in them.
		local own, where = text:match("^<(%a[%w%-]*)()%s+[%a_:]", at)
		while own and where do
			local after_one = text:match("^%s+[%a_:][%w_.:%-]*%s*=%s*\"[^\"]*\"()", where) or text:match("^%s+[%a_:][%w_.:%-]*%s*=%s*'[^']*'()", where) or text:match("^%s+[%a_:][%w_.:%-]*%s*=%s*[^%s\"'=<>`]+()", where)
				or text:match("^%s+[%a_:][%w_.:%-]*()", where)
			if after_one then where = after_one
			else
				next_at = text:match("^%s*/?>()", where)
				if next_at then name = own end
				break
			end
		end
	end
	if name and next_at then
		local low = name:lower()
		local tag = text:sub(at, next_at - 1)
		local to = text:lower():find("</" .. low .. ">", next_at, true)
		local top = tags.parse(tag, true, false)
		local element = top and tags.list_child_elements(top, nil)[1]
		if low == "br" then
			local further = text:match("^\n()", next_at) or next_at
			run.add_inline_text("\n", at, further, false)
			return further
		end
		if low == "img" and element then
			local reading = source.create_parsed_document()
			html.add_page(reading, 1, tag, false)
			local block = reading.blocks[1]
			local own = block and documents.text_block_from_block(block)
			local mark = own and own.marks[1]
			if own and mark then
				run.add_inline_mark(function(from_byte, to_byte)
					mark.start_byte, mark.end_byte = from_byte, to_byte
					return mark
				end, at, next_at, next_at, next_at)
				if own.text ~= "" then run.add_inline_text(own.text, at, next_at, false, "picture") end
				return next_at
			end
		end
		if to and element then
			local attributes = element.attributes
			local make = nil
			--: is(make, Optional(MarkFactory))
			-- html.add_page() knows what each element means, so it parses the element with a letter in it.
			local reading = source.create_parsed_document()
			html.add_page(reading, 1, tag .. "x</" .. low .. ">", false)
			local block = reading.blocks[1]
			local own = block and documents.text_block_from_block(block)
			local mark = own and own.marks[1]
			if mark and (mark.discriminator ~= "link" or run.can_link) and own and own.text == "x" and attributes then
				make = function(from_byte, to_byte)
					mark.start_byte, mark.end_byte = from_byte, to_byte
					return mark
				end
				run.add_inline_mark(make, at, next_at, to, to + #low + 3)
				return to + #low + 3
			end
		end
	end
	next_at = next_at or text:match("^</%a[%w%-]*%s*>()", at) or text:match("^<%?.-%?>()", at) or text:match("^<!%a[^>]*>()", at)
	if not next_at then return nil end
	local written = text:sub(at, next_at - 1)
	run.add_inline_mark(function(from_byte) return { discriminator = "unknown", start_byte = from_byte, end_byte = from_byte, description = "HTML: " .. written } end, at, next_at, next_at, next_at)
	return next_at
end


-- What follows the bracket that ends at `at`: where it leads, and where that ends.
local function target(text, at, to, inside)
	--: is(text, String); is(at, Number); is(to, Number); is(inside, Inside)
	--: returns(Optional(LinkTo), Number)
	if text:sub(to + 1, to + 1) == "(" then
		local place = text:match("^[ \n\t]*()", to + 2) or to + 2
		local address, next_at = nil, nil
		--: is(address, Optional(String)); is(next_at, Optional(Number))
		if text:sub(place, place) == "<" then
			local where = place + 1
			while true do
				local sign = text:sub(where, where)
				if sign == "" or sign == "<" or sign == "\n" then break end
				if sign == ">" then
					address, next_at = text:sub(place + 1, where - 1), where + 1
					break
				end
				where = where + (sign == "\\" and 2 or 1)
			end
		else
			local depth, where = 0, place
			while true do
				local sign = text:sub(where, where)
				if sign == "" or sign:find("[%s%c]") then break end
				if sign == "\\" and text:find("^" .. PUNCTUATION, where + 1) then where = where + 1
				elseif sign == "(" then depth = depth + 1
				elseif sign == ")" then
					if depth == 0 then break end
					depth = depth - 1
				end
				where = where + 1
			end
			address, next_at = depth == 0 and text:sub(place, where - 1) or nil, where
		end
		if address and next_at then
			local title, after_title = nil, nil
			--: is(title, Optional(String)); is(after_title, Optional(Number))
			local gap = text:match("^[ \n\t]+()", next_at)
			if gap then
				local quote = text:sub(gap, gap)
				local ends = quote == "(" and ")" or quote
				if quote == '"' or quote == "'" or quote == "(" then
					local where = gap + 1
					while true do
						local sign = text:sub(where, where)
						if sign == "" then break end
						if sign == ends then
							title, after_title = unescaped(text:sub(gap + 1, where - 1)), where + 1
							break
						end
						where = where + (sign == "\\" and 2 or 1)
					end
				end
			end
			local stop = text:match("^[ \n\t]*%)()", after_title or next_at)
			if stop then return { address = unescaped(address), title = title }, stop end
		end
	end
	local label, stop = nil, to + 1
	--: is(label, Optional(String)); is(stop, Number)
	if text:sub(to + 1, to + 1) == "[" then
		local ends = text:find("]", to + 1, true)
		if ends then label, stop = text:sub(to + 2, ends - 1), ends + 1 end
	end
	if not label or label == "" then label = text:sub(at + 1, to - 1) end
	local known = inside.links[label_of(label)]
	if not known then return nil, to end
	return known, stop
end

local function cited_in(inner)
	--: is(inner, String)
	--: returns(Optional(List(documents.CitedSource)))
	local cited = {}
	--: is(cited, List(documents.CitedSource))
	for part in (inner .. ";"):gmatch("([^;]*);") do
		local before, key, said = part:match("^(.-)%-?@([%w_][%w_:.#$%%&%-+?<>~/]*)(.*)$")
		if not before or not key or not said or before:find("%w$") then return nil end
		local tail = key:match("[:.#$%%&%-+?<>~/]*$") or ""
		cited[#cited + 1] = { key = key:sub(1, #key - #tail), prefix = before:match("^%s*(.-)%s*$") or "", suffix = (tail .. said):match("^,?%s*(.-)%s*$") or "" }
	end
	return cited
end
function M.citation(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Optional(Number))
	local to = closing(text, at)
	if not to then return nil end
	local cited = text:find("@", at, true) and cited_in(text:sub(at + 1, to - 1))
	if not cited or text:find("^[%(%[]", to + 1) then return nil end
	run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "citation", start_byte = from_byte, end_byte = to_byte, cited_sources = cited } end, at, to + 1, to + 1, to + 1)
	local said = text:sub(at, to):gsub("\n", " ")
	run.add_inline_text(said, at, to + 1, false, "citation")
	return to + 1
end

function M.parse_footnote_reference(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Optional(Number))
	local label, next_at = text:match("^%[%^([^%]%s]+)%]()", at)
	local note = label and run.inside.notes[label]
	if not note or not next_at or note.is_used then return nil end
	note.is_used = true
	local blocks, reading = run.inside.blocks(note.lines, run.inside.before .. "    "), run.inside.reading
	run.add_inline_mark(function(from_byte)
		local mark = { discriminator = "footnote", start_byte = from_byte, end_byte = from_byte, blocks = blocks }
		--: is(mark, Mark)
		reading.dependent_places[mark] = { { part_index = 1, source_start_byte = note.from, inner_start_byte = note.from, inner_end_byte = note.to, source_end_byte = note.to } }
		return mark
	end, at, next_at, next_at, next_at)
	return next_at
end

-- Whether there is a link between these brackets: then they are none themselves.
local function holds_link(text, from, to, inside)
	--: is(text, String); is(from, Number); is(to, Number); is(inside, Inside)
	--: returns(Boolean)
	local at = from
	while true do
		local found = text:find("[%[\\`<]", at)
		if not found or found >= to then return false end
		local sign = text:sub(found, found)
		if sign == "\\" then at = found + 2
		elseif sign == "`" then
			local signs = text:match("^`+", found) or "`"
			local _, last = text:find("[^`]" .. signs .. "%f[^`]", found + #signs)
			at = (last or found + #signs - 1) + 1
		elseif sign == "<" then
			if text:find("^<%a[%w+.%-]+:[^%s<>]*>", found) then return true end
			at = found + 1
		else
			local ends = closing(text, found)
			if ends and ends < to and text:sub(found - 1, found - 1) ~= "!" and target(text, found, ends, inside) then return true end
			at = found + 1
		end
	end
end

function M.link(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Optional(Number))
	local is_picture = text:sub(at, at) == "!"
	local open = is_picture and at + 1 or at
	if text:sub(open, open) ~= "[" or not is_picture and not run.can_link then return nil end
	local to = closing(text, open)
	if not to then return nil end
	local leads, next_at = target(text, open, to, run.inside)
	if not leads or not is_picture and holds_link(text, open + 1, to, run.inside) then return nil end
	if is_picture then
		run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "image", start_byte = from_byte, end_byte = to_byte, destination = leads.address, title = leads.title } end, at, open + 1, to, next_at)
	else run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "link", start_byte = from_byte, end_byte = to_byte, destination = leads.address, title = leads.title } end, at, open + 1, to, next_at) end
	return next_at
end

function M.formula_span(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Optional(Number))
	local is_alone = text:sub(at, at + 1) == "$$"
	local inner, next_at = nil, nil
	--: is(inner, Optional(String)); is(next_at, Optional(Number))
	if is_alone then inner, next_at = text:match("^%$%$([^$]+)%$%$()", at)
	else
		-- As pandoc has it: no space right inside, and no digit after it, so that "$5 and $6" stays.
		local said, ends = text:match("^%$([^$]-[^\\$])%$()", at)
		if not said or not ends or said:find("^%s") or said:find("%s$") or text:find("^%d", ends) then return nil end
		inner, next_at = said, ends
	end
	local formula = inner
	if not formula or not next_at then return nil end
	run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "formula", start_byte = from_byte, end_byte = to_byte, notation = "TeX", source = formula, is_display = is_alone } end, at, next_at, next_at, next_at)
	run.add_inline_text(formula, at, next_at, false, "formula")
	return next_at
end

function M.emphasis(text, at, run)
	--: is(text, String); is(run, InlineParser)
	--: returns(Number)
	local sign = text:sub(at, at)
	local signs = sign == "*" and text:match("^%*+", at) or sign == "_" and text:match("^_+", at) or text:match("^~+", at) or sign
	if sign == "~" and #signs > 2 then
		run.add_inline_text(signs, at, at + #signs, true)
		return at + #signs
	end
	local before, follows = at > 1 and text:sub(at - 1, at - 1) or "", text:sub(at + #signs, at + #signs)
	-- CommonMark, 6.2: a run that is next to a letter on one side can begin or end something there. A space that isn't ASCII is one, too.
	local is_space_before, is_space_after = before == "" or before:find("%s") ~= nil or text:sub(at - 2, at - 1) == "\194\160", follows == "" or follows:find("%s") ~= nil or text:find("^\194\160", at + #signs) ~= nil
	local is_sign_before, is_sign_after = before:find("^" .. PUNCTUATION) ~= nil, follows:find("^" .. PUNCTUATION) ~= nil
	local is_left = not is_space_after and (not is_sign_after or is_space_before or is_sign_before)
	local is_right = not is_space_before and (not is_sign_before or is_space_after or is_sign_after)
	if sign == "_" then run.delimiter(at, at + #signs, is_left and (not is_right or is_sign_before), is_right and (not is_left or is_sign_after))
	else run.delimiter(at, at + #signs, is_left, is_right) end
	return at + #signs
end

M.default_syntax = { blocks = { RULES.fenced_code, RULES.formula, RULES.heading, RULES.line, RULES.quote, RULES.list, RULES.indented_code, RULES.html, RULES.note_text, RULES.link_target, RULES.table, RULES.paragraph },
	inline_rules = { { trigger_characters = "\\", read = M.escape_sign }, { trigger_characters = " \n", read = M.line_break }, { trigger_characters = "&", read = M.entity }, { trigger_characters = "`", read = M.code }, { trigger_characters = "<", read = M.address }, { trigger_characters = "<", read = M.html_span }, { trigger_characters = "[", read = M.parse_footnote_reference },
		{ trigger_characters = "[", read = M.citation }, { trigger_characters = "[!", read = M.link }, { trigger_characters = "$", read = M.formula_span }, { trigger_characters = "*_~", read = M.emphasis } } }
--: is(M.default_syntax, Parts)
M.rules = RULES

-- Reading

-- A piece of text, or a place where marks begin and end. count, from, to: what is left of a delimiter. size: how long it was
--: Bit = { text = String, kind = String, from = Number, to = Number, is_exact = Boolean, sign = String, size = Number, can_open = Boolean, can_close = Boolean }
--: Marked = { make = MarkFactory, first = Number, last = Number, from = Number, inner_from = Number, inner_to = Number, to = Number }

-- Pairs what begins with what ends, among these bits (CommonMark, "An algorithm for parsing nested emphasis and links").
function M.pair(bits, first, last, marked)
	--: is(bits, List(Bit)); is(first, Number); is(last, Number); is(marked, List(Marked))
	--: returns()
	local is_off = {}
	--: is(is_off, Set(Number))
	for ends = first, last do
		local closer = bits[ends]
		while closer and closer.sign ~= "" and closer.can_close and closer.to > closer.from and not is_off[ends] do
			local found, opener = nil, nil
			--: is(found, Optional(Number)); is(opener, Optional(Bit))
			for begins = ends - 1, first, -1 do
				local own = bits[begins]
				if own and own.sign == closer.sign and own.can_open and own.to > own.from and not is_off[begins] then
					local is_odd = (own.can_close or closer.can_open) and (own.size + closer.size) % 3 == 0 and not (own.size % 3 == 0 and closer.size % 3 == 0)
					if closer.sign == "~" then is_odd = own.size ~= closer.size end
					if not is_odd then
						found, opener = begins, own
						break
					end
				end
			end
			if not found or not opener then break end
			local use = closer.sign == "~" and closer.size or (opener.to - opener.from >= 2 and closer.to - closer.from >= 2) and 2 or 1
			local look = closer.sign == "~" and "struck" or use == 2 and "strong" or "emphasized"
			--: is(look, documents.InlineStyle)
			marked[#marked + 1] = { make = function(from_byte, to_byte) return { discriminator = "style", start_byte = from_byte, end_byte = to_byte, text_style = look } end, first = found, last = ends,
				from = opener.to - use, inner_from = opener.to, inner_to = closer.from, to = closer.from + use }
			opener.to, closer.from = opener.to - use, closer.from + use
			for between = found + 1, ends - 1 do is_off[between] = true end
		end
	end
	for i = first, last do
		local own = bits[i]
		if own and own.sign ~= "" then own.text, own.sign = own.sign:rep(own.to - own.from), "" end
	end
end

local function read_text(block, lines, kind, inside, parts)
	--: is(block, TextBlock); is(lines, List(Line)); is(kind, String); is(inside, Inside); is(parts, Parts)
	--: returns()
	local joined, starts, length = {}, {}, 0
	--: is(joined, List(String)); is(starts, List(Number))
	for i, line in ipairs(lines) do
		starts[i], joined[i] = length, line.text
		length = length + #line.text + 1
	end
	local text = table.concat(joined, "\n")
	-- Where a byte of the joined text is in the source. at: 1 is the first
	local line_number = 1
	local function at_source(at)
		--: is(at, Number)
		--: returns(Number)
		while line_number > 1 and (starts[line_number] or 0) >= at do line_number = line_number - 1 end
		while starts[line_number + 1] and (starts[line_number + 1] or 0) < at do line_number = line_number + 1 end
		local line = lines[line_number]
		if not line then return 0 end
		return line.text_start_byte + math.max(0, at - 1 - (starts[line_number] or 0) - line.pad)
	end
	local bits, marked = {}, {}
	--: is(bits, List(Bit)); is(marked, List(Marked))
	local by_byte = {}
	--: is(by_byte, Map(String, List(SpanRule)))
	for _, rule in ipairs(parts.inline_rules) do for byte in rule.trigger_characters:gmatch(".") do
		local own = by_byte[byte] or {}
		own[#own + 1] = rule
		by_byte[byte] = own
	end end
	local function say(said, from, to, is_exact, its_kind)
		--: is(said, String); is(from, Number); is(to, Number); is(is_exact, Boolean)
		--: is(its_kind, Optional(String))
		--: returns()
		bits[#bits + 1] = { text = said, kind = its_kind or "text", from = at_source(from), to = at_source(to), is_exact = is_exact, sign = "", size = 0, can_open = false, can_close = false }
	end
	local function read(from, to, can_link)
		--: is(from, Number); is(to, Number); is(can_link, Boolean)
		--: returns()
		local first, at, plain = #bits + 1, from, from
		-- The parts of a mark that are said by the rule itself, right after it: until then, it isn't over.
		local open = nil
		--: is(open, Optional(Marked))
		local function flush(stop)
			--: is(stop, Number)
			--: returns()
			if stop > plain then say(text:sub(plain, stop - 1), plain, stop, true) end
		end
		local run = nil
		--: is(run, Optional(InlineParser))
		local function run_of()
			local known = run
			if known then return known end
			local own = { text = text, add_inline_text = say, at = at_source, first = from, last = to - 1, inside = inside, can_link = can_link, delimiter = function(begins, ends, can_open, can_close)
				--: is(begins, Number); is(ends, Number)
				bits[#bits + 1] = { text = "", kind = "text", from = at_source(begins), to = at_source(ends - 1) + 1, is_exact = true, sign = text:sub(begins, begins), size = ends - begins, can_open = can_open, can_close = can_close }
			end, add_inline_mark = function(make, begins, inner_from, inner_to, ends)
				--: is(begins, Number); is(inner_from, Number); is(inner_to, Number); is(ends, Number)
				say("", begins, begins, true)
				local own_mark = { make = make, first = #bits, last = #bits + 1, from = at_source(begins), inner_from = at_source(inner_from), inner_to = at_source(inner_to), to = at_source(ends) }
				--: is(own_mark, Marked)
				marked[#marked + 1] = own_mark
				open = own_mark
			end }
			--: is(own, InlineParser)
			run = own
			return own
		end
		while at < to do
			local rules = by_byte[text:sub(at, at)]
			local next_at = nil
			--: is(next_at, Optional(Number))
			if rules then
				local before, count = plain, #bits
				flush(at)
				plain = at
				for _, rule in ipairs(rules) do
					open = nil
					next_at = rule.read(text, at, run_of())
					if next_at and next_at > to then next_at = nil end
					if next_at then break end
				end
				if next_at then
					local own = open
					if own then
						-- A rule that said nothing after its mark leaves what is inside to be read.
						if own.first == #bits and own.inner_from < own.inner_to then
							local inner_from, inner_to = at, next_at
							while inner_from < next_at and at_source(inner_from) < own.inner_from do inner_from = inner_from + 1 end
							while inner_to > inner_from and at_source(inner_to) > own.inner_to do inner_to = inner_to - 1 end
							local make = own.make
							local probe = make(0, 0, "")
							local is_link = probe ~= nil and probe.discriminator == "link"
							local go = read
							if go then go(inner_from, inner_to, can_link and not is_link) end
						end
						say("", next_at, next_at, true)
						own.last = #bits
					end
					plain, at = next_at, next_at
				else
					-- Nothing began here, so what was before goes on.
					while #bits > count do table.remove(bits) end
					plain = before
				end
			end
			if not next_at then at = at + 1 end
		end
		flush(to)
		M.pair(bits, first, #bits, marked)
	end
	read(1, #text + 1, true)

	local own = source.create_text_builder(1, inside.reading.mark_places)
	local offsets = {}
	--: is(offsets, List(Number))
	for i, one in ipairs(bits) do
		offsets[i] = own.get_byte_length()
		own.add_text(one.text, one.from, one.to, one.is_exact, one.kind)
	end
	offsets[#bits + 1] = own.get_byte_length()
	local whole, made = own.get_text(), {}
	--: is(made, List({ mark = Mark, of = Marked, number = Number }))
	for i, one in ipairs(marked) do
		local from_byte, to_byte = offsets[one.first + 1] or 0, offsets[one.last] or 0
		local mark = one.make(from_byte, math.max(from_byte, to_byte), whole)
		if mark then
			made[#made + 1] = { mark = mark, of = one, number = i }
		end
	end
	table.sort(made, function(a, b)
		if a.mark.start_byte ~= b.mark.start_byte then return a.mark.start_byte < b.mark.start_byte end
		if a.mark.end_byte ~= b.mark.end_byte then return a.mark.end_byte > b.mark.end_byte end
		return a.of.from == b.of.from and a.number < b.number or a.of.from < b.of.from
	end)
	for _, one in ipairs(made) do own.add_mark(one.mark, one.of.from, one.of.inner_from, one.of.inner_to, one.of.to) end
	block.text, block.marks = whole, own.marks
	local first = lines[1]
	inside.reading.text_places[block] = own.create_text_place(kind, first and first.text_start_byte or nil, inside.before)
end

local function lines_of(text)
	--: is(text, String)
	--: returns(List(Line))
	local lines, at = {}, 1
	--: is(lines, List(Line))
	while at <= #text do
		local stop, last = text:find("\r?\n", at)
		if not stop or not last then stop, last = #text + 1, #text end
		lines[#lines + 1] = { text = text:sub(at, stop - 1), text_start_byte = at - 1, pad = 0, to = stop - 1 }
		at = last + 1
	end
	return lines
end

-- What stands before the text between two lines of "---", as many programs write it: only the title and who wrote it are read.
local function front(lines, reading, is_certain)
	--: is(lines, List(Line)); is(reading, Reading); is(is_certain, Boolean)
	--: returns(Number)
	local first = lines[1]
	if not first or not first.text:find("^%-%-%-%s*$") then return 1 end
	local last, key = 2, ""
	while true do
		local line = lines[last]
		if not line then return 1 end
		if line.text:find("^%-%-%-%s*$") or line.text:find("^%.%.%.%s*$") then break end
		if last == 2 and not is_certain and not line.text:find("^[%w_%-]+%s*:") and not line.text:find("^#") then return 1 end
		last = last + 1
	end
	if last == 2 and not is_certain then return 1 end
	local function said(value)
		--: is(value, String)
		--: returns(String)
		return value:match('^"(.*)"%s*$') or value:match("^'(.*)'%s*$") or value:match("^(.-)%s*$") or value
	end
	for i = 2, last - 1 do
		local line = lines[i] or first
		local name, value = line.text:match("^([%w_%-]+)%s*:%s*(.*)$")
		local item = line.text:match("^%s*%-%s+(.+)$")
		if name and value then
			key = name:lower()
			if key == "title" and value ~= "" then reading.title = said(value) end
			if key == "author" and value ~= "" then
				local several = value:match("^%[(.*)%]%s*$")
				if several then for one in several:gmatch("[^,]+") do reading.author_names[#reading.author_names + 1] = said(one:match("^%s*(.*)$") or one) end
				else reading.author_names[#reading.author_names + 1] = said(value) end
			end
		elseif item and key == "author" then reading.author_names[#reading.author_names + 1] = said(item) end
	end
	return last + 1
end

local function read_with(parts)
	--: is(parts, Parts)
	--: returns(Function({ List(String) }, { Optional(Reading), Optional(String) }))
	return function(texts)
		--: is(texts, List(String))
		local text, reading = texts[1] or "", source.create_parsed_document()
		if text:find("\0", 1, true) then return nil, "it isn't text" end
		local lines = lines_of(text)
		local begin, top = front(lines, reading, parts.is_front_certain == true), {}
		--: is(top, List(Line))
		for i = begin, #lines do top[#top + 1] = lines[i] end
		local links, notes, queue = {}, {}, {}
		--: is(links, Map(String, LinkTo)); is(notes, Map(String, NoteText)); is(queue, List(Function({}, {})))
		local depth = 0
		local function ends_paragraph(line)
			--: is(line, Line)
			--: returns(Boolean)
			if line.is_lazy or indent_of(line.text) >= 4 then return false end
			for _, rule in ipairs(parts.blocks) do if rule.ends_paragraph(line) then return true end end
			return false
		end
		local function blocks_of(own, before)
			--: is(own, List(Line)); is(before, String)
			--: returns(List(Block))
			local out = {}
			--: is(out, List(Block))
			depth = depth + 1
			local inside = { reading = reading, source = text, links = links, notes = notes, before = before, ends_paragraph = ends_paragraph, blocks = function(inner, inner_before)
				local go = blocks_of
				return go(inner, inner_before)
			end, put = function(block, from_line, to_line)
				--: is(from_line, Number); is(to_line, Number)
				out[#out + 1] = block
				local first, last, start = own[from_line], own[to_line], from_line
				if not first or not last then return end
				while start > 1 and is_blank(own[start - 1]) do start = start - 1 end
				local previous = own[start - 1]
				if not reading.block_places[block] then reading.block_places[block] = { part_index = 1, source_start_byte = previous and previous.to or first.text_start_byte, source_end_byte = last.to, line_prefix = before } end
			end, fill = function() end }
			--: is(inside, Inside)
			inside.fill = function(block, its_lines, kind) queue[#queue + 1] = function() read_text(block, its_lines, kind, inside, parts) end end
			local at = 1
			while at <= #own do
				if is_blank(own[at]) then at = at + 1
				else
					local next_at = nil
					--: is(next_at, Optional(Number))
					for i, rule in ipairs(parts.blocks) do
						-- Too deep in one another, all is a paragraph.
						if not next_at and (depth < 60 or i == #parts.blocks) then next_at = rule.read(own, at, inside) end
					end
					at = math.max(next_at or 0, at + 1)
				end
			end
			depth = depth - 1
			return out
		end
		reading.blocks = blocks_of(top, "")
		local done = 0
		-- Notes add to it on the way.
		while done < #queue do
			done = done + 1
			local own = queue[done]
			if own then own() end
		end
		local first = top[1]
		local start = first and first.text_start_byte or #text
		reading.start_place = { part_index = 1, source_start_byte = start, source_end_byte = start, line_prefix = "" }
		return reading, nil
	end
end

-- Writing

local function escaped(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[\\`*%[%]<$~|]", "\\%0"):gsub("&(#?%w+;)", "\\&%1"):gsub("()(_+)()", function(from, signs, to)
		--: is(from, Number); is(to, Number); is(signs, String)
		if is_letter(text:sub(from - 1, from - 1)) and is_letter(text:sub(to, to)) then return signs end
		return (signs:gsub("_", "\\_"))
	end))
end
-- What would begin something else at the beginning of a line.
local function guarded(line)
	--: is(line, String)
	--: returns(String)
	if line:find("^#+%s") or line:find("^#+$") or line:find("^[%-+]%s") or line:find("^[%-+]$") or line:find("^[=%-]+%s*$") or line:find("^>") or line:find("^:%s") then return "\\" .. line end
	return (line:gsub("^(%d+)([.)])(%s)", "%1\\%2%3"):gsub("^(%d+)([.)])$", "%1\\%2"))
end
local function text_written(text, before, more)
	--: is(text, String); is(before, String); is(more, Optional(MarkdownSerializerExtension))
	--: returns(String)
	local said = escaped(text)
	if more then said = more.guard(said) end
	return (said:gsub("\n([^\n]*)", function(line)
		--: is(line, String)
		return "\\\n" .. before .. guarded(line)
	end))
end

local function address_written(address)
	--: is(address, String)
	--: returns(String)
	if address == "" or address:find("[%s()<>]") then return "<" .. address:gsub("[<>\\]", "\\%0"):gsub("\n", "%%0A") .. ">" end
	return address
end
local function titled(title)
	--: is(title, Optional(String))
	--: returns(String)
	return title and ' "' .. title:gsub('["\\]', "\\%0") .. '"' or ""
end
local RULERS = { left = ":---", center = ":---:", right = "---:" } --: is(RULERS, Map(String, String))
local LOOKS = { emphasized = "*", strong = "**", struck = "~~" }
--: is(LOOKS, Map(String, String))
local TAGS = { underlined = "u", raised = "sup", lowered = "sub", highlighted = "mark" }
--: is(TAGS, Map(String, String))
local function fence(text, least)
	--: is(text, String); is(least, Number)
	--: returns(String)
	local longest = least - 1
	for signs in text:gmatch("`+") do longest = math.max(longest, #signs) end
	return ("`"):rep(longest + 1)
end
-- What stands around a text for a mark. text: all of it, as what is next to it counts. nil: Markdown has nothing for that.
local function simply(mark, under, lose)
	--: is(mark, Mark); is(under, String); is(lose, html.DataLossCallback)
	--: returns(Optional(nesting.Written))
	if mark.discriminator == "style" then
		local sign, tag = LOOKS[mark.text_style], TAGS[mark.text_style] or "u"
		return { opening = sign or "<" .. tag .. ">", closing = sign or "</" .. tag .. ">", instead = nil }
	elseif mark.discriminator == "code" then
		local signs = fence(under, 1)
		local gap = (under:find("^`") or under:find("`$") or under:find("^ .* $")) and " " or ""
		return { opening = signs .. gap, closing = gap .. signs, instead = under }
	elseif mark.discriminator == "link" then return { opening = "[", closing = "](" .. address_written(mark.destination) .. titled(mark.title) .. ")", instead = nil }
	elseif mark.discriminator == "image" and (mark.html_width or mark.html_height) then
		-- Markdown has no syntax for a size, so this is HTML. In the attributes, "|" would end the cell of a table, and an empty line the paragraph.
		local written = html.serialize_mark(mark, under, lose)
		if not written then return nil end
		local tag = (written.opening .. (written.instead or "") .. written.closing):gsub("[|\n]", { ["|"] = "&#124;", ["\n"] = "&#10;" })
		return { opening = "", closing = "", instead = tag }
	elseif mark.discriminator == "image" then return { opening = "![", closing = "](" .. address_written(mark.destination) .. titled(mark.title) .. ")", instead = escaped(under) }
	elseif mark.discriminator == "formula" then
		if mark.notation == "TeX" then
			local sign = mark.is_display and "$$" or "$"
			return { opening = sign, closing = sign, instead = mark.source }
		end
		lose("a formula", "Markdown only has formulas in TeX", under)
	elseif mark.discriminator == "citation" then
		local parts = {}
		--: is(parts, List(String))
		for _, one in ipairs(mark.cited_sources) do parts[#parts + 1] = (one.prefix ~= "" and one.prefix .. " " or "") .. "@" .. one.key .. (one.suffix ~= "" and ", " .. one.suffix or "") end
		return { opening = "[", closing = "]", instead = table.concat(parts, "; ") }
	elseif mark.discriminator == "comment" then
		if not mark.text:find("--", 1, true) then return { opening = "<!-- " .. mark.text .. " -->", closing = "", instead = nil } end
		lose("a comment", "it has -- in it", mark.text)
	elseif mark.discriminator == "insertion" then return html.serialize_mark(mark, under, lose)
	elseif mark.discriminator == "deletion" then return html.serialize_mark(mark, under, lose)
	elseif mark.discriminator == "tag" then return html.serialize_mark(mark, under, lose)
	elseif mark.discriminator == "embed" then return html.serialize_mark(mark, under, lose)
	elseif mark.discriminator == "unknown" then
		local tag = mark.description:match("^HTML: (.*)$")
		if tag then return { opening = tag, closing = "", instead = nil } end
		lose("something", "it wasn't understood when it was read", mark.description)
	else return nil end
	return nil
end
function M.serialize_mark(mark, under, text, lose)
	--: is(mark, Mark); is(under, String); is(text, String); is(lose, html.DataLossCallback)
	--: returns(Optional(nesting.Written))
	local written = simply(mark, under, lose)
	-- "**" next to a letter or a space means nothing where a mark begins or ends in a word, and then only HTML does.
	if written and written.opening:find("^[*~]") then
		local before, follows = text:sub(mark.start_byte, mark.start_byte), text:sub(mark.end_byte + 1, mark.end_byte + 1)
		local is_wrong = under:find("^%s") or under:find("%s$") or under:find("^" .. PUNCTUATION) and is_letter(before) or under:find(PUNCTUATION .. "$") and is_letter(follows)
		if is_wrong then return html.serialize_mark(mark, under, lose) end
	end
	return written
end

function M.serialize(blocks, lose, first_note, more)
	--: is(blocks, List(Block)); is(lose, html.DataLossCallback); is(first_note, Number); is(more, Optional(MarkdownSerializerExtension))
	--: returns(String)
	local count = first_note - 1
	local function lines_with(text, first, others)
		--: is(text, String); is(first, String); is(others, String)
		--: returns(String)
		local lines, is_first = {}, true
		--: is(lines, List(String))
		for line in (text .. "\n"):gmatch("([^\n]*)\n") do
			lines[#lines + 1] = line == "" and (is_first and first or others):gsub("%s+$", "") or (is_first and first or others) .. line
			is_first = false
		end
		return table.concat(lines, "\n")
	end
	local function inline(own, notes, is_cell)
		--: is(own, TextBlock); is(notes, List(String)); is(is_cell, Boolean)
		--: returns(String)
		return nesting.nested(own.text, own.marks, function(text)
			local said = text_written(text, "", more)
			return is_cell and said:gsub("\\\n", "<br>") or said
		end, function(mark, under)
			if mark.discriminator == "footnote" then
				count = count + 1
				local name = "[^" .. count .. "]"
				local inner = M.serialize(mark.blocks, lose, 1000 * count, more)
				notes[#notes + 1] = lines_with(inner, name .. ": ", "    ")
				return { opening = name, closing = "", instead = nil }
			else return more and more.serialize_mark(mark, under, own.text, lose) or M.serialize_mark(mark, under, own.text, lose) end
		end)
	end
	local function one(block)
		--: is(block, Block)
		--: returns(Optional(String))
		local notes, text = {}, nil
		--: is(notes, List(String)); is(text, Optional(String))
		local own = documents.text_block_from_block(block)
		if own and own.discriminator == "code" then
			if #own.marks > 0 then lose("marks in code", "Markdown has none there") end
			local signs = fence(own.text, 3)
			text = signs .. (own.language or "") .. "\n" .. own.text .. (own.text ~= "" and "\n" or "") .. signs
		elseif own and own.discriminator == "heading" then
			if own.level > 6 then lose(("level %d of a heading"):format(own.level), "Markdown has six", own.text) end
			text = ("#"):rep(math.min(own.level, 6)) .. " " .. inline(own, notes, false):gsub("\\\n", " "):gsub("(#+)$", "\\%1") .. (own.name and " {#" .. own.name .. "}" or "")
		elseif own then
			local first = own.marks[1]
			if own.text == "" and #own.marks == 0 then return nil end
			text = inline(own, notes, false)
			if not first or first.start_byte > 0 then text = guarded(text) end
			text = text:gsub("\\\n([^\n]*)", function(line)
				--: is(line, String)
				return "\\\n" .. guarded(line)
			end)
		elseif block.discriminator == "list" then
			local items, is_loose = {}, false
			--: is(items, List(String))
			for _, item in ipairs(block.items) do for i, inner in ipairs(item.blocks) do is_loose = is_loose or i > 1 and inner.discriminator ~= "list" end end
			for i, item in ipairs(block.items) do
				local sign = block.is_ordered and block.first_item_number + i - 1 .. ". " or "- "
				items[i] = lines_with((item.is_checked ~= nil and (item.is_checked and "[x] " or "[ ] ") or "") .. M.join_blocks(item.blocks, one, is_loose), sign, (" "):rep(#sign))
			end
			text = table.concat(items, is_loose and "\n\n" or "\n")
		elseif block.discriminator == "quote" then text = lines_with(M.join_blocks(block.blocks, one, true), "> ", "> ")
		elseif block.discriminator == "group" then
			if block.group_role ~= "HTML" then lose("what a group is", "Markdown has nothing for that", block.group_role) end
			text = M.join_blocks(block.blocks, one, true)
		elseif block.discriminator == "table" then
			local head, columns, is_simple = block.rows[1], 0, true
			for i, row in ipairs(block.rows) do
				columns = math.max(columns, #row)
				for _, cell in ipairs(row) do
					local inner = cell.blocks[1]
					is_simple = is_simple and #cell.blocks <= 1 and (not inner or inner.discriminator == "paragraph") and cell.column_span == 1 and cell.row_span == 1 and (cell.is_header == (i == 1))
				end
			end
			if not is_simple or not head then
				-- HTML in Markdown ends with an empty line, and what is written has none.
				text = html.serialize({ block }, lose, 1000 * (count + 1)):gsub("\n+$", ""):gsub("\n\n+", "\n")
			else
				local lines = {}
				--: is(lines, List(String))
				for i, row in ipairs(block.rows) do
					local cells = {}
					--: is(cells, List(String))
					for k = 1, columns do
						local cell = row[k]
						local inner = cell and cell.blocks[1]
						local its = inner and documents.text_block_from_block(inner)
						cells[k] = its and inline(its, notes, true) or ""
					end
					lines[#lines + 1] = "| " .. table.concat(cells, " | ") .. " |"
					if i == 1 then
						local under = {} --: is(under, List(String))
						for k = 1, columns do under[k] = " " .. (RULERS[row[k] and row[k].align or ""] or "---") .. " |" end
						lines[#lines + 1] = "|" .. table.concat(under)
					end
				end
				text = table.concat(lines, "\n")
			end
		elseif block.discriminator == "thematic break" then text = "***"
		elseif block.discriminator == "unknown" then lose("something", "it wasn't understood when it was read", block.description)
		else return nil end
		if not text then return nil end
		for _, note in ipairs(notes) do text = text .. "\n\n" .. note end
		return text
	end
	return M.join_blocks(blocks, one, true)
end

function M.join_blocks(blocks, one, is_loose)
	--: is(blocks, List(Block)); is(one, Function({ Block }, { Optional(String) })); is(is_loose, Boolean)
	--: returns(String)
	local parts, previous = {}, nil
	--: is(parts, List(String)); is(previous, Optional(Block))
	for _, block in ipairs(blocks) do
		-- Two lists after each other would be one.
		local was_list, is_list = previous ~= nil and previous.discriminator == "list", block.discriminator == "list"
		if was_list and is_list and #parts > 0 then parts[#parts] = (parts[#parts] or "") .. "\n\n<!-- -->" end
		local text = one(block)
		if text then parts[#parts + 1] = text end
		previous = block
	end
	return table.concat(parts, is_loose and "\n\n" or "\n")
end

-- Each line of these with what is around it.
local function moved_in(text, before)
	--: is(text, String); is(before, String)
	--: returns(String)
	return (text:gsub("\n([^\n]*)", function(line)
		--: is(line, String)
		return "\n" .. (line == "" and before:gsub("%s+$", "") or before .. line)
	end))
end

function M.language(parts)
	--: is(parts, Parts)
	--: returns(source.DocumentSyntax)
	local in_html = html.create_syntax(function() return nil, nil end)
	local function is_html(place)
		--: is(place, source.TextPlace)
		--: returns(Boolean)
		return place.syntax_context == "text" or place.syntax_context == "code"
	end
	local function strict(blocks, first)
		--: is(blocks, List(Block)); is(first, Number)
		--: returns(Optional(String), Optional(String))
		local lost = nil
		--: is(lost, Optional(String))
		local text = M.serialize(blocks, function(what, why) lost = lost or what .. ": " .. why end, first, parts.serializer_extension)
		if lost then return nil, lost end
		return text, nil
	end
	local function find_free_footnote_number(text)
		--: is(text, String)
		--: returns(Number)
		local highest_number = 0
		for number in text:gmatch("%[%^(%d+)%]") do highest_number = math.max(highest_number, tonumber(number) or 0) end
		return highest_number + 1
	end
	local function write(text, place, kind)
		--: is(text, String); is(place, source.TextPlace); is(kind, String)
		--: returns(Optional(String), Optional(String))
		if place.syntax_context == "fenced" then return text:gsub("\n", "\n" .. place.line_prefix), nil end
		if kind == "code" then
			if text:find("[`\n]") then return nil, "this can't be in code in a line of text" end
			return text, nil
		end
		if kind ~= "text" then return nil, "this can only be changed as a whole: take the " .. kind .. " away and add another" end
		if text:find("\n", 1, true) then
			if place.syntax_context == "heading" then return nil, "a heading is one line" end
			if place.syntax_context == "cell" then return text_written(text, "", parts.serializer_extension):gsub("\\\n", "<br>"), nil end
		end
		return text_written(text, place.line_prefix, parts.serializer_extension), nil
	end
	local read = read_with(parts)
	return {
		parse = read,
		escape_text = function(text, place, piece)
			if is_html(place) then return in_html.escape_text(text, place, piece) end
			return write(text, place, piece.segment_context)
		end,
		escape_first_text = function(text, place)
			if is_html(place) then return in_html.escape_first_text(text, place) end
			return write(text, place, "text")
		end,
		create_mark_edits = function(texts, block, place, mark, reading)
			if is_html(place) then return in_html.create_mark_edits(texts, block, place, mark, reading) end
			if place.syntax_context == "fenced" then return nil, "a block of code has no marks in Markdown" end
			if mark.discriminator == "footnote" then
				local at = reading.block_places[block]
				if not at then return nil, "no note can be put here" end
				local footnote_number = find_free_footnote_number(texts[1] or "")
				local name = "[^" .. footnote_number .. "]"
				local text, why = strict(mark.blocks, footnote_number + 1)
				if not text then return nil, why end
				if mark.start_byte < mark.end_byte then return nil, "a note is at a place, and not on a text" end
				local edits, trouble = source.create_wrapping_edits(texts, block, place, mark, reading, name, "")
				if not edits then return nil, trouble end
				edits[#edits + 1] = { part_index = 1, source_start_byte = at.source_end_byte, source_end_byte = at.source_end_byte, text = moved_in("\n\n" .. name .. ": " .. moved_in(text, "    "), at.line_prefix) }
				return edits, nil
			end
			local under, lost = block.text:sub(mark.start_byte + 1, mark.end_byte), nil
			--: is(lost, Optional(String))
			local more, own = parts.serializer_extension, nil
			--: is(own, Optional(nesting.Written))
			local function lose(what, why) lost = lost or what .. ": " .. why end
			--: is(lose, html.DataLossCallback)
			if more then own = more.serialize_mark(mark, under, block.text, lose) end
			own = own or M.serialize_mark(mark, under, block.text, lose)
			if not own or lost then return nil, lost or "Markdown has nothing for this" end
			local instead = own.instead
			if instead then return source.create_replacing_edits(texts, block, place, mark, reading, own.opening .. instead .. own.closing) end
			return source.create_wrapping_edits(texts, block, place, mark, reading, own.opening, own.closing)
		end,
		create_unmark_edits = function(texts, block, place, mark, reading, has_text_kept)
			local at = reading.mark_places[mark]
			if not is_html(place) and at and has_text_kept and at.inner_start_byte == at.inner_end_byte and mark.start_byte < mark.end_byte then
				return { { part_index = 1, source_start_byte = at.source_start_byte, source_end_byte = at.source_end_byte, text = text_written(block.text:sub(mark.start_byte + 1, mark.end_byte), place.line_prefix, parts.serializer_extension) } }, nil
			end
			return in_html.create_unmark_edits(texts, block, place, mark, reading, has_text_kept)
		end,
		serialize_blocks = function(texts, blocks, at)
			local text, why = strict(blocks, find_free_footnote_number(texts[1] or ""))
			if not text then return nil, why end
			if not at then return text .. "\n\n", nil end
			return moved_in("\n\n" .. text, at.line_prefix), nil
		end,
		create_suggestion_edits = function(_, _, place, new, suggestion)
			if place.syntax_context == "fenced" or place.syntax_context == "code" then return nil, "suggestions can't be added in code" end
			local written, why = write(new.replacement_text, place, "text")
			if is_html(place) then written, why = in_html.escape_first_text(new.replacement_text, place) end
			if not written then return nil, why end
			return html.create_suggestion_edits(place, new, suggestion, written)
		end,
		complete_edits = function(texts, edits)
			local text, first = texts[1] or "", {}
			--: is(first, Map(Number, Boolean))
			for _, edit in ipairs(edits) do
				local start = edit.source_start_byte
				if edit.syntax_context == "paragraph" and not first[start] then
					first[start] = true
					local from = start
					while from > 0 and text:sub(from, from) ~= "\n" do from = from - 1 end
					local around_it = text:sub(from + 1, start):gsub("^[%s>]+", "")
					while true do
						local rest = around_it:match("^[%-+*]%s+(.*)$") or around_it:match("^%d+[.)]%s+(.*)$")
						if not rest then break end
						around_it = rest:gsub("^[%s>]+", "")
					end
					if around_it == "" then
						local follows = edit.text:find("\n", 1, true) and "" or text:match("^[^\n]*", edit.source_end_byte + 1) or ""
						local line = (edit.text:match("^[^\n]*") or "") .. follows
						local safe = guarded(line)
						if safe ~= line then
							if safe:sub(1, 1) == "\\" then edit.text = "\\" .. edit.text else edit.text = guarded(edit.text) end
						end
					end
				end
			end
			return edits
		end,
	}
end

function M.reader(tools, parts)
	--: is(tools, results.EventLoop)
	--: is(parts, Optional(Parts))
	--: returns(documents.DocumentReader)
	return { supported_formats = { M.FORMAT }, read_document = function(original, told)
		--: is(original, documents.SerializedDocument)
		--: is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		local language, none = M.language(parts or M.default_syntax), {}
		--: is(none, List(results.DataLoss))
		local reading, why = language.parse({ original.content })
		if not reading then return results.deliver_later(tools, told, results.failed(why or "")) end
		return results.deliver_later(tools, told, results.success_with_data_losses(source.create_document(tools, M.FORMAT, language, { content = original.content, part_texts = { original.content }, parsed_document = reading, pack_parts = source.pack_text(tools), add_format_functions = function() end, is_text = true }), none))
	end }
end

function M.writer(tools)
	--: is(tools, results.EventLoop)
	--: returns(documents.DocumentWriter)
	return { supported_formats = { M.FORMAT }, write_document = function(new, told)
		--: is(new, documents.NewDocument)
		--: is(told, results.ResultCallback(results.WithDataLosses(String)))
		local losses, title = {}, new.title
		--: is(losses, List(results.DataLoss))
		local text = M.serialize(new.blocks, function(what, why, content) losses[#losses + 1] = { lost_item_description = what, identifying_content = content, reason = why } end, 1)
		if title then text = '---\ntitle: "' .. title:gsub('["\n]', " ") .. '"\n---\n\n' .. text end
		return results.deliver_later(tools, told, results.success_with_data_losses(text .. "\n", losses))
	end }
end

return M
