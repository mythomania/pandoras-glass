-- Using a program in a terminal from code: waiting for what it shows and reading that. Typing and pressing keys is terminal.Terminal's. It's what is left where a program has
-- neither a protocol nor files nor commands: what a program shows is made for people, changes with its version, and says nothing of what it has done.
--
--   using.wait_until(tools, terminal, is_so, most_ms, told) -> a Running: the first Screen for which is_so(screen) is true, also if that is so already. "not now" if none came
--     in time, "failed" if the program has ended before. What was there for less than a moment may have been missed
--   using.wait_until_still(tools, terminal, still_ms, most_ms, told) -> a Running: the Screen once nothing was different for so long. That it's done isn't said by that
--   using.text_of(row) -> what is in a Row, or a Line. using.texts(screen) -> one for each row
--   using.find(screen, text) -> where it is, a list of Found, also where it goes on in the next row
--     Found: row, column: where it begins. columns: how many it takes. look: of its first character
--   using.find_in_history(terminal, text, told) -> a Running: the Lines with it, the newest first, as a Part, which is a list that can have none while there is more
--   using.named(name), using.character(text), using.with_ctrl(text) -> a Press
local results = require("results")
local rows = require("terminals.rows")
local terminal = require("terminals.terminal")

local M = {}

--: local Running = results.Running
--: local Screen = terminal.Screen
--: local Terminal = terminal.Terminal
--: local Line = terminal.Line
--: Found = { row = Number, column = Number, columns = Number, look = terminal.Look }
--: Cell = { row = Number, column = Number, cells = Number, look = terminal.Look }
--: HasText = { stretches = List(terminal.Stretch) }
--: extends(terminal.Row, HasText); extends(terminal.Line, HasText)

function M.text_of(row)
	--: is(row, HasText)
	return rows.text_of(row.stretches)
end
--: is_function(M.text_of, { HasText }, { String })

function M.texts(screen)
	--: is(screen, Screen)
	local out = {}
	--: is(out, List(String))
	for i, row in ipairs(screen.rows) do out[i] = M.text_of(row) end
	return out
end
--: is_function(M.texts, { Screen }, { List(String) })

function M.find(screen, text)
	--: is(screen, Screen)
	--: is(text, String)
	local found, parts, cells, at = {}, {}, {}, 1
	--: is(found, List(Found)); is(parts, List(String)); is(cells, Map(Number, Cell))
	if text == "" then return found end
	local function look()
		local all, from = table.concat(parts), 1
		while true do
			local first, last = all:find(text, from, true)
			if not first or not last then break end
			local cell, columns = cells[first], 0
			for i = first, last do
				local own = cells[i]
				if own then columns = columns + own.cells end
			end
			if cell then found[#found + 1] = { row = cell.row, column = cell.column, columns = columns, look = cell.look } end
			from = last + 1
		end
		parts, cells, at = {}, {}, 1
	end
	for y, row in ipairs(screen.rows) do
		local column = 1
		for _, one in ipairs(row.stretches) do
			for _, character in ipairs(rows.characters(one)) do
				cells[at] = { row = y, column = column, cells = one.cells_per_character, look = one.look }
				parts[#parts + 1] = character
				at, column = at + #character, column + one.cells_per_character
			end
		end
		if not row.goes_on or y == #screen.rows then look() end
	end
	return found
end
--: is_function(M.find, { Screen, String }, { List(Found) })

-- Follows it until tell(result) or, after so many ms, `late` is told.
local function followed(tools, own, most_ms, late, told, begin)
	--: is(tools, results.Tools)
	--: is(own, Terminal)
	--: is(most_ms, Number)
	--: is(late, String)
	--: is(told, results.Told(Screen))
	--: is(begin, Function({ Function({ results.Result(Screen) }, {}) }, { Function({ Screen }, {}) }))
	local is_over, running = false, nil
	--: is(running, Optional(Running))
	local function tell(result)
		--: is(result, results.Result(Screen))
		if is_over then return end
		is_over = true
		if running then running.stop() end
		told(result)
	end
	local heard = begin(tell)
	running = own.follow({ started = function() end, interrupted = function() end, heard = function(one)
		if one.is ~= "seen" or is_over then return end
		heard(one.screen)
	end })
	tools.wake(function() tell({ is = "not now", why = late, again_in_ms = nil }) end, tools.now_ms() + most_ms)
	return { stop = function() tell({ is = "stopped" }) end }
end
--: is_function(followed, { results.Tools, Terminal, Number, String, results.Told(Screen), Function({ Function({ results.Result(Screen) }, {}) }, { Function({ Screen }, {}) }) }, { Running })

function M.wait_until(tools, own, is_so, most_ms, told)
	--: is(tools, results.Tools)
	--: is(own, Terminal)
	--: is(is_so, Function({ Screen }, { Boolean }))
	--: is(most_ms, Number)
	--: is(told, results.Told(Screen))
	return followed(tools, own, most_ms, "it wasn't to be seen in time", told, function(tell)
		return function(screen)
			if is_so(screen) then tell(results.done(screen)) elseif screen.ending then tell(results.failed("the program has ended")) end
		end
	end)
end
--: is_function(M.wait_until, { results.Tools, Terminal, Function({ Screen }, { Boolean }), Number, results.Told(Screen) }, { Running })

function M.wait_until_still(tools, own, still_ms, most_ms, told)
	--: is(tools, results.Tools)
	--: is(own, Terminal)
	--: is(still_ms, Number)
	--: is(most_ms, Number)
	--: is(told, results.Told(Screen))
	return followed(tools, own, most_ms, "it has gone on changing", told, function(tell)
		local count = 0
		return function(screen)
			count = count + 1
			local number = count
			if screen.ending then return tell(results.done(screen)) end
			tools.wake(function() if number == count then tell(results.done(screen)) end end, tools.now_ms() + still_ms)
		end
	end)
end
--: is_function(M.wait_until_still, { results.Tools, Terminal, Number, Number, results.Told(Screen) }, { Running })

function M.find_in_history(own, text, told)
	--: is(own, Terminal)
	--: is(text, String)
	--: is(told, results.Told(results.Part(Line)))
	local history = own.history
	if not history then error("this terminal keeps no history") end
	local function sieve(own_told)
		--: is(own_told, results.Told(results.Part(Line)))
		local function hear(result)
			--: is(result, results.Result(results.Part(Line)))
			if result.is ~= "done" then return own_told(result) end
			local list, more = {}, result.value.list_more
			--: is(list, List(Line))
			for _, line in ipairs(result.value.items) do if M.text_of(line):find(text, 1, true) then list[#list + 1] = line end end
			local next_part = nil --: is(next_part, Optional(Function({ results.Told(results.Part(Line)) }, { Running })))
			if more then next_part = function(later_told) return more(sieve(later_told)) end end
			own_told(results.part(list, next_part))
		end
		--: is(hear, results.Told(results.Part(Line)))
		return hear
	end
	--: is_function(sieve, { results.Told(results.Part(Line)) }, { results.Told(results.Part(Line)) })
	return history.list_lines(sieve(told))
end
--: is_function(M.find_in_history, { Terminal, String, results.Told(results.Part(Line)) }, { Running })

function M.named(name)
	--: is(name, terminal.KeyName)
	return { key = { is = "named", name = name }, has_shift = false, has_ctrl = false, has_alt = false, has_super = false }
end
--: is_function(M.named, { terminal.KeyName }, { terminal.Press })

function M.character(text)
	--: is(text, String)
	return { key = { is = "character", text = text }, has_shift = false, has_ctrl = false, has_alt = false, has_super = false }
end
--: is_function(M.character, { String }, { terminal.Press })

function M.with_ctrl(text)
	--: is(text, String)
	return { key = { is = "character", text = text }, has_shift = false, has_ctrl = true, has_alt = false, has_super = false }
end
--: is_function(M.with_ctrl, { String }, { terminal.Press })

return M
