-- Highlights the code blocks of formatted texts (ui.page_description.FormattedTextElement), for ui.markup and ui.formatted_text_view.
-- These ask for the ranges while they create a page and can't wait, but the highlighter answers later.
local change_tracking = require("object_store.change_tracking")
local documents = require("documents.document")
local results = require("results")
local syntax_highlighter = require("writing.syntax_highlighter")
local text_colors = require("pdog.text_colors")

local M = {}

--: CodeBlockWithoutHighlighting = { unhighlighted_code_block = documents.CodeBlock, missing_highlighting_reason = String }
--: HighlightingRequest = {
--:   requested_code_block = documents.CodeBlock, requested_language_name = String, arrived_highlighted_ranges = Optional(List(syntax_highlighter.HighlightedRange)),
--:   code_block_without_highlighting = Optional(CodeBlockWithoutHighlighting), is_request_answered = Boolean,
--: }
-- get_arrived_highlighted_ranges: returns nil if the code can't be highlighted or isn't highlighted yet. Code that reads the result while changes are
-- tracked (object_store.change_tracking) is notified when the ranges arrive.
-- create_html_with_highlighting(create_html, on_html_created): for HTML files, which need the highlighting from the start. Calls create_html
-- again until every code block that it asks for has an answer. Never calls back before it returns.
--: HighlightedCode = {
--:   get_arrived_highlighted_ranges = Function({ documents.CodeBlock }, { Optional(List(syntax_highlighter.HighlightedRange)) }),
--:   create_html_with_highlighting = Function({ Function({}, { String }), Function({ String, List(CodeBlockWithoutHighlighting) }, {}) }, {}),
--: }

local DEFAULT_RETRY_DELAY_MS = 1000

local function create_request_key(language_name, text)
	--: is(language_name, String); is(text, String)
	--: returns(String)
	return language_name .. "\n" .. text
end

local function create_highlighted_ranges(colors)
	--: is(colors, text_colors.Colors)
	--: returns(List(syntax_highlighter.HighlightedRange))
	local highlighted_ranges, token_ranges = {}, colors.token_ranges
	--: is(highlighted_ranges, List(syntax_highlighter.HighlightedRange))
	for i = 1, #token_ranges - 2, 3 do
		highlighted_ranges[#highlighted_ranges + 1] = { start_byte = token_ranges[i] or 0, end_byte = token_ranges[i + 1] or 0, highlight_name = colors.names[token_ranges[i + 2] or 0] or "" }
	end
	return highlighted_ranges
end

function M.create_highlighted_code(text_color_reader, event_loop)
	--: is(text_color_reader, text_colors.TextColors); is(event_loop, results.EventLoop)
	--: returns(HighlightedCode)
	local requests_by_key, waiting_requests, callbacks_when_idle, highlighting_change_log, is_reading = {}, {}, {}, change_tracking.create_change_log(), false
	--: is(requests_by_key, Map(String, HighlightingRequest)); is(waiting_requests, List(HighlightingRequest)); is(callbacks_when_idle, List(Function({}, {})))
	local read_next_code_block = function() end
	--: is(read_next_code_block, Function({}, {}))

	local function finish_request(request)
		--: is(request, HighlightingRequest)
		--: returns()
		request.is_request_answered, is_reading = true, false
		if request.arrived_highlighted_ranges then highlighting_change_log:record_change(create_request_key(request.requested_language_name, request.requested_code_block.text)) end
		read_next_code_block()
	end

	read_next_code_block = function()
		if is_reading then return end
		local request = waiting_requests[1]
		if not request then
			local callbacks = callbacks_when_idle
			callbacks_when_idle = {}
			for _, callback in ipairs(callbacks) do callback() end
			return
		end
		table.remove(waiting_requests, 1)
		is_reading = true
		text_color_reader.read({ language = request.requested_language_name, text = request.requested_code_block.text }, function(read_result)
			if read_result.discriminator == "not now" then
				-- The highlighter is also used by others.
				waiting_requests[#waiting_requests + 1], is_reading = request, false
				event_loop.schedule(read_next_code_block, event_loop.now_ms() + (read_result.retry_after_ms or DEFAULT_RETRY_DELAY_MS))
				return
			elseif read_result.discriminator == "done" then
				request.arrived_highlighted_ranges = create_highlighted_ranges(read_result.value)
			else
				local code_block_without_highlighting = { unhighlighted_code_block = request.requested_code_block, missing_highlighting_reason = results.error_message_from_result(read_result) }
				--: is(code_block_without_highlighting, CodeBlockWithoutHighlighting)
				request.code_block_without_highlighting = code_block_without_highlighting
			end
			finish_request(request)
		end)
	end

	-- While create_html_with_highlighting calls create_html: the requests for the code blocks in this HTML.
	local requests_for_html = nil
	--: is(requests_for_html, Optional(List(HighlightingRequest)))

	local function get_arrived_highlighted_ranges(code_block)
		--: is(code_block, documents.CodeBlock)
		--: returns(Optional(List(syntax_highlighter.HighlightedRange)))
		local language_name = code_block.language and code_block.language:match("^[^%s,{]+")
		if not language_name then return nil end
		local request_key = create_request_key(language_name, code_block.text)
		local request = requests_by_key[request_key]
		if not request then
			local new_request = { requested_code_block = code_block, requested_language_name = language_name, is_request_answered = false }
			--: is(new_request, HighlightingRequest)
			requests_by_key[request_key], request = new_request, new_request
			waiting_requests[#waiting_requests + 1] = new_request
			event_loop.schedule(read_next_code_block, event_loop.now_ms())
		end
		if not request.is_request_answered then highlighting_change_log:record_read(request_key) end
		if requests_for_html then requests_for_html[#requests_for_html + 1] = request end
		return request.arrived_highlighted_ranges
	end

	local function create_html_with_highlighting(create_html, on_html_created)
		--: is(create_html, Function({}, { String })); is(on_html_created, Function({ String, List(CodeBlockWithoutHighlighting) }, {}))
		--: returns()
		local function try_to_create_html()
			--: returns()
			local requests = {}
			--: is(requests, List(HighlightingRequest))
			requests_for_html = requests
			local html = create_html()
			requests_for_html = nil
			local code_blocks_without_highlighting, has_unanswered_request = {}, false
			--: is(code_blocks_without_highlighting, List(CodeBlockWithoutHighlighting))
			for _, request in ipairs(requests) do
				has_unanswered_request = has_unanswered_request or not request.is_request_answered
				code_blocks_without_highlighting[#code_blocks_without_highlighting + 1] = request.code_block_without_highlighting
			end
			if has_unanswered_request then callbacks_when_idle[#callbacks_when_idle + 1] = try_to_create_html else on_html_created(html, code_blocks_without_highlighting) end
		end
		event_loop.schedule(try_to_create_html, event_loop.now_ms())
	end
	return { get_arrived_highlighted_ranges = get_arrived_highlighted_ranges, create_html_with_highlighting = create_html_with_highlighting }
end

return M
