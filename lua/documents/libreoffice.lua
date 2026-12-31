-- Converters by LibreOffice without a window: for what other programs than ours make of the files of Word, Excel and PowerPoint, and for PDFs that look as they do there.
--
--   libreoffice.texts(options), libreoffice.tables(options), libreoffice.slides(options) -> a Converter each. options: { tools, program, work, reader }
--     program: soffice. work: where files can be that it needs while it runs: its settings too, so that it never sees those of the user, and none are left
--     reader: with which the original and what was made of it are compared, or nil
--
-- It says nothing of what it leaves out. Without a reader that knows both formats, is_checked is false.
-- A document can name other files and what is on the web, and what LibreOffice does with that depends on its version and settings: 26.8 follows neither when it converts. So the program has to be shut in (linux.commands), or
-- nothing is converted: it gets no network, and of the files only those in `work`, which should have nothing else in it. What a document needs from elsewhere has to be in the document.
local commands = require("commands.process_runner")
local comparing = require("documents.document_diff")
local converters = require("documents.document_converter")
local documents = require("documents.document")
local formats = require("documents.formats")
local folders = require("folders.folder")
local made = require("commands.made.soffice")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("repositories.command_queue")
local working = require("documents.temporary_files")

local soffice = made.itself
local M = {}

-- What these begin with. LibreOffice takes a file that is something else than its name says for a text.
local BEGINS = { docx = "PK", odt = "PK", xlsx = "PK", ods = "PK", pptx = "PK", odp = "PK", doc = "\208\207\17\224", rtf = "{\\rtf" } --: is(BEGINS, Map(String, String))

--: Options = { tools = results.EventLoop, program = commands.Program, work = working.Work, reader = Optional(documents.DocumentReader) }

-- How it calls what it makes, where the ending alone isn't enough. CSV: with commas, in quotation marks, UTF-8, from the first row on.
local FILTERS = { txt = "txt:Text (encoded):UTF8", csv = "csv:Text - txt - csv (StarCalc):44,34,76,1", html = "html:HTML (StarWriter):UTF8" } --: is(FILTERS, Map(String, String))

local function converter(options, sources, targets, how, known_losses)
	--: is(options, Options); is(sources, List(String)); is(targets, List(String)); is(how, made.OfSoffice); is(known_losses, Map(String, results.DataLoss))
	--: returns(converters.Converter)
	local runner = running.new({ event_loop = options.tools, program = options.program, working_directory = options.work.place, environment = {}, is_busy_message = function() return false end })
	local all, reads = {}, {}
	--: is(all, List(converters.Target)); is(reads, List(documents.DocumentFormat))
	for _, id in ipairs(targets) do
		local format = formats[id]
		if format then all[#all + 1] = { format = format, looks = {}, has_contents = false, has_numbered_headings = false, has_written_out_citations = false, takes_pictures = false } end
	end
	for _, id in ipairs(sources) do reads[#reads + 1] = formats[id] end
	local own = nil
	--: is(own, Optional(converters.Converter))
	local result = { sources = reads, targets = all, convert = function(order, told)
		--: is(order, converters.Order)
		--: is(told, results.ResultCallback(results.WithDataLosses(converters.Converted)))
		local problem = own and converters.problem_of(own, order)
		if not options.program.is_sandboxed then problem = "LibreOffice has to be shut in" end
		if order.title then problem = problem or "a title can't be given here" end
		local begins = BEGINS[order.original.format.file_extension]
		if begins and order.original.content:sub(1, #begins) ~= begins then problem = problem or "this isn't " .. order.original.format.name end
		if problem then return results.deliver_later(options.tools, told, results.failed(problem)) end
		local original, format = order.original, order.target.format
		return running.queued(runner, function(steps, done)
			--: is(steps, results.OperationSequence); is(done, results.ResultCallback(results.WithDataLosses(converters.Converted)))
			local source_name = "original." .. original.format.file_extension
			local files = {}
			--: is(files, Map(String, String))
			files[source_name] = original.content
			working.with_files(options.work, files, steps, done, function(folder, place, finish)
				--: is(folder, folders.Folder); is(place, places.PathCapability); is(finish, Function({ results.Result(results.WithDataLosses(converters.Converted)) }, {}))
				local source, made_in = place.create_child(source_name), place.create_child("made")
				if not source or not made_in then return finish(results.failed("this place can't be given to a program")) end
				local call = soffice.call({ how, soffice.headless(), soffice.norestore(), soffice.nolockcheck(), soffice.env_UserInstallation("file://" .. place.path .. "/settings"), soffice.convert_to_(FILTERS[format.file_extension] or format.file_extension), soffice.outdir(), soffice.path(made_in), soffice.path(source) })
				-- Its graphics are calculated without the graphics card.
				running.ask(runner, steps, call, { has_side_effects = false, environment = { "HOME=" .. place.path, "SAL_DISABLE_OPENCL=1", "SAL_USE_VCLPLUGIN=svp" } }, finish, function(_, said)
					steps.set_current_operation(folder.list(function(listed)
						if listed.discriminator ~= "done" then return finish(listed) end
						local into = nil
						--: is(into, Optional(folders.Folder))
						for _, entry in ipairs(listed.value.items) do if entry.discriminator == "folder" then if entry.name == "made" then into = entry end else continue end end
						-- It returns 0 also if it couldn't read the file.
						if not into then return finish(results.failed(said:match("Error: ([^\n]+)") or "LibreOffice made nothing")) end
						working.read(into, "original." .. format.file_extension, steps, finish, function(content)
							local converted, losses, reader = { content = content, format = format, is_checked = false }, {}, options.reader
							--: is(converted, converters.Converted); is(losses, List(results.DataLoss))
							losses[1] = known_losses[format.file_extension]
							if not reader or not documents.find_format_by_name(reader.supported_formats, original.format.name) or not documents.find_format_by_name(reader.supported_formats, format.name) then return finish(results.success_with_data_losses(converted, losses)) end
							steps.set_current_operation(reader.read_document(original, function(before)
								if before.discriminator == "stopped" then return finish(before) end
								if before.discriminator ~= "done" then return finish(results.success_with_data_losses(converted, losses)) end
								steps.set_current_operation(reader.read_document({ content = content, format = format }, function(after)
									if after.discriminator == "stopped" then return finish(after) end
									if after.discriminator ~= "done" then return finish(results.success_with_data_losses(converted, losses)) end
									for _, one in ipairs(comparing.find_data_losses(before.value.value.blocks, after.value.value.blocks)) do losses[#losses + 1] = one end
									converted.is_checked = true
									finish(results.success_with_data_losses(converted, losses))
								end))
							end))
						end)
					end))
				end)
			end)
		end, told)
	end }
	--: is(result, converters.Converter)
	own = result
	return result
end

function M.texts(options)
	--: is(options, Options)
	--: returns(converters.Converter)
	return converter(options, { "docx", "odt", "doc", "rtf", "html", "plain" }, { "pdf", "docx", "odt", "doc", "rtf", "html", "epub", "plain" }, soffice.writer(), {})
end
function M.tables(options)
	--: is(options, Options)
	--: returns(converters.Converter)
	return converter(options, { "xlsx", "ods", "csv" }, { "pdf", "xlsx", "ods", "csv" }, soffice.calc(), { csv = { lost_item_description = "all but the values in the first table", reason = "CSV has no more than that" } })
end
function M.slides(options)
	--: is(options, Options)
	--: returns(converters.Converter)
	return converter(options, { "pptx", "odp" }, { "pdf", "pptx", "odp" }, soffice.impress(), {})
end

return M
