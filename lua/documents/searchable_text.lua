-- Reads the text of files so that a search can find them by it (docs/finding.md). Each call reads the file again; search.indexed_source
-- stores the texts.
local documents = require("documents.document")
local files = require("files.file")
local is_utf8 = require("web.json").is_utf8
local document_formats = require("documents.formats")
local results = require("results")
local table_interface = require("tables.table")

local M = {}

-- Only the values and the names of the tables are read.
--: SpreadsheetFormat = { format = documents.DocumentFormat, open_tables = Function({ files.File }, { table_interface.Tables }) }
--: SearchableTextOptions = { event_loop = results.EventLoop, document_reader = documents.DocumentReader, spreadsheet_formats = List(SpreadsheetFormat), max_byte_count = Number }
-- Both give nil for a file that isn't text in a known format, such as an image, unless document_reader reads it. They fail if the format is
-- known, but the file is broken, locked or larger than max_byte_count.
-- read_document_from_file: For the place of a match in the file. It fails for a spreadsheet. A match that spans two paragraphs is in the
-- text, but not in any block.
--: SearchableTextReader = { read_text = Function({ files.File, Optional(String), results.ResultCallback(Optional(results.Content(String))) }, { results.Operation }), read_document_from_file = Function({ files.File, Optional(String), results.ResultCallback(Optional(documents.Document)) }, { results.Operation }) }
--: RecognizedFile = { format = documents.DocumentFormat, content = String }

local FORMAT_DETECTION_BYTE_COUNT = 4096

-- "mimetype" is the first file in EPUB (OCF 3.3, 4.3) and OpenDocument (1.3, part 2, 3.3) and isn't compressed. In Office Open XML, the
-- folder name says which format it is.
local function detect_zip_format(first_bytes)
	--: is(first_bytes, String)
	--: returns(Optional(String))
	local function contains(text)
		--: is(text, String)
		--: returns(Boolean)
		return first_bytes:find(text, 1, true) ~= nil
	end
	if contains("mimetypeapplication/epub+zip") then return "epub" end
	if contains("mimetypeapplication/vnd.oasis.opendocument.text") then return "odt" end
	if contains("mimetypeapplication/vnd.oasis.opendocument.spreadsheet") then return "ods" end
	if contains("mimetypeapplication/vnd.oasis.opendocument.presentation") then return "odp" end
	if contains("word/") then return "docx" end
	if contains("xl/") then return "xlsx" end
	if contains("ppt/") then return "pptx" end
	return nil
end

local function detect_format_id(first_bytes)
	--: is(first_bytes, String)
	--: returns(Optional(String))
	if first_bytes:sub(1, 4) == "PK\3\4" then return detect_zip_format(first_bytes) end
	if first_bytes:sub(1, 5) == "%PDF-" then return "pdf" end
	if first_bytes:sub(1, 5) == "{\\rtf" then return "rtf" end
	-- The last character can be cut off.
	local complete_characters = #first_bytes < FORMAT_DETECTION_BYTE_COUNT and first_bytes or first_bytes:gsub("[\192-\255][\128-\191]*$", "")
	if first_bytes:find("\0", 1, true) or not is_utf8(complete_characters) then return nil end
	local first_tag = first_bytes:gsub("^\239\187\191", ""):match("^%s*(<!?%a+[^>]*)")
	if first_tag and (first_tag:lower():find("^<!doctype%s+html") or first_tag:lower():find("^<html")) then return "html" end
	return "plain"
end

-- The file extension decides if it belongs to one of the formats. first_bytes: The first 4096 bytes, or the whole file if it's smaller.
-- Text in no other known format has to be UTF-8.
function M.detect_format(first_bytes, name, formats)
	--: is(first_bytes, String); is(name, Optional(String)); is(formats, List(documents.DocumentFormat))
	--: returns(Optional(documents.DocumentFormat))
	local file_extension = name and name:match("%.([^.]+)$")
	if file_extension then for _, format in ipairs(formats) do if format.file_extension == file_extension:lower() then return format end end end
	local detected_format = document_formats[detect_format_id(first_bytes) or ""]
	return detected_format and documents.find_format_by_name(formats, detected_format.name)
end

function M.create_reader(options)
	--: is(options, SearchableTextOptions)
	--: returns(SearchableTextReader)
	local event_loop, document_reader, max_byte_count = options.event_loop, options.document_reader, options.max_byte_count
	local formats = {}
	--: is(formats, List(documents.DocumentFormat))
	for _, format in ipairs(document_reader.supported_formats) do formats[#formats + 1] = format end
	for _, spreadsheet_format in ipairs(options.spreadsheet_formats) do formats[#formats + 1] = spreadsheet_format.format end

	-- Calls on_recognized(nil) if the file has none of the formats.
	local function recognize(operation_sequence, file, name, on_error, on_recognized)
		--: is(operation_sequence, results.OperationSequence); is(file, files.File); is(name, Optional(String))
		--: is(on_error, Function({ results.ErrorResult }, {})); is(on_recognized, Function({ Optional(RecognizedFile) }, {}))
		--: returns()
		operation_sequence.set_current_operation(file.read_part({ from_byte = 0, count_bytes = FORMAT_DETECTION_BYTE_COUNT }, function(first_part)
			if first_part.discriminator ~= "done" then return on_error(first_part) end
			local first_bytes = first_part.value
			local format, size_bytes = M.detect_format(first_bytes, name, formats), file.size_bytes
			if not format then return on_recognized(nil) end
			if #first_bytes < FORMAT_DETECTION_BYTE_COUNT and #first_bytes <= max_byte_count then return on_recognized({ format = format, content = first_bytes }) end
			if size_bytes and size_bytes > max_byte_count then return on_error(results.failed("it's too large to be searched")) end
			operation_sequence.set_current_operation(file.read_part({ from_byte = 0, count_bytes = max_byte_count + 1 }, function(content_result)
				if content_result.discriminator ~= "done" then return on_error(content_result) end
				if #content_result.value > max_byte_count then return on_error(results.failed("it's too large to be searched")) end
				on_recognized({ format = format, content = content_result.value })
			end))
		end))
	end

	local function read_document(file, name, callback)
		--: is(file, files.File); is(name, Optional(String)); is(callback, results.ResultCallback(Optional(documents.Document)))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		recognize(operation_sequence, file, name, callback, function(recognized_file)
			if not recognized_file then return callback(results.success(nil)) end
			operation_sequence.set_current_operation(document_reader.read_document({ content = recognized_file.content, format = recognized_file.format }, function(reading_result)
				if reading_result.discriminator ~= "done" then return callback(reading_result) end
				callback(results.success(reading_result.value.value))
			end))
		end)
		return operation_sequence.operation
	end

	local function read_spreadsheet_text(operation_sequence, spreadsheet_format, file, callback)
		--: is(operation_sequence, results.OperationSequence); is(spreadsheet_format, SpreadsheetFormat); is(file, files.File); is(callback, results.ResultCallback(Optional(String)))
		--: returns()
		operation_sequence.set_current_operation(table_interface.open_all(spreadsheet_format.open_tables(file), function(listing_result)
			if listing_result.discriminator ~= "done" then return callback(listing_result) end
			local lines, table_index = {}, 0
			--: is(lines, List(String))
			local function read_next_table()
				--: returns()
				table_index = table_index + 1
				local table_ = listing_result.value[table_index]
				if not table_ then return callback(results.success(table.concat(lines, "\n"))) end
				lines[#lines + 1] = table_.name
				operation_sequence.set_current_operation(results.list_all_ignoring_data_losses(table_interface.list_rows(table_, {}), function(rows_result)
					--: is(rows_result, results.Result(List(table_interface.Row)))
					if rows_result.discriminator ~= "done" then return callback(rows_result) end
					for _, row in ipairs(rows_result.value) do for _, value in ipairs(row.values) do lines[#lines + 1] = table_interface.text(value) end end
					read_next_table()
				end))
			end
			read_next_table()
		end))
	end

	return { read_document_from_file = read_document, read_text = function(file, name, callback)
		local operation_sequence = results.create_operation_sequence()
		recognize(operation_sequence, file, name, callback, function(recognized_file)
			if not recognized_file then return callback(results.success(nil)) end
			for _, spreadsheet_format in ipairs(options.spreadsheet_formats) do if spreadsheet_format.format.name == recognized_file.format.name then return read_spreadsheet_text(operation_sequence, spreadsheet_format, file, callback) end end
			operation_sequence.set_current_operation(document_reader.read_document({ content = recognized_file.content, format = recognized_file.format }, function(reading_result)
				if reading_result.discriminator ~= "done" then return callback(reading_result) end
				local text = documents.plain_text_from_blocks(reading_result.value.value.blocks)
				if not is_utf8(text) then return callback(results.failed("its text isn't UTF-8")) end
				callback(results.success(text))
			end))
		end)
		return operation_sequence.operation
	end }
end

return M
