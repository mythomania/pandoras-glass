local controls = require("ui.control")
local editor = require("text.editor")
local piece_tree = require("text.piece_tree")

local M = {}

-- The maximum length of removed text that is announced.
local MAX_ANNOUNCED_BYTES = 1000

local function format_line_range(first_line_number, line_count)
	--: is(first_line_number, Number); is(line_count, Number)
	--: returns(String)
	return line_count == 1 and ("line %d"):format(first_line_number) or ("lines %d to %d"):format(first_line_number, first_line_number + line_count - 1)
end

-- Returns what a text field draws in addition to its text, for screen readers: folds that can be opened, and during a comparison removed
-- and added lines. For ControlProperties.list_inner_controls. width: that of the field in logical pixels.
function M.list_inner_controls(text_editor, width)
	--: is(text_editor, editor.TextEditor); is(width, Number)
	--: returns(List(controls.InnerControl))
	local inner_controls, comparison, parts = {}, text_editor.comparison, text_editor.virtualized_layout
	--: is(inner_controls, List(controls.InnerControl))
	if not parts then return inner_controls end
	if not comparison then
		local folding = text_editor.folding
		for _, fold in ipairs(folding and folding:list_outermost_folds() or {}) do
			local control = { role = "button", name = (fold.hidden_line_count == 1 and "1 folded line" or ("%d folded lines"):format(fold.hidden_line_count)) .. ", " .. format_line_range(parts:get_line_number(fold.start_byte), fold.hidden_line_count),
				press = function() if folding then folding:unfold(fold.start_byte - 1) end end } --: is(control, controls.ControlProperties)
			inner_controls[#inner_controls + 1] = { key = ("fold %d"):format(fold.start_byte), control = control, box = nil }
		end
		return inner_controls
	end
	local boxes, layout = {}, parts.viewport_layout
	--: is(boxes, Map(String, controls.InnerBox))
	local top, bottom = layout.start_y, layout.start_y + layout.height
	for _, placed in ipairs(parts:list_rows_between(top, bottom)) do boxes[placed.row.name] = { x = 0, y = placed.y, width = width, height = placed.row.height } end
	for _, block in ipairs(text_editor:list_removed_blocks_between(top, bottom)) do boxes[("%d %d"):format(block.region.before_start_byte, block.region.before_end_byte)] = { x = 0, y = block.y, width = width, height = block.height } end
	local content, regions, next_region = comparison.compared_content, comparison.regions, 1
	local function add_regions(upto)
		--: is(upto, Number)
		--: returns()
		local region = regions[next_region]
		while region and region.after_start_byte < upto do
			local line = parts:get_line_number(region.after_start_byte)
			local key = ("%d %d"):format(region.before_start_byte, region.before_end_byte)
			if region.before_end_byte > region.before_start_byte then
				local text = comparison:get_base_text(region)
				if #text > MAX_ANNOUNCED_BYTES then text = text:sub(1, MAX_ANNOUNCED_BYTES):gsub("[\192-\255][\128-\191]*$", "") .. "…" end
				local control = { role = "deletion", name = ("Removed before line %d: %s"):format(line, text) } --: is(control, controls.ControlProperties)
				inner_controls[#inner_controls + 1] = { key = "removed " .. key, control = control, box = boxes[key] }
			end
			if region.after_end_byte > region.after_start_byte then
				local end_byte = piece_tree.get_text_range(content, region.after_end_byte - 1, region.after_end_byte) == "\n" and region.after_end_byte - 1 or region.after_end_byte
				local control = { role = "insertion", name = "Added " .. format_line_range(line, parts:get_line_number(end_byte) - line + 1) } --: is(control, controls.ControlProperties)
				inner_controls[#inner_controls + 1] = { key = "added " .. key, control = control, box = nil }
			end
			next_region = next_region + 1
			region = regions[next_region]
		end
	end
	for _, row in ipairs(parts.rows) do
		local count = tonumber(row.name:match("^fold (%d+)") or 0) or 0
		if count > 0 then
			add_regions(row.start_byte)
			local control = { role = "button", name = (count == 1 and "1 unchanged line" or ("%d unchanged lines"):format(count)) .. ", " .. format_line_range(parts:get_line_number(row.start_byte), count),
				press = function() comparison:show_unchanged_run(row.start_byte) end }
			--: is(control, controls.ControlProperties)
			inner_controls[#inner_controls + 1] = { key = row.name, control = control, box = boxes[row.name] }
		end
	end
	add_regions(math.huge)
	return inner_controls
end

return M
