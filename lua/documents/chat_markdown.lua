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
local source = require("documents.source")

local M = {}

--: local Block = documents.Block
--: local TextBlock = documents.TextBlock
--: Values = { names = List(String), by_name = Map(String, String) }

M.FORMAT = markdown.FORMAT

local OPEN, CLOSE, LEGACY = "<details>", "</details>", { BOT = "char", USER = "user" } --: is(LEGACY, Map(String, String))

-- The front matter's values by their names in small letters, read once for each text.
local known = weak_map() --: is(known, Map(source.Reading, Map(String, String)))
local function values_of(inside)
	--: is(inside, markdown.Inside)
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
--: is_function(values_of, { markdown.Inside }, { Map(String, String) })

function M.placeholder(text, at, run)
	--: is(text, String); is(run, markdown.Run)
	local name, next_at = text:match("^{{([%a_][%w_]*)}}()", at)
	if not name then
		local old, after_old = text:match("^<(%u+)>()", at)
		name, next_at = old and LEGACY[old], after_old
	end
	local said = name and values_of(run.inside)[name:lower()]
	if not said or not next_at or said == "" then return nil end
	local written = text:sub(at, next_at - 1)
	run.mark(function(from_byte, to_byte) return { is = "substituted", from_byte = from_byte, to_byte = to_byte, written = written } end, at, at, next_at, next_at)
	run.say(said, at, next_at, false, "placeholder")
	return next_at
end
--: is_function(M.placeholder, { String, Number, markdown.Run }, { Optional(Number) })

function M.line_break(text, at, run)
	--: is(text, String); is(run, markdown.Run)
	local start, next_at = text:match("^()[ ]*\n[ ]*()", at)
	if not start or not next_at then return nil end
	run.say("\n", at, next_at, false)
	return next_at
end
--: is_function(M.line_break, { String, Number, markdown.Run }, { Optional(Number) })

local function summary_of(text)
	--: is(text, String)
	local from, _, to = text:match("^%s*<summary>()(.-)()</summary>%s*$")
	return from, to
end
--: is_function(summary_of, { String }, { Optional(Number), Optional(Number) })

function M.fold(lines, number, inside)
	--: is(lines, List(markdown.Line)); is(inside, markdown.Inside)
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
		local paragraph = { is = "paragraph", text = "", marks = {} } --: is(paragraph, TextBlock)
		local start = line.from + math.max(0, offset + from - 1 - line.pad)
		inside.fill(paragraph, { { text = text, from = start, pad = 0, to = start + #text } }, "paragraph")
		blocks[1] = { is = "group", what = "summary", blocks = { paragraph } }
	else body = number + 1 end
	local inner = {} --: is(inner, List(markdown.Line))
	for at = body, last - 1 do inner[#inner + 1] = lines[at] end
	for _, one in ipairs(inside.blocks(inner, inside.before)) do blocks[#blocks + 1] = one end
	inside.put({ is = "group", what = "details", blocks = blocks }, number, last)
	return last + 1
end
--: is_function(M.fold, { List(markdown.Line), Number, markdown.Inside }, { Optional(Number) })

local function parts()
	local usual, rules = markdown.usual, markdown.rules
	local blocks = { { read = M.fold, ends_paragraph = function(line) return line.text:find("^ ? ? ?</?details>") ~= nil end } } --: is(blocks, List(markdown.BlockRule))
	local spans = { { first = "{<", read = M.placeholder } } --: is(spans, List(markdown.SpanRule))
	for _, one in ipairs(usual.blocks) do if one ~= rules.indented_code then blocks[#blocks + 1] = one end end
	for _, one in ipairs(usual.spans) do spans[#spans + 1] = one.read == markdown.line_break and { first = one.first, read = M.line_break } or one end
	local own = { blocks = blocks, spans = spans, own = nil, is_front_certain = true } --: is(own, markdown.Parts)
	return own
end
--: is_function(parts, {}, { markdown.Parts })

-- What begins something that is spoken, and what ends it (UTF-8).
local QUOTES = { { '"', '"' }, { "\226\128\156", "\226\128\157" }, { "\194\171", "\194\187" }, { "\227\128\140", "\227\128\141" }, { "\227\128\142", "\227\128\143" }, { "\239\188\130", "\239\188\130" } }
--: is(QUOTES, List(List(String)))

-- Marks what is spoken in a text, but not in code or a formula, where quotation marks are something else.
local function mark_spoken(block)
	--: is(block, TextBlock)
	local text = block.text
	if block.is == "code" or not text:find('["\194\226\227\239]') then return end
	local skipped = {} --: is(skipped, List(documents.Mark))
	for _, mark in ipairs(block.marks) do if mark.is == "code" or mark.is == "formula" or mark.is == "picture" then skipped[#skipped + 1] = mark else end end
	local function is_skipped(at)
		--: is(at, Number)
		for _, mark in ipairs(skipped) do if at > mark.from_byte and at <= mark.to_byte then return true end end
		return false
	end
	--: is_function(is_skipped, { Number }, { Boolean })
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
			block.marks[#block.marks + 1] = { is = "look", from_byte = at - 1, to_byte = found - 1, look = "spoken" }
			at = found
		else at = at + 1 end
	end
end
--: is_function(mark_spoken, { TextBlock }, {})

function M.reader(tools)
	--: is(tools, results.Tools)
	local own = markdown.reader(tools, parts())
	return { formats = { M.FORMAT }, read = function(original, told)
		--: is(original, documents.Original); is(told, results.Told(results.WithLosses(documents.Document)))
		return own.read(original, function(result)
			if result.is ~= "done" then return told(result) end
			local read = result.value.value
			for _, block in ipairs(documents.texts(read.blocks)) do mark_spoken(block) end
			-- The marks added here aren't in the source, so nothing can be changed in place.
			local document = { format = read.format, content = read.content, title = read.title, author_names = read.author_names, blocks = read.blocks, change = nil, suggest = nil, read_picture = nil, find_in_source = read.find_in_source, leads_to = read.leads_to }
			--: is(document, documents.Document)
			told(results.with_losses(document, result.value.losses))
		end)
	end }
end
--: is_function(M.reader, { results.Tools }, { documents.Reader })

function M.front(values)
	--: is(values, Values)
	local lines = { "---" } --: is(lines, List(String))
	for _, name in ipairs(values.names) do lines[#lines + 1] = name .. ': "' .. (values.by_name[name] or ""):gsub('[%c"]', " ") .. '"' end
	lines[#lines + 1] = "---"
	return table.concat(lines, "\n")
end
--: is_function(M.front, { Values }, { String })

function M.escaped(text)
	--: is(text, String)
	return (text:gsub("%c+", " "):gsub("[\\`*_{}%[%]<>~&$]", "\\%0"))
end
--: is_function(M.escaped, { String }, { String })

function M.folded(summary, body)
	--: is(summary, String); is(body, String)
	return OPEN .. "<summary>" .. summary .. "</summary>\n\n" .. body .. "\n\n" .. CLOSE
end
--: is_function(M.folded, { String, String }, { String })

return M
