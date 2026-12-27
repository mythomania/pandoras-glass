-- The beginning of a document as it is formatted, for tiles of folders and other previews.
--
--   previews.small(tools, document) -> a Small of everything.way. tools: of results
-- It's still: nothing in it reacts to the pointer or the keyboard. Pictures are only their description, and code has one color.

local bars = require("ui.bar")
local documents = require("documents.document")
local elements = require("ui.elements")
local layouts = require("text.layout")
local page_fonts = require("pages.fonts")
local from_document = require("pages.from_document")
local results = require("results")
local shown = require("ui.shown")
local viewings = require("pages.viewing")
local way = require("everything.way")

local M = {}

local Preview = {}
Preview.__index = Preview

local MOST_BLOCKS, TEXT = 12, 16
-- Around the page, in heights of its text.
local AROUND = 0.8
local GENERAL, FIXED, FORMULAS = "sans-serif", "monospace", "math"

local function css(color)
	--: is(color, Number)
	return ("#%06x%02x"):format(color % 2 ^ 24, math.floor(color / 2 ^ 24) % 256)
end

-- Its first blocks, which are all that is kept of it.
local function shortened(document)
	--: is(document, documents.Document)
	local blocks = {} --: is(blocks, List(documents.Block))
	for i = 1, math.min(MOST_BLOCKS, #document.blocks) do blocks[i] = document.blocks[i] end
	local own = { format = document.format, content = "", title = document.title, author_names = {}, blocks = blocks, change = nil, suggest = nil, read_picture = nil, find_in_source = nil, leads_to = nil } --: is(own, documents.Document)
	return own
end
--: is_function(shortened, { documents.Document }, { documents.Document })

local function new(tools, document, o)
	--: is(tools, results.Tools); is(document, documents.Document); is(o, way.Drawing)
	local person = o.person
	local function style_of(letters)
		--: is(letters, String)
		local lettered = person.lettered
		return letters ~= GENERAL and lettered and lettered(TEXT, letters == FIXED and "fixed" or letters) or person.style(TEXT)
	end
	--: is_function(style_of, { String }, { layouts.Wanted })
	local function look()
		local now = o.seen().document
		local ink, pale, raised = css(now.ink), css(now.pale), css(now.raised)
		return { text = ink, faint = pale, back = "transparent", raised = raised, line = css(now.line), accent = css(now.accent), text_px = o.size,
			fixed_part = 0.9 * style_of(FIXED).size / style_of(GENERAL).size, families = GENERAL, fixed_families = FIXED, word = ink, number = ink, comment = pale, name = ink, added = ink, removed = ink, marked = raised }
	end
	--: is_function(look, {}, { from_document.Look })
	local function image(_, told) return results.later(tools, told, results.failed("Previews have no pictures.")) end
	--: is(image, viewings.ReadPicture)
	local viewing = viewings.new({ fonts = page_fonts.of_lists(function(families) return style_of(families[1] or GENERAL).fonts end), math_families = { FORMULAS }, look = look, is_dark = function() return false end, image = image, is_clear = true,
		colored = function() return nil end, instead = function() return nil end, follow = function() end })
	viewing:show({ is = "document", document = document }, false)
	local around = o.size * AROUND
	local fitted = { widths = function() return 0, 600 end, place = function(children, room)
		--: is(children, elements.Items); is(room, elements.Room)
		local wide, y = math.max(1, room.w - 2 * around), around
		viewing:fit(wide, o.high, wide, o.high, 1)
		for i, key in ipairs(viewing:keys()) do
			if i > children.count then break end
			local child, piece = children.at(i), viewing:piece(key)
			local high = piece and piece.h or 0
			-- Without the space above the first one, as a heading has much of it.
			if i == 1 and piece then y = around - piece.above end
			child:measure(wide, high)
			child:put(around, y)
			y = y + high
		end
		return room.w, o.high
	end } --: is(fitted, elements.Arrange)
	local whole = { widths = function() return 0, 600 end, place = function(children, room)
		--: is(children, elements.Items); is(room, elements.Room)
		local child = children.at(1)
		child:measure(room.w, o.high)
		child:put(0, 0)
		return room.w, o.high
	end } --: is(whole, elements.Arrange)
	-- One for each piece, as a drawing is only made again if it has another function.
	local draws = {} --: is(draws, List(elements.Draw))
	for i, key in ipairs(viewing:keys()) do
		if i > MOST_BLOCKS then break end
		local function draw(list) viewing:draw(key, list, true, true) end
		--: is(draw, elements.Draw)
		draws[i] = draw
	end
	local function make()
		local pieces = {} --: is(pieces, List(elements.Element))
		for i, draw in ipairs(draws) do pieces[i] = { kind = "drawing", key = "piece " .. i, w = 0, h = 0, draw = draw, args = {} } end
		-- Drawings right in a group aren't cut off by it.
		return { kind = "group", key = "preview", arrange = whole, clip = { border = 0, round = o.seen().round.control * 0.5 }, children = { { kind = "group", key = "pieces", arrange = fitted, children = pieces } } }
	end
	--: is_function(make, {}, { elements.Element })
	return setmetatable({ bar = bars.new(), is_still = true, make = make }, Preview)
end
--: is_function(new, { results.Tools, documents.Document, way.Drawing }, { Preview })

function Preview:element(key)
	--: is(key, String)
	return elements.part(key, self.make)
end
--: is_function(Preview.element, { Preview, String, Boolean }, { elements.Element })
--: extends(Preview, shown.Shown)

function M.small(tools, document)
	--: is(tools, results.Tools); is(document, documents.Document)
	local own = shortened(document)
	local small = { picture = nil, text = documents.plain(own.blocks), drawn = function(o) return new(tools, own, o) end } --: is(small, way.Small)
	return small
end
--: is_function(M.small, { results.Tools, documents.Document }, { way.Small })

return M
