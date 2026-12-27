-- Drawing over a picture: the tools (drawings.tools) with a board as large as is needed, and what is seen of it (boards.drawn).
--
--   on_picture.new(options) -> a drawing.Drawing. Options: those of the tools that are its own matter, and
--     items(), edit(edits, text): what is drawn over it now, and how that is changed: it has to be in items() afterwards. style: of letters, as boards.drawn has it. now_ms
--     copy, copied: of everything.way's Around, for the clipboard
--   Drawing: tools: Tools as in everything.way. over(w, h): what is seen over a plane of this size, for ui.things' Plane
--     resize, choosers, out: as drawings.tools has them. is_drawing(): whether one of the tools is in use; is_selecting(): the one for selecting. is_selected(): whether something is. select_all(), duplicate(). boxes(): where the items are, in units of the plane
--     clipboard: drawings.clipboard's, for what is selected. Of what another program gives, only text becomes an item
--   on_picture.COLORS, SOURCES: how boards.painting draws it: the colors are those of the items, whatever is behind them, and there is nothing of other files
local color_choosers = require("ui.color_chooser")
local boards = require("boards.board")
local clipboards = require("drawings.clipboard")
local display = require("draw.list")
local drawings = require("drawings.drawing")
local drawn = require("boards.drawn")
local elements = require("ui.elements")
local json = require("web.json")
local layouts = require("text.layout")
local paints = require("draw.paint")
local painting = require("boards.painting")
local planes = require("ui.plane")
local selections = require("window.selections")
local tools = require("drawings.tools")

local M = {}

--: local Item = boards.Item
--: Options = { plane = planes.Plane, origin = Function({}, { Number, Number }), items = Function({}, { List(Item) }), edit = Function({ List(boards.Edit), String }, {}), drag_of = Function({ String }, { Optional(String) }), new_id = Function({}, { String }), style = Function({ Number }, { layouts.Wanted }), now_ms = Function({}, { Number }), size = Number,
--:   say = Function({ String }, {}), palette = List(color_choosers.Named), ask = drawings.Ask, color_dialog = Optional(color_choosers.Dialog), pick_color = Optional(color_choosers.Pick), saved = Optional(json.Json), copy = Function({ selections.Offered }, {}), copied = Function({ selections.Hear }, {}) }

local BLACK, WHITE, ACCENT = 0xff000000, 0xffffffff, 0xff2f6fe0

M.COLORS = { ink = BLACK, pale = 0xff808080, line = 0xff808080, raised = WHITE, is_dark = false }
--: is(M.COLORS, painting.Colors)
local NOT_HERE = { name = "", image = nil, text = nil, why = nil } --: is(NOT_HERE, painting.There)
M.SOURCES = { picture = function() return nil, "" end, file = function() return NOT_HERE end }
--: is(M.SOURCES, painting.Sources)
local LOOK = { back = nil, colors = M.COLORS, halo = nil, sources = M.SOURCES } --: is(LOOK, drawn.Look)

function M.new(o)
	--: is(o, Options)
	local version, units = 0, 1
	-- The same one as long as nothing changes, as what is known about it is kept by it.
	local board = drawings.board(o.items())
	local function now()
		local items = o.items()
		if board.items ~= items then
			board = drawings.board(items)
			version = version + 1
		end
		return board
	end
	--: is_function(now, {}, { boards.Board })
	local painter = drawn.new(o.style, o.now_ms)
	local first_color = o.palette[1]
	local all = tools.new({ plane = o.plane, origin = o.origin, board = now, edit = o.edit, changed = function() version = version + 1 end, drag_of = o.drag_of, new_id = o.new_id, only = nil, is_always = false, measure = function(text, size) return painter.measure(text, size) end, color = first_color and first_color.color or BLACK, size = o.size,
		letters = drawings.LETTERS, is_free = false, palette = o.palette, ask = o.ask, say = o.say, open = function() end, color_dialog = o.color_dialog, pick_color = o.pick_color, saved = o.saved })
	-- The part of the board that was drawn last.
	local seen_last = nil --: is(seen_last, Optional(painting.Box))
	local function draw(list, w, h, seen)
		--: is(list, display.DisplayList); is(w, Number); is(h, Number); is(seen, Optional(planes.Area))
		local x, y = o.origin()
		local scale = w / units
		seen_last = seen and { x = x + seen.x / scale, y = y + seen.y / scale, w = seen.w / scale, h = seen.h / scale } or { x = x, y = y, w = units, h = h / scale }
		local shown, moved = all.shown()
		if not shown then return end
		local area = { x = x, y = y, w = units, h = h / scale } --: is(area, painting.Box)
		-- All at once: there is little of it.
		local is_whole = painter.draw(list, shown, x, y, scale, area, LOOK, moved)
		if not is_whole then
			while not is_whole do is_whole = painter.go_on() end
			painter.draw(list, shown, x, y, scale, area, LOOK, moved)
		end
		all.draw(list, scale, ACCENT, WHITE)
	end
	--: is_function(draw, { display.DisplayList, Number, Number, Optional(planes.Area) }, {})
	local function draws(list, w, h, _, status)
		local seen = status.seen
		draw(list, w, h, seen and { x = seen.x, y = seen.y, w = seen.w, h = seen.h } or nil)
	end
	--: is(draws, elements.Draw)
	local clipboard = clipboards.new({ board = now, seen = function() return seen_last end, lift = all.hands.lift, remove = all.hands.remove, paste = all.paste, text_item = all.text_item, measure = function(text, size) return painter.measure(text, size) end,
		copy = o.copy, copied = o.copied, say = o.say, take = nil, path_on = nil })
	return { clipboard = clipboard, tools = all.tools, resize = all.resize, choosers = all.choosers, out = all.out, over = function(w)
		units = w
		all.in_use()
		now()
		return { draw = draws, version = version }
	end, is_drawing = function() return all.in_use() ~= nil end, is_selecting = function() return all.in_use() == "draw_select" end, is_selected = function() return all.hands.chosen()[1] ~= nil end, select_all = all.hands.choose_all, duplicate = all.hands.duplicate, hold = function(id, is_down, input) return not (is_down and all.in_use() == nil) and all.hands.hold(id, is_down, input) end, boxes = function()
		local x, y = o.origin()
		local out = {} --: is(out, List(planes.Area))
		for _, one in ipairs(now().items) do
			local box, line = painting.around(drawings.board({ one })), (one.look.line_width or 0) / 2
			if box then out[#out + 1] = { x = box.x - x - line, y = box.y - y - line, w = box.w + 2 * line, h = box.h + 2 * line } end
		end
		return out
	end }
end
--: is_function(M.new, { Options }, { drawings.Drawing })

return M
