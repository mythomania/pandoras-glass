-- The beginning of a document as it is formatted, for tiles of folders and other previews.
--
--   previews.create_thumbnail(converter, tools, document) -> a Thumbnail of pdog.viewer. tools: of results
-- It's still: nothing in it reacts to the pointer or the keyboard. Pictures are only their description, and code has one color.

local bars = require("ui.bar")
local documents = require("documents.document")
local elements = require("ui.elements")
local formats = require("pdog.document_formats")
local layouts = require("text.layout")
local lists = require("draw.display_list")
local page_fonts = require("pages.fonts")
local results = require("results")
local shown = require("ui.window_renderer")
local viewings = require("pages.document_view")
local way = require("pdog.viewer")
--: local document_page_converter = require("pages.document_page_converter")

local M = {}

local Preview = {}
Preview.__index = Preview

local TEXT = 16
-- Around the page, in heights of its text.
local AROUND = 0.8
local GENERAL, FIXED, FORMULAS = "sans-serif", "monospace", "math"

local function css(color)
	--: is(color, Number)
	--: returns(String)
	return ("#%06x%02x"):format(color % 2 ^ 24, math.floor(color / 2 ^ 24) % 256)
end

local function new(converter, tools, document, o)
	--: is(converter, document_page_converter.DocumentPageConverter); is(tools, results.EventLoop); is(document, documents.Document); is(o, way.Drawing)
	--: returns(Preview)
	local person = o.person
	local function style_of(letters)
		--: is(letters, String)
		--: returns(layouts.TextStyle)
		local lettered = person.find_text_style_in_font
		return letters ~= GENERAL and lettered and lettered(TEXT, letters == FIXED and "fixed" or letters) or person.get_text_style(TEXT)
	end
	local function look()
		--: returns(document_page_converter.DocumentStyle)
		local now = o.get_theme().document
		local ink, pale, raised = css(now.ink), css(now.pale), css(now.raised)
		return { text_color = ink, secondary_text_color = pale, background_color = "transparent", raised_background_color = raised, border_color = css(now.line), accent_color = css(now.accent), font_size_px = o.size,
			code_font_size_ratio = 0.9 * style_of(FIXED).size / style_of(GENERAL).size, font_families = GENERAL, monospace_font_families = FIXED, string_color = ink, number_color = ink, comment_color = pale, name_color = ink, insertion_color = ink, deletion_color = ink, comment_highlight_color = raised }
	end
	local function halo()
		--: returns(Optional(lists.Halo))
		local now = o.get_theme().document.halo
		return now and { color = now.color, width_em = now.wide } or nil
	end
	local function image(_, told) return results.deliver_later(tools, told, results.failed("Previews have no images.")) end
	--: is(image, viewings.LoadImage)
	local viewing = viewings.create({ fonts = page_fonts.from_font_lists(function(families) return style_of(families[1] or GENERAL).fonts end), math_font_families = { FORMULAS }, is_dark = function() return false end, load_image = image, has_transparent_canvas = true,
		open_link = function() end, get_text_halo = halo })
	viewing:set_source({ discriminator = "document", document = document, document_page_converter = converter, document_page_options = { get_syntax_tree = function() return nil end, get_image_replacement = nil }, get_document_style = look }, false)
	local around = o.size * AROUND
	local fitted = { measure_intrinsic_widths = function() return 0, 600 end, place_children = function(children, room)
		--: is(children, elements.LayoutChildren); is(room, elements.AvailableSpace)
		local wide, y = math.max(1, room.width - 2 * around), around
		local viewport = { width = wide, height = o.height_px, screen_width = wide, screen_height = o.height_px, device_pixel_ratio = 1 } --: is(viewport, viewings.Viewport)
		viewing:set_viewport(viewport)
		for i, key in ipairs(viewing:list_leaf_keys()) do
			if i > children.count then break end
			local child, piece = children.get_child(i), viewing:get_leaf_layout(key)
			local high = piece and piece.height or 0
			-- Without the space above the first one, as a heading has much of it.
			if i == 1 and piece then y = around - piece.space_above end
			child:measure(wide, high)
			child:set_position(around, y)
			y = y + high
		end
		return room.width, o.height_px
	end } --: is(fitted, elements.LayoutManager)
	local whole = { measure_intrinsic_widths = function() return 0, 600 end, place_children = function(children, room)
		--: is(children, elements.LayoutChildren); is(room, elements.AvailableSpace)
		local child = children.get_child(1)
		child:measure(room.width, o.height_px)
		child:set_position(0, 0)
		return room.width, o.height_px
	end } --: is(whole, elements.LayoutManager)
	-- One for each piece, as a drawing is only made again if it has another function.
	local draws = {} --: is(draws, List(elements.DrawFunction))
	for i, key in ipairs(viewing:list_leaf_keys()) do
		if i > formats.MOST_BLOCKS then break end
		local function draw(list) viewing:draw_leaf(key, list, "all") end
		--: is(draw, elements.DrawFunction)
		draws[i] = draw
	end
	local function make()
		--: returns(elements.Element)
		local pieces = {} --: is(pieces, List(elements.Element))
		for i, draw in ipairs(draws) do pieces[i] = { discriminator = "drawing", key = "piece " .. i, width = 0, height = 0, draw = draw, draw_arguments = {} } end
		-- Drawings right in a group aren't cut off by it.
		return { discriminator = "group", key = "preview", layout_manager = whole, clip_border = { border_width_px = 0, corner_radius_px = o.get_theme().corner_radii_px.control * 0.5 }, children = { { discriminator = "group", key = "pieces", layout_manager = fitted, children = pieces } } }
	end
	return setmetatable({ scroll_bar_state = bars.new(), has_fixed_size = true, make = make }, Preview)
end

function Preview:create_element(key)
	--: is(key, String)
	--: returns(elements.Element)
	return elements.create_part(key, self.make)
end
--: extends(Preview, shown.DocumentView)

function M.create_thumbnail(converter, tools, document)
	--: is(converter, document_page_converter.DocumentPageConverter); is(tools, results.EventLoop); is(document, documents.Document)
	--: returns(way.Thumbnail)
	local own = formats.beginning(document)
	local small = { picture = nil, text = documents.plain_text_from_blocks(own.blocks), create_renderer = function(o) return new(converter, tools, own, o) end } --: is(small, way.Thumbnail)
	return small
end

return M
