-- Shows the pictures of a folder side by side, or one of them. It is started by examples/run.lua.
--
-- Side by side: a double press or Enter shows the one that is chosen, and letters go to the next that begins with them.
-- One of them:
--   left, right     the one before and after, as long as there is nothing more of this one there
--   +, -, 0, and the wheel with Ctrl    larger, smaller, and as large as it fits. Dragging moves it, and the wheel and the arrows do
--   escape          side by side again
-- What is seen of a large picture is read anew for each place and size, so it's as sharp as the picture has it.
--
--   pictures(options) -> { root, kept, close }; options: person, timers and so on as below
local changes = require("things.changes")
local controls = require("ui.control")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local larges = require("picture.large")
local lists = require("ui.list")
local looks = require("ui.looks")
local memories = require("bind.memory")
local paints = require("draw.paint")
local pictures = require("picture.picture")
local shown = require("ui.shown")
local source = require("film.source")
local things = require("ui.things")

-- open, read: linux.system's open_picture and read_picture. scale(): how many device pixels a logical one has.
--: Options = { person = elements.Person, memory = memories.Memory, paths = List(String), open = Function({ source.From, pictures.Opened }, { pictures.Request }), read = Function({ source.From, pictures.Wanted, pictures.Shown }, { pictures.Request }), scale = Function({}, { Number }) }

-- How large the small ones are, in heights of the text.
local SIDE = 11.25
-- How many of them are kept, and how many are asked for at a time. More than are seen at once.
local KEPT, ASKED = 600, 200

local color = looks.color
local back, plate, empty = color("back", 0xff16181d), color("plate", 0xff282c34), color("empty", 0xff21252b)
local text, dim, light, held = color("text", 0xffe6e6e6), color("dim", 0xff8b93a3), color("light", 0xff3a4150), color("held", 0xff4a5468)
local look = looks.sheet({
	page = { fill = back, color = text, size = 0.8125 },
	top = { fill = plate, lay = { kind = "places", gap = 0.5, columns = { { kind = "share", of = 1 }, { kind = "fit" } }, lines = { { "name", "actions" } } },
		across = 0.75, down = 0.375, when = { { below = 48, lay = { kind = "down", gap = 0.25 } } } },
	name = {},
	actions = { lay = { kind = "across", gap = 0.25 } },
	button = { across = 0.5, down = 0.25, round = 0.25, when = {
		{ hovered = true, fill = light }, { pressed = true, fill = held }, { off = true, color = dim }, { active = true, ring = text } } },
	all = { lay = { kind = "tiles", gap = 0.75, least = SIDE }, across = 0.75, down = 0.75 },
	one = { lay = { kind = "down", gap = 0.25 }, down = 0.25, round = 0.25, when = { { chosen = true, fill = plate }, { active = true, ring = text } } },
	small = { least_h = SIDE, most_h = SIDE },
	middle = { lay = { kind = "places", columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "share", of = 1 } },
		lines = { { ".", "seen", "." } } } },
	seen = { most_h = SIDE, most_w = SIDE },
	title = { align = "center", color = dim, across = 0.25 },
	trouble = { across = 1, down = 1 },
	plane = { when = { { active = true, ring = light } } },
})

-- Those of the cells of each line.
local SMALL, TITLE = look.small or error("it has none"), look.title or error("it has none")

--: extends(larges.Large, shown.Large)

--: Small = { request = pictures.Request, image = Optional(pictures.Image), why = Optional(String), number = Number }
--: One = { index = Number, request = Optional(pictures.Request), picture = Optional(pictures.Picture), why = Optional(String), large = Optional(larges.Large) }

return function(o)
	--: is(o, Options)
	local paths, kept, noted = o.paths, keeping.new(nil), changes.new()
	local blank = { px = o.memory.UInt32s(1), w = 1, h = 1 }
	--: is(blank, paints.Image)

	local function name_of(path)
		--: is(path, String)
		return path:match("[^/]*$") or path
	end
	local function from(index)
		--: is(index, Number)
		local one = { path = paths[index], bytes = nil }
		--: is(one, source.From)
		return one
	end
	local function key_of(index) return ("%d"):format(index) end
	--: is_function(key_of, { Number }, { String })
	local function index_of(key)
		--: is(key, String)
		return tonumber(key) or 0
	end

	-- Side by side -----------------------------------------------------------------------------------

	local small, count, waiting, last = {}, 0, 0, 0
	--: is(small, Map(String, Small))
	-- The one that was asked for longest ago. waits: among those that aren't here yet.
	local function drop_oldest(waits)
		--: is(waits, Boolean)
		local oldest, number = nil, math.huge
		--: is(oldest, Optional(String))
		for key, one in pairs(small) do
			if one.number < number and (not one.image and not one.why) == waits then oldest, number = key, one.number end
		end
		local one = oldest and small[oldest]
		if not oldest or not one then return end
		one.request:cancel()
		small[oldest], count = nil, count - 1
		if waits then waiting = waiting - 1 end
		-- If it is in sight after all, it is asked for again.
		noted:wrote(oldest)
	end
	local function small_of(key)
		--: is(key, String)
		noted:read(key)
		local known = small[key]
		if known then return known end
		local side, path = math.floor(SIDE * o.person.style(16).size * o.scale()), paths[index_of(key)] or ""
		last, count, waiting = last + 1, count + 1, waiting + 1
		local wanted = { fit = { width = side, height = side } }
		--: is(wanted, pictures.Wanted)
		local one = { image = nil, why = nil, number = last, request = o.read(from(index_of(key)), wanted, function(image, why)
			local its = small[key]
			if not its then return end
			its.image, its.why, waiting = image, not image and name_of(path) .. ": " .. (why or "it can't be read") or nil, waiting - 1
			noted:wrote(key)
		end) }
		--: is(one, Small)
		small[key] = one
		return one
	end
	local function make_room()
		while waiting > ASKED do drop_oldest(true) end
		while count - waiting > KEPT do drop_oldest(false) end
	end

	local all = { count = function() return #paths end, key_at = function(i) return paths[i] and key_of(i) or nil end, index_of = function(key)
		local index = index_of(key)
		return index, paths[index] ~= nil
	end, name = function(key) return name_of(paths[index_of(key)] or "") end }
	--: is(all, controls.Source)

	-- One of them ------------------------------------------------------------------------------------

	local one = nil
	--: is(one, Optional(One))
	local function let_go()
		local old = one
		if not old then return end
		if old.request then old.request:cancel() end
		if old.large then old.large:stop() end
		if old.picture then old.picture:close() end
		kept:forget("one " .. key_of(old.index))
		one = nil
	end
	local choice = kept:choice("all")
	local function show(index)
		--: is(index, Number)
		let_go()
		local new = { index = index, request = nil, picture = nil, why = nil, large = nil }
		--: is(new, One)
		one = new
		choice:only({ key_of(index) })
		kept:plane("one " .. key_of(index)):ask()
		new.request = o.open(from(index), function(picture, why)
			new.request, new.picture, new.why = nil, picture, not picture and (why or "it can't be read") or nil
			if picture then new.large = larges.new(picture, kept:timers()) end
			noted:wrote("one")
		end)
		noted:wrote("one")
	end
	local list = lists.new({ name = "Pictures", source = all, asked = kept:asking():of(all), choice = choice, open = function(keys)
		local key = choice.active or keys[1]
		if key then show(index_of(key)) end
	end })
	local function leave()
		let_go()
		list:ask()
		noted:wrote("one")
	end
	local function turn(by)
		--: is(by, Number)
		if one then show((one.index - 1 + by) % #paths + 1) end
	end

	-- What there is to see ---------------------------------------------------------------------------

	local function button(key, words, label, press, keys)
		--: is(key, String)
		--: is(words, String)
		--: is(label, Optional(String))
		--: is(press, Function({}, {}))
		--: is(keys, Optional(List(String)))
		return { kind = "button", key = key, text = words, label = label, press = press, keys = keys }
	end
	--: is_function(button, { String, String, Optional(String), Function({}, {}), Optional(List(String)) }, { things.Thing })
	local function row(key)
		--: is(key, String)
		local its = small_of(key)
		return { { look = SMALL, thing = its.why and { kind = "text", key = "why", look = TITLE, text = its.why }
			or { kind = "group", key = "middle", look = look.middle, children = {
				{ kind = "picture", key = "picture", look = look.seen, picture = key, label = "" } } } }, { look = TITLE, text = all.name(key) } }
	end
	--: is_function(row, { String }, { List(things.Cell) })
	local function page()
		noted:read("one")
		local now = one
		if not now then
			return { title = "Pictures", look = look, top = { { kind = "heading", key = "name", look = look.name, text = ("%d pictures"):format(#paths) } },
				main = { kind = "table", key = "all", look = look.all, row_look = look.one, name = "Pictures", columns = { { name = "Picture" }, { name = "Name" } }, source = all, list = list, row = row } }
		end
		local picture, name = now.picture, name_of(paths[now.index] or "")
		local plane, large = kept:plane("one " .. key_of(now.index)), now.large
		local said, actions = name, {}
		--: is(actions, List(things.Thing))
		if large then large.changes:read("") end
		if #paths > 1 then
			actions = { button("all", "All", "All pictures", leave, { "escape" }), button("before", "‹", "The one before", function() turn(-1) end, { "left" }),
				button("after", "›", "The one after", function() turn(1) end, { "right" }) }
		end
		local main = { kind = "text", key = "trouble", look = look.trouble, text = now.why and name .. ": " .. now.why or "", live = "status" }
		--: is(main, things.Thing)
		if picture then
			local trouble = picture.problem or large and large.why
			said = ("%s   %d × %d   %d%%%s"):format(name, picture.width, picture.height, math.floor(plane:shows() * 100 + 0.5), trouble and "   " .. trouble or "")
			for _, each in ipairs({ button("smaller", "−", "Smaller", function() plane:by(0.8) end, nil), button("larger", "+", "Larger", function() plane:by(1.25) end, nil),
				button("whole", "Whole", nil, function() plane:fit("whole") end, nil), button("wide", "Wide", nil, function() plane:fit("wide") end, nil) }) do actions[#actions + 1] = each end
			main = { kind = "plane", key = "one " .. key_of(now.index), label = name, w = picture.width, h = picture.height, picture = "one", plane = plane }
		end
		return { title = name .. " - Pictures", look = look, top = { { kind = "heading", key = "name", look = look.name, text = said },
			{ kind = "group", key = "actions", look = look.actions, children = actions } }, main = main }
	end
	--: is_function(page, {}, { things.Page })

	if #paths == 1 then show(1) else choice:only({ key_of(1) }) end
	return { kept = kept, close = function()
		let_go()
		for _, its in pairs(small) do its.request:cancel() end
	end, root = shown.new({ person = o.person, kept = kept, page = page,
		large = function(name) return name == "one" and one and one.large or nil end,
		pictures = function(name)
			make_room()
			local its = small[name]
			return its and its.image or blank
		end }) }
end
