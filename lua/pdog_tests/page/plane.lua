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

local ink, white, line, accent = looks.color("ink", 0xff20242b), looks.color("white", 0xffffffff), looks.color("line", 0xffc3c9d4), looks.color("accent", 0xff2f6fde)
M.look = looks.sheet({
	page = { fill = white, color = ink },
	top = { layout = { discriminator = "down", gap_rem = 0.5 }, padding_inline_rem = 1, padding_block_rem = 0.5 },
	actions = { layout = { discriminator = "across", gap_rem = 0.5 } },
	button = { fill = white, line = line, padding_inline_rem = 0.5, padding_block_rem = 0.25, conditional_styles = { { active = true, ring = accent } } },
	plane = { conditional_styles = { { active = true, ring = accent } } },
	marks = { max_height_rem = 7 },
	row = { padding_inline_rem = 0.5, conditional_styles = { { is_selected_or_checked = true, fill = line } } },
	mark = { line = line, conditional_styles = { { is_selected_or_checked = true, line = accent } } },
})

-- Two that overlap, and two that are far from there.
M.MARKS = { { key = "a", x = 100, y = 150, w = 200, h = 300 }, { key = "b", x = 250, y = 200, w = 300, h = 200 }, { key = "c", x = 900, y = 1500, w = 250, h = 250 },
	{ key = "d", x = 10, y = 1700, w = 60, h = 40 } }
--: is(M.MARKS, List(planes.PlaneMark))

-- What a person gave last, and asks for another.
function M.areas(plane, noted)
	--: is(plane, planes.Plane)
	--: is(noted, changes.Changes)
	--: returns(Function({}, { String }), Function({ Boolean }, {}))
	local last = nil
	--: is(last, Optional(planes.Area))
	local function words(area)
		--: is(area, Optional(planes.Area))
		--: returns(String)
		return area and ("%d %d %d %d"):format(area.x, area.y, area.w, area.h) or "none"
	end
	return function()
		noted:read("area")
		return (plane:is_selecting_area() and "gives " or "has ") .. words(plane:is_selecting_area() and plane:area() or last)
	end, function(is_new)
		plane:give(function(area)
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
	return lists.new({ name = "Marks", source = source, source_queries = kept:get_item_query_queue():create_queries_for_source(source), choice = kept:get_list_selection("marks"), open = function() end })
end

local NAME = {}
--: is(NAME, looks.Rule)
local function row(key)
	--: is(key, String)
	--: returns(List(things.Cell))
	return { { style_rule = NAME, text = key } }
end

-- turned: how often somebody went on to the next one. w, h: of the plane.
-- areas: what was given last, or what is drawn; give(is_new): asks for one.
--: Model = { area = Function({}, { String }), give = Function({ Boolean }, {}), list = lists.ListBox, plane = planes.Plane, turned = Function({}, { Number }), turn = Function({ Number }, {}), w = Number, h = Number }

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
		return { discriminator = "button", key = key, text = text, press = press, keys = keys }
	end
	return { title = "A plane", style_sheet = look, top = {
		{ discriminator = "text", key = "last", text = ("%d%%, turned %d"):format(math.floor(plane:get_scale() * 100 + 0.5), model.turned()) },
		{ discriminator = "group", key = "actions", style_rule = look.actions, children = {
			button("back", "Back", function() model.turn(-1) end, { "left" }),
			button("next", "Next", function() model.turn(1) end, { "right" }),
			button("smaller", "Smaller", function() plane:zoom_by(0.8) end, nil),
			button("larger", "Larger", function() plane:zoom_by(1.25) end, nil),
			button("whole", "Whole", function() plane:fit("whole") end, nil),
			button("wide", "Wide", function() plane:fit("wide") end, nil),
			button("new", "New", function() model.give(true) end, nil),
			button("change", "Change", function() model.give(false) end, nil),
			button("keep", "Keep", function() plane:keep() end, nil),
			button("leave", "Leave", function() plane:cancel_area_selection() end, nil),
		} },
		{ discriminator = "table", key = "marks", style_rule = look.marks, name = "Marks", columns = { { name = "Name" } }, source = model.list.list_options.source, row = row, list = model.list },
	}, main = { discriminator = "plane", key = "map", label = "Map", w = model.w, h = model.h, picture = "map", plane = plane, marks = M.MARKS, list = model.list } }
end

return M
