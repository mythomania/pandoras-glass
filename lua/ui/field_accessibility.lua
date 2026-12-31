-- What a field draws besides its text, for screen readers, as there are no elements for it: folds that can be opened and, if it's compared, removed and added lines.
--
--   changes_said.of(ed, width) -> for controls.Is.inner. ed: a text.editor; width: of the field, in logical pixels
local controls = require("ui.control")
local editor = require("text.editor")
local pieces = require("text.piece_tree")

local M = {}

-- The maximum length of removed text that is announced, in bytes.
local MOST = 1000

local function lines_said(first, count)
	--: is(first, Number); is(count, Number)
	--: returns(String)
	return count == 1 and ("line %d"):format(first) or ("lines %d to %d"):format(first, first + count - 1)
end

function M.list_inner_elements(ed, width)
	--: is(ed, editor.TextEditor); is(width, Number)
	--: returns(List(controls.Inner))
	local out, comparison, parts = {}, ed.comparison, ed.virtualized_layout
	--: is(out, List(controls.Inner))
	if not parts then return out end
	if not comparison then
		local folding = ed.folding
		for _, one in ipairs(folding and folding:list_outermost_folds() or {}) do
			local is = { role = "button", name = (one.hidden_line_count == 1 and "1 folded line" or ("%d folded lines"):format(one.hidden_line_count)) .. ", " .. lines_said(parts:get_line_number(one.start_byte), one.hidden_line_count),
				press = function() if folding then folding:unfold(one.start_byte - 1) end end } --: is(is, controls.ControlProperties)
			out[#out + 1] = { key = ("fold %d"):format(one.start_byte), is = is, box = nil }
		end
		return out
	end
	local boxes, seen = {}, parts.viewport_layout
	--: is(boxes, Map(String, controls.InnerBox))
	local top, bottom = seen.start_y, seen.start_y + seen.height
	for _, placed in ipairs(parts:list_rows_between(top, bottom)) do boxes[placed.row.name] = { x = 0, y = placed.y, w = width, h = placed.row.height } end
	for _, one in ipairs(ed:list_removed_blocks_between(top, bottom)) do boxes[("%d %d"):format(one.region.before_start_byte, one.region.before_end_byte)] = { x = 0, y = one.y, w = width, h = one.height } end
	local content, regions, next_region = comparison.compared_content, comparison.regions, 1
	local function add_regions(upto)
		--: is(upto, Number)
		--: returns()
		local one = regions[next_region]
		while one and one.after_start_byte < upto do
			local line = parts:get_line_number(one.after_start_byte)
			local key = ("%d %d"):format(one.before_start_byte, one.before_end_byte)
			if one.before_end_byte > one.before_start_byte then
				local text = comparison:get_base_text(one)
				if #text > MOST then text = text:sub(1, MOST):gsub("[\192-\255][\128-\191]*$", "") .. "…" end
				local is = { role = "deletion", name = ("Removed before line %d: %s"):format(line, text) } --: is(is, controls.ControlProperties)
				out[#out + 1] = { key = "removed " .. key, is = is, box = boxes[key] }
			end
			if one.after_end_byte > one.after_start_byte then
				local last = pieces.get_text_range(content, one.after_end_byte - 1, one.after_end_byte) == "\n" and one.after_end_byte - 1 or one.after_end_byte
				local is = { role = "insertion", name = "Added " .. lines_said(line, parts:get_line_number(last) - line + 1) } --: is(is, controls.ControlProperties)
				out[#out + 1] = { key = "added " .. key, is = is, box = nil }
			end
			next_region = next_region + 1
			one = regions[next_region]
		end
	end
	for _, row in ipairs(parts.rows) do
		local count = tonumber(row.name:match("^fold (%d+)") or 0) or 0
		if count > 0 then
			add_regions(row.start_byte)
			local is = { role = "button", name = (count == 1 and "1 unchanged line" or ("%d unchanged lines"):format(count)) .. ", " .. lines_said(parts:get_line_number(row.start_byte), count),
				press = function() comparison:show_unchanged_run(row.start_byte) end }
			--: is(is, controls.ControlProperties)
			out[#out + 1] = { key = row.name, is = is, box = boxes[row.name] }
		end
	end
	add_regions(math.huge)
	return out
end

return M
