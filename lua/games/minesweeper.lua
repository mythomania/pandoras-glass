-- The rules of Minesweeper, without a user interface. Columns and rows are counted from 1.

--: GameState = OneOf("playing", "won", "lost")
--: ClosedField = { discriminator = "closed" }
--: FlaggedField = { discriminator = "flag" }
--: OpenField = { discriminator = "open", adjacent_mine_count = Number }
-- Only returned after the game is won or lost.
--: RevealedMine = { discriminator = "mine" }
--: BoardField = OneOf(ClosedField, FlaggedField, OpenField, RevealedMine)
-- get_field(column, row): Returns a closed field for a position outside the board.
-- get_remaining_mine_count(): Returns the number of mines minus the number of flags, which is negative if there are too many flags.
-- open_field(column, row): Opens a closed field, and also the fields around it if none of them has a mine. For an open field with as many
--   adjacent flags as adjacent mines, opens its other adjacent fields. Does nothing for a field with a flag.
-- toggle_flag(column, row): Sets or removes a flag on a closed field.
--: Board = { column_count = Number, row_count = Number, get_state = Function({}, { GameState }), get_field = Function({ Number, Number }, { BoardField }), get_remaining_mine_count = Function({}, { Number }), open_field = Function({ Number, Number }, {}), toggle_flag = Function({ Number, Number }, {}) }

-- mine_count: Limited to one less than the number of fields. The mines are placed when the first field is opened, so that it never has one.
-- random_below(limit): Returns a random integer from 0 to limit - 1.
local function create_board(column_count, row_count, mine_count, random_below)
	--: is(column_count, Number)
	--: is(row_count, Number)
	--: is(mine_count, Number)
	--: is(random_below, Function({ Number }, { Number }))
	--: returns(Board)
	local is_mine, is_open, is_flagged, game_state, closed_field_count, are_mines_placed = {}, {}, {}, "playing", column_count * row_count, false
	--: is(is_mine, Set(Number)); is(is_open, Set(Number)); is(is_flagged, Set(Number)); is(game_state, GameState)
	mine_count = math.max(0, math.min(mine_count, column_count * row_count - 1))
	local function find_index(column, row)
		--: is(column, Number)
		--: is(row, Number)
		--: returns(Optional(Number))
		if column < 1 or row < 1 or column > column_count or row > row_count then return nil end
		return (row - 1) * column_count + column
	end
	local function list_adjacent_indices(index)
		--: is(index, Number)
		--: returns(List(Number))
		local column, row, adjacent_indices = (index - 1) % column_count + 1, math.floor((index - 1) / column_count) + 1, {}
		--: is(adjacent_indices, List(Number))
		for adjacent_row = row - 1, row + 1 do for adjacent_column = column - 1, column + 1 do
			local adjacent_index = find_index(adjacent_column, adjacent_row)
			if adjacent_index and adjacent_index ~= index then adjacent_indices[#adjacent_indices + 1] = adjacent_index end
		end end
		return adjacent_indices
	end
	local function count_adjacent(index_set, index)
		--: is(index_set, Set(Number))
		--: is(index, Number)
		--: returns(Number)
		local adjacent_count = 0
		for _, adjacent_index in ipairs(list_adjacent_indices(index)) do if index_set[adjacent_index] then adjacent_count = adjacent_count + 1 end end
		return adjacent_count
	end
	local function place_mines(first_opened_index)
		--: is(first_opened_index, Number)
		--: returns()
		are_mines_placed = true
		local free_indices = {}
		--: is(free_indices, List(Number))
		for index = 1, column_count * row_count do if index ~= first_opened_index then free_indices[#free_indices + 1] = index end end
		for _ = 1, mine_count do
			local mine_index = table.remove(free_indices, random_below(#free_indices) + 1)
			if mine_index then is_mine[mine_index] = true end
		end
	end
	local function open_from(start_index)
		--: is(start_index, Number)
		--: returns()
		local indices_to_open = { start_index }
		--: is(indices_to_open, List(Number))
		while true do
			local index = table.remove(indices_to_open)
			if not index then return end
			if is_open[index] or is_flagged[index] then continue end
			is_open[index] = true
			if is_mine[index] then
				game_state = "lost"
				return
			end
			closed_field_count = closed_field_count - 1
			if closed_field_count == mine_count then
				game_state = "won"
				return
			end
			if count_adjacent(is_mine, index) == 0 then for _, adjacent_index in ipairs(list_adjacent_indices(index)) do indices_to_open[#indices_to_open + 1] = adjacent_index end end
		end
	end
	return { column_count = column_count, row_count = row_count, get_state = function() return game_state end, get_field = function(column, row)
		local index = find_index(column, row)
		if not index then return { discriminator = "closed" } end
		if game_state ~= "playing" and is_mine[index] then return { discriminator = "mine" } end
		if is_open[index] then return { discriminator = "open", adjacent_mine_count = count_adjacent(is_mine, index) } end
		return is_flagged[index] and { discriminator = "flag" } or { discriminator = "closed" }
	end, get_remaining_mine_count = function()
		local flag_count = 0
		for _ in pairs(is_flagged) do flag_count = flag_count + 1 end
		return mine_count - flag_count
	end, open_field = function(column, row)
		local index = find_index(column, row)
		if not index or game_state ~= "playing" or is_flagged[index] then return end
		if not are_mines_placed then place_mines(index) end
		if not is_open[index] then
			open_from(index)
			if closed_field_count == mine_count and game_state == "playing" then game_state = "won" end
			return
		end
		if count_adjacent(is_mine, index) ~= count_adjacent(is_flagged, index) then return end
		for _, adjacent_index in ipairs(list_adjacent_indices(index)) do if game_state == "playing" then open_from(adjacent_index) end end
	end, toggle_flag = function(column, row)
		local index = find_index(column, row)
		if not index or game_state ~= "playing" or is_open[index] then return end
		is_flagged[index] = not is_flagged[index] or nil
	end }
end

return { create_board = create_board }
