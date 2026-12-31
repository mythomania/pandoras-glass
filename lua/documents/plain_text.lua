-- Files that are only text.
--
--   plain.reader(tools) -> a Reader: a paragraph is what is between empty lines. plain.writer(tools) -> a Writer: marks are lost
--   plain.code_reader(tools, formats) -> a Reader of programs: all of it is one block. The name of the format is its language. How it's built, documents.syntax tells
local documents = require("documents.document")
local results = require("results")
local source = require("documents.source_mapped_document")

local M = {}

M.FORMAT = { name = "plain text", file_extension = "txt" } --: is(M.FORMAT, documents.DocumentFormat)

local function nothing() return nil, "a text alone has no marks" end

-- language: nil for a text that nobody runs.
local function language_of(language)
	--: is(language, Optional(String))
	--: returns(source.DocumentSyntax)
	return { parse = function(parts)
		--: is(parts, List(String))
		local reading, text = source.create_parsed_document(), parts[1] or ""
		if text:find("\0", 1, true) then return nil, "this isn't a text" end
		local function add(from, to)
			--: is(from, Number); is(to, Number)
			--: returns()
			local own = source.create_text_builder(1, reading.mark_places)
			own.add_text(text:sub(from + 1, to), from, to, true, "")
			local block = { discriminator = "paragraph", text = own.get_text(), marks = own.marks }
			--: is(block, documents.TextBlock)
			if language then block = { discriminator = "code", text = own.get_text(), marks = own.marks, language = language } end
			reading.text_places[block] = own.create_text_place("text", from, "")
			reading.blocks[#reading.blocks + 1] = block
			-- What separates it from the one before is its own.
			local start = from
			while start > 0 and text:find("^[\r\n]", start) do start = start - 1 end
			if not language then reading.block_places[block] = { part_index = 1, source_start_byte = start, source_end_byte = to, line_prefix = "" } end
		end
		if language then add(0, #text) return reading, nil end
		reading.start_place = { part_index = 1, source_start_byte = 0, source_end_byte = 0, line_prefix = "" }
		local at = 1
		while true do
			local from = text:find("[^\r\n]", at)
			if not from then break end
			local ends = text:find("\r?\n[ \t]*\r?\n", from) or (text:find("[\r\n]+$", from) or #text + 1)
			add(from - 1, ends - 1)
			at = ends
		end
		return reading, nil
	end, escape_text = function(text) return text, nil end, escape_first_text = function(text) return text, nil end, create_mark_edits = nothing, create_unmark_edits = nothing, serialize_blocks = function(_, blocks, at)
		local texts = {}
		--: is(texts, List(String))
		for _, one in ipairs(documents.list_text_blocks(blocks)) do
			if #one.marks > 0 then return nil, "a text alone has no marks" end
			texts[#texts + 1] = one.text
		end
		local text = table.concat(texts, "\n\n")
		return at and "\n\n" .. text or text .. "\n\n", nil
	end, create_suggestion_edits = nil, complete_edits = function(_, edits) return edits end }
end

local function reader(tools, formats, are_code)
	--: is(tools, results.EventLoop); is(formats, List(documents.DocumentFormat)); is(are_code, Boolean)
	--: returns(documents.DocumentReader)
	return { supported_formats = formats, read_document = function(original, told)
		--: is(original, documents.SerializedDocument)
		--: is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		local language, none = language_of(are_code and original.format.name or nil), {}
		--: is(none, List(results.DataLoss))
		local reading, why = language.parse({ original.content })
		if not reading then return results.deliver_later(tools, told, results.failed(why or "")) end
		return results.deliver_later(tools, told, results.success_with_data_losses(source.create_document(tools, original.format, language, { content = original.content, part_texts = { original.content }, parsed_document = reading, pack_parts = source.pack_text(tools), add_format_functions = function() end, is_text = true }), none))
	end }
end

function M.reader(tools)
	--: is(tools, results.EventLoop)
	--: returns(documents.DocumentReader)
	return reader(tools, { M.FORMAT }, false)
end
function M.code_reader(tools, formats)
	--: is(tools, results.EventLoop); is(formats, List(documents.DocumentFormat))
	--: returns(documents.DocumentReader)
	return reader(tools, formats, true)
end

function M.writer(tools)
	--: is(tools, results.EventLoop)
	--: returns(documents.DocumentWriter)
	return { supported_formats = { M.FORMAT }, write_document = function(new, told)
		--: is(new, documents.NewDocument)
		--: is(told, results.ResultCallback(results.WithDataLosses(String)))
		local losses, texts = {}, {}
		--: is(losses, List(results.DataLoss)); is(texts, List(String))
		for _, one in ipairs(documents.list_text_blocks(new.blocks)) do
			texts[#texts + 1] = one.text
			for _, mark in ipairs(one.marks) do losses[#losses + 1] = { lost_item_description = "the " .. documents.get_type_label(mark.discriminator), identifying_content = one.text:sub(mark.start_byte + 1, mark.end_byte), reason = "a text alone has no marks" } end
			if one.discriminator == "heading" then losses[#losses + 1] = { lost_item_description = "that something is a heading", identifying_content = one.text, reason = "a text alone has none" } else continue end
		end
		return results.deliver_later(tools, told, results.success_with_data_losses(table.concat(texts, "\n\n") .. "\n", losses))
	end }
end

return M
