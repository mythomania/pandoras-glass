-- What a field draws besides its text, for screen readers, as there are no elements for it: folds that can be opened and, if it's compared, removed and added lines.
--
--   changes_said.of(ed, width) -> for controls.Is.inner. ed: a text.editor; width: of the field, in logical pixels
local controls = require("ui.control")
local editor = require("text.editor")
local pieces = require("text.pieces")

local M = {}

-- The maximum length of removed text that is announced, in bytes.
local MOST = 1000

local function lines_said(first, count)
	--: is(first, Number); is(count, Number)
	return count == 1 and ("line %d"):format(first) or ("lines %d to %d"):format(first, first + count - 1)
end
--: is_function(lines_said, { Number, Number }, { String })

function M.of(ed, width)
	--: is(ed, editor.Editor); is(width, Number)
	local out, comparison, parts = {}, ed.comparison, ed.parts
	--: is(out, List(controls.Inner))
	if not parts then return out end
	if not comparison then
		local folding = ed.folding
		for _, one in ipairs(folding and folding:folds() or {}) do
			local is = { role = "button", name = (one.lines == 1 and "1 folded line" or ("%d folded lines"):format(one.lines)) .. ", " .. lines_said(parts:line_number(one.from), one.lines),
				press = function() if folding then folding:unfold(one.from - 1) end end } --: is(is, controls.Is)
			out[#out + 1] = { key = ("fold %d"):format(one.from), is = is, box = nil }
		end
		return out
	end
	local boxes, seen = {}, parts.seen
	--: is(boxes, Map(String, controls.InnerBox))
	local top, bottom = seen.from_y, seen.from_y + seen.height
	for _, placed in ipairs(parts:rows_between(top, bottom)) do boxes[placed.row.name] = { x = 0, y = placed.y, w = width, h = placed.row.height } end
	for _, one in ipairs(ed:removed_between(top, bottom)) do boxes[("%d %d"):format(one.region.from_before, one.region.to_before)] = { x = 0, y = one.y, w = width, h = one.h } end
	local content, regions, next_region = comparison.after, comparison.regions, 1
	local function add_regions(upto)
		--: is(upto, Number)
		local one = regions[next_region]
		while one and one.from_after < upto do
			local line = parts:line_number(one.from_after)
			local key = ("%d %d"):format(one.from_before, one.to_before)
			if one.to_before > one.from_before then
				local text = comparison:base_text(one)
				if #text > MOST then text = text:sub(1, MOST):gsub("[\192-\255][\128-\191]*$", "") .. "…" end
				local is = { role = "deletion", name = ("Removed before line %d: %s"):format(line, text) } --: is(is, controls.Is)
				out[#out + 1] = { key = "removed " .. key, is = is, box = boxes[key] }
			end
			if one.to_after > one.from_after then
				local last = pieces.between(content, one.to_after - 1, one.to_after) == "\n" and one.to_after - 1 or one.to_after
				local is = { role = "insertion", name = "Added " .. lines_said(line, parts:line_number(last) - line + 1) } --: is(is, controls.Is)
				out[#out + 1] = { key = "added " .. key, is = is, box = nil }
			end
			next_region = next_region + 1
			one = regions[next_region]
		end
	end
	for _, row in ipairs(parts.rows) do
		local count = tonumber(row.name:match("^fold (%d+)") or 0) or 0
		if count > 0 then
			add_regions(row.from)
			local is = { role = "button", name = (count == 1 and "1 unchanged line" or ("%d unchanged lines"):format(count)) .. ", " .. lines_said(parts:line_number(row.from), count),
				press = function() comparison:unfold(row.from) end }
			--: is(is, controls.Is)
			out[#out + 1] = { key = row.name, is = is, box = boxes[row.name] }
		end
	end
	add_regions(math.huge)
	return out
end
--: is_function(M.of, { editor.Editor, Number }, { List(controls.Inner) })

return M
