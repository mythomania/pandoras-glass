-- The text in pictures, by Tesseract, on this machine.
--
--   tesseract.reader({ tools, program, place, languages }) -> a Reader for PNG, JPEG and TIFF. program: tesseract. place: where it runs; it needs nothing there
--     languages: in which the text can be, as it calls them, such as { "eng", "deu" }. Each needs to be installed
--
-- What it reads is guessed. Words that it isn't sure of are told as lost, and where text is that it can't tell at all, nobody knows.
local commands = require("commands.process_runner")
local documents = require("documents.document")
local formats = require("documents.formats")
local made = require("commands.made.tesseract")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("repositories.command_queue")

local M = {}

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, languages = List(String) }

local tesseract = made.itself
-- In percent, as it says it itself.
local SURE = 80

function M.reader(options)
	--: is(options, Options)
	--: returns(documents.DocumentReader)
	local runner = running.new({ event_loop = options.tools, program = options.program, working_directory = options.place, is_busy_message = function() return false end, environment = { "OMP_THREAD_LIMIT=1" } })
	local own = { formats.png, formats.jpeg, formats.tiff }
	--: is(own, List(documents.DocumentFormat))
	return { supported_formats = own, read_document = function(original, told)
		--: is(original, documents.SerializedDocument)
		--: is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		if not documents.find_format_by_name(own, original.format.name) then return results.deliver_later(options.tools, told, results.failed(original.format.name .. " can't be read here")) end
		return running.queued(runner, function(steps, done)
			--: is(steps, results.OperationSequence); is(done, results.ResultCallback(results.WithDataLosses(documents.Document)))
			local call = tesseract.call({ tesseract.raw("stdin"), tesseract.raw("stdout"), tesseract.l(table.concat(options.languages, "+")), tesseract.raw("tsv") })
			running.ask(runner, steps, call, { has_side_effects = false, input = original.content }, done, function(output)
				local blocks, losses, words, last = {}, {}, {}, ""
				--: is(blocks, List(documents.DocumentBlock)); is(losses, List(results.DataLoss)); is(words, List(String))
				local function flush()
					if #words > 0 then blocks[#blocks + 1] = { discriminator = "paragraph", text = table.concat(words, " "), marks = {} } end
					words = {}
				end
				for line in output:gmatch("[^\n]+") do
					-- level page block paragraph line word left top width height confidence text
					local paragraph, sureness, word = line:match("^5\t(%d+\t%d+\t%d+)\t%d+\t%d+\t%d+\t%d+\t%d+\t%d+\t([%d.%-]+)\t(.*)$")
					if paragraph and sureness and word and word:find("%S") then
						if paragraph ~= last then flush() end
						last = paragraph
						words[#words + 1] = word
						local percent = tonumber(sureness) or 0
						if percent < SURE then losses[#losses + 1] = { lost_item_description = "what a word says", identifying_content = word, reason = ("this is only %d %% sure"):format(percent) } end
					end
				end
				flush()
				local document = { format = original.format, content = original.content, title = nil, author_names = {}, blocks = blocks, create_changed_document = nil, suggest_changes = nil, read_embedded_image = nil, find_source_range = nil, link_targets = nil }
				--: is(document, documents.Document)
				done(results.success_with_data_losses(document, losses))
			end)
		end, told)
	end }
end

return M
