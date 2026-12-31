-- From one format of documents to another.
--
--   Converter: sources, targets: each of the sources can become each of the targets
--     convert(order, told): a new document. Its losses are what is known to be missing in it
--   Target: format. looks: the formats of what it can take its look from: another document of that kind, or a style sheet. has_...: which of the wishes of an Order can be fulfilled
--   Order: original, target: one of this Converter. title: nil for what the original says. Something that is wished for and can't be had fails, and nothing is made
--     look: a document whose styles the new one gets, not its text, or a style sheet. has_contents: a table of contents at the beginning. has_numbered_headings
--     citing: each citation is written out, with a list of all that is cited at the end. entries: in BibTeX. style: in CSL (citationstyles.org), or nil for what is usual there
--     pictures: the folder that the addresses of the pictures begin in, for a document that only names them, such as Markdown. nil: they are lost where the new one would have to have them in it. Nothing
--       is read from outside of it, nor fetched
--   Converted: is_checked: whether the new document was read again and compared with the original: then the losses are all that is missing that comparing.lost can see. If it's false, there can be
--     more that nobody has noticed, as with a PDF. For printing: { title, content } is a Pdf of printers.printer
--
-- For any Converter:
--   converter.target(converter, format) -> its Target for this format, or nil
--   converter.source(converter, format) -> whether it can read this one
--   converter.from_reader_and_writer(tools, reader, writer) -> a Converter for what the Reader reads and the Writer writes
-- For impls:
--   converter.problem_of(converter, order) -> why this can't be, or nil
local comparing = require("documents.document_diff")
local documents = require("documents.document")
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: Target = { format = documents.DocumentFormat, looks = List(documents.DocumentFormat), has_contents = Boolean, has_numbered_headings = Boolean, has_written_out_citations = Boolean, takes_pictures = Boolean }
--: Citing = { entries = results.Content(String), style = Optional(String) }
--: Order = { original = documents.SerializedDocument, target = Target, title = Optional(results.Content(String)), look = Optional(documents.SerializedDocument), has_contents = Boolean, has_numbered_headings = Boolean, citing = Optional(Citing), pictures = Optional(folders.Folder) }
--: Converted = { content = results.Content(String), format = documents.DocumentFormat, is_checked = Boolean }
--: Converter = { sources = List(documents.DocumentFormat), targets = List(Target), convert = results.ReadOnly(Function({ Order, results.ResultCallback(results.WithDataLosses(Converted)) }, { results.Operation })) }

function M.target(converter, format)
	--: is(converter, Converter); is(format, documents.DocumentFormat)
	--: returns(Optional(Target))
	for _, one in ipairs(converter.targets) do if one.format.name == format.name then return one end end
	return nil
end
function M.source(converter, format)
	--: is(converter, Converter); is(format, documents.DocumentFormat)
	--: returns(Boolean)
	return documents.find_format_by_name(converter.sources, format.name) ~= nil
end

function M.problem_of(converter, order)
	--: is(converter, Converter); is(order, Order)
	--: returns(Optional(String))
	local from, target, look = order.original.format, M.target(converter, order.target.format), order.look
	if not M.source(converter, from) then return from.name .. " can't be read here" end
	if not target then return order.target.format.name .. " can't be made here" end
	if look and not documents.find_format_by_name(target.looks, look.format.name) then return ("the look of %s can't come from %s here"):format(target.format.name, look.format.name) end
	if order.has_contents and not target.has_contents then return "a table of contents can't be made here" end
	if order.has_numbered_headings and not target.has_numbered_headings then return "headings can't be numbered here" end
	if order.citing and not target.has_written_out_citations then return "citations can't be written out here" end
	if order.pictures and not target.takes_pictures then return "pictures can't be handed over here" end
	return nil
end

function M.from_reader_and_writer(tools, reader, writer)
	--: is(tools, results.EventLoop); is(reader, documents.DocumentReader); is(writer, documents.DocumentWriter)
	--: returns(Converter)
	local targets = {}
	--: is(targets, List(Target))
	for i, format in ipairs(writer.supported_formats) do targets[i] = { format = format, looks = {}, has_contents = false, has_numbered_headings = false, has_written_out_citations = false, takes_pictures = false } end
	local own = nil
	--: is(own, Optional(Converter))
	local made = { sources = reader.supported_formats, targets = targets, convert = function(order, told)
		--: is(order, Order)
		--: is(told, results.ResultCallback(results.WithDataLosses(Converted)))
		local problem = own and M.problem_of(own, order)
		if problem then return results.deliver_later(tools, told, results.failed(problem)) end
		local steps = results.create_operation_sequence()
		steps.set_current_operation(reader.read_document(order.original, function(read)
			if read.discriminator ~= "done" then return told(read) end
			local before = read.value.value
			steps.set_current_operation(writer.write_document({ format = order.target.format, title = order.title or before.title, blocks = before.blocks }, function(written)
				if written.discriminator ~= "done" then return told(written) end
				local losses, content = {}, written.value.value
				--: is(losses, List(results.DataLoss))
				for _, one in ipairs(read.value.data_losses) do losses[#losses + 1] = one end
				for _, one in ipairs(written.value.data_losses) do losses[#losses + 1] = one end
				if before.read_embedded_image then
					for _, block in ipairs(documents.list_text_blocks(before.blocks)) do
						for _, mark in ipairs(block.marks) do if mark.discriminator == "image" and not mark.destination:find("^%a+:") then losses[#losses + 1] = { lost_item_description = "a picture", identifying_content = mark.destination, reason = "only its address is in the new document" } else continue end end
					end
				end
				local format = documents.find_format_by_name(reader.supported_formats, order.target.format.name)
				-- Another program than this one would have to read it.
				if not format then
					local converted = { content = content, format = order.target.format, is_checked = false } --: is(converted, Converted)
					return told(results.success_with_data_losses(converted, losses))
				end
				steps.set_current_operation(reader.read_document({ content = content, format = format }, function(again)
					if again.discriminator == "stopped" then return told(again) end
					local converted = { content = content, format = order.target.format, is_checked = false } --: is(converted, Converted)
					if again.discriminator ~= "done" then return told(results.success_with_data_losses(converted, losses)) end
					for _, one in ipairs(comparing.find_data_losses(before.blocks, again.value.value.blocks)) do losses[#losses + 1] = one end
					converted.is_checked = true
					told(results.success_with_data_losses(converted, losses))
				end))
			end))
		end))
		return steps.operation
	end }
	--: is(made, Converter)
	own = made
	return made
end

return M
