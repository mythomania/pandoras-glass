-- Minesweeper: the rules, for whatever shows it.
--
--   mines(columns, rows, count, random) -> a Board. random(below) -> a whole number, 0 <= n < below. The first field that is opened is never a mine
--   Board: state(): "playing", "won" or "lost". at(column, row) -> a Field, from 1 on. mines_left(): by the flags
--     open(column, row): also all around it if none of these is a mine; of one that is open with as many flags around as its number: what is left around it
--     flag(column, row): or takes the flag away
--   Field.is: "closed", "flag", "open" with around: how many mines are, or "mine": only once it's lost or won
--: State = OneOf("playing", "won", "lost")
--: Closed = { is = "closed" }
--: Flag = { is = "flag" }
--: Open = { is = "open", around = Number }
--: Mine = { is = "mine" }
--: Field = OneOf(Closed, Flag, Open, Mine)
--: Board = { columns = Number, rows = Number, state = Function({}, { State }), at = Function({ Number, Number }, { Field }), mines_left = Function({}, { Number }), open = Function({ Number, Number }, {}), flag = Function({ Number, Number }, {}) }

local function mines(columns, rows, count, random)
	--: is(columns, Number)
	--: is(rows, Number)
	--: is(count, Number)
	--: is(random, Function({ Number }, { Number }))
	local is_mine, is_open, is_flagged, state, closed, is_laid = {}, {}, {}, "playing", columns * rows, false
	--: is(is_mine, Set(Number)); is(is_open, Set(Number)); is(is_flagged, Set(Number)); is(state, State)
	count = math.max(0, math.min(count, columns * rows - 1))
	local function key(column, row)
		--: is(column, Number)
		--: is(row, Number)
		if column < 1 or row < 1 or column > columns or row > rows then return nil end
		return (row - 1) * columns + column
	end
	--: is_function(key, { Number, Number }, { Optional(Number) })
	local function around(at)
		--: is(at, Number)
		local column, row, all = (at - 1) % columns + 1, math.floor((at - 1) / columns) + 1, {}
		--: is(all, List(Number))
		for y = row - 1, row + 1 do for x = column - 1, column + 1 do
			local one = key(x, y)
			if one and one ~= at then all[#all + 1] = one end
		end end
		return all
	end
	--: is_function(around, { Number }, { List(Number) })
	local function count_of(set, at)
		--: is(set, Set(Number))
		--: is(at, Number)
		local sum = 0
		for _, one in ipairs(around(at)) do if set[one] then sum = sum + 1 end end
		return sum
	end
	--: is_function(count_of, { Set(Number), Number }, { Number })
	local function lay(first)
		--: is(first, Number)
		is_laid = true
		local free = {}
		--: is(free, List(Number))
		for at = 1, columns * rows do if at ~= first then free[#free + 1] = at end end
		for _ = 1, count do
			local mine = table.remove(free, random(#free) + 1)
			if mine then is_mine[mine] = true end
		end
	end
	local function open(first)
		--: is(first, Number)
		local waiting = { first }
		--: is(waiting, List(Number))
		while true do
			local at = table.remove(waiting)
			if not at then return end
			if is_open[at] or is_flagged[at] then continue end
			is_open[at] = true
			if is_mine[at] then
				state = "lost"
				return
			end
			closed = closed - 1
			if closed == count then
				state = "won"
				return
			end
			if count_of(is_mine, at) == 0 then for _, one in ipairs(around(at)) do waiting[#waiting + 1] = one end end
		end
	end
	--: is_function(open, { Number }, {})
	return { columns = columns, rows = rows, state = function() return state end, at = function(column, row)
		local at = key(column, row)
		if not at then return { is = "closed" } end
		if state ~= "playing" and is_mine[at] then return { is = "mine" } end
		if is_open[at] then return { is = "open", around = count_of(is_mine, at) } end
		return is_flagged[at] and { is = "flag" } or { is = "closed" }
	end, mines_left = function()
		local flags = 0
		for _ in pairs(is_flagged) do flags = flags + 1 end
		return count - flags
	end, open = function(column, row)
		local at = key(column, row)
		if not at or state ~= "playing" or is_flagged[at] then return end
		if not is_laid then lay(at) end
		if not is_open[at] then
			open(at)
			if closed == count and state == "playing" then state = "won" end
			return
		end
		if count_of(is_mine, at) ~= count_of(is_flagged, at) then return end
		for _, one in ipairs(around(at)) do if state == "playing" then open(one) end end
	end, flag = function(column, row)
		local at = key(column, row)
		if not at or state ~= "playing" or is_open[at] then return end
		is_flagged[at] = not is_flagged[at] or nil
	end }
end
--: is_function(mines, { Number, Number, Number, Function({ Number }, { Number }) }, { Board })

return { new = mines }
