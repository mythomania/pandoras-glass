-- The actions for a grid (ui.grid), whatever its table comes from.
--
--   grid_actions.add(out, grid, shown, around): adds the available actions to the list: sorting, filtering, copying, and for editable tables pasting, editing cells, adding and deleting rows
--   grid_actions.label(id, grid) -> a more specific label for one of them, or nil for the usual one
local grid_shown = require("ui.grid_shown")
local grids = require("ui.grid")
local invoking = require("actions.invoking")
local property = require("finding.property")
local way = require("everything.way")

local M = {}

function M.label(id, grid)
	--: is(id, String); is(grid, grids.Grid)
	if not grid.active then return nil end
	local name = "“" .. grid:about().column .. "”"
	if id == "sort_up" then return "Sort ascending by " .. name elseif id == "sort_down" then return "Sort descending by " .. name
	elseif id == "filter_by" then return "Filter by " .. name .. "…" end
	return nil
end
--: is_function(M.label, { String, grids.Grid }, { Optional(String) })

function M.add(out, grid, shown, around)
	--: is(out, List(invoking.Action)); is(grid, grids.Grid); is(shown, grid_shown.Shown); is(around, way.Around)
	local function add(id, run)
		--: is(id, String); is(run, Function({}, {}))
		out[#out + 1] = { id = id, needs = {}, run = function(_, context)
			run()
			context.finish()
		end }
	end
	--: is_function(add, { String, Function({}, {}) }, {})
	local table_, active = grid.table, grid.active
	local column = active and table_.columns[active.column]
	if #grid.order > 0 then add("sort_none", function()
		local order = {}
		--: is(order, List(String))
		for _, one in ipairs(grid.order) do order[#order + 1] = one.column end
		for _, id in ipairs(order) do for i, one in ipairs(table_.columns) do if one.id == id then grid:sort(i, nil) end end end
	end) end
	if #grid.conditions > 0 then add("filter_none", function() grid:only({}) end) end
	if not active or not column then return end
	local index = active.column
	local function only_also(condition)
		--: is(condition, property.Condition)
		local conditions = {}
		--: is(conditions, List(property.Condition))
		for i, one in ipairs(grid.conditions) do conditions[i] = one end
		conditions[#conditions + 1] = condition
		grid:only(conditions)
	end
	--: is_function(only_also, { property.Condition }, {})
	add("sort_up", function() grid:sort(index, "up") end)
	add("sort_down", function() grid:sort(index, "down") end)
	local same = grid:same()
	if same then add("filter_same", function() only_also(same) end) end
	out[#out + 1] = { id = "filter_by", needs = { { name = "text", wants = "text" } }, run = function(given, context)
		local text = given.text
		if type(text) == "string" and text ~= "" then only_also(grids.containing(column, text)) end
		context.finish()
	end }
	add("fit_width", function() grid:wide(index, nil) end)
	add("copy_cells", function()
		local offered = shown:offered(false)
		if offered then
			around.copy(offered)
			around.say("Copied")
		end
	end)
	local begin = around.begin_edit
	if not grid.can_change and (not grid.o.writes or not begin) then return end
	-- Each turns on editing, so that they're found without it.
	local function add_change(id, run)
		--: is(id, String); is(run, Function({}, {}))
		add(id, function()
			if not grid.can_change and begin then begin() end
			run()
		end)
	end
	--: is_function(add_change, { String, Function({}, {}) }, {})
	add_change("paste_cells", function()
		around.copied(function(given) if given then shown:take(given) else around.say("The clipboard is empty.") end end)
	end)
	add_change("edit_cell", function() grid:begin(nil) end)
	if table_.adds then add_change("add_row", function() grid:add_row() end) end
	if table_.removes then add_change("remove_rows", function() grid:remove_rows() end) end
end
--: is_function(M.add, { List(invoking.Action), grids.Grid, grid_shown.Shown, way.Around }, {})

return M
