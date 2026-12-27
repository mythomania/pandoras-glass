-- Colors texts of other devices (everything.text_colors) with the colorer of this computer.
--
--   coloring_texts(colorer, outliner, tools) -> a TextColors. outliner: another colorer, for writing.outlines. tools: of results
local colorers = require("writing.colorer")
local results = require("results")
local text_colors = require("everything.text_colors")

-- Each takes a process of its own for as long as it's under way.
local MOST = 4
-- After that it stays plain (ms); and when to ask again if there are too many (ms).
local LONGEST_MS, AGAIN_MS = 10000, 1000

return function(colorer, outliner, tools)
	--: is(colorer, colorers.Colorer); is(outliner, colorers.Colorer); is(tools, results.Tools)
	local count = 0
	local function read(by, what, told)
		--: is(by, colorers.Colorer); is(what, text_colors.What); is(told, results.Told(text_colors.Colors))
		if count >= MOST then
			local later = { is = "not now", why = "Too many files are being highlighted.", again_in_ms = AGAIN_MS } --: is(later, results.Result(text_colors.Colors))
			return results.later(tools, told, later)
		end
		local colored = by.open(what.language, function() return what.text end, what.around)
		if not colored then
			local unknown = results.failed("No syntax highlighting for this language.") --: is(unknown, results.Result(text_colors.Colors))
			return results.later(tools, told, unknown)
		end
		count = count + 1
		local is_over = false
		local too_long
		local function finish(result)
			--: is(result, results.Result(text_colors.Colors))
			if is_over then return end
			is_over, count = true, count - 1
			tools.wake(too_long, nil)
			colored.close()
			told(result)
		end
		--: is_function(finish, { results.Result(text_colors.Colors) }, {})
		function too_long() finish(results.failed("Timed out.")) end
		--: is_function(too_long, {}, {})
		tools.wake(too_long, tools.now_ms() + LONGEST_MS)
		colored.ask(0, #what.text, function(marks, is_partial)
			--: is(marks, List(colorers.Mark)); is(is_partial, Optional(Boolean))
			if is_partial then return end
			local names, places, numbers = {}, {}, {}
			--: is(names, List(String)); is(places, List(Number)); is(numbers, Map(String, Number))
			for _, one in ipairs(marks) do
				local number = numbers[one.name]
				if not number then
					number = #names + 1
					names[number], numbers[one.name] = one.name, number
				end
				local at = #places
				places[at + 1], places[at + 2], places[at + 3] = one.from_byte, one.to_byte, number
			end
			local colors = { names = names, places = places } --: is(colors, text_colors.Colors)
			finish(results.done(colors))
		end)
		local running = { stop = function() finish({ is = "stopped" }) end } --: is(running, results.Running)
		return running
	end
	--: is_function(read, { colorers.Colorer, text_colors.What, results.Told(text_colors.Colors) }, { results.Running })
	local own = { read = function(what, told) return read(colorer, what, told) end, outline = function(what, told) return read(outliner, what, told) end } --: is(own, text_colors.TextColors)
	return own
end
