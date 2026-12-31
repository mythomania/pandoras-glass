-- Org (https://orgmode.org/worg/org-syntax.html), as Emacs writes it. It's read by the rules of documents.markdown, which don't know what they read, with others for blocks and texts.
--
--   org.reader(tools) -> a Reader whose Documents can be changed in place. org.writer(tools) -> a Writer. org.FORMAT
--   org.written(blocks, lose) -> the blocks as Org
-- For others that are written in Org, such as notes:
--   org.language() -> a Language. org.look_at(text) -> what a heading says besides its text: a Headline: word: "TODO" and the like; is_done; priority: "A"; tag_names; from_byte, to_byte: its text in what was given
--   org.open(tools, content) -> a Document and its Reading, or nil, nil and why. org.guarded(text): a text of which nothing is a sign in Org
--
-- Hidden in the Document, as it's about the text and not in it: lines with "#+name:", "<<name>>", comments, drawers such as ":PROPERTIES:", when something is planned, and the word, priority and tags of a heading.
-- "[fn:1]" and what isn't known here are texts as they stand there. In Org, a zero-width space separates a sign from what it would mean. It's not in the text here.
-- A link has the address that Org has: "file:a.org::*Heading", "id:…", "*Heading", "https://…".
local documents = require("documents.document")
local html = require("documents.html")
local markdown = require("documents.markdown")
local nesting = require("documents.nested_markup")
local results = require("results")
local source = require("documents.source_mapped_document")

local M = {}

--: local Block = documents.DocumentBlock
--: local TextBlock = documents.TextBlock
--: local Line = markdown.Line
--: local Inside = markdown.Inside
--: local BlockRule = markdown.BlockRule
--: local SpanRule = markdown.SpanRule
--: Headline = { word = Optional(String), is_done = Boolean, priority = Optional(String), tag_names = List(String), from_byte = Number, to_byte = Number }

M.FORMAT = { name = "Org", file_extension = "org" } --: is(M.FORMAT, documents.DocumentFormat)

-- A zero-width space, U+200B
local NOTHING = "\226\128\139"
-- Those that Org has without anybody saying so are TODO and DONE; the others are what most people add. "#+TODO:" isn't looked at.
local OPEN = { TODO = true, NEXT = true, WAITING = true, WAIT = true, STARTED = true, HOLD = true, DOING = true } --: is(OPEN, Set(String))
local OVER = { DONE = true, CANCELLED = true, CANCELED = true } --: is(OVER, Set(String))
local LOOKS = { ["*"] = "strong", ["/"] = "emphasized", _ = "underlined", ["+"] = "struck" } --: is(LOOKS, Map(String, documents.InlineStyle))
local PICTURES = { png = true, jpg = true, jpeg = true, gif = true, svg = true, webp = true, avif = true, bmp = true } --: is(PICTURES, Set(String))

local function after(line, at)
	--: is(line, Line); is(at, Number)
	--: returns(Line)
	return { text = line.text:sub(at), text_start_byte = line.text_start_byte + math.max(0, at - 1 - line.pad), pad = math.max(0, line.pad - at + 1), to = line.to }
end
local function trimmed(line)
	--: is(line, Line)
	--: returns(Line)
	local own = after(line, line.text:find("[^ \t]") or #line.text + 1)
	own.text = own.text:match("^(.-)[ \t]*$") or ""
	return own
end
local function never()
	--: returns(Boolean)
	return false
end
local function always()
	--: returns(Boolean)
	return true
end

function M.look_at(text)
	--: is(text, String)
	--: returns(Headline)
	local at, word, is_done = 1, nil, false
	--: is(word, Optional(String))
	local first, next_at = text:match("^(%u+)%f[ \t%z][ \t]*()")
	if first and next_at and (OPEN[first] or OVER[first]) then word, is_done, at = first, OVER[first] == true, next_at end
	local priority, behind = text:match("^%[#(%w)%][ \t]*()", at)
	if behind then at = behind end
	local tags, names, ends = text:match("[ \t]:([%w_@#%%:\128-\255]+):[ \t]*$", at - 1), {}, #text
	--: is(names, List(String))
	if not tags and at == 1 then tags = text:match("^:([%w_@#%%:\128-\255]+):[ \t]*$") end
	if tags then
		for one in tags:gmatch("[^:]+") do names[#names + 1] = one end
		ends = (text:find("[ \t]*:[%w_@#%%:\128-\255]+:[ \t]*$") or #text + 1) - 1
	end
	return { word = word, is_done = is_done, priority = priority, tag_names = names, from_byte = math.min(at - 1, ends), to_byte = ends }
end

local look_at = M.look_at
local heading = { read = function(lines, number, inside)
	local line = lines[number]
	if not line or inside.before ~= "" then return nil end
	local stars, at = line.text:match("^(%*+)[ \t]+()")
	if not stars or not at then return nil end
	local own = trimmed(after(line, at))
	local look = look_at(own.text)
	local text = after(own, look.from_byte + 1)
	text.text = own.text:sub(look.from_byte + 1, look.to_byte)
	local block = { discriminator = "heading", text = "", marks = {}, level = #stars, name = nil } --: is(block, TextBlock)
	inside.fill(block, { text }, "heading")
	-- What is hidden below it belongs to it.
	local last = number
	while true do
		local below = lines[last + 1]
		if not below then break end
		if below.text:find("^[ \t]*%u+: *[<%[]") and (below.text:find("DEADLINE:", 1, true) or below.text:find("SCHEDULED:", 1, true) or below.text:find("CLOSED:", 1, true)) then last = last + 1
		elseif below.text:find("^[ \t]*:[%w_-]+:[ \t]*$") then
			local ends = last + 2
			while lines[ends] and not (lines[ends] or line).text:lower():find("^[ \t]*:end:[ \t]*$") do ends = ends + 1 end
			if not lines[ends] then break end
			last = ends
		else break end
	end
	inside.put(block, number, last)
	return last + 1
end, ends_paragraph = function(line) return line.text:find("^%*+[ \t]") ~= nil end } --: is(heading, BlockRule)

-- What nobody reads: "#+title: …", "# …", ":NAME: … :END:", and planned times that stand elsewhere.
local hidden = { read = function(lines, number)
	local line = lines[number]
	if not line then return nil end
	if line.text:find("^[ \t]*#%+[%w_%-]+%[?[^ \t:]*:") or line.text:find("^[ \t]*#[ \t]") or line.text:find("^[ \t]*#$") then return number + 1 end
	if not line.text:find("^[ \t]*:[%w_-]+:[ \t]*$") then return nil end
	local ends = number + 1
	while true do
		local own = lines[ends]
		if not own or own.text:find("^%*+[ \t]") then return nil end
		if own.text:lower():find("^[ \t]*:end:[ \t]*$") then return ends + 1 end
		ends = ends + 1
	end
end, ends_paragraph = function(line) return line.text:find("^[ \t]*#%+[%w_%-]+") ~= nil or line.text:find("^[ \t]*:[%w_-]+:[ \t]*$") ~= nil end } --: is(hidden, BlockRule)

local function code_of(lines, first, last, cut, language, inside)
	--: is(lines, List(Line)); is(first, Number); is(last, Number); is(cut, Function({ Line }, { Line })); is(language, Optional(String)); is(inside, Inside)
	--: returns(TextBlock)
	local own, start = source.create_text_builder(1, inside.reading.mark_places), lines[first - 1]
	for i = first, last do
		local line, following = lines[i], lines[i + 1]
		if line then
			local text = cut(line)
			-- "," stands before what would be a sign of Org.
			local from = text.text_start_byte
			if text.text:find("^[ \t]*,+%*") or text.text:find("^[ \t]*,+#%+") then
				local comma = text.text:find(",", 1, true) or 1
				own.add_text(text.text:sub(1, comma - 1), from, from + comma - 1, true, "code")
				own.add_text(text.text:sub(comma + 1), from + comma, from + #text.text, true, "code")
			else own.add_text(text.text, from, from + #text.text, true, "code") end
			if i < last and following then own.add_text("\n", line.to, cut(following).text_start_byte, cut(following).text_start_byte == line.to + 1, "code") end
		end
	end
	local block = { discriminator = "code", text = own.get_text(), marks = own.marks, language = language } --: is(block, TextBlock)
	inside.reading.text_places[block] = own.create_text_place("fenced", first > last and start and start.to or nil, inside.before)
	return block
end

local surrounded = { read = function(lines, number, inside)
	local line = lines[number]
	if not line then return nil end
	local name, more = line.text:match("^[ \t]*#%+[bB][eE][gG][iI][nN]_(%S+)[ \t]*(.-)[ \t]*$")
	if not name or not more then return nil end
	name = name:lower()
	local last = number + 1
	while true do
		local own = lines[last]
		if not own then return nil end
		if own.text:lower():match("^[ \t]*#%+end_(%S+)[ \t]*$") == name then break end
		last = last + 1
	end
	if name == "src" or name == "example" or name == "export" then
		-- All lines are indented as the first one is, if they are.
		local first = lines[number + 1]
		local spaces = first and last > number + 1 and first.text:match("^[ ]*") or ""
		for i = number + 1, last - 1 do
			local own = lines[i]
			if own and own.text:find("%S") and own.text:sub(1, #spaces) ~= spaces then spaces = "" end
		end
		inside.put(code_of(lines, number + 1, last - 1, function(own) return after(own, math.min(#spaces, #own.text) + 1) end, name ~= "example" and more:match("^[%w_+#%-]+") or nil, inside), number, last)
	else
		local inner = {}
		--: is(inner, List(Line))
		for i = number + 1, last - 1 do inner[#inner + 1] = lines[i] end
		local blocks = inside.blocks(inner, inside.before)
		if name == "quote" then inside.put({ discriminator = "quote", blocks = blocks }, number, last) elseif name == "comment" then return last + 1 else inside.put({ discriminator = "group", group_role = name, blocks = blocks }, number, last) end
	end
	return last + 1
end, ends_paragraph = never } --: is(surrounded, BlockRule)

local fixed = { read = function(lines, number, inside)
	local last = number
	while lines[last] and (lines[last] or { text = "" }).text:find("^[ \t]*:%f[ \t%z]") do last = last + 1 end
	if last == number then return nil end
	inside.put(code_of(lines, number, last - 1, function(own) return after(own, own.text:match("^[ \t]*: ?()") or 1) end, nil, inside), number, last - 1)
	return last
end, ends_paragraph = function(line) return line.text:find("^[ \t]*:%f[ \t%z]") ~= nil end } --: is(fixed, BlockRule)

local line_across = { read = function(lines, number, inside)
	local line = lines[number]
	if not line or not line.text:find("^[ \t]*%-%-%-%-%-+[ \t]*$") then return nil end
	inside.put({ discriminator = "thematic break" }, number, number)
	return number + 1
end, ends_paragraph = function(line) return line.text:find("^[ \t]*%-%-%-%-%-+[ \t]*$") ~= nil end } --: is(line_across, BlockRule)

local rows = { read = function(lines, number, inside)
	local all, at, are_heads = {}, number, true
	--: is(all, List(List(documents.DocumentTableCell)))
	while true do
		local line = lines[at]
		if not line or not line.text:find("^[ \t]*|") then break end
		if line.text:find("^[ \t]*|%-") then
			-- What is above the first line across are headings.
			if are_heads and #all > 0 then for _, row in ipairs(all) do for _, cell in ipairs(row) do cell.is_header = true end end end
			are_heads = false
		else
			local row, own = {}, trimmed(line)
			--: is(row, List(documents.DocumentTableCell))
			own = after(own, 2)
			local from = 1
			while from <= #own.text do
				local stop = own.text:find("|", from, true) or #own.text + 1
				local cell = after(own, from)
				cell.text = cell.text:sub(1, stop - from)
				cell = trimmed(cell)
				local block = { discriminator = "paragraph", text = "", marks = {} } --: is(block, TextBlock)
				inside.fill(block, { cell }, "cell")
				row[#row + 1] = { blocks = cell.text ~= "" and { block } or {}, is_header = false, column_span = 1, row_span = 1 }
				from = stop + 1
			end
			all[#all + 1] = row
		end
		at = at + 1
	end
	if at == number then return nil end
	inside.put({ discriminator = "table", rows = all }, number, at - 1)
	return at
end, ends_paragraph = function(line) return line.text:find("^[ \t]*|") ~= nil end } --: is(rows, BlockRule)

-- As in Markdown, but that nothing at the beginning of a line with "*" is an item.
local usual_list = markdown.rules.list
local list = { read = function(lines, number, inside)
	local line = lines[number]
	if not usual_list or not line or line.text:find("^[ \t]*%*") then return nil end
	local spaces = line.text:match("^[ ]*") or ""
	if #spaces > 3 then
		-- Deeper than Markdown allows for the first one.
		local own = {}
		--: is(own, List(Line))
		for i, one in ipairs(lines) do own[i] = i >= number and one.text:sub(1, #spaces) == spaces and after(one, #spaces + 1) or one end
		return usual_list.read(own, number, inside)
	end
	return usual_list.read(lines, number, inside)
end, ends_paragraph = function(line) return line.text:find("^[ \t]*[-+][ \t]") ~= nil or line.text:find("^[ \t]*%d+[.)][ \t]") ~= nil end } --: is(list, BlockRule)

local paragraph = { read = function(lines, number, inside)
	local own, at = {}, number
	--: is(own, List(Line))
	while true do
		local line = lines[at]
		if not line or not line.text:find("[^ \t]") then break end
		if at > number and inside.ends_paragraph(line) then break end
		own[#own + 1] = after(line, line.text:find("[^ \t]") or 1)
		at = at + 1
	end
	local last = own[#own]
	if last then last.text = last.text:match("^(.-)[ \t]*$") or "" end
	local block = { discriminator = "paragraph", text = "", marks = {} } --: is(block, TextBlock)
	inside.fill(block, own, "paragraph")
	inside.put(block, number, at - 1)
	return at
end, ends_paragraph = never } --: is(paragraph, BlockRule)

-- Texts

local nothing = { trigger_characters = "\226", read = function(text, at, run)
	if text:sub(at, at + 2) ~= NOTHING then return nil end
	run.add_inline_mark(function() return nil end, at, at + 3, at + 3, at + 3)
	return at + 3
end } --: is(nothing, SpanRule)

-- What is in another mark or in a link is read as if nothing else was around it.
local function can_begin(text, at, run)
	--: is(text, String); is(at, Number); is(run, markdown.InlineParser)
	--: returns(Boolean)
	return at == run.first or text:find("^[%s%-({'\"\139]", at - 1) ~= nil
end
local function ends_at(text, at, sign, run)
	--: is(text, String); is(at, Number); is(sign, String); is(run, markdown.InlineParser)
	--: returns(Optional(Number))
	local from = at + 1
	if not text:find("^%S", from) or text:sub(from, from + 2) == NOTHING then return nil end
	while true do
		local found = text:find(sign, from + 1, true)
		if not found or found > run.last then return nil end
		-- At most one line break is in between.
		if text:sub(at, found):find("\n[^\n]*\n") then return nil end
		if not text:find("^%s", found - 1) and (found == run.last or text:find("^[%s%-.,;:!?'\")}%[\\\226|]", found + 1)) then return found end
		from = found
	end
end
local emphasis = { trigger_characters = "*/_+", read = function(text, at, run)
	local sign = text:sub(at, at)
	local look, ends = LOOKS[sign], can_begin(text, at, run) and ends_at(text, at, sign, run) or nil
	if not look or not ends then return nil end
	run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "style", start_byte = from_byte, end_byte = to_byte, text_style = look } end, at, at + 1, ends, ends + 1)
	return ends + 1
end } --: is(emphasis, SpanRule)
local verbatim = { trigger_characters = "=~", read = function(text, at, run)
	local ends = can_begin(text, at, run) and ends_at(text, at, text:sub(at, at), run) or nil
	if not ends then return nil end
	run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "code", start_byte = from_byte, end_byte = to_byte } end, at, at + 1, ends, ends + 1)
	run.add_inline_text(text:sub(at + 1, ends - 1), at + 1, ends, true, "code")
	return ends + 1
end } --: is(verbatim, SpanRule)

local link = { trigger_characters = "[", read = function(text, at, run)
	local target, behind = text:match("^%[%[([^%[%]]+)()%]", at)
	if not target or not behind or not run.can_link then return nil end
	local address = target:gsub("%s*\n%s*", " ")
	if text:sub(behind, behind + 1) == "]]" then
		-- Without one of these before it, a name isn't that of a file.
		local ending = (target:find("^file:") or target:find("^https?:") or target:find("^%.*/") or target:find("^~/")) and target:match("%.(%w+)$")
		local is_picture = ending ~= nil and PICTURES[ending:lower()] == true
		run.add_inline_mark(function(from_byte, to_byte)
			if is_picture then return { discriminator = "image", start_byte = from_byte, end_byte = to_byte, destination = address, title = nil } end
			return { discriminator = "link", start_byte = from_byte, end_byte = to_byte, destination = address, title = nil }
		end, at, at + 2, behind, behind + 2)
		run.add_inline_text(target, at + 2, behind, true, "address")
		return behind + 2
	end
	if text:sub(behind, behind + 1) ~= "][" then return nil end
	local ends = text:find("]]", behind + 2, true)
	if not ends or ends == behind + 2 then return nil end
	run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "link", start_byte = from_byte, end_byte = to_byte, destination = address, title = nil } end, at, behind + 2, ends, ends + 2)
	return ends + 2
end } --: is(link, SpanRule)

-- <<name>>, which links can lead to
local target = { trigger_characters = "<", read = function(text, at, run)
	local ends = text:match("^<<[^<>\n]+>>[ \t]?()", at)
	if not ends then return nil end
	run.add_inline_mark(function() return nil end, at, ends, ends, ends)
	return ends
end } --: is(target, SpanRule)

-- An address that stands in the text, with or without "<" and ">".
local address_there = { trigger_characters = "<hm", read = function(text, at, run)
	if not run.can_link then return nil end
	local is_in = text:sub(at, at) == "<"
	if not is_in and at > 1 and text:find("^[%w]", at - 1) then return nil end
	local from = is_in and at + 1 or at
	local found = text:match("^https?://[^%s<>%[%]]+", from) or text:match("^mailto:[^%s<>%[%]]+", from)
	if not found then return nil end
	if not is_in then found = found:gsub("[.,;:!?'\")]+$", "") elseif text:sub(from + #found, from + #found) ~= ">" then return nil end
	local own, ends = found, from + #found
	run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "link", start_byte = from_byte, end_byte = to_byte, destination = own, title = nil } end, at, from, ends, is_in and ends + 1 or ends)
	run.add_inline_text(own, from, ends, true, "address")
	return is_in and ends + 1 or ends
end } --: is(address_there, SpanRule)

local formula = { trigger_characters = "\\$", read = function(text, at, run)
	local inner, ends, is_alone = nil, nil, false
	--: is(inner, Optional(String)); is(ends, Optional(Number))
	if text:sub(at, at + 1) == "\\(" then inner, ends = text:match("^(.-)\\%)()", at + 2)
	elseif text:sub(at, at + 1) == "\\[" then
		inner, ends = text:match("^(.-)\\%]()", at + 2)
		is_alone = true
	elseif text:sub(at, at + 1) == "$$" then
		inner, ends = text:match("^([^$]+)%$%$()", at + 2)
		is_alone = true
	elseif text:sub(at, at) == "$" and not text:find("^[%s$]", at + 1) and (at == 1 or not text:find("^[%w$]", at - 1)) then
		inner, ends = text:match("^([^$\n]+)%$()", at + 1)
		if inner and ends and (inner:find("%s$") or text:find("^%w", ends)) then inner = nil end
	end
	if not inner or not ends then return nil end
	local own = inner
	run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "formula", start_byte = from_byte, end_byte = to_byte, notation = "TeX", source = own, is_display = is_alone } end, at, ends, ends, ends)
	run.add_inline_text(own, at, ends, false, "formula")
	return ends
end } --: is(formula, SpanRule)

local ENTITIES = { ["\\dollar{}"] = "$", ["\\vert{}"] = "|" } --: is(ENTITIES, Map(String, String))
local line_break = { trigger_characters = "\\\n", read = function(text, at, run)
	local entity = text:match("^\\%a+{}", at)
	local sign = entity and ENTITIES[entity]
	if entity and sign then
		run.add_inline_text(sign, at, at + #entity, false)
		return at + #entity
	end
	local ends = text:match("^\\\\[ \t]*\n[ \t]*()", at)
	if ends then
		run.add_inline_text("\n", at, ends, false)
		return ends
	end
	if text:sub(at, at) ~= "\n" then return nil end
	run.add_inline_text(" ", at, at + 1, false)
	return at + 1
end } --: is(line_break, SpanRule)

local PARTS = { blocks = { heading, surrounded, hidden, fixed, line_across, rows, list, paragraph }, inline_rules = { nothing, line_break, formula, link, target, address_there, verbatim, emphasis }, serializer_extension = nil, is_front_certain = false } --: is(PARTS, markdown.Parts)

-- Writing

-- No sign in the middle of a line.
local function escaped(text)
	--: is(text, String)
	--: returns(String)
	local said = (" " .. text):gsub("([%s%-({'\"])([*/_+=~])(%S)", "%1%2" .. NOTHING .. "%3"):gsub("%[%[", "[" .. NOTHING .. "["):gsub("\\([(%[])", "\\" .. NOTHING .. "%1"):gsub("\\\\", "\\" .. NOTHING .. "\\")
	said = said:sub(2)
	-- One alone begins nothing.
	if said:find("%$.*%$") then said = said:gsub("%$", "\\dollar{}") end
	said = said:gsub("<<", "<" .. NOTHING .. "<"):gsub("%f[%w](https?)(://)", "%1" .. NOTHING .. "%2"):gsub("%f[%w]mailto:", "mailto" .. NOTHING .. ":")
	return said
end
-- Nor at its beginning.
local function guarded(line)
	--: is(line, String)
	--: returns(String)
	if line:find("^%*+%s") or line:find("^[-+]%s") or line:find("^[-+]$") or line:find("^%d+[.)]%s") or line:find("^#") or line:find("^:") or line:find("^|") or line:find("^%-%-%-%-%-") then return NOTHING .. line end
	return line
end
function M.guarded(text)
	--: is(text, String)
	--: returns(String)
	return (("\n" .. escaped(text)):gsub("\n([^\n]*)", function(line)
		--: is(line, String)
		return "\\\\\n" .. guarded(line)
	end):sub(4))
end

local SIGNS = { strong = "*", emphasized = "/", underlined = "_", struck = "+" } --: is(SIGNS, Map(String, String))
-- What is around a text for a mark. before, behind: what is next to it
local function around(mark, under, before, behind, lose)
	--: is(mark, documents.InlineMark); is(under, String); is(before, String); is(behind, String); is(lose, html.DataLossCallback)
	--: returns(Optional(nesting.Written))
	-- A sign is one only between spaces and the like.
	local first = (before == "" or before:find("^[%s%-({'\"]")) and "" or NOTHING
	local last = (behind == "" or behind:find("^[%s%-.,;:!?'\")}%[]")) and "" or NOTHING
	if mark.discriminator == "style" then
		local sign = SIGNS[mark.text_style]
		if not sign then
			lose("that a text is " .. mark.text_style, "Org has nothing for that", under)
			return nil
		end
		if under == "" or under:find("^%s") or under:find("%s$") then
			lose("that a text is " .. mark.text_style, "in Org a mark can't begin or end with a space", under)
			return nil
		end
		return { opening = first .. sign, closing = sign .. last, instead = nil }
	elseif mark.discriminator == "code" then
		if under == "" or under:find("^%s") or under:find("%s$") or under:find("\n", 1, true) then
			lose("that a text is code", "in Org it can't begin or end with a space", under)
			return nil
		end
		local sign = not under:find("=", 1, true) and "=" or not under:find("~", 1, true) and "~" or nil
		if not sign then
			lose("that a text is code", "it has both signs that Org has for that", under)
			return nil
		end
		return { opening = first .. sign, closing = sign .. last, instead = under }
	elseif mark.discriminator == "link" then
		local address = mark.destination:gsub("[%[%]]", function(sign) return ("%%%02X"):format(sign:byte() or 0) end)
		if under == address then return { opening = "[[" .. address .. "]]", closing = "", instead = "" } end
		if under == "" or under:find("%]%]") then
			lose("where a text leads", "it can't be a link in Org", mark.destination)
			return nil
		end
		return { opening = "[[" .. address .. "][", closing = "]]", instead = nil }
	elseif mark.discriminator == "image" then
		if under ~= "" and under ~= mark.destination then lose("what a picture is called", "Org has nothing for that", under) end
		if mark.html_width or mark.html_height then lose("the size of a picture", "it isn't written here in Org yet", mark.destination) end
		return { opening = "[[" .. ((mark.destination:find("^[%w+]+:") or mark.destination:find("^%.*/")) and "" or "file:") .. mark.destination .. "]]", closing = "", instead = "" }
	elseif mark.discriminator == "formula" then
		if mark.notation ~= "TeX" then lose("a formula", "Org has only those of TeX", mark.source) end
		return { opening = mark.is_display and "\\[" or "\\(", closing = mark.is_display and "\\]" or "\\)", instead = mark.source }
	elseif mark.discriminator == "tag" then return { opening = "", closing = "", instead = nil }
	elseif mark.discriminator == "footnote" then lose("a note", "it isn't written here in Org yet", documents.plain_text_from_blocks(mark.blocks))
	elseif mark.discriminator == "citation" then lose("that something is cited", "it isn't written here in Org yet", under)
	elseif mark.discriminator == "insertion" then lose("that something is only suggested", "Org has nothing for that", under)
	elseif mark.discriminator == "deletion" then lose("that something is suggested to go", "Org has nothing for that", under)
	elseif mark.discriminator == "comment" then lose("a comment", "Org has none in a text", mark.text)
	elseif mark.discriminator == "embed" then lose("embedded content", "Org shows nothing from elsewhere", mark.destination)
	elseif mark.discriminator == "placeholder" then lose("that a placeholder was written", "Org has nothing for that", mark.placeholder)
	else lose("something", "it wasn't understood when it was read", mark.description) end
	return nil
end

local function inline(own, lose)
	--: is(own, TextBlock); is(lose, html.DataLossCallback)
	--: returns(String)
	return nesting.nested(own.text, own.marks, function(text) return (escaped(text):gsub("\n", "\\\\\n")) end, function(mark, under)
		return around(mark, under, own.text:sub(mark.start_byte, mark.start_byte), own.text:sub(mark.end_byte + 1, mark.end_byte + 1), lose)
	end)
end
local function indented(text, first, others)
	--: is(text, String); is(first, String); is(others, String)
	--: returns(String)
	return first .. text:gsub("\n([^\n])", "\n" .. others .. "%1")
end

function M.serialize(blocks, lose)
	--: is(blocks, List(Block)); is(lose, html.DataLossCallback)
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	for _, block in ipairs(blocks) do
		local own, text = documents.text_block_from_block(block), nil
		--: is(text, Optional(String))
		if own and own.discriminator == "code" then
			local inner = own.text:gsub("^([ \t]*)(,*%*)", "%1,%2"):gsub("(\n[ \t]*)(,*%*)", "%1,%2"):gsub("^([ \t]*)(,*#%+)", "%1,%2"):gsub("(\n[ \t]*)(,*#%+)", "%1,%2")
			local name = own.language and "src" or "example"
			text = "#+begin_" .. name .. (own.language and " " .. own.language or "") .. "\n" .. inner .. (inner ~= "" and "\n" or "") .. "#+end_" .. name
		elseif own and own.discriminator == "heading" then
			local said = inline(own, lose):gsub("\\\\\n", " ")
			local look = M.look_at(said)
			if look.word or look.priority then said = NOTHING .. said end
			if #look.tag_names > 0 then said = said .. NOTHING end
			text = ("*"):rep(own.level) .. " " .. said
		elseif own then
			if own.text ~= "" or #own.marks > 0 then text = (("\n" .. inline(own, lose)):gsub("\n([^\n]*)", function(line)
				--: is(line, String)
				return "\n" .. (guarded(line))
			end):sub(2)) end
		elseif block.discriminator == "list" then
			local items = {}
			--: is(items, List(String))
			for i, item in ipairs(block.items) do
				local sign = block.is_ordered and block.first_item_number + i - 1 .. ". " or "- "
				local box = item.is_checked == true and "[X] " or item.is_checked == false and "[ ] " or ""
				local go, inner, is_tight = M.serialize, "", true
				for k, one in ipairs(item.blocks) do if one.discriminator == "list" then continue else is_tight = is_tight and k == 1 end end
				if is_tight then
					local parts = {}
					--: is(parts, List(String))
					for k, one in ipairs(item.blocks) do parts[k] = go({ one }, lose) end
					inner = table.concat(parts, "\n")
				else inner = go(item.blocks, lose) end
				items[i] = indented(box .. inner, sign, (" "):rep(#sign))
			end
			text = table.concat(items, "\n")
		elseif block.discriminator == "quote" then text = "#+begin_quote\n" .. M.serialize(block.blocks, lose) .. "\n#+end_quote"
		elseif block.discriminator == "group" then text = M.serialize(block.blocks, lose)
		elseif block.discriminator == "thematic break" then text = "-----"
		elseif block.discriminator == "table" then
			local lines = {}
			--: is(lines, List(String))
			for i, row in ipairs(block.rows) do
				local cells, is_head = {}, #row > 0
				--: is(cells, List(String))
				for k, cell in ipairs(row) do
					local first = cell.blocks[1]
					local its = first and documents.text_block_from_block(first)
					if #cell.blocks > 1 or first and not its or cell.column_span > 1 or cell.row_span > 1 then lose("how a table is divided", "in Org each cell is a text of its own") end
					cells[k] = its and inline(its, lose):gsub("\\\\\n", " "):gsub("|", "\\vert{}") or ""
					is_head = is_head and cell.is_header
				end
				lines[#lines + 1] = "| " .. table.concat(cells, " | ") .. " |"
				if i == 1 and is_head then lines[#lines + 1] = "|" .. ("---+"):rep(#row):sub(1, -2) .. "|" end
			end
			text = table.concat(lines, "\n")
		elseif block.discriminator == "unknown" then lose("something", "it wasn't understood when it was read", block.description)
		else text = nil end
		if text then out[#out + 1] = text end
	end
	return table.concat(out, "\n\n")
end

function M.language()
	--: returns(source.DocumentSyntax)
	local in_html, reading_of = html.create_syntax(function() return nil, nil end), markdown.language(PARTS)
	local function write(text, place, kind)
		--: is(text, String); is(place, source.TextPlace); is(kind, String)
		--: returns(Optional(String), Optional(String))
		if place.syntax_context == "fenced" then
			if ("\n" .. text):find("\n[ \t]*,*%*") or ("\n" .. text):find("\n[ \t]*,*#%+") then return nil, "a line of code that begins like that can't be written here" end
			return text, nil
		end
		if kind == "code" then
			if text:find("[=~\n]") then return nil, "this can't be in code in a line of text" end
			return text, nil
		end
		if kind ~= "text" then return nil, "this can only be changed as a whole: take the " .. kind .. " away and add another" end
		if text:find("\n", 1, true) and place.syntax_context ~= "paragraph" then return nil, "this is only one line in Org" end
		if place.syntax_context == "cell" and text:find("|", 1, true) then return nil, "\"|\" can't be in a table in Org" end
		local said = escaped(text):gsub("\n", "\\\\\n")
		if place.syntax_context == "heading" then
			local look = M.look_at(said)
			if look.word or look.priority then said = NOTHING .. said end
			if #look.tag_names > 0 then said = said .. NOTHING end
		end
		return said, nil
	end
	local function strict(blocks)
		--: is(blocks, List(Block))
		--: returns(Optional(String), Optional(String))
		local lost = nil
		--: is(lost, Optional(String))
		local text = M.serialize(blocks, function(what, why) lost = lost or what .. ": " .. why end)
		if lost then return nil, lost end
		return text, nil
	end
	return { parse = function(texts)
		local reading, why = reading_of.parse(texts)
		if reading then
			-- What the file says about itself.
			for name, value in ("\n" .. (texts[1] or "")):gmatch("\n#%+(%a+):[ \t]*([^\r\n]*)") do
				if name:lower() == "title" and not reading.title then reading.title = value elseif name:lower() == "author" and value ~= "" then reading.author_names[#reading.author_names + 1] = value end
			end
		end
		return reading, why
	end, escape_text = function(text, place, piece) return write(text, place, piece.segment_context) end, escape_first_text = function(text, place) return write(text, place, "text") end, create_mark_edits = function(texts, block, place, mark, reading)
		if place.syntax_context == "fenced" then return nil, "a block of code has no marks in Org" end
		local lost = nil
		--: is(lost, Optional(String))
		local own = around(mark, block.text:sub(mark.start_byte + 1, mark.end_byte), block.text:sub(mark.start_byte, mark.start_byte), block.text:sub(mark.end_byte + 1, mark.end_byte + 1), function(what, why) lost = lost or what .. ": " .. why end)
		if not own or lost then return nil, lost or "Org has nothing for this" end
		local instead = own.instead
		if instead then return source.create_replacing_edits(texts, block, place, mark, reading, own.opening .. instead .. own.closing) end
		return source.create_wrapping_edits(texts, block, place, mark, reading, own.opening, own.closing)
	end, create_unmark_edits = function(texts, block, place, mark, reading, has_text_kept) return in_html.create_unmark_edits(texts, block, place, mark, reading, has_text_kept) end, serialize_blocks = function(_, blocks, at)
		local text, why = strict(blocks)
		if not text then return nil, why end
		if not at then return text .. "\n\n", nil end
		return "\n\n" .. at.line_prefix .. text:gsub("\n([^\n])", "\n" .. at.line_prefix .. "%1"), nil
	end, create_suggestion_edits = nil, complete_edits = function(texts, edits)
		local text = texts[1] or ""
		for _, edit in ipairs(edits) do
			local start = edit.source_start_byte
			local from = start
			while from > 0 and text:sub(from, from) ~= "\n" do from = from - 1 end
			-- What makes it an item of a list is before it.
			local before = text:sub(from + 1, start):gsub("^[ \t]*[-+*][ \t]+", ""):gsub("^[ \t]*%d+[.)][ \t]+", ""):gsub("^%[[ X-]%][ \t]+", "")
			if edit.syntax_context == "paragraph" and not before:find("[^ \t]") then
				local follows = text:match("^[^\n]*", edit.source_end_byte + 1) or ""
				if guarded(edit.text .. follows) ~= edit.text .. follows then edit.text = NOTHING .. edit.text end
			end
		end
		return edits
	end }
end

function M.open(tools, content)
	--: is(tools, results.EventLoop); is(content, String)
	--: returns(Optional(documents.Document), Optional(source.ParsedDocument), Optional(String))
	local language = M.language()
	local reading, why = language.parse({ content })
	if not reading then return nil, nil, why end
	return source.create_document(tools, M.FORMAT, language, { content = content, part_texts = { content }, parsed_document = reading, pack_parts = source.pack_text(tools), add_format_functions = function() end, is_text = true }), reading, nil
end

function M.reader(tools)
	--: is(tools, results.EventLoop)
	--: returns(documents.DocumentReader)
	return { supported_formats = { M.FORMAT }, read_document = function(original, told)
		--: is(original, documents.SerializedDocument); is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		local document, _, why = M.open(tools, original.content)
		local none = {}
		--: is(none, List(results.DataLoss))
		if not document then return results.deliver_later(tools, told, results.failed(why or "")) end
		return results.deliver_later(tools, told, results.success_with_data_losses(document, none))
	end }
end

function M.writer(tools)
	--: is(tools, results.EventLoop)
	--: returns(documents.DocumentWriter)
	return { supported_formats = { M.FORMAT }, write_document = function(new, told)
		--: is(new, documents.NewDocument); is(told, results.ResultCallback(results.WithDataLosses(String)))
		local losses, title = {}, new.title
		--: is(losses, List(results.DataLoss))
		local text = M.serialize(new.blocks, function(what, why, content) losses[#losses + 1] = { lost_item_description = what, identifying_content = content, reason = why } end)
		if title then text = "#+title: " .. title:gsub("\n", " ") .. "\n\n" .. text end
		return results.deliver_later(tools, told, results.success_with_data_losses(text .. "\n", losses))
	end }
end

return M
