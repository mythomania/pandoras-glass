-- What can be read from a PDF, by pdftotext (Poppler).
--
--   pdf.reader({ tools, program, place }) -> a Reader. program: pdftotext. place: where it runs; it needs nothing there
--
-- A PDF only says where on the page each letter is. So paragraphs are guessed from where the lines are, each page is a group, and nothing says what is a heading, a table or a link: that is told as lost. A PDF
-- can't be changed in place here. One that was scanned has no text at all, which fails: documents.tesseract reads pictures.
local commands = require("commands.running")
local documents = require("documents.document")
local formats = require("documents.formats")
local made = require("commands.made.pdftotext")
local places = require("commands.places")
local results = require("results")
local running = require("repositories.running")
local tags = require("documents.tags")

local M = {}

--: Options = { tools = results.Tools, program = commands.Program, place = places.Place }

local pdftotext = made.itself
local children, attribute = tags.children, tags.attribute

local function number(element, name)
	--: is(element, tags.Element); is(name, String)
	return tonumber(attribute(element, name) or "") or 0
end

function M.reader(options)
	--: is(options, Options)
	local runner = running.new({ tools = options.tools, program = options.program, place = options.place, environment = {}, is_busy = function() return false end })
	return { formats = { formats.pdf }, read = function(original, told)
		--: is(original, documents.Original)
		--: is(told, results.Told(results.WithLosses(documents.Document)))
		if original.format.name ~= "PDF" then return results.later(options.tools, told, results.failed("this Reader only knows PDF")) end
		return running.queued(runner, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(results.WithLosses(documents.Document)))
			running.ask(runner, steps, pdftotext.call({ pdftotext.bbox_layout(), pdftotext.enc("UTF-8"), pdftotext.raw("-"), pdftotext.raw("-") }), { is_change = false, input = original.content }, done, function(output)
				local top, why = tags.read(output, false, false)
				if not top then return done(results.failed(why or "")) end
				local blocks, names, title, has_text = {}, {}, nil, false
				--: is(blocks, List(documents.Block)); is(names, List(String)); is(title, Optional(String))
				local function page(element)
					--: is(element, tags.Element)
					local inner = {}
					--: is(inner, List(documents.Block))
					for _, flow in ipairs(children(element, "flow")) do
						for _, block in ipairs(children(flow, "block")) do
							local text = {}
							--: is(text, List(String))
							for i, line in ipairs(children(block, "line")) do
								if i > 1 then text[#text + 1] = " " end
								local last = nil
								--: is(last, Optional(tags.Element))
								for _, word in ipairs(children(line, "word")) do
									-- A note's number or a sign can be a word of its own right after another.
									if last and number(word, "xMin") - number(last, "xMax") > (number(last, "yMax") - number(last, "yMin")) * 0.05 then text[#text + 1] = " " end
									text[#text + 1] = tags.plain(output, word, false)
									last = word
								end
							end
							has_text = has_text or #text > 0
							inner[#inner + 1] = { is = "paragraph", text = table.concat(text), marks = {} }
						end
					end
					blocks[#blocks + 1] = { is = "group", what = "page", blocks = inner }
				end
				local function look(element)
					--: is(element, tags.Element)
					for _, one in ipairs(children(element, nil)) do
						if one.name == "page" then page(one)
						elseif one.name == "title" then
							local said = tags.plain(output, one, false)
							if said ~= "" then title = said end
						elseif one.name == "meta" then if attribute(one, "name") == "Author" then names[1] = attribute(one, "content") end
						else look(one) end
					end
				end
				--: is_function(look, { tags.Element }, {})
				look(top)
				if not has_text then return done(results.failed("there is no text in it, only pictures")) end
				local document = { format = original.format, content = original.content, title = title, author_names = names, blocks = blocks, change = nil, suggest = nil, read_picture = nil, find_in_source = nil, leads_to = nil }
				--: is(document, documents.Document)
				local losses = { { what = "headings, lists, tables, links and pictures", why = "a PDF only says where each letter is" } }
				--: is(losses, List(results.Loss))
				done(results.with_losses(document, losses))
			end)
		end, told)
	end }
end
--: is_function(M.reader, { Options }, { documents.Reader })

return M
