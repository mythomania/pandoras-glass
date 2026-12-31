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
	--: is(text_editor, editor.Editor); is(width, Number)
	--: returns(List(controls.InnerControl))
	local inner_controls, comparison, parts = {}, text_editor.comparison, text_editor.virtualized_layout
	--: is(inner_controls, List(controls.InnerControl))
	if not parts then return inner_controls end
	if not comparison then
		local folding = text_editor.folding
		for _, fold in ipairs(folding and folding:folds() or {}) do
			local control = { role = "button", name = (fold.lines == 1 and "1 folded line" or ("%d folded lines"):format(fold.lines)) .. ", " .. format_line_range(parts:line_number(fold.start_byte), fold.lines),
				press = function() if folding then folding:unfold(fold.start_byte - 1) end end } --: is(control, controls.ControlProperties)
			inner_controls[#inner_controls + 1] = { key = ("fold %d"):format(fold.start_byte), control = control, box = nil }
		end
		return inner_controls
	end
	local boxes, layout = {}, parts.viewport_layout
	--: is(boxes, Map(String, controls.InnerBox))
	local top, bottom = layout.from_y, layout.from_y + layout.height
	for _, placed in ipairs(parts:rows_between(top, bottom)) do boxes[placed.row.name] = { x = 0, y = placed.y, width = width, height = placed.row.height } end
	for _, block in ipairs(text_editor:removed_between(top, bottom)) do boxes[("%d %d"):format(block.region.from_before, block.region.before_end_byte)] = { x = 0, y = block.y, width = width, height = block.h } end
	local content, regions, next_region = comparison.compared_content, comparison.regions, 1
	local function add_regions(upto)
		--: is(upto, Number)
		--: returns()
		local region = regions[next_region]
		while region and region.from_after < upto do
			local line = parts:line_number(region.from_after)
			local key = ("%d %d"):format(region.from_before, region.before_end_byte)
			if region.before_end_byte > region.from_before then
				local text = comparison:base_text(region)
				if #text > MAX_ANNOUNCED_BYTES then text = text:sub(1, MAX_ANNOUNCED_BYTES):gsub("[\192-\255][\128-\191]*$", "") .. "…" end
				local control = { role = "deletion", name = ("Removed before line %d: %s"):format(line, text) } --: is(control, controls.ControlProperties)
				inner_controls[#inner_controls + 1] = { key = "removed " .. key, control = control, box = boxes[key] }
			end
			if region.after_end_byte > region.from_after then
				local end_byte = piece_tree.get_text_range(content, region.after_end_byte - 1, region.after_end_byte) == "\n" and region.after_end_byte - 1 or region.after_end_byte
				local control = { role = "insertion", name = "Added " .. format_line_range(line, parts:line_number(end_byte) - line + 1) } --: is(control, controls.ControlProperties)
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
			local control = { role = "button", name = (count == 1 and "1 unchanged line" or ("%d unchanged lines"):format(count)) .. ", " .. format_line_range(parts:line_number(row.start_byte), count),
				press = function() comparison:unfold(row.start_byte) end }
			--: is(control, controls.ControlProperties)
			inner_controls[#inner_controls + 1] = { key = row.name, control = control, box = boxes[row.name] }
		end
	end
	add_regions(math.huge)
	return inner_controls
end

return M
