-- The actions for a grid (ui.grid), whatever its table comes from.
--
--   grid_actions.add(out, grid, shown, around): adds the available actions to the list: sorting, filtering, copying, and for editable tables pasting, editing cells, adding and deleting rows
--   grid_actions.label(id, grid) -> a more specific label for one of them, or nil for the usual one
local grid_shown = require("ui.grid_shown")
local grids = require("ui.grid")
local invoking = require("actions.action")
local property = require("search.property")
local way = require("pdog.viewer")

local M = {}

function M.label(id, grid)
	--: is(id, String); is(grid, grids.Grid)
	--: returns(Optional(String))
	if not grid.active_cell then return nil end
	local name = "“" .. grid:get_status().column_label .. "”"
	if id == "sort_up" then return "Sort ascending by " .. name elseif id == "sort_down" then return "Sort descending by " .. name
	elseif id == "filter_by" then return "Filter by " .. name .. "…" end
	return nil
end

function M.add_grid_actions(out, grid, shown, around)
	--: is(out, List(invoking.Action)); is(grid, grids.Grid); is(shown, grid_shown.GridView); is(around, way.ViewerContext)
	--: returns()
	local function add(id, run)
		--: is(id, String); is(run, Function({}, {}))
		--: returns()
		out[#out + 1] = { id = id, required_parameters = {}, run = function(_, context)
			run()
			context.finish()
		end }
	end
	local table_, active = grid.table, grid.active_cell
	local column = active and table_.columns[active.column]
	if #grid.order > 0 then add("sort_none", function()
		local order = {}
		--: is(order, List(String))
		for _, one in ipairs(grid.order) do order[#order + 1] = one.column end
		for _, id in ipairs(order) do for i, one in ipairs(table_.columns) do if one.id == id then grid:sort(i, nil) end end end
	end) end
	if #grid.conditions > 0 then add("filter_none", function() grid:set_filter_conditions({}) end) end
	if not active or not column then return end
	local index = active.column
	local function only_also(condition)
		--: is(condition, property.Condition)
		--: returns()
		local conditions = {}
		--: is(conditions, List(property.Condition))
		for i, one in ipairs(grid.conditions) do conditions[i] = one end
		conditions[#conditions + 1] = condition
		grid:set_filter_conditions(conditions)
	end
	add("sort_up", function() grid:sort(index, "up") end)
	add("sort_down", function() grid:sort(index, "down") end)
	local same = grid:condition_from_active_cell()
	if same then add("filter_same", function() only_also(same) end) end
	out[#out + 1] = { id = "filter_by", required_parameters = { { name = "text", value_type = "text" } }, run = function(given, context)
		local text = given.text
		if type(text) == "string" and text ~= "" then only_also(grids.create_contains_condition(column, text)) end
		context.finish()
	end }
	add("fit_width", function() grid:set_column_width(index, nil) end)
	add("copy_cells", function()
		local offered = shown:create_selection_data_source(false)
		if offered then
			around.copy(offered)
			around.show_message("Copied")
		end
	end)
	local begin = around.begin_edit
	if not grid.can_change and (not grid.grid_options.table_writer or not begin) then return end
	-- Each turns on editing, so that they're found without it.
	local function add_change(id, run)
		--: is(id, String); is(run, Function({}, {}))
		--: returns()
		add(id, function()
			if not grid.can_change and begin then begin() end
			run()
		end)
	end
	add_change("paste_cells", function()
		around.copied(function(given) if given then shown:paste_data(given) else around.show_message("The clipboard is empty.") end end)
	end)
	add_change("edit_cell", function() grid:begin_cell_edit(nil) end)
	if table_.adds then add_change("add_row", function() grid:add_row() end) end
	if table_.removes then add_change("remove_rows", function() grid:remove_rows() end) end
end

return M
