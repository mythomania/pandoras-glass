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
local rows = require("terminals.cell_rows")
local terminal = require("terminals.terminal")

local M = {}

--: local Running = results.Operation
--: local Screen = terminal.Screen
--: local Terminal = terminal.Terminal
--: local Line = terminal.Line
--: Found = { row = Number, column = Number, columns = Number, look = terminal.Look }
--: Cell = { row = Number, column = Number, cells = Number, look = terminal.Look }
--: HasText = { stretches = List(terminal.Stretch) }
--: extends(terminal.Row, HasText); extends(terminal.Line, HasText)

function M.text_from_row(row)
	--: is(row, HasText)
	--: returns(String)
	return rows.text_from_runs(row.stretches)
end

function M.texts(screen)
	--: is(screen, Screen)
	--: returns(List(String))
	local out = {}
	--: is(out, List(String))
	for i, row in ipairs(screen.rows) do out[i] = M.text_from_row(row) end
	return out
end

function M.find_text(screen, text)
	--: is(screen, Screen)
	--: is(text, String)
	--: returns(List(Found))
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

-- Follows it until tell(result) or, after so many ms, `late` is told.
local function followed(tools, own, most_ms, late, told, begin)
	--: is(tools, results.EventLoop)
	--: is(own, Terminal)
	--: is(most_ms, Number)
	--: is(late, String)
	--: is(told, results.ResultCallback(Screen))
	--: is(begin, Function({ Function({ results.Result(Screen) }, {}) }, { Function({ Screen }, {}) }))
	--: returns(Running)
	local is_over, running = false, nil
	--: is(running, Optional(Running))
	local function tell(result)
		--: is(result, results.Result(Screen))
		--: returns()
		if is_over then return end
		is_over = true
		if running then running.cancel() end
		told(result)
	end
	local heard = begin(tell)
	running = own.follow({ on_started = function() end, on_interrupted = function() end, on_event = function(one)
		if one.discriminator ~= "seen" or is_over then return end
		heard(one.screen)
	end })
	tools.schedule(function() tell({ discriminator = "not now", error_message = late, retry_after_ms = nil }) end, tools.now_ms() + most_ms)
	return { cancel = function() tell({ discriminator = "stopped" }) end }
end

function M.wait_until(tools, own, is_so, most_ms, told)
	--: is(tools, results.EventLoop)
	--: is(own, Terminal)
	--: is(is_so, Function({ Screen }, { Boolean }))
	--: is(most_ms, Number)
	--: is(told, results.ResultCallback(Screen))
	--: returns(Running)
	return followed(tools, own, most_ms, "it wasn't to be seen in time", told, function(tell)
		return function(screen)
			if is_so(screen) then tell(results.success(screen)) elseif screen.ending then tell(results.failed("the program has ended")) end
		end
	end)
end

function M.wait_until_still(tools, own, still_ms, most_ms, told)
	--: is(tools, results.EventLoop)
	--: is(own, Terminal)
	--: is(still_ms, Number)
	--: is(most_ms, Number)
	--: is(told, results.ResultCallback(Screen))
	--: returns(Running)
	return followed(tools, own, most_ms, "it has gone on changing", told, function(tell)
		local count = 0
		return function(screen)
			count = count + 1
			local number = count
			if screen.ending then return tell(results.success(screen)) end
			tools.schedule(function() if number == count then tell(results.success(screen)) end end, tools.now_ms() + still_ms)
		end
	end)
end

function M.find_in_history(own, text, told)
	--: is(own, Terminal)
	--: is(text, String)
	--: is(told, results.ResultCallback(results.ListPage(Line)))
	--: returns(Running)
	local history = own.history
	if not history then error("this terminal keeps no history") end
	local function sieve(own_told)
		--: is(own_told, results.ResultCallback(results.ListPage(Line)))
		--: returns(results.ResultCallback(results.ListPage(Line)))
		local function hear(result)
			--: is(result, results.Result(results.ListPage(Line)))
			if result.discriminator ~= "done" then return own_told(result) end
			local list, more = {}, result.value.list_more
			--: is(list, List(Line))
			for _, line in ipairs(result.value.items) do if M.text_from_row(line):find(text, 1, true) then list[#list + 1] = line end end
			local next_part = nil --: is(next_part, Optional(Function({ results.ResultCallback(results.ListPage(Line)) }, { Running })))
			if more then next_part = function(later_told) return more(sieve(later_told)) end end
			own_told(results.success_with_list_page(list, next_part))
		end
		--: is(hear, results.ResultCallback(results.ListPage(Line)))
		return hear
	end
	return history.list_lines(sieve(told))
end

function M.named(name)
	--: is(name, terminal.KeyName)
	--: returns(terminal.Press)
	return { key = { discriminator = "named", name = name }, has_shift = false, has_ctrl = false, has_alt = false, has_super = false }
end

function M.character(text)
	--: is(text, String)
	--: returns(terminal.Press)
	return { key = { discriminator = "character", text = text }, has_shift = false, has_ctrl = false, has_alt = false, has_super = false }
end

function M.with_ctrl(text)
	--: is(text, String)
	--: returns(terminal.Press)
	return { key = { discriminator = "character", text = text }, has_shift = false, has_ctrl = true, has_alt = false, has_super = false }
end

return M
