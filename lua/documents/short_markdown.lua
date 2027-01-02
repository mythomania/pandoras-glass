-- Reads short texts in Markdown, such as the explanation of a name in a program.
local documents = require("documents.document")
local markdown = require("documents.markdown")

local M = {}

local cached_parser = nil --: is(cached_parser, Optional(Function({ String }, { List(documents.DocumentBlock) })))
-- Returns an empty list if the text can't be read.
function M.parse_blocks(text)
	--: is(text, String)
	--: returns(List(documents.DocumentBlock))
	local parse_text = cached_parser
	if not parse_text then
		local parse_markdown = markdown.create_markdown_parse_function(markdown.default_syntax)
		parse_text = function(content)
			local parsed_document = parse_markdown({ content })
			return parsed_document and parsed_document.blocks or {}
		end
		cached_parser = parse_text
	end
	return parse_text((text:gsub("\r\n?", "\n")))
end

-- Shortens a text to at most this many bytes, without cutting a character, and adds "…" if something is missing.
function M.truncate(text, max_byte_count)
	--: is(text, String); is(max_byte_count, Number)
	--: returns(String)
	if #text <= max_byte_count then return text end
	max_byte_count = math.max(0, max_byte_count)
	-- UTF-8: a continuation byte after the cut means that the cut is within a character.
	while max_byte_count > 0 do
		local next_byte = text:byte(max_byte_count + 1) or 0
		if next_byte < 0x80 or next_byte >= 0xc0 then break end
		max_byte_count = max_byte_count - 1
	end
	return text:sub(1, max_byte_count) .. "…"
end

-- Returns the text without its marks, truncated.
function M.get_plain_text(text, max_byte_count)
	--: is(text, String); is(max_byte_count, Number)
	--: returns(String)
	return M.truncate(documents.plain_text_from_blocks(M.parse_blocks(text)):gsub("%s+$", ""), max_byte_count)
end

-- text_style: "plain", "strong", "emphasized", "code" or "link".
--: StyledRun = { text = String, text_style = String }
-- A block for a UI that doesn't nest blocks.
-- depth: How many lists and quotes the block is in.
-- list_marker: What to show before the block, such as "•" or "2.", or "" for nothing.
--: FlatBlock = { block_type = OneOf("text", "heading", "code", "line"), depth = Number, list_marker = String, runs = List(StyledRun) }

local STYLE_NAMES = { strong = "strong", emphasized = "emphasized" } --: is(STYLE_NAMES, Map(String, String))

-- Returns the blocks one after the other, truncated. An image is its alt text, a table row is one block, and a link has no destination.
function M.parse_flat_blocks(text, max_byte_count)
	--: is(text, String); is(max_byte_count, Number)
	--: returns(List(FlatBlock))
	local flat_blocks, remaining_byte_count = {}, max_byte_count --: is(flat_blocks, List(FlatBlock)); is(remaining_byte_count, Number)
	-- Belongs to the next block that is added.
	local list_marker = ""
	local function add_flat_block(block_type, depth, block_text, marks)
		--: is(block_type, OneOf("text", "heading", "code", "line")); is(depth, Number); is(block_text, String); is(marks, List(documents.InlineMark))
		--: returns()
		if remaining_byte_count <= 0 or block_type ~= "line" and not block_text:find("%S") then return end
		local shown_text, sorted_marks, styled_runs, shown_byte_count = M.truncate(block_text, remaining_byte_count), {}, {}, 0 --: is(sorted_marks, List(documents.InlineMark)); is(styled_runs, List(StyledRun))
		-- A mark can end after the cut.
		local is_whole = #block_text <= remaining_byte_count
		remaining_byte_count = remaining_byte_count - #block_text
		for i, mark in ipairs(marks) do sorted_marks[i] = mark end
		table.sort(sorted_marks, function(a, b) return a.start_byte < b.start_byte end)
		for _, mark in ipairs(is_whole and sorted_marks or {}) do
			local text_style = mark.discriminator == "style" and STYLE_NAMES[mark.text_style] or mark.discriminator == "code" and "code" or mark.discriminator == "link" and "link" or nil
			-- Of overlapping marks, only the first one is used.
			if text_style and mark.start_byte >= shown_byte_count and mark.start_byte < mark.end_byte then
				if mark.start_byte > shown_byte_count then styled_runs[#styled_runs + 1] = { text = shown_text:sub(shown_byte_count + 1, mark.start_byte), text_style = "plain" } end
				styled_runs[#styled_runs + 1], shown_byte_count = { text = shown_text:sub(mark.start_byte + 1, mark.end_byte), text_style = text_style }, mark.end_byte
			end
		end
		if shown_byte_count < #shown_text then styled_runs[#styled_runs + 1] = { text = shown_text:sub(shown_byte_count + 1), text_style = "plain" } end
		flat_blocks[#flat_blocks + 1] = { block_type = block_type, depth = depth, list_marker = list_marker, runs = styled_runs }
		list_marker = ""
	end
	local add_blocks = nil --: is(add_blocks, Optional(Function({ List(documents.DocumentBlock), Number }, {})))
	local function add_child_blocks(blocks, depth)
		--: is(blocks, List(documents.DocumentBlock)); is(depth, Number)
		--: returns()
		if add_blocks then add_blocks(blocks, depth) end
	end
	add_blocks = function(blocks, depth)
		for _, block in ipairs(blocks) do
			if remaining_byte_count <= 0 then break end
			if block.discriminator == "paragraph" then add_flat_block("text", depth, block.text, block.marks)
			elseif block.discriminator == "heading" then add_flat_block("heading", depth, block.text, block.marks)
			elseif block.discriminator == "code" then add_flat_block("code", depth, block.text:gsub("\n+$", ""), {})
			elseif block.discriminator == "thematic break" then add_flat_block("line", depth, "", {})
			elseif block.discriminator == "quote" then add_child_blocks(block.blocks, depth + 1)
			elseif block.discriminator == "group" then add_child_blocks(block.blocks, depth)
			elseif block.discriminator == "list" then
				for i, item in ipairs(block.items) do
					if item.is_checked ~= nil then list_marker = item.is_checked and "☑" or "☐" else list_marker = block.is_ordered and (block.first_item_number + i - 1) .. "." or "•" end
					add_child_blocks(item.blocks, depth + 1)
				end
				list_marker = ""
			elseif block.discriminator == "table" then
				for _, row in ipairs(block.rows) do
					local cell_texts = {} --: is(cell_texts, List(String))
					for i, cell in ipairs(row) do cell_texts[i] = documents.plain_text_from_blocks(cell.blocks):gsub("\n", " ") end
					add_flat_block("text", depth, table.concat(cell_texts, " · "), {})
				end
			else end
		end
	end
	add_child_blocks(M.parse_blocks(text), 0)
	return flat_blocks
end

return M
