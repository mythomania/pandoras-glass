-- The controls for sorting and filtering a grid (ui.grid), beside its window (ui.chooser). The grid itself has the state, so it's the same as in the menu and in the column headers.
--
--   grid_choosers.new(grid, around) -> a function that returns the Choosers "sort" and "filter_rows", for View.choosers
local choosers = require("ui.chooser")
local grids = require("ui.grid")
local keeping = require("ui.kept")
local property = require("finding.property")
local texts = require("unicode.texts")
local way = require("everything.way")

local M = {}

-- How many columns and how many values are offered at once. With more columns, a text field finds the others.
local COLUMNS, VALUES = 12, 10

-- The first columns whose names contain the text. chosen: this one is always included.
local function columns_of(grid, text, chosen)
	--: is(grid, grids.Grid); is(text, String); is(chosen, Optional(Number))
	local out, count = {}, 0 --: is(out, List(Number))
	for i, one in ipairs(grid.table.columns) do
		if i == chosen or grids.name_of(one):lower():find(text:lower(), 1, true) then
			count = count + 1
			if i == chosen or #out < COLUMNS then out[#out + 1] = i end
		end
	end
	return out, count - #out
end
--: is_function(columns_of, { grids.Grid, String, Optional(Number) }, { List(Number), Number })

local function choices_of(grid, text, chosen, others)
	--: is(grid, grids.Grid); is(text, String); is(chosen, Optional(Number)); is(others, String)
	local shown, more = columns_of(grid, text, chosen)
	local out = {} --: is(out, List(choosers.Choice))
	for i, index in ipairs(shown) do
		local column = grid.table.columns[index]
		if column then out[i] = { id = "column " .. index, label = grids.name_of(column), is_on = index == chosen } end
	end
	return { label = more > 0 and "Column (" .. more .. " more: " .. others .. ")" or "Column", is = "one", choices = out }
end
--: is_function(choices_of, { grids.Grid, String, Optional(Number), String }, { choosers.Group })

local function without(text, start)
	--: is(text, String); is(start, String)
	return texts.starts(text, start) and text:sub(#start + 1) or text
end
--: is_function(without, { String, String }, { String })

local function is_value(one, id)
	--: is(one, property.Condition); is(id, String)
	if one.is == "text is" or one.is == "is so" or one.is == "time from before" then return one.name == id end
	return one.is == "number from to" and one.name == id and one.from == one.to
end
--: is_function(is_value, { property.Condition, String }, { Boolean })

function M.new(grid, around)
	--: is(grid, grids.Grid); is(around, way.Around)
	local typed_here = keeping.new(nil)
	local function index_of(id)
		--: is(id, Optional(String))
		for i, one in ipairs(grid.table.columns) do if one.id == id then return i end end
		return nil
	end
	--: is_function(index_of, { Optional(String) }, { Optional(Number) })

	local wanted = typed_here:field("columns", { now_ms = around.now_ms, changed = function() grid.changes:wrote("") end })
	local function sorted_by()
		local first = grid.order[1]
		return first and index_of(first.column), first ~= nil and first.is_descending
	end
	--: is_function(sorted_by, {}, { Optional(Number), Boolean })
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
		local active = grid.active
		return column or active and active.column > 0 and active.column or 1
	end
	--: is_function(filtered, {}, { Number })
	-- Replaces one condition by another; nil: none.
	local function instead(old, new)
		--: is(old, Optional(property.Condition)); is(new, Optional(property.Condition))
		local out, is_in = {}, false --: is(out, List(property.Condition))
		for _, one in ipairs(grid.conditions) do
			if one ~= old then out[#out + 1] = one
			elseif new then out[#out + 1], is_in = new, true end
		end
		if new and not is_in then out[#out + 1] = new end
		grid:only(out)
	end
	--: is_function(instead, { Optional(property.Condition), Optional(property.Condition) }, {})
	local contains = typed_here:field("contains", { now_ms = around.now_ms, changed = function(text)
		local now = text()
		local index = filtered()
		local one = grid.table.columns[index]
		if not one or now == "" and not typed then return end
		-- It stays the column of what is typed, even if another cell becomes active.
		column = index
		local new = now ~= "" and grids.containing(one, now) or nil
		local before = typed
		typed = new
		instead(before, new)
	end })
	local function starts_over()
		typed = nil
		if contains:text() == "" then return end
		contains.on:start_over("")
		contains:touched()
	end
	-- The condition that the values ticked in a column are in: one value, or any of several.
	local function ticked(id)
		--: is(id, String)
		for _, one in ipairs(grid.conditions) do
			if one ~= typed then
				local all = one.is == "any of" and one.conditions or { one } --: is(all, List(property.Condition))
				local is_own = true
				for _, each in ipairs(all) do
					if not (is_value(each, id) or each.is == "not" and each.condition.is == "has" and each.condition.name == id) then is_own = false end
				end
				if is_own then return one, all end
			end
		end
		return nil, {}
	end
	--: is_function(ticked, { String }, { Optional(property.Condition), List(property.Condition) })

	-- The values that can be ticked: those that are, and the most frequent ones. The latter are from before anything was ticked in the column, because after that only the ticked ones are loaded.
	local offered = {} --: is(offered, Map(String, property.Condition))
	local frequent, frequent_of = {}, 0 --: is(frequent, List(property.Condition))
	local function values_of(index)
		--: is(index, Number)
		local out, own = {}, grid.table.columns[index] --: is(out, List(choosers.Choice))
		offered = {}
		if not own then return out end
		local name = grids.name_of(own)
		local function add(condition, is_on)
			--: is(condition, property.Condition); is(is_on, Boolean)
			local says = grid:say(condition)
			if offered[says] then return end
			offered[says] = condition
			local short = condition.is == "not" and "(empty)" or condition.is == "text is" and condition.text or condition.is == "is so" and tostring(condition.is_so) or without(says, name .. " is ")
			out[#out + 1] = { id = "value " .. says, label = short, is_on = is_on }
		end
		--: is_function(add, { property.Condition, Boolean }, {})
		local _, all = ticked(own.id)
		if #all == 0 or frequent_of ~= index then frequent, frequent_of = grid:common(index, VALUES), index end
		local is_on, is_frequent = {}, {} --: is(is_on, Map(String, Boolean)); is(is_frequent, Map(String, Boolean))
		for _, one in ipairs(all) do is_on[grid:say(one)] = true end
		for _, one in ipairs(frequent) do is_frequent[grid:say(one)] = true end
		for _, one in ipairs(all) do if not is_frequent[grid:say(one)] then add(one, true) end end
		for _, one in ipairs(frequent) do add(one, is_on[grid:say(one)] == true) end
		return out
	end
	--: is_function(values_of, { Number }, { List(choosers.Choice) })

	local label_up, label_down = around.label("sort_ascending"), around.label("sort_descending")
	return function()
		grid.changes:read("")
		grid.changes:read("about")
		local by, is_down = sorted_by()
		local sorting = { id = "sort", label = around.label("sort"), field = #grid.table.columns > COLUMNS and wanted or nil, says = function()
			local one = by and grid.table.columns[by]
			return one and grids.name_of(one) .. (is_down and " ↓" or " ↑") or nil
		end, is_kept = function() return false end, clear = by and unsorted or nil, groups = function()
			grid.changes:read("")
			return { choices_of(grid, wanted:text(), by, "type a name"), { label = "", is = "one", choices = { { id = "up", label = label_up, is_on = by ~= nil and not is_down }, { id = "down", label = label_down, is_on = by ~= nil and is_down } } } }
		end, pick = function(id)
			local index = tonumber((id:match("^column (%d+)$")))
			if index then return grid:sort(index, is_down and "down" or "up") end
			local own = by or filtered()
			if id == "up" then grid:sort(own, "up") else grid:sort(own, "down") end
		end } --: is(sorting, choosers.Chooser)
		local conditions = grid.conditions
		local filtering = { id = "filter_rows", label = around.label("filter_rows"), field = contains, says = function()
			if #conditions == 0 then return nil end
			local all, count, total = {}, grid.count, grid.total --: is(all, List(String))
			for i, one in ipairs(conditions) do all[i] = grid:say(one) end
			return (count and (total and count .. " of " .. total or count .. " rows") .. " · " or "") .. table.concat(all, ", ")
		end, is_kept = function() return #conditions > 0 end, clear = #conditions > 0 and function()
			starts_over()
			grid:only({})
		end or nil, groups = function()
			grid.changes:read("")
			local index = filtered()
			local out = { choices_of(grid, "", index, "select a cell there"), { label = "Values", is = "any", choices = values_of(index) } } --: is(out, List(choosers.Group))
			-- What was set in another way, or in another column, can be removed on its own.
			if #conditions > 1 then
				local set = {} --: is(set, List(choosers.Choice))
				for i, one in ipairs(conditions) do set[i] = { id = "set " .. i, label = grid:say(one), is_on = true } end
				out[#out + 1] = { label = "", is = "any", choices = set }
			end
			return out
		end, pick = function(id)
			local index, set = tonumber((id:match("^column (%d+)$"))), tonumber((id:match("^set (%d+)$")))
			if index then
				-- What was typed stays a condition of the column before.
				starts_over()
				column = index
				grid.changes:wrote("")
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
					for _, one in ipairs(all) do if grid:say(one) == says then was_on = true else new[#new + 1] = one end end
					if not was_on then new[#new + 1] = condition end
					local several = { is = "any of", conditions = new } --: is(several, property.Condition)
					instead(before, #new > 1 and several or new[1])
					return
				end
			end
		end } --: is(filtering, choosers.Chooser)
		return { sorting, filtering }
	end
end
--: is_function(M.new, { grids.Grid, way.Around }, { Function({}, { List(choosers.Chooser) }) })

return M
