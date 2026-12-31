-- What can be read from a PDF, by pdftotext (Poppler).
--
--   pdf.reader({ tools, program, place }) -> a Reader. program: pdftotext. place: where it runs; it needs nothing there
--
-- A PDF only says where on the page each letter is. So paragraphs are guessed from where the lines are, each page is a group, and nothing says what is a heading, a table or a link: that is told as lost. A PDF
-- can't be changed in place here. One that was scanned has no text at all, which fails: documents.tesseract reads pictures.
local commands = require("commands.process_runner")
local documents = require("documents.document")
local formats = require("documents.formats")
local made = require("commands.made.pdftotext")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("repositories.command_queue")
local tags = require("documents.source_mapped_xml")

local M = {}

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability }

local pdftotext = made.itself
local children, attribute = tags.list_child_elements, tags.find_attribute_by_local_name

local function number(element, name)
	--: is(element, tags.SourceElement); is(name, String)
	--: returns(Number)
	return tonumber(attribute(element, name) or "") or 0
end

function M.reader(options)
	--: is(options, Options)
	--: returns(documents.DocumentReader)
	local runner = running.new({ event_loop = options.tools, program = options.program, working_directory = options.place, environment = {}, is_busy_message = function() return false end })
	return { supported_formats = { formats.pdf }, read_document = function(original, told)
		--: is(original, documents.SerializedDocument)
		--: is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		if original.format.name ~= "PDF" then return results.deliver_later(options.tools, told, results.failed("this Reader only knows PDF")) end
		return running.queued(runner, function(steps, done)
			--: is(steps, results.OperationSequence); is(done, results.ResultCallback(results.WithDataLosses(documents.Document)))
			running.ask(runner, steps, pdftotext.call({ pdftotext.bbox_layout(), pdftotext.enc("UTF-8"), pdftotext.raw("-"), pdftotext.raw("-") }), { has_side_effects = false, input = original.content }, done, function(output)
				local top, why = tags.parse(output, false, false)
				if not top then return done(results.failed(why or "")) end
				local blocks, names, title, has_text = {}, {}, nil, false
				--: is(blocks, List(documents.DocumentBlock)); is(names, List(String)); is(title, Optional(String))
				local function page(element)
					--: is(element, tags.SourceElement)
					--: returns()
					local inner = {}
					--: is(inner, List(documents.DocumentBlock))
					for _, flow in ipairs(children(element, "flow")) do
						for _, block in ipairs(children(flow, "block")) do
							local text = {}
							--: is(text, List(String))
							for i, line in ipairs(children(block, "line")) do
								if i > 1 then text[#text + 1] = " " end
								local last = nil
								--: is(last, Optional(tags.SourceElement))
								for _, word in ipairs(children(line, "word")) do
									-- A note's number or a sign can be a word of its own right after another.
									if last and number(word, "xMin") - number(last, "xMax") > (number(last, "yMax") - number(last, "yMin")) * 0.05 then text[#text + 1] = " " end
									text[#text + 1] = tags.get_text_content(output, word, false)
									last = word
								end
							end
							has_text = has_text or #text > 0
							inner[#inner + 1] = { discriminator = "paragraph", text = table.concat(text), marks = {} }
						end
					end
					blocks[#blocks + 1] = { discriminator = "group", group_role = "page", blocks = inner }
				end
				local function look(element)
					--: is(element, tags.SourceElement)
					--: returns()
					for _, one in ipairs(children(element, nil)) do
						if one.name == "page" then page(one)
						elseif one.name == "title" then
							local said = tags.get_text_content(output, one, false)
							if said ~= "" then title = said end
						elseif one.name == "meta" then if attribute(one, "name") == "Author" then names[1] = attribute(one, "content") end
						else look(one) end
					end
				end
				look(top)
				if not has_text then return done(results.failed("there is no text in it, only pictures")) end
				local document = { format = original.format, content = original.content, title = title, author_names = names, blocks = blocks, create_changed_document = nil, suggest_changes = nil, read_embedded_image = nil, find_source_range = nil, link_targets = nil }
				--: is(document, documents.Document)
				local losses = { { lost_item_description = "headings, lists, tables, links and pictures", reason = "a PDF only says where each letter is" } }
				--: is(losses, List(results.DataLoss))
				done(results.success_with_data_losses(document, losses))
			end)
		end, told)
	end }
end

return M
