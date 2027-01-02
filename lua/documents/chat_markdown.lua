-- Reads Markdown as chat apps show messages and the fields of a character card. It's the Markdown of documents.markdown, with these
-- differences:
--
-- - A line break in a paragraph is a hard one, and indented text isn't code, as in remark-breaks and SillyTavern.
-- - Text in quotation marks gets the style "spoken": "…", “…”, «…», 「…」, 『…』, ＂…＂, within one block.
-- - {{name}} is a "placeholder" mark that shows the value of this name in the front matter. Names are case-insensitive. <BOT> and <USER>
-- mean {{char}} and {{user}}, as in the first version of the character card specification. A placeholder without a value stays as it is.
-- - <details>, alone in a line or followed by its <summary>…</summary>, folds everything up to its </details>. It's a group "details"
-- that begins with a group "summary".
local documents = require("documents.document")
local markdown = require("documents.markdown")
local results = require("results")
local source_mapped_document = require("documents.source_mapped_document")
local html_serializers = require("documents.html_serializer")
local nested_markup = require("documents.nested_markup")

local M = {}

--: local Block = documents.DocumentBlock
--: local TextBlock = documents.TextBlock
--: PlaceholderValues = { names = List(String), value_by_name = Map(String, String) }

M.FORMAT = markdown.FORMAT

local DETAILS_START_TAG, DETAILS_END_TAG, PLACEHOLDER_NAME_BY_LEGACY_NAME = "<details>", "</details>", { BOT = "char", USER = "user" } --: is(PLACEHOLDER_NAME_BY_LEGACY_NAME, Map(String, String))

-- The values in the front matter by their names in lowercase.
local values_by_document = weak_map() --: is(values_by_document, Map(source_mapped_document.ParsedDocument, Map(String, String)))
local function get_front_matter_values(block_parser)
	--: is(block_parser, markdown.BlockParser)
	--: returns(Map(String, String))
	local cached_values = values_by_document[block_parser.parsed_document]
	if cached_values then return cached_values end
	local value_by_name, source_text = {}, block_parser.source --: is(value_by_name, Map(String, String))
	local front_matter = source_text:match("^%-%-%-[ \t]*\r?\n(.-)\n%-%-%-[ \t]*\r?\n") or source_text:match("^%-%-%-[ \t]*\r?\n(.-)\n%-%-%-[ \t]*$")
	for line in (front_matter or ""):gmatch("[^\r\n]+") do
		local name, value = line:match("^([%w_%-]+)%s*:%s*(.-)%s*$")
		if name and value then value_by_name[name:lower()] = value:match('^"(.*)"$') or value end
	end
	values_by_document[block_parser.parsed_document] = value_by_name
	return value_by_name
end

local function parse_placeholder(text, position, inline_parser)
	--: is(text, String); is(inline_parser, markdown.InlineParser)
	--: is(position, Number)
	--: returns(Optional(Number))
	local name, next_position = text:match("^{{([%a_][%w_]*)}}()", position)
	if not name then
		local legacy_name, legacy_end_position = text:match("^<(%u+)>()", position)
		name, next_position = legacy_name and PLACEHOLDER_NAME_BY_LEGACY_NAME[legacy_name], legacy_end_position
	end
	local placeholder_value = name and get_front_matter_values(inline_parser.block_parser)[name:lower()]
	if not placeholder_value or not next_position or placeholder_value == "" then return nil end
	local placeholder_source = text:sub(position, next_position - 1)
	inline_parser.add_inline_mark(function(start_byte, end_byte) return { discriminator = "placeholder", start_byte = start_byte, end_byte = end_byte, placeholder = placeholder_source } end, position, position, next_position, next_position)
	inline_parser.add_inline_text(placeholder_value, position, next_position, false, "placeholder")
	return next_position
end

local function parse_line_break(text, position, inline_parser)
	--: is(text, String); is(inline_parser, markdown.InlineParser)
	--: is(position, Number)
	--: returns(Optional(Number))
	local start_position, next_position = text:match("^()[ ]*\n[ ]*()", position)
	if not start_position or not next_position then return nil end
	inline_parser.add_inline_text("\n", position, next_position, false)
	return next_position
end

local function find_summary(text)
	--: is(text, String)
	--: returns(Optional(Number), Optional(Number))
	local start_position, _, end_position = text:match("^%s*<summary>()(.-)()</summary>%s*$")
	return start_position, end_position
end

local function parse_details(lines, line_number, block_parser)
	--: is(lines, List(markdown.SourceLine)); is(block_parser, markdown.BlockParser)
	--: is(line_number, Number)
	--: returns(Optional(Number))
	local first_line = lines[line_number]
	local summary_position = first_line and first_line.text:match("^ ? ? ?<details>()")
	if not first_line or not summary_position then return nil end
	local depth, last_line_number = 0, nil --: is(last_line_number, Optional(Number))
	for current_line_number = line_number, #lines do
		local line = lines[current_line_number]
		local text = line and line.text or ""
		if text:find("^ ? ? ?<details>") then depth = depth + 1 end
		if text:find("^ ? ? ?</details>%s*$") then depth = depth - 1 end
		if depth == 0 then
			last_line_number = current_line_number
			break
		end
	end
	if not last_line_number or last_line_number == line_number then return nil end
	local summary_line_number, body_line_number = line_number, line_number + 1
	local summary_start, summary_end = find_summary(first_line.text:sub(summary_position))
	local summary_offset = summary_position - 1
	if not summary_start and first_line.text:find("^%s*$", summary_position) then
		local second_line = lines[line_number + 1]
		summary_start, summary_end = find_summary(second_line and second_line.text or "")
		summary_line_number, body_line_number, summary_offset = line_number + 1, line_number + 2, 0
	elseif not summary_start then return nil end
	local blocks = {} --: is(blocks, List(Block))
	local summary_line = lines[summary_line_number]
	if summary_start and summary_end and summary_line then
		local summary_text = summary_line.text:sub(summary_offset + summary_start, summary_offset + summary_end - 1)
		local paragraph = { discriminator = "paragraph", text = "", marks = {} } --: is(paragraph, TextBlock)
		local source_start_byte = summary_line.source_start_byte + math.max(0, summary_offset + summary_start - 1 - summary_line.virtual_space_count)
		block_parser.queue_inline_parsing(paragraph, { { text = summary_text, source_start_byte = source_start_byte, virtual_space_count = 0, source_end_byte = source_start_byte + #summary_text } }, "paragraph")
		blocks[1] = { discriminator = "group", group_role = "summary", blocks = { paragraph } }
	else body_line_number = line_number + 1 end
	local body_lines = {} --: is(body_lines, List(markdown.SourceLine))
	for body_line_index = body_line_number, last_line_number - 1 do body_lines[#body_lines + 1] = lines[body_line_index] end
	for _, block in ipairs(block_parser.parse_blocks(body_lines, block_parser.line_prefix)) do blocks[#blocks + 1] = block end
	block_parser.add_block({ discriminator = "group", group_role = "details", blocks = blocks }, line_number, last_line_number)
	return last_line_number + 1
end

local function create_chat_syntax()
	--: returns(markdown.MarkdownSyntax)
	local default_syntax, block_rules = markdown.default_syntax, markdown.block_rules
	local chat_block_rules = { { parse = parse_details, ends_paragraph = function(line) return line.text:find("^ ? ? ?</?details>") ~= nil end } } --: is(chat_block_rules, List(markdown.BlockRule))
	local inline_rules = { { trigger_characters = "{<", parse = parse_placeholder } } --: is(inline_rules, List(markdown.InlineRule))
	for _, block_rule in ipairs(default_syntax.block_rules) do if block_rule ~= block_rules.indented_code then chat_block_rules[#chat_block_rules + 1] = block_rule end end
	for _, inline_rule in ipairs(default_syntax.inline_rules) do inline_rules[#inline_rules + 1] = inline_rule.parse == markdown.parse_line_break and { trigger_characters = inline_rule.trigger_characters, parse = parse_line_break } or inline_rule end
	local chat_syntax = { block_rules = chat_block_rules, inline_rules = inline_rules, serializer_extension = nil, is_front_matter_certain = true } --: is(chat_syntax, markdown.MarkdownSyntax)
	return chat_syntax
end

-- Opening and closing marks in UTF-8.
local QUOTATION_MARKS = { { '"', '"' }, { "\226\128\156", "\226\128\157" }, { "\194\171", "\194\187" }, { "\227\128\140", "\227\128\141" }, { "\227\128\142", "\227\128\143" }, { "\239\188\130", "\239\188\130" } }
--: is(QUOTATION_MARKS, List(List(String)))

-- Quotation marks in code, formulas and images don't count.
local function add_spoken_marks(block)
	--: is(block, TextBlock)
	--: returns()
	local text = block.text
	if block.discriminator == "code" or not text:find('["\194\226\227\239]') then return end
	local excluded_marks = {} --: is(excluded_marks, List(documents.InlineMark))
	for _, mark in ipairs(block.marks) do if mark.discriminator == "code" or mark.discriminator == "formula" or mark.discriminator == "image" then excluded_marks[#excluded_marks + 1] = mark else end end
	local function is_excluded(position)
		--: is(position, Number)
		--: returns(Boolean)
		for _, mark in ipairs(excluded_marks) do if position > mark.start_byte and position <= mark.end_byte then return true end end
		return false
	end
	local position = 1
	while position <= #text do
		local end_position = nil --: is(end_position, Optional(Number))
		for _, quotation_marks in ipairs(QUOTATION_MARKS) do
			local opening_mark, closing_mark = quotation_marks[1] or "", quotation_marks[2] or ""
			if text:sub(position, position + #opening_mark - 1) == opening_mark and not is_excluded(position) then
				local search_position = position + #opening_mark
				while true do
					local closing_position = text:find(closing_mark, search_position, true)
					if not closing_position then break end
					if not is_excluded(closing_position) then
						if closing_position > position + #opening_mark then end_position = closing_position + #closing_mark end
						break
					end
					search_position = closing_position + #closing_mark
				end
				break
			end
		end
		if end_position then
			block.marks[#block.marks + 1] = { discriminator = "style", start_byte = position - 1, end_byte = end_position - 1, text_style = "spoken" }
			position = end_position
		else position = position + 1 end
	end
end

-- The documents can't be changed.
function M.create_reader(create_nested_markup_writer, html_serializer, event_loop)
	--: is(create_nested_markup_writer, nested_markup.NestedMarkupWriterConstructor)
	--: is(html_serializer, html_serializers.HtmlSerializer); is(event_loop, results.EventLoop)
	--: returns(documents.DocumentReader)
	local markdown_reader = markdown.create_reader(create_nested_markup_writer, html_serializer, event_loop, create_chat_syntax())
	return { supported_formats = { M.FORMAT }, read_document = function(serialized_document, callback)
		--: is(serialized_document, documents.SerializedDocument); is(callback, results.ResultCallback(results.WithDataLosses(documents.Document)))
		return markdown_reader.read_document(serialized_document, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local markdown_document = result.value.value
			for _, block in ipairs(documents.list_text_blocks(markdown_document.blocks)) do add_spoken_marks(block) end
			-- The marks added here aren't in the source, so nothing can be changed in place.
			local document = { format = markdown_document.format, content = markdown_document.content, title = markdown_document.title, author_names = markdown_document.author_names, blocks = markdown_document.blocks, create_changed_document = nil, suggest_changes = nil, read_embedded_image = nil, find_source_range = markdown_document.find_source_range, link_targets = markdown_document.link_targets }
			--: is(document, documents.Document)
			callback(results.success_with_data_losses(document, result.value.data_losses))
		end)
	end }
end

-- Creates the front matter that gives the placeholders their values.
function M.serialize_front_matter(placeholder_values)
	--: is(placeholder_values, PlaceholderValues)
	--: returns(String)
	local lines = { "---" } --: is(lines, List(String))
	for _, name in ipairs(placeholder_values.names) do lines[#lines + 1] = name .. ': "' .. (placeholder_values.value_by_name[name] or ""):gsub('[%c"]', " ") .. '"' end
	lines[#lines + 1] = "---"
	return table.concat(lines, "\n")
end

-- Escapes a text for the middle of a line, so that nothing in it is markup.
function M.escape_text(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%c+", " "):gsub("[\\`*_{}%[%]<>~&$]", "\\%0"))
end

-- summary: One line of Markdown. body: Markdown.
function M.serialize_details(summary, body)
	--: is(summary, String); is(body, String)
	--: returns(String)
	return DETAILS_START_TAG .. "<summary>" .. summary .. "</summary>\n\n" .. body .. "\n\n" .. DETAILS_END_TAG
end

return M
