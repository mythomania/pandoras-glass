-- The controls for sorting and filtering a grid (ui.grid), beside its window (ui.chooser). The grid itself has the state, so it's the same as in the menu and in the column headers.
--
--   grid_choosers.new(grid, around) -> a function that returns the Choosers "sort" and "filter_rows", for View.choosers
local choosers = require("ui.chooser")
local grids = require("ui.grid")
local keeping = require("ui.persistent_state")
local property = require("search.property")
local texts = require("unicode.text_operations")
local way = require("pdog.viewer")

local M = {}

-- How many columns and how many values are offered at once. With more columns, a text field finds the others.
local COLUMNS, VALUES = 12, 10

-- The first columns whose names contain the text. chosen: this one is always included.
local function columns_of(grid, text, chosen)
	--: is(grid, grids.Grid); is(text, String); is(chosen, Optional(Number))
	--: returns(List(Number), Number)
	local out, count = {}, 0 --: is(out, List(Number))
	for i, one in ipairs(grid.table.columns) do
		if i == chosen or grids.get_column_label(one):lower():find(text:lower(), 1, true) then
			count = count + 1
			if i == chosen or #out < COLUMNS then out[#out + 1] = i end
		end
	end
	return out, count - #out
end

local function choices_of(grid, text, chosen, others)
	--: is(grid, grids.Grid); is(text, String); is(chosen, Optional(Number)); is(others, String)
	--: returns(choosers.ChoiceGroup)
	local shown, more = columns_of(grid, text, chosen)
	local out = {} --: is(out, List(choosers.ChooserChoice))
	for i, index in ipairs(shown) do
		local column = grid.table.columns[index]
		if column then out[i] = { id = "column " .. index, label = grids.get_column_label(column), is_checked = index == chosen } end
	end
	return { label = more > 0 and "Column (" .. more .. " more: " .. others .. ")" or "Column", discriminator = "one", choices = out }
end

local function without(text, start)
	--: is(text, String); is(start, String)
	--: returns(String)
	return texts.starts_with(text, start) and text:sub(#start + 1) or text
end

local function is_value(one, id)
	--: is(one, property.Condition); is(id, String)
	--: returns(Boolean)
	if one.discriminator == "text is" or one.discriminator == "is so" or one.discriminator == "time from before" then return one.name == id end
	return one.discriminator == "number from to" and one.name == id and one.min_number == one.max_number
end

function M.new(grid, around)
	--: is(grid, grids.Grid); is(around, way.ViewerContext)
	--: returns(Function({}, { List(choosers.Chooser) }))
	local typed_here = keeping.new(nil)
	local function index_of(id)
		--: is(id, Optional(String))
		--: returns(Optional(Number))
		for i, one in ipairs(grid.table.columns) do if one.id == id then return i end end
		return nil
	end

	local wanted = typed_here:get_text_field("columns", { now_ms = around.now_ms, on_text_changed = function() grid.changes:record_change("") end })
	local function sorted_by()
		--: returns(Optional(Number), Boolean)
		local first = grid.order[1]
		return first and index_of(first.column), first ~= nil and first.is_descending
	end
	local function unsorted()
		local order = {} --: is(order, List(String))
		for i, one in ipairs(grid.order) do order[i] = one.column end
		for _, id in ipairs(order) do
			local index = index_of(id)
			if index then grid:sort(index, nil) end
		end
	end

	-- column: the one that is being filtered by; nil: that of the active cell. typed: the condition from the text field
	local column, typed = nil, nil --: is(column, Optional(Number)); is(typed, Optional(property.Condition))
	local function filtered()
		--: returns(Number)
		local active = grid.active_cell
		return column or active and active.column > 0 and active.column or 1
	end
	-- Replaces one condition by another; nil: none.
	local function instead(old, new)
		--: is(old, Optional(property.Condition)); is(new, Optional(property.Condition))
		--: returns()
		local out, is_in = {}, false --: is(out, List(property.Condition))
		for _, one in ipairs(grid.conditions) do
			if one ~= old then out[#out + 1] = one
			elseif new then out[#out + 1], is_in = new, true end
		end
		if new and not is_in then out[#out + 1] = new end
		grid:set_filter_conditions(out)
	end
	local contains = typed_here:get_text_field("contains", { now_ms = around.now_ms, on_text_changed = function(text)
		local now = text()
		local index = filtered()
		local one = grid.table.columns[index]
		if not one or now == "" and not typed then return end
		-- It stays the column of what is typed, even if another cell becomes active.
		column = index
		local new = now ~= "" and grids.create_contains_condition(one, now) or nil
		local before = typed
		typed = new
		instead(before, new)
	end })
	local function starts_over()
		typed = nil
		if contains:get_text() == "" then return end
		contains.edited_text:reset_text("")
		contains:record_change()
	end
	-- The condition that the values ticked in a column are in: one value, or any of several.
	local function ticked(id)
		--: is(id, String)
		--: returns(Optional(property.Condition), List(property.Condition))
		for _, one in ipairs(grid.conditions) do
			if one ~= typed then
				local all = one.discriminator == "any of" and one.conditions or { one } --: is(all, List(property.Condition))
				local is_own = true
				for _, each in ipairs(all) do
					if not (is_value(each, id) or each.discriminator == "not" and each.condition.discriminator == "has" and each.condition.name == id) then is_own = false end
				end
				if is_own then return one, all end
			end
		end
		return nil, {}
	end

	-- The values that can be ticked: those that are, and the most frequent ones. The latter are from before anything was ticked in the column, because after that only the ticked ones are loaded.
	local offered = {} --: is(offered, Map(String, property.Condition))
	local frequent, frequent_of = {}, 0 --: is(frequent, List(property.Condition))
	local function values_of(index)
		--: is(index, Number)
		--: returns(List(choosers.ChooserChoice))
		local out, own = {}, grid.table.columns[index] --: is(out, List(choosers.ChooserChoice))
		offered = {}
		if not own then return out end
		local name = grids.get_column_label(own)
		local function add(condition, is_on)
			--: is(condition, property.Condition); is(is_on, Boolean)
			--: returns()
			local says = grid:describe_condition(condition)
			if offered[says] then return end
			offered[says] = condition
			local short = condition.discriminator == "not" and "(empty)" or condition.discriminator == "text is" and condition.text or condition.discriminator == "is so" and tostring(condition.is_true) or without(says, name .. " is ")
			out[#out + 1] = { id = "value " .. says, label = short, is_checked = is_on }
		end
		local _, all = ticked(own.id)
		if #all == 0 or frequent_of ~= index then frequent, frequent_of = grid:list_common_conditions(index, VALUES), index end
		local is_on, is_frequent = {}, {} --: is(is_on, Map(String, Boolean)); is(is_frequent, Map(String, Boolean))
		for _, one in ipairs(all) do is_on[grid:describe_condition(one)] = true end
		for _, one in ipairs(frequent) do is_frequent[grid:describe_condition(one)] = true end
		for _, one in ipairs(all) do if not is_frequent[grid:describe_condition(one)] then add(one, true) end end
		for _, one in ipairs(frequent) do add(one, is_on[grid:describe_condition(one)] == true) end
		return out
	end

	local label_up, label_down = around.label("sort_ascending"), around.label("sort_descending")
	return function()
		grid.changes:record_read("")
		grid.changes:record_read("about")
		local by, is_down = sorted_by()
		local sorting = { id = "sort", label = around.label("sort"), text_field = #grid.table.columns > COLUMNS and wanted or nil, get_value_text = function()
			local one = by and grid.table.columns[by]
			return one and grids.get_column_label(one) .. (is_down and " ↓" or " ↑") or nil
		end, is_always_visible = function() return false end, clear_value = by and unsorted or nil, list_groups = function()
			grid.changes:record_read("")
			return { choices_of(grid, wanted:get_text(), by, "type a name"), { label = "", discriminator = "one", choices = { { id = "up", label = label_up, is_checked = by ~= nil and not is_down }, { id = "down", label = label_down, is_checked = by ~= nil and is_down } } } }
		end, select_choice = function(id)
			local index = tonumber((id:match("^column (%d+)$")))
			if index then return grid:sort(index, is_down and "down" or "up") end
			local own = by or filtered()
			if id == "up" then grid:sort(own, "up") else grid:sort(own, "down") end
		end } --: is(sorting, choosers.Chooser)
		local conditions = grid.conditions
		local filtering = { id = "filter_rows", label = around.label("filter_rows"), text_field = contains, get_value_text = function()
			if #conditions == 0 then return nil end
			local all, count, total = {}, grid.row_count, grid.total_row_count --: is(all, List(String))
			for i, one in ipairs(conditions) do all[i] = grid:describe_condition(one) end
			return (count and (total and count .. " of " .. total or count .. " rows") .. " · " or "") .. table.concat(all, ", ")
		end, is_always_visible = function() return #conditions > 0 end, clear_value = #conditions > 0 and function()
			starts_over()
			grid:set_filter_conditions({})
		end or nil, list_groups = function()
			grid.changes:record_read("")
			local index = filtered()
			local out = { choices_of(grid, "", index, "select a cell there"), { label = "Values", discriminator = "any", choices = values_of(index) } } --: is(out, List(choosers.ChoiceGroup))
			-- What was set in another way, or in another column, can be removed on its own.
			if #conditions > 1 then
				local set = {} --: is(set, List(choosers.ChooserChoice))
				for i, one in ipairs(conditions) do set[i] = { id = "set " .. i, label = grid:describe_condition(one), is_checked = true } end
				out[#out + 1] = { label = "", discriminator = "any", choices = set }
			end
			return out
		end, select_choice = function(id)
			local index, set = tonumber((id:match("^column (%d+)$"))), tonumber((id:match("^set (%d+)$")))
			if index then
				-- What was typed stays a condition of the column before.
				starts_over()
				column = index
				grid.changes:record_change("")
				return
			end
			if set then
				local one = conditions[set]
				if one and one == typed then starts_over() end
				if one then instead(one, nil) end
				return
			end
			for says, condition in pairs(offered) do
				if "value " .. says == id then
					local own = grid.table.columns[filtered()]
					if not own then return end
					column = filtered()
					local before, all = ticked(own.id)
					local new, was_on = {}, false --: is(new, List(property.Condition))
					for _, one in ipairs(all) do if grid:describe_condition(one) == says then was_on = true else new[#new + 1] = one end end
					if not was_on then new[#new + 1] = condition end
					local several = { discriminator = "any of", conditions = new } --: is(several, property.Condition)
					instead(before, #new > 1 and several or new[1])
					return
				end
			end
		end } --: is(filtering, choosers.Chooser)
		return { sorting, filtering }
	end
end

return M
