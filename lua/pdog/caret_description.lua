-- Where the caret is in a text and how much is selected, for people: "Line 8, column 3", "3 lines, 45 characters selected".
local fields = require("ui.text_field")
local pieces = require("text.piece_tree")
local texts = require("unicode.text_operations")
local way = require("pdog.viewer")

-- Larger selections and longer lines aren't counted letter by letter (bytes).
local MOST = 1000000

local function counted(count, one, many)
	--: is(count, Number); is(one, String); is(many, String)
	--: returns(String)
	return ("%d %s"):format(count, count == 1 and one or many)
end

-- nil if it isn't to be shown, such as the place of a caret that nobody sees while the text is only read; and whether it's to be there all the time.
return function(around, field)
	--: is(around, way.ViewerContext); is(field, fields.Field)
	local set = around.get_theme("text", around.resource).editor
	local wanted, stays = set.cursor_position.value, set.cursor_position_always_visible.value
	if wanted == false or wanted == nil and not field.code_options then return nil, false end
	field:get_edit_revision()
	local on, content, letters, from, to = field.edited_text, field.edited_text.content, 0, math.huge, 0 --: is(letters, Optional(Number))
	for _, one in ipairs(on.selected) do
		local a, b = math.min(one.anchor, one.caret), math.max(one.anchor, one.caret)
		from, to = math.min(from, a), math.max(to, b)
		if letters then letters = b - a <= MOST and letters + texts.utf8_byte_count(pieces.get_text_range(content, a, b)) or nil end
	end
	local function line_of(at)
		--: is(at, Number)
		--: returns(Number)
		return (pieces.get_measured_values_before(content, at, pieces.line_and_utf16_measure)[1] or 0) + 1
	end
	local count = #on.selected
	if letters == 0 then
		if not field:is_editable() then return nil, false end
		if count > 1 then return count .. " carets", stays end
		local line = line_of(on.caret)
		local start = pieces.get_line_start(content, line)
		return on.caret - start <= MOST and ("Line %d, column %d"):format(line, texts.utf8_byte_count(pieces.get_text_range(content, start, on.caret)) + 1) or ("Line %d"):format(line), stays
	end
	local out = {} --: is(out, List(String))
	if count > 1 then out[1] = counted(count, "selection", "selections")
	else
		local lines = line_of(to) - line_of(from) + 1
		if lines > 1 then out[1] = counted(lines, "line", "lines") end
	end
	if letters then out[#out + 1] = counted(letters, "character", "characters") end
	return table.concat(out, ", ") .. " selected", stays
end
