-- Reads and writes plain text, and reads source code.
local documents = require("documents.document")
local results = require("results")
local source_mapped_document = require("documents.source_mapped_document")

local M = {}

M.FORMAT = { name = "plain text", file_extension = "txt" } --: is(M.FORMAT, documents.DocumentFormat)

local function refuse_mark() return nil, "a text alone has no marks" end

-- language: The name of the programming language, or nil for plain text.
local function create_syntax(language)
	--: is(language, Optional(String))
	--: returns(source_mapped_document.DocumentSyntax)
	return { parse = function(part_texts)
		--: is(part_texts, List(String))
		local parsed_document, text = source_mapped_document.create_parsed_document(), part_texts[1] or ""
		if text:find("\0", 1, true) then return nil, "this isn't a text" end
		local function add_block(start_byte, end_byte)
			--: is(start_byte, Number); is(end_byte, Number)
			--: returns()
			local text_builder = source_mapped_document.create_text_builder(1, parsed_document.mark_places)
			text_builder.add_text(text:sub(start_byte + 1, end_byte), start_byte, end_byte, true, "")
			local block = { discriminator = "paragraph", text = text_builder.get_text(), marks = text_builder.marks }
			--: is(block, documents.TextBlock)
			if language then block = { discriminator = "code", text = text_builder.get_text(), marks = text_builder.marks, language = language } end
			parsed_document.text_places[block] = text_builder.create_text_place("text", start_byte, "")
			parsed_document.blocks[#parsed_document.blocks + 1] = block
			-- The place of a block includes the empty lines before it.
			local separator_start_byte = start_byte
			while separator_start_byte > 0 and text:find("^[\r\n]", separator_start_byte) do separator_start_byte = separator_start_byte - 1 end
			if not language then parsed_document.block_places[block] = { part_index = 1, source_start_byte = separator_start_byte, source_end_byte = end_byte, line_prefix = "" } end
		end
		if language then add_block(0, #text) return parsed_document, nil end
		parsed_document.start_place = { part_index = 1, source_start_byte = 0, source_end_byte = 0, line_prefix = "" }
		local position = 1
		while true do
			local start_position = text:find("[^\r\n]", position)
			if not start_position then break end
			local end_position = text:find("\r?\n[ \t]*\r?\n", start_position) or (text:find("[\r\n]+$", start_position) or #text + 1)
			add_block(start_position - 1, end_position - 1)
			position = end_position
		end
		return parsed_document, nil
	end, escape_text = function(text) return text, nil end, escape_first_text = function(text) return text, nil end, create_mark_edits = refuse_mark, create_unmark_edits = refuse_mark, serialize_blocks = function(_, blocks, previous_block_place)
		local block_texts = {}
		--: is(block_texts, List(String))
		for _, text_block in ipairs(documents.list_text_blocks(blocks)) do
			if #text_block.marks > 0 then return nil, "a text alone has no marks" end
			block_texts[#block_texts + 1] = text_block.text
		end
		local text = table.concat(block_texts, "\n\n")
		return previous_block_place and "\n\n" .. text or text .. "\n\n", nil
	end, create_suggestion_edits = nil, complete_edits = function(_, edits) return edits end }
end

local function create_document_reader(event_loop, supported_formats, is_code)
	--: is(event_loop, results.EventLoop); is(supported_formats, List(documents.DocumentFormat)); is(is_code, Boolean)
	--: returns(documents.DocumentReader)
	return { supported_formats = supported_formats, read_document = function(serialized_document, callback)
		--: is(serialized_document, documents.SerializedDocument)
		--: is(callback, results.ResultCallback(results.WithDataLosses(documents.Document)))
		local syntax, data_losses = create_syntax(is_code and serialized_document.format.name or nil), {}
		--: is(data_losses, List(results.DataLoss))
		local parsed_document, error_message = syntax.parse({ serialized_document.content })
		if not parsed_document then return results.deliver_later(event_loop, callback, results.failed(error_message or "")) end
		return results.deliver_later(event_loop, callback, results.success_with_data_losses(source_mapped_document.create_document(event_loop, serialized_document.format, syntax, { content = serialized_document.content, part_texts = { serialized_document.content }, parsed_document = parsed_document, pack_parts = source_mapped_document.pack_text(event_loop), add_format_functions = function() end, is_text = true }), data_losses))
	end }
end

-- Each paragraph ends at an empty line.
function M.create_reader(event_loop)
	--: is(event_loop, results.EventLoop)
	--: returns(documents.DocumentReader)
	return create_document_reader(event_loop, { M.FORMAT }, false)
end
-- The whole content is one block of code, whose language is the name of the format. documents.syntax reads the structure of the code.
function M.create_code_reader(event_loop, supported_formats)
	--: is(event_loop, results.EventLoop); is(supported_formats, List(documents.DocumentFormat))
	--: returns(documents.DocumentReader)
	return create_document_reader(event_loop, supported_formats, true)
end

-- Reports marks and headings as data losses.
function M.create_writer(event_loop)
	--: is(event_loop, results.EventLoop)
	--: returns(documents.DocumentWriter)
	return { supported_formats = { M.FORMAT }, write_document = function(new_document, callback)
		--: is(new_document, documents.NewDocument)
		--: is(callback, results.ResultCallback(results.WithDataLosses(String)))
		local data_losses, block_texts = {}, {}
		--: is(data_losses, List(results.DataLoss)); is(block_texts, List(String))
		for _, text_block in ipairs(documents.list_text_blocks(new_document.blocks)) do
			block_texts[#block_texts + 1] = text_block.text
			for _, mark in ipairs(text_block.marks) do data_losses[#data_losses + 1] = { lost_item_description = "the " .. documents.get_type_label(mark.discriminator), identifying_content = text_block.text:sub(mark.start_byte + 1, mark.end_byte), reason = "a text alone has no marks" } end
			if text_block.discriminator == "heading" then data_losses[#data_losses + 1] = { lost_item_description = "that something is a heading", identifying_content = text_block.text, reason = "a text alone has none" } else continue end
		end
		return results.deliver_later(event_loop, callback, results.success_with_data_losses(table.concat(block_texts, "\n\n") .. "\n", data_losses))
	end }
end

return M
