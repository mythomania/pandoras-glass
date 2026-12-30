-- Reads what programs print for --help and the like: nothing but text, where only the columns say what belongs together.
--
--   plain(text) -> commands.text_blocks' Blocks
local text_blocks = require("commands.text_blocks")

-- Text is moved to the column where it begins; a tab goes to the next multiple of 8.
local function expand_tabs(line)
	--: is(line, String)
	--: returns(String)
	-- Underlined and bold as printers had it, and colors.
	line = line:gsub("\27%[[%d;:]*[A-Za-z]", ""):gsub(".\8", ""):gsub("%s+$", "")
	local parts, column = {}, 0
	for text_part, tab in line:gmatch("([^\t]*)(\t?)") do
		parts[#parts + 1] = text_part
		column = column + #text_part
		if tab ~= "" then
			local tab_width = 8 - column % 8
			parts[#parts + 1] = (" "):rep(tab_width)
			column = column + tab_width
		end
	end
	return table.concat(parts)
end

return function(text)
	--: is(text, String)
	local parsed_blocks = {}
	--: is(parsed_blocks, text_blocks.Blocks)
	local can_continue = false
	-- Lists of names stay as they are: what follows is one line for each.
	local is_in_name_list = false
	-- The column of what explains the last head, and of the head itself.
	local explanation_column, term_column = nil, nil
	--: is(explanation_column, Optional(Number)); is(term_column, Optional(Number))
	for source_line in (text:gsub("\r\n?", "\n") .. "\n"):gmatch("(.-)\n") do
		local line = expand_tabs(source_line)
		local indent_columns = (line:find("%S") or 1) - 1
		local line_text = line:sub(indent_columns + 1)
		local last_block = parsed_blocks[#parsed_blocks]
		if line_text == "" then
			can_continue = false
		elseif indent_columns <= 2 and line_text:lower():find("^usage:%s+%S") or line_text:find("^or:%s+%S") then
			parsed_blocks[#parsed_blocks + 1] = text_blocks.create_block("text", indent_columns, (line_text:gsub("^(%S+)%s+", "%1 ")), "", false)
			explanation_column, term_column, can_continue = nil, indent_columns, false
		elseif line_text:find("^[^%s%-].*:$") and #line_text < 60 and indent_columns <= 2 or indent_columns == 0 and #line_text > 3 and line_text:find("^%u[%u%s%-]*$") then
			-- "Options:" and "OPTIONS"
			parsed_blocks[#parsed_blocks + 1] = text_blocks.create_block("heading", indent_columns, (line_text:gsub(":$", "")), "", false)
			can_continue, explanation_column, term_column = false, nil, nil
			is_in_name_list = line_text:lower():find("commands") ~= nil or line_text:lower():find("topic") ~= nil
		elseif is_in_name_list and indent_columns > 0 and line_text:find("^%l[%w%-_]*%s*%([%w%-_%?, ]+%)$") or is_in_name_list and indent_columns >= 0 and not line_text:find("[^%w%-_%s]") and not line_text:find("%S%s%S") and not line_text:find("%f[%w]%u") then
			parsed_blocks[#parsed_blocks + 1] = text_blocks.create_block("line", indent_columns, line_text, "", false)
			can_continue, explanation_column, term_column = false, nil, nil
		else
			-- "-v,  --verbose  Print more" has two names. What comes after keeps its column.
			local removed_byte_count = #line_text
			line_text = line_text:gsub("^(%-%w,?)%s+(%-%-%w)", "%1 %2")
			removed_byte_count = removed_byte_count - #line_text
			local gap_position, explanation_offset = line_text:find("%s%s+")
			if explanation_offset then explanation_offset = explanation_offset + removed_byte_count end
			-- Two columns, unless the wide space is only between words of a text that goes on.
			local has_explanation = gap_position and explanation_offset and not (can_continue and explanation_column and indent_columns >= explanation_column) and (gap_position > 1)
			if can_continue and last_block and explanation_column and term_column and indent_columns > term_column and not line_text:find("^%-") and not (has_explanation and explanation_offset and indent_columns + explanation_offset == explanation_column) then
				last_block.text = last_block.text .. (last_block.text == "" and "" or " ") .. line_text
			elseif has_explanation and gap_position and explanation_offset and (line_text:find("^[%-%+/%%]") or gap_position <= 40 and explanation_column == indent_columns + explanation_offset or gap_position <= 40 and not line_text:sub(1, gap_position - 1):find("%s%l+%s%l+%s%l+")) then
				parsed_blocks[#parsed_blocks + 1] = text_blocks.create_block("text", indent_columns, line_text:sub(1, gap_position - 1), "", true)
				parsed_blocks[#parsed_blocks + 1] = text_blocks.create_block("text", indent_columns + explanation_offset, line_text:sub(explanation_offset - removed_byte_count + 1), "", false)
				explanation_column, term_column, can_continue = indent_columns + explanation_offset, indent_columns, true
			elseif line_text:find("^%-") and can_continue and last_block and last_block.text_block_type == "text" and last_block.indent_columns == indent_columns and not last_block.text:find("^%-") and line_text:find("%s%l+%s%l+%s") then
				-- A sentence whose line happens to begin with an option.
				last_block.text = last_block.text .. " " .. line_text
			elseif line_text:find("^%-") then
				parsed_blocks[#parsed_blocks + 1] = text_blocks.create_block("text", indent_columns, line_text, "", false)
				explanation_column, term_column, can_continue = nil, indent_columns, false
			elseif can_continue and last_block and last_block.indent_columns == indent_columns and last_block.text_block_type == "text" then
				last_block.text = last_block.text .. " " .. line_text
			else
				parsed_blocks[#parsed_blocks + 1] = text_blocks.create_block("text", indent_columns, line_text, "", false)
				can_continue = true
				if term_column and indent_columns <= term_column then explanation_column, term_column = nil, nil end
			end
		end
	end
	return parsed_blocks
end
