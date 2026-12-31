-- Reads the text of PDFs with pdftotext (Poppler).
--
-- A PDF only says where each letter is on the page. So paragraphs are guessed from the positions of the lines, each page is a group, and
-- headings, tables and links are reported as lost. PDFs can't be changed in place here. A scanned PDF has no text and fails;
-- documents.tesseract reads images.
local commands = require("commands.process_runner")
local documents = require("documents.document")
local document_formats = require("documents.formats")
local pdftotext_command = require("commands.made.pdftotext")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local command_queue = require("repositories.command_queue")
local source_mapped_xml = require("documents.source_mapped_xml")

local M = {}

-- program: pdftotext. working_directory: It needs no files there.
--: PdfOptions = { event_loop = results.EventLoop, program = commands.Program, working_directory = path_capabilities.PathCapability }

local pdftotext = pdftotext_command.itself
local list_child_elements, find_attribute = source_mapped_xml.list_child_elements, source_mapped_xml.find_attribute_by_local_name

local function get_number_attribute(element, name)
	--: is(element, source_mapped_xml.SourceElement); is(name, String)
	--: returns(Number)
	return tonumber(find_attribute(element, name) or "") or 0
end

function M.create_reader(options)
	--: is(options, PdfOptions)
	--: returns(documents.DocumentReader)
	local queue = command_queue.new({ event_loop = options.event_loop, program = options.program, working_directory = options.working_directory, environment = {}, is_busy_message = function() return false end })
	return { supported_formats = { document_formats.pdf }, read_document = function(serialized_document, callback)
		--: is(serialized_document, documents.SerializedDocument)
		--: is(callback, results.ResultCallback(results.WithDataLosses(documents.Document)))
		if serialized_document.format.name ~= "PDF" then return results.deliver_later(options.event_loop, callback, results.failed("this Reader only knows PDF")) end
		return command_queue.queued(queue, function(operation_sequence, on_finished)
			--: is(operation_sequence, results.OperationSequence); is(on_finished, results.ResultCallback(results.WithDataLosses(documents.Document)))
			command_queue.ask(queue, operation_sequence, pdftotext.call({ pdftotext.bbox_layout(), pdftotext.enc("UTF-8"), pdftotext.raw("-"), pdftotext.raw("-") }), { has_side_effects = false, input = serialized_document.content }, on_finished, function(output)
				local document_node, error_message = source_mapped_xml.parse(output, false, false)
				if not document_node then return on_finished(results.failed(error_message or "")) end
				local blocks, author_names, title, has_text = {}, {}, nil, false
				--: is(blocks, List(documents.DocumentBlock)); is(author_names, List(String)); is(title, Optional(String))
				local function add_page(element)
					--: is(element, source_mapped_xml.SourceElement)
					--: returns()
					local page_blocks = {}
					--: is(page_blocks, List(documents.DocumentBlock))
					for _, flow in ipairs(list_child_elements(element, "flow")) do
						for _, block in ipairs(list_child_elements(flow, "block")) do
							local text_parts = {}
							--: is(text_parts, List(String))
							for i, line in ipairs(list_child_elements(block, "line")) do
								if i > 1 then text_parts[#text_parts + 1] = " " end
								local previous_word = nil
								--: is(previous_word, Optional(source_mapped_xml.SourceElement))
								for _, word in ipairs(list_child_elements(line, "word")) do
									-- A footnote number or symbol can be a separate word without a space before it.
									if previous_word and get_number_attribute(word, "xMin") - get_number_attribute(previous_word, "xMax") > (get_number_attribute(previous_word, "yMax") - get_number_attribute(previous_word, "yMin")) * 0.05 then text_parts[#text_parts + 1] = " " end
									text_parts[#text_parts + 1] = source_mapped_xml.get_text_content(output, word, false)
									previous_word = word
								end
							end
							has_text = has_text or #text_parts > 0
							page_blocks[#page_blocks + 1] = { discriminator = "paragraph", text = table.concat(text_parts), marks = {} }
						end
					end
					blocks[#blocks + 1] = { discriminator = "group", group_role = "page", blocks = page_blocks }
				end
				local function add_child_elements(element)
					--: is(element, source_mapped_xml.SourceElement)
					--: returns()
					for _, child_element in ipairs(list_child_elements(element, nil)) do
						if child_element.name == "page" then add_page(child_element)
						elseif child_element.name == "title" then
							local title_text = source_mapped_xml.get_text_content(output, child_element, false)
							if title_text ~= "" then title = title_text end
						elseif child_element.name == "meta" then if find_attribute(child_element, "name") == "Author" then author_names[1] = find_attribute(child_element, "content") end
						else add_child_elements(child_element) end
					end
				end
				add_child_elements(document_node)
				if not has_text then return on_finished(results.failed("there is no text in it, only pictures")) end
				local document = { format = serialized_document.format, content = serialized_document.content, title = title, author_names = author_names, blocks = blocks, create_changed_document = nil, suggest_changes = nil, read_embedded_image = nil, find_source_range = nil, link_targets = nil }
				--: is(document, documents.Document)
				local data_losses = { { lost_item_description = "headings, lists, tables, links and pictures", reason = "a PDF only says where each letter is" } }
				--: is(data_losses, List(results.DataLoss))
				on_finished(results.success_with_data_losses(document, data_losses))
			end)
		end, callback)
	end }
end

return M
