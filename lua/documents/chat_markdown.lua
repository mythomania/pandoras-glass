-- Markdown as chat front ends show a message or a field of a character card: CommonMark as documents.markdown reads it, except that
--   a line break in a paragraph is one that is seen, and indented text isn't code (as remark-breaks and SillyTavern have it);
--   what is between quotation marks is "spoken": "…", “…”, «…», 「…」, 『…』, ＂…＂, within one text;
--   {{name}} is a placeholder: it shows the value that the front matter has for `name` (letters of either case), as a "substituted" mark. <BOT> and <USER> are
--     {{char}} and {{user}}, as the first character card specification has them. A placeholder that the front matter doesn't name stays as it is written;
--   <details>, alone on a line or with its <summary>…</summary>, folds all up to its </details>: a group "details" that begins with a group "summary".
--
--   chat_markdown.reader(tools) -> a Reader whose Documents can't be changed. chat_markdown.FORMAT
--   chat_markdown.front(values) -> the front matter that names these placeholders, in the order of `names`: { names, by_name }
--   chat_markdown.escaped(text) -> the text so that nothing in it is a sign of Markdown, for the middle of a line
--   chat_markdown.folded(summary, body) -> lines that fold the body, which is Markdown. summary: one line of Markdown
local documents = require("documents.document")
local markdown = require("documents.markdown")
local results = require("results")
local source = require("documents.source_mapped_document")

local M = {}

--: local Block = documents.DocumentBlock
--: local TextBlock = documents.TextBlock
--: Values = { names = List(String), by_name = Map(String, String) }

M.FORMAT = markdown.FORMAT

local OPEN, CLOSE, LEGACY = "<details>", "</details>", { BOT = "char", USER = "user" } --: is(LEGACY, Map(String, String))

-- The front matter's values by their names in small letters, read once for each text.
local known = weak_map() --: is(known, Map(source.ParsedDocument, Map(String, String)))
local function values_of(inside)
	--: is(inside, markdown.Inside)
	--: returns(Map(String, String))
	local own = known[inside.reading]
	if own then return own end
	local made, text = {}, inside.source --: is(made, Map(String, String))
	local front = text:match("^%-%-%-[ \t]*\r?\n(.-)\n%-%-%-[ \t]*\r?\n") or text:match("^%-%-%-[ \t]*\r?\n(.-)\n%-%-%-[ \t]*$")
	for line in (front or ""):gmatch("[^\r\n]+") do
		local name, value = line:match("^([%w_%-]+)%s*:%s*(.-)%s*$")
		if name and value then made[name:lower()] = value:match('^"(.*)"$') or value end
	end
	known[inside.reading] = made
	return made
end

function M.placeholder(text, at, run)
	--: is(text, String); is(run, markdown.InlineParser)
	--: is(at, Number)
	--: returns(Optional(Number))
	local name, next_at = text:match("^{{([%a_][%w_]*)}}()", at)
	if not name then
		local old, after_old = text:match("^<(%u+)>()", at)
		name, next_at = old and LEGACY[old], after_old
	end
	local said = name and values_of(run.inside)[name:lower()]
	if not said or not next_at or said == "" then return nil end
	local written = text:sub(at, next_at - 1)
	run.add_inline_mark(function(from_byte, to_byte) return { discriminator = "placeholder", start_byte = from_byte, end_byte = to_byte, placeholder = written } end, at, at, next_at, next_at)
	run.add_inline_text(said, at, next_at, false, "placeholder")
	return next_at
end

function M.line_break(text, at, run)
	--: is(text, String); is(run, markdown.InlineParser)
	--: is(at, Number)
	--: returns(Optional(Number))
	local start, next_at = text:match("^()[ ]*\n[ ]*()", at)
	if not start or not next_at then return nil end
	run.add_inline_text("\n", at, next_at, false)
	return next_at
end

local function summary_of(text)
	--: is(text, String)
	--: returns(Optional(Number), Optional(Number))
	local from, _, to = text:match("^%s*<summary>()(.-)()</summary>%s*$")
	return from, to
end

function M.fold(lines, number, inside)
	--: is(lines, List(markdown.Line)); is(inside, markdown.Inside)
	--: is(number, Number)
	--: returns(Optional(Number))
	local first = lines[number]
	local begins = first and first.text:match("^ ? ? ?<details>()")
	if not first or not begins then return nil end
	local depth, last = 0, nil --: is(last, Optional(Number))
	for at = number, #lines do
		local line = lines[at]
		local text = line and line.text or ""
		if text:find("^ ? ? ?<details>") then depth = depth + 1 end
		if text:find("^ ? ? ?</details>%s*$") then depth = depth - 1 end
		if depth == 0 then
			last = at
			break
		end
	end
	if not last or last == number then return nil end
	-- The summary is on the first line or alone on the next one.
	local at_summary, body = number, number + 1
	local from, to = summary_of(first.text:sub(begins))
	local offset = begins - 1
	if not from and first.text:find("^%s*$", begins) then
		local second = lines[number + 1]
		from, to = summary_of(second and second.text or "")
		at_summary, body, offset = number + 1, number + 2, 0
	elseif not from then return nil end
	local blocks = {} --: is(blocks, List(Block))
	local line = lines[at_summary]
	if from and to and line then
		local text = line.text:sub(offset + from, offset + to - 1)
		local paragraph = { discriminator = "paragraph", text = "", marks = {} } --: is(paragraph, TextBlock)
		local start = line.text_start_byte + math.max(0, offset + from - 1 - line.pad)
		inside.fill(paragraph, { { text = text, text_start_byte = start, pad = 0, to = start + #text } }, "paragraph")
		blocks[1] = { discriminator = "group", group_role = "summary", blocks = { paragraph } }
	else body = number + 1 end
	local inner = {} --: is(inner, List(markdown.Line))
	for at = body, last - 1 do inner[#inner + 1] = lines[at] end
	for _, one in ipairs(inside.blocks(inner, inside.before)) do blocks[#blocks + 1] = one end
	inside.put({ discriminator = "group", group_role = "details", blocks = blocks }, number, last)
	return last + 1
end

local function parts()
	--: returns(markdown.Parts)
	local usual, rules = markdown.default_syntax, markdown.rules
	local blocks = { { read = M.fold, ends_paragraph = function(line) return line.text:find("^ ? ? ?</?details>") ~= nil end } } --: is(blocks, List(markdown.BlockRule))
	local spans = { { trigger_characters = "{<", read = M.placeholder } } --: is(spans, List(markdown.SpanRule))
	for _, one in ipairs(usual.blocks) do if one ~= rules.indented_code then blocks[#blocks + 1] = one end end
	for _, one in ipairs(usual.inline_rules) do spans[#spans + 1] = one.read == markdown.line_break and { trigger_characters = one.trigger_characters, read = M.line_break } or one end
	local own = { blocks = blocks, inline_rules = spans, serializer_extension = nil, is_front_certain = true } --: is(own, markdown.Parts)
	return own
end

-- What begins something that is spoken, and what ends it (UTF-8).
local QUOTES = { { '"', '"' }, { "\226\128\156", "\226\128\157" }, { "\194\171", "\194\187" }, { "\227\128\140", "\227\128\141" }, { "\227\128\142", "\227\128\143" }, { "\239\188\130", "\239\188\130" } }
--: is(QUOTES, List(List(String)))

-- Marks what is spoken in a text, but not in code or a formula, where quotation marks are something else.
local function mark_spoken(block)
	--: is(block, TextBlock)
	--: returns()
	local text = block.text
	if block.discriminator == "code" or not text:find('["\194\226\227\239]') then return end
	local skipped = {} --: is(skipped, List(documents.InlineMark))
	for _, mark in ipairs(block.marks) do if mark.discriminator == "code" or mark.discriminator == "formula" or mark.discriminator == "image" then skipped[#skipped + 1] = mark else end end
	local function is_skipped(at)
		--: is(at, Number)
		--: returns(Boolean)
		for _, mark in ipairs(skipped) do if at > mark.start_byte and at <= mark.end_byte then return true end end
		return false
	end
	local at = 1
	while at <= #text do
		local found = nil --: is(found, Optional(Number))
		for _, pair in ipairs(QUOTES) do
			local open, close = pair[1] or "", pair[2] or ""
			if text:sub(at, at + #open - 1) == open and not is_skipped(at) then
				local ends = at + #open
				while true do
					local stop = text:find(close, ends, true)
					if not stop then break end
					if not is_skipped(stop) then
						if stop > at + #open then found = stop + #close end
						break
					end
					ends = stop + #close
				end
				break
			end
		end
		if found then
			block.marks[#block.marks + 1] = { discriminator = "style", start_byte = at - 1, end_byte = found - 1, text_style = "spoken" }
			at = found
		else at = at + 1 end
	end
end

function M.reader(tools)
	--: is(tools, results.EventLoop)
	--: returns(documents.DocumentReader)
	local own = markdown.reader(tools, parts())
	return { supported_formats = { M.FORMAT }, read_document = function(original, told)
		--: is(original, documents.SerializedDocument); is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		return own.read_document(original, function(result)
			if result.discriminator ~= "done" then return told(result) end
			local read = result.value.value
			for _, block in ipairs(documents.list_text_blocks(read.blocks)) do mark_spoken(block) end
			-- The marks added here aren't in the source, so nothing can be changed in place.
			local document = { format = read.format, content = read.content, title = read.title, author_names = read.author_names, blocks = read.blocks, create_changed_document = nil, suggest_changes = nil, read_embedded_image = nil, find_source_range = read.find_source_range, link_targets = read.link_targets }
			--: is(document, documents.Document)
			told(results.success_with_data_losses(document, result.value.data_losses))
		end)
	end }
end

function M.front(values)
	--: is(values, Values)
	--: returns(String)
	local lines = { "---" } --: is(lines, List(String))
	for _, name in ipairs(values.names) do lines[#lines + 1] = name .. ': "' .. (values.by_name[name] or ""):gsub('[%c"]', " ") .. '"' end
	lines[#lines + 1] = "---"
	return table.concat(lines, "\n")
end

function M.escaped(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%c+", " "):gsub("[\\`*_{}%[%]<>~&$]", "\\%0"))
end

function M.folded(summary, body)
	--: is(summary, String); is(body, String)
	--: returns(String)
	return OPEN .. "<summary>" .. summary .. "</summary>\n\n" .. body .. "\n\n" .. CLOSE
end

return M
