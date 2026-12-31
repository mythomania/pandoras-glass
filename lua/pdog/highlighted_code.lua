-- What stands where in the code of formatted texts (ui.page_description), for ui.markup and ui.window_renderer. Both ask for it while they work and don't wait, but reading a language takes a moment.
--
--   highlighted_code.new(text_colors, event_loop) -> HighlightedCode. text_colors: pdog.text_colors, such as pdog.coloring_texts with the colorer of this computer
--   get_ranges(code): the option get_code_ranges of both. nil: there is nothing to color, or not yet; then it's read, one after the other. A window or a live page is described again once it's there
--   write_colored(create, on_written): for who writes a page to a file, which has to have all colors from the start. on_written(what create returned, failures) runs once nothing that create asked for is missing anymore,
--     never within write_colored. failures: the code that stays plain, and why, such as "No syntax highlighting for this language."
local changes = require("object_store.change_tracking")
local colorers = require("writing.syntax_highlighter")
local documents = require("documents.document")
local results = require("results")
local text_colors = require("pdog.text_colors")

local M = {}

--: UncoloredCode = { uncolored_code = documents.Code, uncolored_reason = String }
--: CodeRequest = { requested_code = documents.Code, code_language = String, arrived_ranges = Optional(List(colorers.HighlightedRange)), uncolored = Optional(UncoloredCode), is_answered = Boolean }
--: HighlightedCode = { get_ranges = Function({ documents.Code }, { Optional(List(colorers.HighlightedRange)) }), write_colored = Function({ Function({}, { String }), Function({ String, List(UncoloredCode) }, {}) }, {}) }

function M.new(colors, event_loop)
	--: is(colors, text_colors.TextColors); is(event_loop, results.EventLoop)
	--: returns(HighlightedCode)
	local known, waiting, listeners, told, is_reading = {}, {}, {}, changes.new(), false
	--: is(known, Map(String, CodeRequest)); is(waiting, List(CodeRequest)); is(listeners, List(Function({}, {})))
	local read_next = function() end
	--: is(read_next, Function({}, {}))

	local function finish(one, key)
		--: is(one, CodeRequest); is(key, String)
		--: returns()
		one.is_answered, is_reading = true, false
		if one.arrived_ranges then told:record_change(key) end
		read_next()
	end

	local function key_of(language, text)
		--: is(language, String); is(text, String)
		--: returns(String)
		return language .. "\n" .. text
	end

	read_next = function()
		if is_reading then return end
		local one = waiting[1]
		if not one then
			local all = listeners
			listeners = {}
			for _, listener in ipairs(all) do listener() end
			return
		end
		table.remove(waiting, 1)
		is_reading = true
		colors.read({ language = one.code_language, text = one.requested_code.text }, function(result)
			if result.discriminator == "not now" then
				-- Others read, too.
				waiting[#waiting + 1], is_reading = one, false
				event_loop.schedule(read_next, event_loop.now_ms() + (result.retry_after_ms or 1000))
				return
			elseif result.discriminator == "done" then
				local ranges, names, places = {}, result.value.names, result.value.token_ranges
				--: is(ranges, List(colorers.HighlightedRange))
				for i = 1, #places - 2, 3 do
					ranges[#ranges + 1] = { from_byte = places[i] or 0, to_byte = places[i + 1] or 0, name = names[places[i + 2] or 0] or "" }
				end
				one.arrived_ranges = ranges
			else
				local uncolored = { uncolored_code = one.requested_code, uncolored_reason = results.error_message_from_result(result) }
				--: is(uncolored, UncoloredCode)
				one.uncolored = uncolored
			end
			finish(one, key_of(one.code_language, one.requested_code.text))
		end)
	end

	local asked = nil
	--: is(asked, Optional(List(CodeRequest)))

	local function get_ranges(code)
		--: is(code, documents.Code)
		--: returns(Optional(List(colorers.HighlightedRange)))
		local language = code.language and code.language:match("^[^%s,{]+")
		if not language then return nil end
		local key = key_of(language, code.text)
		local one = known[key]
		if not one then
			local new = { requested_code = code, code_language = language, is_answered = false }
			--: is(new, CodeRequest)
			known[key], one = new, new
			waiting[#waiting + 1] = new
			event_loop.schedule(read_next, event_loop.now_ms())
		end
		if not one.is_answered then told:read(key) end
		if asked then asked[#asked + 1] = one end
		return one.arrived_ranges
	end

	local function write_colored(create, on_written)
		--: is(create, Function({}, { String })); is(on_written, Function({ String, List(UncoloredCode) }, {}))
		--: returns()
		local function try()
			--: returns()
			local all = {}
			--: is(all, List(CodeRequest))
			asked = all
			local created = create()
			asked = nil
			local failures, is_missing = {}, false
			--: is(failures, List(UncoloredCode))
			for _, one in ipairs(all) do
				is_missing = is_missing or not one.is_answered
				failures[#failures + 1] = one.uncolored
			end
			if is_missing then listeners[#listeners + 1] = try else on_written(created, failures) end
		end
		event_loop.schedule(try, event_loop.now_ms())
	end
	return { get_ranges = get_ranges, write_colored = write_colored }
end

return M
