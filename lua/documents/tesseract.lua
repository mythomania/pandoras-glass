-- Reads the text in PNG, JPEG and TIFF images with Tesseract, on this computer.
--
-- The text is guessed. Words that Tesseract isn't sure of are reported as data losses, but text that it doesn't find at all isn't.
local commands = require("commands.process_runner")
local documents = require("documents.document")
local document_formats = require("documents.formats")
local tesseract_command = require("commands.made.tesseract")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local command_queue = require("repositories.command_queue")

local M = {}

-- program: tesseract. working_directory: It needs no files there. languages: By Tesseract's names, such as "eng" and "deu". Each has to be
-- installed.
--: TesseractOptions = { event_loop = results.EventLoop, program = commands.Program, working_directory = path_capabilities.PathCapability, languages = List(String) }

local tesseract = tesseract_command.itself
local MIN_CONFIDENCE_PERCENT = 80

function M.create_reader(options)
	--: is(options, TesseractOptions)
	--: returns(documents.DocumentReader)
	local queue = command_queue.new({ event_loop = options.event_loop, program = options.program, working_directory = options.working_directory, is_busy_message = function() return false end, environment = { "OMP_THREAD_LIMIT=1" } })
	local supported_formats = { document_formats.png, document_formats.jpeg, document_formats.tiff }
	--: is(supported_formats, List(documents.DocumentFormat))
	return { supported_formats = supported_formats, read_document = function(serialized_document, callback)
		--: is(serialized_document, documents.SerializedDocument)
		--: is(callback, results.ResultCallback(results.WithDataLosses(documents.Document)))
		if not documents.find_format_by_name(supported_formats, serialized_document.format.name) then return results.deliver_later(options.event_loop, callback, results.failed(serialized_document.format.name .. " can't be read here")) end
		return command_queue.queued(queue, function(operation_sequence, on_finished)
			--: is(operation_sequence, results.OperationSequence); is(on_finished, results.ResultCallback(results.WithDataLosses(documents.Document)))
			local command_call = tesseract.call({ tesseract.raw("stdin"), tesseract.raw("stdout"), tesseract.l(table.concat(options.languages, "+")), tesseract.raw("tsv") })
			command_queue.ask(queue, operation_sequence, command_call, { has_side_effects = false, input = serialized_document.content }, on_finished, function(output)
				local blocks, data_losses, words, previous_paragraph = {}, {}, {}, ""
				--: is(blocks, List(documents.DocumentBlock)); is(data_losses, List(results.DataLoss)); is(words, List(String))
				local function add_paragraph()
					if #words > 0 then blocks[#blocks + 1] = { discriminator = "paragraph", text = table.concat(words, " "), marks = {} } end
					words = {}
				end
				for line in output:gmatch("[^\n]+") do
					-- Columns: level page block paragraph line word left top width height confidence text.
					local paragraph, confidence_text, word = line:match("^5\t(%d+\t%d+\t%d+)\t%d+\t%d+\t%d+\t%d+\t%d+\t%d+\t([%d.%-]+)\t(.*)$")
					if paragraph and confidence_text and word and word:find("%S") then
						if paragraph ~= previous_paragraph then add_paragraph() end
						previous_paragraph = paragraph
						words[#words + 1] = word
						local confidence_percent = tonumber(confidence_text) or 0
						if confidence_percent < MIN_CONFIDENCE_PERCENT then data_losses[#data_losses + 1] = { lost_item_description = "what a word says", identifying_content = word, reason = ("this is only %d %% sure"):format(confidence_percent) } end
					end
				end
				add_paragraph()
				local document = { format = serialized_document.format, content = serialized_document.content, title = nil, author_names = {}, blocks = blocks, create_changed_document = nil, suggest_changes = nil, read_embedded_image = nil, find_source_range = nil, link_targets = nil }
				--: is(document, documents.Document)
				on_finished(results.success_with_data_losses(document, data_losses))
			end)
		end, callback)
	end }
end

return M
