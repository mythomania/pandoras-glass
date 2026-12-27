-- The text in pictures, by Tesseract, on this machine.
--
--   tesseract.reader({ tools, program, place, languages }) -> a Reader for PNG, JPEG and TIFF. program: tesseract. place: where it runs; it needs nothing there
--     languages: in which the text can be, as it calls them, such as { "eng", "deu" }. Each needs to be installed
--
-- What it reads is guessed. Words that it isn't sure of are told as lost, and where text is that it can't tell at all, nobody knows.
local commands = require("commands.running")
local documents = require("documents.document")
local formats = require("documents.formats")
local made = require("commands.made.tesseract")
local places = require("commands.places")
local results = require("results")
local running = require("repositories.running")

local M = {}

--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, languages = List(String) }

local tesseract = made.itself
-- In percent, as it says it itself.
local SURE = 80

function M.reader(options)
	--: is(options, Options)
	local runner = running.new({ tools = options.tools, program = options.program, place = options.place, is_busy = function() return false end, environment = { "OMP_THREAD_LIMIT=1" } })
	local own = { formats.png, formats.jpeg, formats.tiff }
	--: is(own, List(documents.Format))
	return { formats = own, read = function(original, told)
		--: is(original, documents.Original)
		--: is(told, results.Told(results.WithLosses(documents.Document)))
		if not documents.format(own, original.format.name) then return results.later(options.tools, told, results.failed(original.format.name .. " can't be read here")) end
		return running.queued(runner, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(results.WithLosses(documents.Document)))
			local call = tesseract.call({ tesseract.raw("stdin"), tesseract.raw("stdout"), tesseract.l(table.concat(options.languages, "+")), tesseract.raw("tsv") })
			running.ask(runner, steps, call, { is_change = false, input = original.content }, done, function(output)
				local blocks, losses, words, last = {}, {}, {}, ""
				--: is(blocks, List(documents.Block)); is(losses, List(results.Loss)); is(words, List(String))
				local function flush()
					if #words > 0 then blocks[#blocks + 1] = { is = "paragraph", text = table.concat(words, " "), marks = {} } end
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
						if percent < SURE then losses[#losses + 1] = { what = "what a word says", content = word, why = ("this is only %d %% sure"):format(percent) } end
					end
				end
				flush()
				local document = { format = original.format, content = original.content, title = nil, author_names = {}, blocks = blocks, change = nil, suggest = nil, read_picture = nil, find_in_source = nil, leads_to = nil }
				--: is(document, documents.Document)
				done(results.with_losses(document, losses))
			end)
		end, told)
	end }
end
--: is_function(M.reader, { Options }, { documents.Reader })

return M
