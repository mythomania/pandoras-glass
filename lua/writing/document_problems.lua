-- Finds the problems in the text of a document (documents.document).
local document = require("documents.document")
local language_assistants = require("writing.language_assistant")
local results = require("results")

local M = {}

-- The offsets in problem refer to the text that was checked, not to the block. Use those of passage.
--: DocumentProblem = { passage = document.Passage, problem = language_assistants.TextProblem }
-- start_byte: The offset of the block in the text that is checked.
--: PlacedBlock = { block = document.TextBlock, start_byte = Number }
-- Ignores problems in code, formulas, citations and deleted text, and those that extend over the end of a block.
function M.list_document_problems(event_loop, language_assistant, blocks, callback)
	--: is(event_loop, results.EventLoop); is(language_assistant, language_assistants.LanguageAssistant); is(blocks, List(document.DocumentBlock)); is(callback, results.ResultCallback(List(DocumentProblem)))
	--: returns(results.Operation)
	local placed_blocks, paragraphs, byte_count = {}, {}, 0
	--: is(placed_blocks, List(PlacedBlock)); is(paragraphs, List(String))
	for _, block in ipairs(document.list_text_blocks(blocks)) do
		if block.discriminator == "code" then continue
		else
			placed_blocks[#placed_blocks + 1] = { block = block, start_byte = byte_count }
			paragraphs[#paragraphs + 1] = block.text
			byte_count = byte_count + #block.text + 2
		end
	end
	local operations = results.create_operation_sequence()
	operations.set_current_operation(language_assistant.open({ relative_path = "text.txt", content = table.concat(paragraphs, "\n\n") }, function(open_result)
		if open_result.discriminator ~= "done" then return callback(open_result) end
		local open_text = open_result.value
		operations.set_current_operation(open_text.list_problems(function(problems_result)
			-- The problems are returned even if the text can't be closed.
			open_text.close(function()
				if problems_result.discriminator ~= "done" then return callback(problems_result) end
				local document_problems, index = {}, 1
				--: is(document_problems, List(DocumentProblem))
				for _, problem in ipairs(problems_result.value) do
					while true do
						local next_block = placed_blocks[index + 1]
						if not next_block or next_block.start_byte > problem.start_byte then break end
						index = index + 1
					end
					local placed_block = placed_blocks[index]
					if placed_block then
						local start_byte, end_byte = problem.start_byte - placed_block.start_byte, problem.end_byte - placed_block.start_byte
						local is_included = end_byte <= #placed_block.block.text
						for _, mark in ipairs(placed_block.block.marks) do
							local is_excluded = mark.discriminator == "code" or mark.discriminator == "formula" or mark.discriminator == "citation" or mark.discriminator == "deletion"
							if is_excluded and mark.start_byte < end_byte and mark.end_byte > start_byte then is_included = false end
						end
						if is_included then document_problems[#document_problems + 1] = { passage = { block = placed_block.block, start_byte = start_byte, end_byte = end_byte }, problem = problem } end
					end
				end
				callback(results.success(document_problems))
			end)
		end))
	end))
	return operations.operation
end

return M
