-- What tests/plane_test.lua shows in a window and as a page: a plane that fills what is left of it, what makes it larger and smaller, and a table
-- of what stands on it.
local changes = require("things.changes")
local controls = require("ui.control")
local keeping = require("ui.kept")
local lists = require("ui.list")
local looks = require("ui.looks")
local planes = require("ui.plane")
local things = require("ui.things")

local M = {}

local ink, white, line, accent = looks.color("ink", 0xff20242b), looks.color("white", 0xffffffff), looks.color("line", 0xffc3c9d4), looks.color("accent", 0xff2f6fde)
M.look = looks.sheet({
	page = { fill = white, color = ink },
	top = { lay = { kind = "down", gap = 0.5 }, across = 1, down = 0.5 },
	actions = { lay = { kind = "across", gap = 0.5 } },
	button = { fill = white, line = line, across = 0.5, down = 0.25, when = { { active = true, ring = accent } } },
	plane = { when = { { active = true, ring = accent } } },
	marks = { most_h = 7 },
	row = { across = 0.5, when = { { chosen = true, fill = line } } },
	mark = { line = line, when = { { chosen = true, line = accent } } },
})

-- Two that overlap, and two that are far from there.
M.MARKS = { { key = "a", x = 100, y = 150, w = 200, h = 300 }, { key = "b", x = 250, y = 200, w = 300, h = 200 }, { key = "c", x = 900, y = 1500, w = 250, h = 250 },
	{ key = "d", x = 10, y = 1700, w = 60, h = 40 } }
--: is(M.MARKS, List(planes.Mark))

-- What a person gave last, and asks for another.
function M.areas(plane, noted)
	--: is(plane, planes.Plane)
	--: is(noted, changes.Changes)
	local last = nil
	--: is(last, Optional(planes.Area))
	local function words(area)
		--: is(area, Optional(planes.Area))
		return area and ("%d %d %d %d"):format(area.x, area.y, area.w, area.h) or "none"
	end
	--: is_function(words, { Optional(planes.Area) }, { String })
	return function()
		noted:read("area")
		return (plane:gives() and "gives " or "has ") .. words(plane:gives() and plane:area() or last)
	end, function(is_new)
		plane:give(function(area)
			last = area or last
			noted:wrote("area")
		end, not is_new and last or nil)
	end
end
--: is_function(M.areas, { planes.Plane, changes.Changes }, { Function({}, { String }), Function({ Boolean }, {}) })

function M.list(kept)
	--: is(kept, keeping.Kept)
	local source = { count = function() return #M.MARKS end, key_at = function(i)
		local mark = M.MARKS[i]
		return mark and mark.key
	end, index_of = function(key)
		for i, mark in ipairs(M.MARKS) do
			if mark.key == key then return i, true end
		end
		return nil, false
	end, name = function(key) return key end }
	--: is(source, controls.Source)
	return lists.new({ name = "Marks", source = source, asked = kept:asking():of(source), choice = kept:choice("marks"), open = function() end })
end
--: is_function(M.list, { keeping.Kept }, { lists.ListBox })

local NAME = {}
--: is(NAME, looks.Rule)
local function row(key)
	--: is(key, String)
	return { { look = NAME, text = key } }
end
--: is_function(row, { String }, { List(things.Cell) })

-- turned: how often somebody went on to the next one. w, h: of the plane.
-- areas: what was given last, or what is drawn; give(is_new): asks for one.
--: Model = { area = Function({}, { String }), give = Function({ Boolean }, {}), list = lists.ListBox, plane = planes.Plane, turned = Function({}, { Number }), turn = Function({ Number }, {}), w = Number, h = Number }

function M.page(model)
	--: is(model, Model)
	local plane, look = model.plane, M.look
	local function button(key, text, press, keys)
		--: is(key, String)
		--: is(text, String)
		--: is(press, Function({}, {}))
		--: is(keys, Optional(List(String)))
		return { kind = "button", key = key, text = text, press = press, keys = keys }
	end
	--: is_function(button, { String, String, Function({}, {}), Optional(List(String)) }, { things.Thing })
	return { title = "A plane", look = look, top = {
		{ kind = "text", key = "last", text = ("%d%%, turned %d"):format(math.floor(plane:shows() * 100 + 0.5), model.turned()) },
		{ kind = "group", key = "actions", look = look.actions, children = {
			button("back", "Back", function() model.turn(-1) end, { "left" }),
			button("next", "Next", function() model.turn(1) end, { "right" }),
			button("smaller", "Smaller", function() plane:by(0.8) end, nil),
			button("larger", "Larger", function() plane:by(1.25) end, nil),
			button("whole", "Whole", function() plane:fit("whole") end, nil),
			button("wide", "Wide", function() plane:fit("wide") end, nil),
			button("new", "New", function() model.give(true) end, nil),
			button("change", "Change", function() model.give(false) end, nil),
			button("keep", "Keep", function() plane:keep() end, nil),
			button("leave", "Leave", function() plane:leave() end, nil),
		} },
		{ kind = "table", key = "marks", look = look.marks, name = "Marks", columns = { { name = "Name" } }, source = model.list.o.source, row = row, list = model.list },
	}, main = { kind = "plane", key = "map", label = "Map", w = model.w, h = model.h, picture = "map", plane = plane, marks = M.MARKS, list = model.list } }
end
--: is_function(M.page, { Model }, { things.Page })

return M
