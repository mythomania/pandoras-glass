-- Turns documents into the pages of a website, which link to each other, and keeps the files that they show. The result is a list of files with
-- their paths, for folders.folder_from_files. Titles and descriptions of all pages are read first, because the navigation of each page can show
-- them. The pages are converted when their files are read.
--: local converted_file = require("files.converted_file")
local document_block_mapping = require("documents.document_block_mapping")
--: local document_formats = require("pdog.document_formats")
local documents = require("documents.document")
--: local files = require("files.file")
--: local folder_from_files = require("folders.folder_from_files")
--: local html_serializers = require("documents.html_serializer")
--: local nested_markup = require("documents.nested_markup")
local path = require("path")
local percent_encoding = require("web.percent_encoding")
local results = require("results")
local unique_names = require("documents.unique_names")

local M = {}

local MAX_DESCRIPTION_BYTES = 300

-- source_path: Where the links of the documents expect the file, relative to the folder of all sources. website_path: Its path in the website.
-- website_source_file: The document, or a file for the website as it is, which can itself be a converted one.
-- page_reader: Reads the document. nil if the file isn't to become a page.
--: WebsiteSourceFile = { source_path = String, website_path = String, website_source_file = files.File, page_reader = Optional(document_formats.DocumentReaderWithFormat) }
-- page_title: From the document, or its first heading, or the name of the file.
-- page_description: The beginning of the first paragraph, or nil if there is none.
--: WebsitePage = { page_website_path = String, page_title = String, page_description = Optional(String) }
-- get_heading_name: From pages.from_document.
-- find_external_url(path): Returns the URL for a link to a file that isn't among the sources, by the path that it would have there, such as
--   "../lua/path.lua", or nil to remove the link and report it as a data loss.
-- render_website_page(page, all_pages, content_html): Returns the HTML of the whole page. content_html: The converted document.
--: WebsiteFilesOptions = {
--:   website_event_loop = results.EventLoop, create_converted_file = Function({ results.EventLoop, converted_file.ContentConversion }, { files.File }), website_html_serializer = html_serializers.HtmlSerializer,
--:   get_heading_name = Function({ documents.HeadingBlock }, { String }), find_external_url = Function({ String }, { Optional(String) }), render_website_page = Function({ WebsitePage, List(WebsitePage), String }, { String }),
--: }
--: is_data_type(WebsiteFilesOptions)
-- website_files: In the order of the sources. website_pages: Those of them that are pages.
--: WebsiteFiles = { website_files = List(folder_from_files.FileWithPath), website_pages = List(WebsitePage) }
-- document_read_error: Why the document can't be read, or nil. Then document_blocks is empty.
--: ReadWebsiteDocument = { document_blocks = List(documents.DocumentBlock), reading_data_losses = List(results.DataLoss), document_read_error = Optional(results.ErrorResult), website_page = WebsitePage }

-- Returns the URL that leads from one file of a website to another. Both paths are relative to the website.
function M.relative_url_from_paths(from_path, to_path)
	--: is(from_path, String); is(to_path, String)
	--: returns(String)
	local from_folder_names, to_names = {}, {} --: is(from_folder_names, List(String)); is(to_names, List(String))
	for name in from_path:gmatch("([^/]+)/") do from_folder_names[#from_folder_names + 1] = name end
	for name in to_path:gmatch("[^/]+") do to_names[#to_names + 1] = name end
	local common_count = 0
	while common_count < #from_folder_names and common_count < #to_names - 1 and from_folder_names[common_count + 1] == to_names[common_count + 1] do common_count = common_count + 1 end
	local url_parts = {} --: is(url_parts, List(String))
	for _ = common_count + 1, #from_folder_names do url_parts[#url_parts + 1] = ".." end
	for i = common_count + 1, #to_names do
		-- All characters except the unreserved ones (RFC 3986, section 2.3). So a ":" can't make the first name look like a scheme.
		url_parts[#url_parts + 1] = (to_names[i] or ""):gsub("[^%w%-%._~]", function(character)
			--: is(character, String)
			return ("%%%02X"):format(character:byte() or 0)
		end)
	end
	return table.concat(url_parts, "/")
end

local function create_page_description(blocks)
	--: is(blocks, List(documents.DocumentBlock))
	--: returns(Optional(String))
	for _, block in ipairs(blocks) do
		if block.discriminator == "paragraph" then
			local text = block.text:gsub("%s+", " "):match("^ ?(.-) ?$") or ""
			if #text > MAX_DESCRIPTION_BYTES then text = (text:sub(1, MAX_DESCRIPTION_BYTES):match("^(.*) ") or "") .. "…" end
			if text ~= "" then return text end
		else continue end
	end
	return nil
end

local function find_first_heading_text(blocks)
	--: is(blocks, List(documents.DocumentBlock))
	--: returns(Optional(String))
	for _, block in ipairs(blocks) do if block.discriminator == "heading" and block.text ~= "" then return (block.text:gsub("%s+", " ")) end end
	return nil
end

-- Calls back with the files of the website. If a document can't be read, it still has a page in the list, whose file can't be read for the same
-- reason, so that whoever reads the files decides whether the others are kept.
function M.create_website_files(options, source_files, callback)
	--: is(options, WebsiteFilesOptions); is(source_files, List(WebsiteSourceFile)); is(callback, results.ResultCallback(WebsiteFiles))
	--: returns(results.Operation)
	local website_path_by_source_path = {} --: is(website_path_by_source_path, Map(String, String))
	for _, source_file in ipairs(source_files) do website_path_by_source_path[path.normalize(source_file.source_path)] = source_file.website_path end
	local website_pages = {} --: is(website_pages, List(WebsitePage))

	-- Returns nil if it leads to a file that the website doesn't have.
	local function resolve_url(url, source_file, find_external_url)
		--: is(url, String); is(source_file, WebsiteSourceFile); is(find_external_url, Function({ String }, { Optional(String) }))
		--: returns(Optional(String))
		if url == "" or url:find("^#") or url:find("^//") or url:find("^%a[%w+.-]*:") then return url end
		local encoded_path, query_and_fragment = url:match("^([^?#]*)(.*)$")
		local target_path = percent_encoding.decode(encoded_path or "")
		-- A path that starts with "/" is relative to the folder of all sources.
		if target_path == "" then target_path = source_file.source_path elseif target_path:sub(1, 1) == "/" then target_path = target_path:gsub("^/+", "") else target_path = path.join(path.dirname(source_file.source_path), target_path) end
		target_path = path.normalize(target_path)
		local website_path = website_path_by_source_path[target_path]
		local resolved_url = website_path and M.relative_url_from_paths(source_file.website_path, website_path) or find_external_url(target_path)
		return resolved_url and resolved_url .. (query_and_fragment or "")
	end

	local function convert_page(source_file, website_document)
		--: is(source_file, WebsiteSourceFile); is(website_document, ReadWebsiteDocument)
		--: returns(results.Result(results.WithDataLosses(String)))
		local read_error = website_document.document_read_error
		if read_error then return read_error end
		local data_losses, create_unique_heading_name = {}, unique_names.create_unique_name_generator() --: is(data_losses, List(results.DataLoss))
		for _, data_loss in ipairs(website_document.reading_data_losses) do data_losses[#data_losses + 1] = data_loss end
		local report_data_loss = function(lost_item_description, reason, content) data_losses[#data_losses + 1] = { lost_item_description = lost_item_description, reason = reason, identifying_content = content } end --: is(report_data_loss, nested_markup.DataLossCallback)
		local convert_block = nil --: is(convert_block, Optional(Function({ documents.DocumentBlock }, { documents.DocumentBlock })))
		local function convert_inner_block(block)
			--: is(block, documents.DocumentBlock)
			--: returns(documents.DocumentBlock)
			return convert_block and convert_block(block) or block
		end
		local function resolve_marks(marks)
			--: is(marks, List(documents.InlineMark))
			--: returns(List(documents.InlineMark))
			local resolved_marks = {} --: is(resolved_marks, List(documents.InlineMark))
			for _, mark in ipairs(marks) do
				if mark.discriminator == "link" then
					local url = resolve_url(mark.destination, source_file, options.find_external_url)
					if url then resolved_marks[#resolved_marks + 1] = { discriminator = "link", start_byte = mark.start_byte, end_byte = mark.end_byte, destination = url, title = mark.title } else report_data_loss("a link", "the website doesn't have the file", mark.destination) end
				elseif mark.discriminator == "image" then
					local url = resolve_url(mark.destination, source_file, function() return nil end)
					if url then
						resolved_marks[#resolved_marks + 1] = { discriminator = "image", start_byte = mark.start_byte, end_byte = mark.end_byte, destination = url, title = mark.title, html_width = mark.html_width, html_height = mark.html_height }
					else report_data_loss("an image", "the website doesn't have the file", mark.destination) end
				else resolved_marks[#resolved_marks + 1] = document_block_mapping.map_inline_mark(mark, function(link) return link.destination end, convert_inner_block) end
			end
			return resolved_marks
		end
		local function keep_mark(mark)
			--: is(mark, documents.InlineMark)
			--: returns(documents.InlineMark)
			return mark
		end
		convert_block = function(block)
			--: is(block, documents.DocumentBlock)
			--: returns(documents.DocumentBlock)
			if block.discriminator == "heading" then return { discriminator = "heading", text = block.text, marks = resolve_marks(block.marks), level = block.level, name = create_unique_heading_name(options.get_heading_name(block)) }
			elseif block.discriminator == "paragraph" then return { discriminator = "paragraph", text = block.text, marks = resolve_marks(block.marks) }
			elseif block.discriminator == "code" then return { discriminator = "code", text = block.text, marks = resolve_marks(block.marks), language = block.language }
			else return document_block_mapping.map_document_block(block, convert_inner_block, keep_mark) end
		end
		local converted_blocks = {} --: is(converted_blocks, List(documents.DocumentBlock))
		for _, block in ipairs(website_document.document_blocks) do converted_blocks[#converted_blocks + 1] = convert_inner_block(block) end
		local content_html = options.website_html_serializer.serialize_document_blocks_as_html(converted_blocks, report_data_loss, 1)
		return results.success_with_data_losses(options.render_website_page(website_document.website_page, website_pages, content_html), data_losses)
	end

	local website_files = {} --: is(website_files, List(folder_from_files.FileWithPath))
	local operation_sequence, next_source_index = results.create_operation_sequence(), 1
	local add_next_files = nil --: is(add_next_files, Optional(Function({}, {})))
	local function add_page(source_file, document, data_losses, read_error)
		--: is(source_file, WebsiteSourceFile); is(document, Optional(documents.Document)); is(data_losses, List(results.DataLoss)); is(read_error, Optional(results.ErrorResult))
		--: returns()
		local blocks = document and document.blocks or {}
		local file_name = source_file.source_path:match("[^/]*$") or ""
		local website_page = { page_website_path = source_file.website_path, page_title = document and document.title or find_first_heading_text(blocks) or file_name:match("^(.+)%.[^.]*$") or file_name, page_description = create_page_description(blocks) } --: is(website_page, WebsitePage)
		website_pages[#website_pages + 1] = website_page
		local website_document = { document_blocks = blocks, reading_data_losses = data_losses, document_read_error = read_error, website_page = website_page } --: is(website_document, ReadWebsiteDocument)
		website_files[#website_files + 1] = { path_in_folder = source_file.website_path, listed_file = options.create_converted_file(options.website_event_loop, function(on_converted) return results.deliver_later(options.website_event_loop, on_converted, convert_page(source_file, website_document)) end) }
		if add_next_files then add_next_files() end
	end
	add_next_files = function()
		--: returns()
		while true do
			if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
			local source_file = source_files[next_source_index]
			if not source_file then
				local all_files = { website_files = website_files, website_pages = website_pages } --: is(all_files, WebsiteFiles)
				return callback(results.success(all_files))
			end
			next_source_index = next_source_index + 1
			local page_reader = source_file.page_reader
			if page_reader then
				local current_source_file, current_page_reader = source_file, page_reader
				operation_sequence.set_current_operation(source_file.website_source_file.read(function(content_result)
					if content_result.discriminator == "stopped" then return callback(content_result) end
					if content_result.discriminator ~= "done" then return add_page(current_source_file, nil, {}, content_result) end
					operation_sequence.set_current_operation(current_page_reader.reader_for_document_format.read_document({ content = content_result.value, format = current_page_reader.document_format }, function(document_result)
						if document_result.discriminator == "stopped" then return callback(document_result) end
						if document_result.discriminator ~= "done" then return add_page(current_source_file, nil, {}, document_result) end
						add_page(current_source_file, document_result.value.value, document_result.value.data_losses, nil)
					end))
				end))
				return
			end
			website_files[#website_files + 1] = { path_in_folder = source_file.website_path, listed_file = source_file.website_source_file }
		end
	end
	-- The callback has to be called after this function has returned.
	options.website_event_loop.schedule(add_next_files, options.website_event_loop.now_ms())
	return operation_sequence.operation
end

return M
