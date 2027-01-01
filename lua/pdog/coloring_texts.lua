-- Colors texts of other devices (pdog.text_colors) with the colorer of this computer.
--
--   coloring_texts(colorer, outliner, tools) -> a TextColors. outliner: another colorer, for writing.outlines. tools: of results
local colorers = require("writing.syntax_highlighter")
local results = require("results")
local text_colors = require("pdog.text_colors")

-- Each takes a process of its own for as long as it's under way.
local MOST = 4
-- After that it stays plain (ms); and when to ask again if there are too many (ms).
local LONGEST_MS, AGAIN_MS = 10000, 1000

return function(colorer, outliner, tools)
	--: is(colorer, colorers.SyntaxHighlighter); is(outliner, colorers.SyntaxHighlighter); is(tools, results.EventLoop)
	local count = 0
	local function read(by, what, told)
		--: is(by, colorers.SyntaxHighlighter); is(what, text_colors.TextAnalysisRequest); is(told, results.ResultCallback(text_colors.Colors))
		--: returns(results.Operation)
		if count >= MOST then
			local later = { discriminator = "not now", error_message = "Too many files are being highlighted.", retry_after_ms = AGAIN_MS } --: is(later, results.Result(text_colors.Colors))
			return results.deliver_later(tools, told, later)
		end
		local colored = by.open_session(what.language, function() return what.text end, what.host_language)
		if not colored then
			local unknown = results.failed("No syntax highlighting for this language.") --: is(unknown, results.Result(text_colors.Colors))
			return results.deliver_later(tools, told, unknown)
		end
		count = count + 1
		local is_over = false
		local too_long
		local function finish(result)
			--: is(result, results.Result(text_colors.Colors))
			--: returns()
			if is_over then return end
			is_over, count = true, count - 1
			tools.schedule(too_long, nil)
			colored.close()
			told(result)
		end
		function too_long()
			--: returns()
			finish(results.failed("Timed out."))
		end
		tools.schedule(too_long, tools.now_ms() + LONGEST_MS)
		colored.request_highlights(0, #what.text, function(marks, is_partial)
			--: is(marks, List(colorers.HighlightedRange)); is(is_partial, Optional(Boolean))
			if is_partial then return end
			local names, places, numbers = {}, {}, {}
			--: is(names, List(String)); is(places, List(Number)); is(numbers, Map(String, Number))
			for _, one in ipairs(marks) do
				local number = numbers[one.highlight_name]
				if not number then
					number = #names + 1
					names[number], numbers[one.highlight_name] = one.highlight_name, number
				end
				local at = #places
				places[at + 1], places[at + 2], places[at + 3] = one.start_byte, one.end_byte, number
			end
			local colors = { names = names, token_ranges = places } --: is(colors, text_colors.Colors)
			finish(results.success(colors))
		end)
		local running = { cancel = function() finish({ discriminator = "stopped" }) end } --: is(running, results.Operation)
		return running
	end
	local own = { read = function(what, told) return read(colorer, what, told) end, outline = function(what, told) return read(outliner, what, told) end } --: is(own, text_colors.TextColors)
	return own
end
