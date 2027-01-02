-- Shows a text (pdog.open_text).
--
--   text(coloring, help) -> a Way. coloring: as for open_text.open. help(around, field): gives the field of a text that was opened its help; nil: there is none
local changes = require("object_store.change_tracking")
local fields = require("ui.text_field")
local open_text = require("pdog.open_text")
local text_files = require("pdog.text_files")
local texts = require("unicode.text_operations")
local way = require("pdog.viewer")

-- Logical pixels. LETTERS: the approximate number of letters per line at that width.
local WIDE, LEAST_HIGH, MOST_HIGH, LETTERS, AROUND = 520, 96, 640, 62, 40
-- Code: as wide as nearly all of its lines, from LEAST_LETTERS to MOST_LETTERS. LETTER: the width of one in a fixed-width font, in heights of the font. BESIDE: the line numbers and the edges.
local LEAST_LETTERS, MOST_LETTERS, NEARLY_ALL, LETTER, BESIDE, CODE_HIGH = 60, 110, 0.95, 0.602, 96, 760
local SMALL_LETTERS = 220
-- The number of bytes from which its height is estimated.
local BEGINS = 65536
-- The additional height while an error message is visible.
local TROUBLE = 96

-- place: pdog.caret_description, where the program knows the caret.
return function(coloring, help, place)
	--: is(coloring, open_text.Coloring); is(help, Optional(Function({ way.ViewerContext, fields.Field }, {})))
	--: is(place, Optional(Function({ way.ViewerContext, fields.Field }, { Optional(String), Boolean })))
	local function small(begins, _, _, told)
		--: is(begins, String)
		--: is(told, Function({ Optional(way.Thumbnail) }, {}))
		--: returns()
		local id = text_files.recognized(begins, coloring.language, way.BEGINS)
		if begins == "" or not id then return told(nil) end
		local text = text_files.whole_letters(text_files.decoded(begins, id), way.BEGINS)
		local short = texts.first_code_points(text, SMALL_LETTERS)
		told({ text = short == text and text or short .. "…" })
	end
	local function open(around, told)
		--: is(around, way.ViewerContext)
		--: is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		open_text.open(around, coloring, nil, function(text)
			if not text then return told(nil) end
			local scale, noted, field = 1, changes.create_change_log(), text.field
			local kept_scale = text.saved.scale
			if type(kept_scale) == "number" then scale = kept_scale end
			local lines, letters, sizes = 0, LETTERS, {} --: is(sizes, List(Number))
			local begins = field.edited_text:get_text_range(0, BEGINS) .. "\n"
			if field.code_options then
				for line in begins:gmatch("(.-)\n") do sizes[#sizes + 1] = texts.utf8_byte_count((line:gsub("\t", "    "))) end
				table.sort(sizes)
				letters = math.max(LEAST_LETTERS, math.min(MOST_LETTERS, sizes[math.ceil(#sizes * NEARLY_ALL)] or 0))
			end
			for line in begins:gmatch("(.-)\n") do
				lines = lines + math.max(1, math.ceil(texts.utf8_byte_count(line) / letters))
				if lines > 40 then break end
			end
			if help then help(around, field) end
			field:request_focus()
			told({ page = function()
				noted:record_read("scale")
				return text.page(around.get_theme("text", around.resource).text(scale), {})
			end, size = function()
				local size = around.person.get_text_style(16).size
				local high = lines * size * 1.5 + AROUND + (text.is_troubled() and TROUBLE or 0)
				return field.code_options and math.ceil(letters * LETTER * size) + BESIDE or WIDE, math.floor(math.max(LEAST_HIGH, math.min(field.code_options and CODE_HIGH or MOST_HIGH, high)))
			end, close = text.close, closing = text.closing, is_shared = text.is_shared, unsaved = text.unsaved, given = text.tell_unsaved_text_content, tools = text.tools, begins_editing = around.is_draft, notes = place and function()
				local tells = place --: is(tells, Function({ way.ViewerContext, fields.Field }, { Optional(String), Boolean }))
				return tells(around, field)
			end or nil, serialize_state = function() return text.out({ scale = scale }) end, actions = text.actions, history = text.history, zoom = function(by)
				scale = by and math.max(0.5, math.min(4, scale * by)) or 1
				noted:record_change("scale")
				around.on_state_changed()
			end, is_paper = true, text = function() return field end, check_for_changes = text.looked, reload = text.reload })
		end)
	end
	local own = { id = "text", supported_type_name = "files.file.File", open = open, create_thumbnail = small } --: is(own, way.Viewer)
	return own
end
