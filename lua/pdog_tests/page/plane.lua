-- What tests/plane_test.lua shows in a window and as a page: a plane that fills what is left of it, what makes it larger and smaller, and a table
-- of what stands on it.
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local keeping = require("ui.persistent_state")
local lists = require("ui.list")
local looks = require("ui.style_sheets")
local planes = require("ui.zoomable_plane")
local things = require("ui.page_description")

local M = {}

local ink, white, line, accent = looks.create_color("ink", 0xff20242b), looks.create_color("white", 0xffffffff), looks.create_color("line", 0xffc3c9d4), looks.create_color("accent", 0xff2f6fde)
M.look = looks.create_style_sheet({
	page = { background_color = white, text_color = ink },
	top = { layout = { discriminator = "down", gap_rem = 0.5 }, padding_inline_rem = 1, padding_block_rem = 0.5 },
	actions = { layout = { discriminator = "across", gap_rem = 0.5 } },
	button = { background_color = white, border_color = line, padding_inline_rem = 0.5, padding_block_rem = 0.25, conditional_styles = { { is_focused = true, outline_color = accent } } },
	plane = { conditional_styles = { { is_focused = true, outline_color = accent } } },
	marks = { max_height_rem = 7 },
	row = { padding_inline_rem = 0.5, conditional_styles = { { is_selected_or_checked = true, background_color = line } } },
	mark = { border_color = line, conditional_styles = { { is_selected_or_checked = true, border_color = accent } } },
})

-- Two that overlap, and two that are far from there.
M.MARKS = { { key = "a", x = 100, y = 150, width = 200, height = 300 }, { key = "b", x = 250, y = 200, width = 300, height = 200 }, { key = "c", x = 900, y = 1500, width = 250, height = 250 },
	{ key = "d", x = 10, y = 1700, width = 60, height = 40 } }
--: is(M.MARKS, List(planes.PlaneMark))

-- What a person gave last, and asks for another.
function M.areas(plane, noted)
	--: is(plane, planes.PlaneView)
	--: is(noted, changes.ChangeLog)
	--: returns(Function({}, { String }), Function({ Boolean }, {}))
	local last = nil
	--: is(last, Optional(planes.PlaneArea))
	local function words(area)
		--: is(area, Optional(planes.PlaneArea))
		--: returns(String)
		return area and ("%d %d %d %d"):format(area.x, area.y, area.width, area.height) or "none"
	end
	return function()
		noted:record_read("area")
		return (plane:is_selecting_area() and "gives " or "has ") .. words(plane:is_selecting_area() and plane:get_visible_selected_area() or last)
	end, function(is_new)
		plane:select_area(function(area)
			last = area or last
			noted:record_change("area")
		end, not is_new and last or nil)
	end
end

function M.list(kept)
	--: is(kept, keeping.UiState)
	--: returns(lists.ListBox)
	local source = { count_items = function() return #M.MARKS end, find_key_at = function(i)
		local mark = M.MARKS[i]
		return mark and mark.key
	end, find_index_of = function(key)
		for i, mark in ipairs(M.MARKS) do
			if mark.key == key then return i, true end
		end
		return nil, false
	end, get_name = function(key) return key end }
	--: is(source, controls.ItemSource)
	return lists.new({ name = "Marks", item_source = source, source_queries = kept:get_item_query_queue():create_queries_for_source(source), list_selection = kept:get_list_selection("marks"), open_items = function() end })
end

local NAME = {}
--: is(NAME, looks.StyleRule)
local function row(key)
	--: is(key, String)
	--: returns(List(things.TableCell))
	return { { style_rule = NAME, text = key } }
end

-- turned: how often somebody went on to the next one. w, h: of the plane.
-- areas: what was given last, or what is drawn; give(is_new): asks for one.
--: Model = { area = Function({}, { String }), give = Function({ Boolean }, {}), list = lists.ListBox, plane = planes.PlaneView, turned = Function({}, { Number }), turn = Function({ Number }, {}), w = Number, h = Number }
--: is_data_type(Model)

function M.page(model)
	--: is(model, Model)
	--: returns(things.Page)
	local plane, look = model.plane, M.look
	local function button(key, text, press, keys)
		--: is(key, String)
		--: is(text, String)
		--: is(press, Function({}, {}))
		--: is(keys, Optional(List(String)))
		--: returns(things.PageElement)
		return { discriminator = "button", key = key, text = text, press = press, shortcuts = keys }
	end
	return { title = "A plane", style_sheet = look, header_elements = {
		{ discriminator = "text", key = "last", text = ("%d%%, turned %d"):format(math.floor(plane:get_scale() * 100 + 0.5), model.turned()) },
		{ discriminator = "group", key = "actions", style_rule = look.actions, children = {
			button("back", "Back", function() model.turn(-1) end, { "left" }),
			button("next", "Next", function() model.turn(1) end, { "right" }),
			button("smaller", "Smaller", function() plane:zoom_by(0.8) end, nil),
			button("larger", "Larger", function() plane:zoom_by(1.25) end, nil),
			button("whole", "Whole", function() plane:set_fit_mode("whole") end, nil),
			button("wide", "Wide", function() plane:set_fit_mode("wide") end, nil),
			button("new", "New", function() model.give(true) end, nil),
			button("change", "Change", function() model.give(false) end, nil),
			button("keep", "Keep", function() plane:accept_area_selection() end, nil),
			button("leave", "Leave", function() plane:cancel_area_selection() end, nil),
		} },
		{ discriminator = "table", key = "marks", style_rule = look.marks, accessible_name = "Marks", columns = { { name = "Name" } }, item_source = model.list.list_options.item_source, create_row_cells = row, list_box = model.list },
	}, main_element = { discriminator = "plane", key = "map", accessible_name = "Map", content_width = model.w, content_height = model.h, picture_name = "map", plane_view = plane, marks = M.MARKS, list_box = model.list } }
end

return M
