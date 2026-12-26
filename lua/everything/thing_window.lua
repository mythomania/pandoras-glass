-- One thing in a window of its own. The window is the thing; what is around it is a presentation (everything.around), and so are the marking menu, what stands beside it, and the palette. All of
-- them run the same actions, which know neither how they were called nor what called them.
--
--   window.open(program, thing, saved, told): asks the Ways, the first that can show it does; told(own) once there is a window, or told(nil, why)
--     saved: what out() gave some time, or nil
--   Own: come_forward(): its window comes before the others. thing: as it is by now. moved(at, name): it's somewhere else. renamed(from, to): something in it is called otherwise. looked(): somebody has changed something about it. out() -> what is to be there again after a new start, as JSON; view(): the part of it that the Way has
--     close(). say(text): beside it. actions() -> what can be done there now, for the palette. did(change, why): something was done from there, as of everything.doing
--   Program: what all windows share. people, bindings, slots, layout: as everything.shipped has them, with what the person has changed
--     path_of(at): where it is, as people write it, or nil. says_of(at): what somebody has to know about where it is, such as that it's in the trash, or nil
--     file_with(name, content) -> the address of a file with that for another program, or nil. add(name, content, folder_at, own): a new file
--     kept_at_once(own), edited(own, field, from, to, text): what is written down before anything else happens
--     gone(own, is_lost, out, is_unsaved, is_wanted), left(own): the window isn't there any more, which had `out`; and then, once, that all that was done in it is where it belongs, but for `unsaved`
--     asked: a folder is to be pressed, in any window. offer(things, verb): as everything.handed. take(given, folder, own): something is put into that folder, or nowhere in particular, in that window
local arounds = require("everything.around")
local arranges = require("ui.arrange")
local besides = require("ui.beside")
local bindings = require("ui.bindings")
local changes = require("things.changes")
local controls = require("ui.control")
local described = require("web.described")
local doing = require("everything.doing")
local edged = require("ui.edged")
local edits = require("text.edit")
local elements = require("ui.elements")
local fields = require("ui.field")
local filled = require("draw.filled")
local following = require("everything.following")
local handed = require("everything.handed")
local invoking = require("actions.invoking")
local json = require("web.json")
local keeping = require("ui.kept")
local kept_json = require("ui.kept_json")
local everything_looks = require("everything.look")
local lists = require("draw.list")
local markings = require("ui.marking")
local nears = require("ui.near")
local planes = require("ui.plane")
local palettes = require("ui.palette")
local pendings = require("actions.pending")
local popups = require("window.popup")
local raster = require("draw.raster")
local reaching = require("everything.reach")
local results = require("results")
local selections = require("window.selections")
local shipped = require("everything.shipped")
local shown = require("ui.shown")
local seens = require("everything.seen")
local slots = require("actions.slots")
local placed = require("window.placed")
local thing = require("everything.thing")
local things = require("ui.things")
local typing = require("ui.typing")
local usages = require("actions.usage")
local ui_windows = require("ui.window")
local values = require("web.values")
local way = require("everything.way")
local windows = require("window.window")

--: extends(planes.Within, windows.Within)
local M = {}

--: local Json = json.Json
--: local Thing = thing.Thing
--: local Change = way.Change
--: Asked = { from = Own, got = Function({ Optional(Json) }, {}) }
--: Own = { id = Number, thing = Thing, moved = Function({ String, String }, {}), renamed = Function({ String, String }, {}), looked = Function({}, {}), go_to = Function({}, {}), come_forward = Function({}, {}), out = Function({}, { Json }), view = Function({}, { Optional(Json) }), close = Function({}, {}), say = Function({ String }, {}), did = doing.Done, actions = Function({}, { List(palettes.Item) }), folder = Function({}, { Optional(Thing) }) }
--: Tool = { id = String, run = Function({ ui_windows.Inside }, {}) }
--: Program = { tools = List(Tool), applied = Function({ String }, { Optional(way.Applied) }), reach = reaching.Reach, types = described.Types, ways = List(way.Way), people = Map(String, shipped.Person), bindings = bindings.Bound, hands = Map(String, String), follow = following.Follow, path_of = Function({ String }, { Optional(String) }), says_of = Function({ String }, { Optional(String) }), file_with = Function({ String, String }, { Optional(String) }), add = Function({ String, String, Optional(String), Optional(Own) }, {}), kept_at_once = Function({ Own }, {}), edited = Function({ Own, String, String, edits.Edit, fields.Field }, {}), texts = Function({ String }, { Map(String, fields.Saved) }), adopt = Function({ String, String, fields.Saved }, {}), first_slots = Map(String, List(String)), layout = arounds.Layout, look = everything_looks.Looks, open_look = Function({ Own }, {}),
--:   doing = doing.Doing, small = Function({ Thing }, { Optional(way.Small) }), small_again = Function({ List(Thing) }, {}), picture_of = Function({ lists.DisplayList, Number, Number, Number }, { raster.Surface }), usage = usages.Usage, slots = slots.Slots, windows = ui_windows.Windows, person = elements.Person, now_ms = Function({}, { Number }), log = Function({ String }, {}), save = Function({}, {}),
--:   open = Function({ Thing }, {}), find = Function({ Optional(Own) }, {}), pick_folder = Function({ Own, Function({ Optional(Json) }, {}) }, {}), folders = Function({ Own }, { Number }), asked = Optional(Asked), offer = Function({ List(Thing), String }, { selections.Offered }), takes = Function({ selections.Given }, { Optional(String) }), take = Function({ selections.Given, Optional(Thing), Optional(Own), Optional(Function({}, {})) }, {}), gone = Function({ Own, Boolean, Json, Boolean, Boolean }, { Boolean }), quit = Function({}, {}), left = Function({ Own }, {}), restored = Function({ Own, String }, {}), came_forward = Function({ Own }, {}) }

-- Something that somebody is asked to type.
-- at: where it stands in the window; nil: where the name of the window's own thing is
--: Typed = { at = Optional(ui_windows.Box), is_wide = Boolean, label = String, field = fields.Field, got = Function({ Optional(Json) }, {}) }
--: extends(ui_windows.Box, besides.Box)
--: extends(ui_windows.Box, controls.Box)

-- How long something said stays (ms).
local SAID_MS = 5000
-- SETTLED_MS: delay after the last change before the input region is recomputed. EDGES: width of the resize border, as in ui.window (logical pixels). MOST_PLACES: maximum number of rectangles in the input region;
-- compositors add them one at a time, at a cost that grows with the number already there.
local SETTLED_MS, EDGES, MOST_PLACES = 150, 6, 1000
-- So many bytes of a path are seen beside a thing; of a longer one it's the end.
local PATH = 80
-- So many steps can be taken back after a new start.
local MOST_KEPT = 100
-- How much more is seen through at a time, of 1.
local CLEARER = 0.1
local KIND = "folders.folder.Folder"
local count = 0

-- The end of a long path says more than its beginning.
local function end_of(path)
	--: is(path, String)
	return #path > PATH and "…" .. path:sub(-PATH):gsub("^[\128-\191]+", "") or path
end
--: is_function(end_of, { String }, { String })

local function plate(list, w, h, args)
	list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2])
end
--: is(plate, elements.Draw)

-- Six dots, as what can be pulled has them.
local function dots(list, w, h, args, status)
	list:round_rect(0, 0, w, h, args[5] or 0, status.hovered and args[4] or args[1], 1, args[2])
	for i = 0, 2 do
		for k = 0, 1 do
			if (args[6] or 0) > 0 then list:round_rect(w / 2 - 6 + k * 7, h / 2 - 9 + i * 6, 5, 5, 2.5, args[6]) end
			list:round_rect(w / 2 - 5 + k * 7, h / 2 - 8 + i * 6, 3, 3, 1.5, args[3])
		end
	end
end
--: is(dots, elements.Draw)

local PADDED = { widths = function(children)
	local narrow, wide = children.at(2):widths()
	return narrow + 20, wide + 20
end, place = function(children, room)
	local inner = children.at(2)
	local _, h = inner:measure(room.w - 20, nil)
	inner:put(10, 5)
	children.at(1):measure(room.w, h + 10)
	children.at(1):put(0, 0)
	return room.w, h + 10
end } --: is(PADDED, elements.Arrange)

local function wide(least)
	--: is(least, Number)
	return { widths = function() return least, least end, place = function(children, room)
		local w, h = children.at(1):measure(room.w, nil)
		children.at(1):put(0, 0)
		return w, h
	end }
end
--: is_function(wide, { Number }, { elements.Arrange })
local WIDE, WIDE_PATH = wide(260), wide(560)

local SIDES = { top = { "top", "top" }, right = { "right", "right" }, bottom = { "bottom", "bottom" }, left = { "left", "left" }, top_right = { "top_right", "bottom_right" }, bottom_left = { "bottom_left", "bottom_right" }, over_bottom = { "bottom", "top" }, bottom_end = { "bottom_right", "bottom_left" } }
--: is(SIDES, Map(String, List(String)))

function M.open(program, first, saved, told)
	--: is(program, Program)
	--: is(first, Thing)
	--: is(saved, Optional(Json))
	--: is(told, Function({ Optional(Own), String }, {}))
	local reach, types, people = program.reach, program.types, program.people
	local mine, own_fields = first, type(saved) == "table" and saved.is == "object" and saved.fields or {}
	--: is(mine, Thing); is(own_fields, Map(String, Json))
	local texts, before = program.texts(first.at), kept_json.read(own_fields.kept or { is = "object", fields = {} })
	for name, one in pairs(before.fields) do
		-- Earlier versions kept texts with the window.
		if not texts[name] then
			texts[name] = one
			program.adopt(first.at, name, one)
		end
	end
	before.fields = texts
	local kept, beside_kept = keeping.new(before), keeping.new(nil)
	local view, view_way, own, inside, opened = nil, nil, nil, nil, nil
	--: is(view, Optional(way.View)); is(view_way, Optional(way.Way)); is(own, Optional(Own)); is(inside, Optional(ui_windows.Inside)); is(opened, Optional(ui_windows.Opened))
	local noted = changes.new()
	local function look_key(at)
		--: is(at, String)
		return program.path_of(at) or at
	end
	--: is_function(look_key, { String }, { String })
	local function seen_now() return program.look.seen(view_way and view_way.id, look_key(mine.at)) end
	--: is_function(seen_now, {}, { seens.Seen })
	-- What ends with the window.
	local stops = {} --: is(stops, List(Function({}, {})))

	-- What was done here --------------------------------------------------------------------------------

	local done, undone = {}, {}
	--: is(done, List(Change)); is(undone, List(Change))
	local beside, menu = nil, nil
	local stays_here = false
	-- Where the window takes the pointer: what that was made of, and what it's to be made of since when.
	local taken, wants_taken, wanted_since = "", "", 0
	local places, had_edges = nil, false --: is(places, Optional(List(popups.Rect)))
	--: is(beside, Optional(besides.Beside)); is(menu, Optional(markings.Menu))
	local said, said_until = "", 0
	local function say(text)
		--: is(text, String)
		said, said_until = text, program.now_ms() + SAID_MS
		noted:wrote("said")
	end
	-- The last ones that can still be told of after the program has ended; nothing that was done before one that can't.
	local function told_of(list)
		--: is(list, List(Change))
		local first, out = #list + 1, {} --: is(out, List(Json))
		for i = #list, math.max(1, #list - MOST_KEPT + 1), -1 do
			local one = list[i]
			if not one or not one.kept then break end
			first = i
		end
		for i = first, #list do
			local ask = list[i] and list[i].kept
			if ask then out[#out + 1] = ask() end
		end
		return { is = "list", items = out }
	end
	--: is_function(told_of, { List(Change) }, { Json })
	-- What somebody has just brought about here is chosen, so that it's found and the next thing can be done with it.
	local function show_brought(change, is_forth)
		--: is(change, Change); is(is_forth, Boolean)
		local own_things, brought, names = view and view.things, change.brought, {} --: is(names, List(String))
		if not own_things or not brought then return end
		local here = look_key(mine.at)
		for _, one in ipairs(brought(is_forth)) do if look_key(one.folder_at) == here then names[#names + 1] = one.name end end
		if #names > 0 then own_things.came(names) end
	end
	--: is_function(show_brought, { Change, Boolean }, {})
	local function add_done(change)
		--: is(change, Change)
		done[#done + 1], undone = change, {}
		noted:wrote("done")
		if own then program.kept_at_once(own) end
	end
	local function did(change, why)
		--: is(change, Optional(Change))
		--: is(why, String)
		if change then
			add_done(change)
			show_brought(change, true)
			say("Done: " .. change.text)
		end
		if why ~= "" then say(why) end
	end
	--: is(did, doing.Done)
	-- One after the other. One that couldn't be taken back stays the next one, so that nobody takes back something older without knowing.
	local is_stepping, more = false, {} --: is(more, List(Boolean))
	local failed = nil --: is(failed, Optional(Change))
	local function step(is_forth)
		--: is(is_forth, Boolean)
		if is_stepping then more[#more + 1] = is_forth return end
		local list, other = done, undone
		if is_forth then list, other = undone, done end
		local last = list[#list]
		if not last then return end
		is_stepping = true
		local go = is_forth and last.forth or last.back
		go(function(why)
			is_stepping, failed = false, nil
			if why then
				failed, more = last, {}
				say((is_forth and "Can't redo: " or "Can't undo: ") .. last.text .. ". " .. why)
			else
				-- It can be another list by now, if something was done meanwhile.
				list = is_forth and undone or done
				for i = #list, 1, -1 do if list[i] == last then table.remove(list, i) break end end
				other = is_forth and done or undone
				other[#other + 1] = last
				show_brought(last, is_forth)
				say((is_forth and "Redone: " or "Undone: ") .. last.text)
			end
			noted:wrote("done")
			if own then program.kept_at_once(own) end
			local next_ = table.remove(more, 1)
			if next_ ~= nil then step(next_) end
		end)
	end
	--: is_function(step, { Boolean }, {})
	-- What a thing remembers by itself, such as typing, comes first, as that is the last that was done as long as there is some.
	local function step_of(is_forth)
		--: is(is_forth, Boolean)
		local list = is_forth and undone or done
		local history, last = view and view.history, list[#list]
		if history and history.can(is_forth) then return history.text, function()
			history.step(is_forth)
			say((is_forth and "Redone: " or "Undone: ") .. history.text)
		end end
		if not last then return nil end
		return last.text, function() step(is_forth) end
	end
	--: is_function(step_of, { Boolean }, { Optional(String), Optional(Function({}, {})) })

	-- Asking for what an action still needs -------------------------------------------------------------------

	local work = pendings.new()
	local typed = nil --: is(typed, Optional(Typed))
	local function ask_text(param, asking, got)
		--: is(param, invoking.Param)
		--: is(asking, invoking.Asking)
		--: is(got, Function({ Optional(Json) }, {}))
		if param.wants ~= "text" then return false end
		local person, what = people[asking.action.id], asking.given.what
		local first_one = nil --: is(first_one, Optional(Json))
		if type(what) == "table" then
			if what.is == "list" then first_one = what.items[1] else first_one = nil end
		end
		local _, old_name = thing.place_of(type(first_one) == "string" and first_one or "")
		local begins = person and person.begins_with == "name" and old_name or ""
		beside_kept:forget("typed")
		local field = beside_kept:field("typed", { text = begins, now_ms = program.now_ms })
		-- What comes after the last dot says what it is, and is rarely what somebody wants to change.
		local stem = begins:match("^(.+)%.[^.]+$") or begins
		field.on:select(0, #stem)
		field:ask()
		local label = person and (person.asks or person.label) or ""
		local own_things, now_inside, at = view and view.things, inside, nil --: is(at, Optional(ui_windows.Box))
		if own_things and now_inside and person and person.begins_with and first_one ~= mine.at then
			at = now_inside.box(function(path)
				local there = own_things.at({ path })
				return there ~= nil and there.at == first_one
			end)
		end
		local new = { at = at, is_wide = false, label = label, field = field, got = got } --: is(new, Typed)
		typed = new
		asking.work.when_stopped(function()
			typed = nil
			noted:wrote("typed")
		end)
		noted:wrote("typed")
		return true
	end
	--: is(ask_text, invoking.Ask)
	-- A text to be read, chosen and copied.
	local function show_text(label, text)
		--: is(label, String); is(text, String)
		beside_kept:forget("typed")
		local field = beside_kept:field("typed", { text = text, now_ms = program.now_ms })
		field.on:select(0, #text)
		field:ask()
		local new = { at = nil, is_wide = true, label = label, field = field, got = function() end } --: is(new, Typed)
		typed = new
		noted:wrote("typed")
	end
	-- The next folder that is pressed, wherever it's seen: for whoever has the pointer in hand.
	local function ask_press(param, asking, got)
		--: is(param, invoking.Param)
		--: is(asking, invoking.Asking)
		--: is(got, Function({ Optional(Json) }, {}))
		local from = own
		if param.wants ~= KIND or asking.trigger.via ~= "menu" or not from or program.folders(from) == 0 then return false end
		local new = { from = from, got = function(value)
			program.asked = nil
			got(value)
		end } --: is(new, Asked)
		program.asked = new
		asking.work.when_stopped(function() if program.asked == new then program.asked = nil end end)
		say("Click the destination folder")
		return true
	end
	--: is(ask_press, invoking.Ask)
	local function ask_palette(param, _, got)
		--: is(param, invoking.Param)
		--: is(got, Function({ Optional(Json) }, {}))
		if param.wants ~= KIND or not own then return false end
		program.pick_folder(own, got)
		return true
	end
	--: is(ask_palette, invoking.Ask)
	local function ask_view(param, asking, got)
		local ask = view and view.ask
		return ask ~= nil and ask(param, asking, got)
	end
	--: is(ask_view, invoking.Ask)
	local invoke = invoking.new({ ask = invoking.first({ ask_view, ask_text, ask_press, ask_palette }), start = work.start })

	-- What can be done --------------------------------------------------------------------------------------

	local function chosen()
		local own_things = view and view.things
		return own_things and own_things.chosen() or {}
	end
	--: is_function(chosen, {}, { List(Thing) })
	-- Where something goes that is put here: the one folder that it's about, if it's about one.
	local function place_among(what)
		--: is(what, List(Thing))
		local one = what[1]
		return one and #what == 1 and thing.part(types, one, KIND) or nil
	end
	--: is_function(place_among, { List(Thing) }, { Optional(Thing) })
	local function clipboard()
		local win = inside and inside.win
		local given = win and win:given("clipboard")
		return given and program.takes(given) and given or nil
	end
	--: is_function(clipboard, {}, { Optional(selections.Given) })
	local function after(context)
		--: is(context, invoking.Context)
		return function(change, why)
			--: is(change, Optional(Change))
			--: is(why, String)
			did(change, why)
			context.finish()
		end
	end
	--: is_function(after, { invoking.Context }, { doing.Done })

	-- What others get of it: what is seen, where that isn't the thing as it is.
	local function offered_of(what, verb)
		--: is(what, List(Thing)); is(verb, String)
		local offered, ask = program.offer(what, verb), view and view.given
		local given = ask and #what == 1 and what[1] == mine and verb ~= "take" and ask() or nil
		return given and handed.instead(offered, given, program.file_with) or offered
	end
	--: is_function(offered_of, { List(Thing), String }, { selections.Offered })

	-- What was changed of the look, which is another one for all windows.
	local function look_change(text, step)
		--: is(text, String); is(step, everything_looks.Step)
		return { text = text, kept = function() return step.kept(text) end, back = function(told) told(step.back()) end, forth = function(told) told(step.forth()) end }
	end
	--: is_function(look_change, { String, everything_looks.Step }, { Change })
	local function look_actions(add)
		--: is(add, Function({ String, Function({ invoking.Context }, {}) }, {}))
		local now_view, by = view, view_way
		if not now_view or not by then return end
		local look, key, id = program.look, look_key(mine.at), by.id
		local function offer(name, change)
			--: is(name, String); is(change, Function({}, { Optional(everything_looks.Step), String }))
			add(name, function(context)
				local step, why = change()
				local label = people[name] and people[name].label or name
				did(step and look_change("“" .. label .. "”", step) or nil, why)
				context.finish()
			end)
		end
		--: is_function(offer, { String, Function({}, { Optional(everything_looks.Step), String }) }, {})
		-- Also for a picture, as what is beside it and the menus are as clear as all else.
		if seen_now().window > 0 then
			offer("more_clear", function() return look.clearer(id, key, CLEARER) end)
			offer("all_clear", function() return look.clearer(id, key, 1) end)
		end
		if seen_now().window < 1 then offer("less_clear", function() return look.clearer(id, key, -CLEARER) end) end
		local now_behind = now_view.behind and now_view.behind()
		if now_behind then
			for _, one in ipairs({ "nothing", "color", "checkerboard" }) do
				if one ~= now_behind then offer("behind_" .. one, function() return look.change(key, function(partial) partial.behind = one end) end) end
			end
		end
		if look.has_own(key) then
			offer("look_for_type", function() return look.for_type(id, key) end)
			offer("look_for_all", function() return look.for_all(key) end)
			offer("look_usual", function() return look.usual(key) end)
		end
		if look.is_dark() then offer("look_light", function() return look.by("light") end) else offer("look_dark", function() return look.by("dark") end) end
		if look.said() then offer("look_desktop", function() return look.by(nil) end) end
		add("edit_look", function(context)
			if own then program.open_look(own) end
			context.finish()
		end)
	end
	--: is_function(look_actions, { Function({ String, Function({ invoking.Context }, {}) }, {}) }, {})

	-- The tool in the hand, while the thing is edited.
	local editing = nil --: is(editing, Optional(way.Tool))
	local function edit(is_begun)
		--: is(is_begun, Boolean)
		local before, tools = editing, view and view.tools
		editing = nil
		if before then before.finish() end
		local first_tool = is_begun and tools and tools[1] or nil
		if first_tool then
			editing = first_tool
			first_tool.begin()
		end
		noted:wrote("editing")
	end
	local function own_actions(what)
		--: is(what, List(Thing))
		local out, is_self = {}, what[1] == mine
		--: is(out, List(invoking.Action))
		local function add(id, run)
			--: is(id, String)
			--: is(run, Function({ invoking.Context }, {}))
			out[#out + 1] = { id = id, needs = {}, run = function(_, context) run(context) end }
		end
		local function now(run)
			--: is(run, Function({}, {}))
			return function(context)
				run()
				context.finish()
			end
		end
		--: is_function(now, { Function({}, {}) }, { Function({ invoking.Context }, {}) })
		if not is_self then add("open", now(function() for _, one in ipairs(what) do program.open(one) end end)) end
		local can_move = #what > 0
		for _, one in ipairs(what) do can_move = can_move and one.can.move_to == true and thing.place_of(one.at) ~= nil end
		local function offer(verb)
			--: is(verb, String)
			local now_open = opened
			if now_open then now_open.copy(offered_of(what, verb)) end
			say((verb == "take" and "Cut: " or "Copied: ") .. (#what == 1 and what[1] and what[1].name or #what .. " items"))
		end
		add("copy", now(function() offer("copy") end))
		local paths = {} --: is(paths, List(String))
		for _, one in ipairs(what) do paths[#paths + 1] = program.path_of(one.at) end
		local first_path = paths[1]
		if first_path and #paths == #what then
			add("copy_path", now(function()
				local now_open = opened
				if now_open then now_open.copy(selections.text(table.concat(paths, "\n"))) end
				say("Copied: " .. (#paths == 1 and end_of(first_path) or #paths .. " paths"))
			end))
			if is_self then add("show_path", now(function() show_text(people.show_path and people.show_path.asks or "", first_path) end)) end
		end
		if can_move then
			add("take", now(function() offer("take") end))
			add("remove", function(context) program.doing.remove(what, after(context)) end)
		end
		local given, here = clipboard(), place_among(what)
		if given and own and (is_self or here) then
			local to = own
			add("put", now(function() program.take(given, here, to, nil) end))
		end
		-- What is just being done with a tool isn't a step yet.
		local function put_away()
			if not editing then return end
			local tool = editing
			tool.give_up()
			if not tool.stays then edit(false) end
		end
		if step_of(false) then add("undo", now(function()
			put_away()
			local _, step = step_of(false)
			if step then step() end
		end)) end
		if step_of(true) then add("redo", now(function()
			put_away()
			local _, step = step_of(true)
			if step then step() end
		end)) end
		local lost = failed
		if lost then add("give_up_step", now(function()
			for _, list in ipairs({ done, undone }) do
				if list[#list] == lost then table.remove(list) end
			end
			failed = nil
			noted:wrote("done")
			if own then program.kept_at_once(own) end
		end)) end
		if is_self and view and view.tools then
			if editing then add("apply", now(function() edit(false) end)) else add("edit", now(function() edit(true) end)) end
		end
		local reload = is_self and view and view.reload or nil
		if reload then add("reload", now(function()
			say("Reloading…")
			reload(function(why) say(why or "Reloaded") end)
		end)) end
		if is_self then look_actions(add) end
		local on = inside
		if is_self and on then
			for _, tool in ipairs(program.tools) do add(tool.id, now(function() tool.run(on) end)) end
		end
		add("find", now(function() program.find(own) end))
		add("quit", now(program.quit))
		add("close", now(function()
			local now_open = opened
			if now_open then now_open.close() end
		end))
		local zoom = is_self and view and view.zoom or nil
		if zoom then
			add("larger", now(function() zoom(1.25) end))
			add("smaller", now(function() zoom(0.8) end))
			add("reset_zoom", now(function() zoom(nil) end))
		end
		return out
	end
	--: is_function(own_actions, { List(Thing) }, { List(invoking.Action) })

	-- All that a person can do with these, by id, and in which order.
	local function actions_for(what)
		--: is(what, List(Thing))
		local out, order = {}, {}
		--: is(out, Map(String, invoking.Action)); is(order, List(String))
		local function add(all)
			--: is(all, List(invoking.Action))
			for _, one in ipairs(all) do if people[one.id] and not out[one.id] then out[one.id], order[#order + 1] = one, one.id end end
		end
		if view and what[1] == mine then add(view.actions()) end
		add(own_actions(what))
		add(program.doing.actions_of(what, did))
		return out, order
	end
	--: is_function(actions_for, { List(Thing) }, { Map(String, invoking.Action), List(String) })

	local function label_of(id)
		--: is(id, String)
		local person = people[id]
		local own_label = view and view.label
		local label = own_label and own_label(id) or person and person.label or id
		-- What is taken back has to be seen before it is.
		local what = id == "undo" and step_of(false) or id == "redo" and step_of(true) or id == "give_up_step" and failed and "“" .. failed.text .. "”" or nil
		return what and label .. " " .. what or label
	end
	--: is_function(label_of, { String }, { String })

	-- Which habits these belong to: those of what shows them, and those of all.
	local function contexts_of(what)
		--: is(what, List(Thing))
		local one = what[1]
		local id = what[1] == mine and view_way and view_way.id or one and thing.part(types, one, KIND) and what[1] == mine and "folder" or "thing"
		return { "type:" .. id, "everywhere" }, id
	end
	--: is_function(contexts_of, { List(Thing) }, { List(String), String })

	local function run(id, what, trigger, more)
		--: is(id, String)
		--: is(what, List(Thing))
		--: is(trigger, invoking.Trigger)
		--: is(more, Optional(invoking.Args))
		local action = actions_for(what)[id]
		if not action then return false end
		program.usage.use((contexts_of(what)), id, nil)
		local all, given = {}, {}
		--: is(all, List(Json)); is(given, invoking.Args)
		for i, one in ipairs(what) do all[i] = one.at end
		for name, value in pairs(more or {}) do given[name] = value end
		given.what = { is = "list", items = all }
		invoke(action, given, trigger)
		return true
	end
	--: is_function(run, { String, List(Thing), invoking.Trigger, Optional(invoking.Args) }, { Boolean })

	-- What is meant ---------------------------------------------------------------------------------------------

	-- What lies there: a thing in this one, which is then chosen, or this one itself.
	local function what_at(paths)
		--: is(paths, List(String))
		local own_things = view and view.things
		local one = own_things and own_things.at(paths)
		if not one or not own_things then return { mine } end
		local all = own_things.chosen()
		for _, each in ipairs(all) do if each.at == one.at then return all end end
		own_things.choose(one)
		return { one }
	end
	--: is_function(what_at, { List(String) }, { List(Thing) })
	local function meant(event, id)
		--: is(event, bindings.Event)
		--: is(id, Optional(String))
		local x, y, now_inside = event.x, event.y, inside
		if event.on then return { mine } end
		if x and y and now_inside then return what_at(now_inside.at(x, y)) end
		local all, person = chosen(), id and people[id]
		if person and person.is_here then return { mine } end
		if #all > 0 then return all end
		if view and view.things and person and person.only_chosen then return {} end
		return { mine }
	end
	--: is_function(meant, { bindings.Event, Optional(String) }, { List(Thing) })

	local function open_menu(event)
		--: is(event, bindings.Event)
		local now_menu, now_inside = menu, inside
		if not now_menu or not now_inside or typed then return false end
		local what, point = meant(event, nil), view and view.point
		if point and what[1] == mine and event.x and event.y and not event.on then point(now_inside.box, event.x, event.y) end
		local actions, order = actions_for(what)
		local contexts, id = contexts_of(what)
		local initial, items = {}, {}
		--: is(initial, Map(Number, String)); is(items, Map(Number, markings.Item))
		for slot, one in ipairs(program.first_slots[id] or program.first_slots[""] or {}) do initial[slot] = one end
		local arranged = program.slots.arrange(contexts, order, initial)
		for slot, one in pairs(arranged) do if actions[one] then items[slot] = { id = one, label = label_of(one), hint = bindings.shown(program.bindings, one) } end end
		local win = now_inside.win
		local x, y = event.x or win.w / win.scale / 2, event.y or win.h / win.scale / 2
		if beside then beside:hide() end
		now_menu:open(x, y, event.is_held, items, function(how, chosen_id, slot)
			if how == "place" then return program.slots.place(contexts[1] or "", chosen_id, slot) end
			run(chosen_id, what, { via = "menu", at = { x = x, y = y } }, nil)
		end)
		return true
	end
	--: is_function(open_menu, { bindings.Event }, { Boolean })

	local function carry(what, popup)
		--: is(what, List(Thing))
		--: is(popup, Optional(popups.Popup))
		local offered, now_inside = offered_of(what, "carry"), inside
		if not now_inside then return false end
		return now_inside.drag(offered, popup)
	end
	--: is_function(carry, { List(Thing), Optional(popups.Popup) }, { Boolean })

	-- Whatever can be bound: the actions, and what only a window has.
	local function commands()
		local out = {} --: is(out, bindings.Commands)
		for id in pairs(people) do
			out[id] = { run = function(event)
				local what = meant(event, id)
				return #what > 0 and run(id, what, { via = event.on and "control" or "key", at = nil }, nil)
			end }
		end
		out.menu = { run = open_menu }
		out.cancel = { run = function()
			if work.cancel() then return true end
			if editing then
				if not editing.give_up() then edit(false) end
				return true
			end
			if program.asked then
				program.asked.got(nil)
				return true
			end
			if beside and beside.are_shown then
				beside:hide()
				return true
			end
			return false
		end }
		out.carry = { run = function(event)
			local on = event.on
			local near = on and beside and beside:near(on)
			return carry(meant(event, nil), near and near.popup or nil)
		end }
		out["move window"] = { run = function()
			local win = inside and inside.win
			stays_here = win ~= nil and not win:begin_move()
			return win ~= nil
		end }
		-- What isn't a text, pasted while one is being typed: that is nothing for the text.
		out["put beside"] = { run = function()
			local given, to = clipboard(), own
			if not given or not to or selections.text_type(given.types) then return false end
			program.take(given, nil, to, nil)
			return true
		end }
		out.apply = { run = function()
			if not editing then return false end
			edit(false)
			return true
		end }
		return out
	end
	--: is_function(commands, {}, { bindings.Commands })
	local function press(scope, name, is_in_text, event)
		--: is(scope, String); is(name, String); is(is_in_text, Boolean)
		--: is(event, bindings.Event)
		return bindings.run(program.bindings, scope == "menu" and menu and menu:commands() or commands(), scope, name, is_in_text, event)
	end
	--: is_function(press, { String, String, Boolean, bindings.Event }, { Boolean })

	-- What stands beside it ----------------------------------------------------------------------------------------

	local person = program.person
	local function colors_now() return seen_now().colors end
	--: is_function(colors_now, {}, { markings.Colors })
	local on_control = nil --: is(on_control, Optional(String))
	-- What the hand can do with a control, as it's bound.
	local function hint_of(key)
		--: is(key, String)
		local word, out = key:match("^%a+") or key, {}
		--: is(out, List(String))
		for _, how in ipairs({ "drag", "click" }) do
			for _, one in ipairs(program.bindings.by_press["thing " .. word .. ":" .. how] or {}) do out[#out + 1] = program.hands[one.id] end
		end
		return table.concat(out, " · ")
	end
	--: is_function(hint_of, { String }, { String })
	local function text_near(text, is_role)
		--: is(text, String)
		--: is(is_role, controls.Is)
		local colors = colors_now()
		return { kind = "group", arrange = PADDED, is = is_role, children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = { colors.fill, colors.line, colors.round } }, { kind = "text", text = text, style = person.style(14), color = colors.ink, halo = colors.halo, whole = true } } }
	end
	--: is_function(text_near, { String, controls.Is }, { elements.Element })
	local function handle()
		noted:read("on")
		local colors = colors_now()
		local dotted = { kind = "drawing", w = 26, h = 30, draw = dots, args = { colors.fill, colors.line, colors.pale, colors.active, colors.round, colors.halo and colors.halo.color or 0 }, is = { role = "button", name = mine.name, cursor = "grab" } } --: is(dotted, elements.Element)
		if on_control ~= "handle" then return dotted end
		return { kind = "group", arrange = arranges.row(4), children = { dotted, text_near(hint_of("handle"), { role = "tooltip", name = hint_of("handle") }) } }
	end
	--: is_function(handle, { String }, { elements.Element })
	local function says_now()
		noted:read("editing")
		if editing then return editing.says end
		local now = view
		if not now then return nil end
		local says, unsaved = now.says, now.unsaved
		return says and says() or unsaved and unsaved() and "Unsaved changes" or nil
	end
	--: is_function(says_now, {}, { Optional(String) })
	local function name_near()
		noted:read("name")
		noted:read("on")
		local colors = colors_now()
		local on, lines = on_control, { { kind = "text", text = mine.name, style = person.style(14), color = colors.ink, halo = colors.halo, whole = true } }
		--: is(lines, List(elements.Element))
		local function line(text)
			--: is(text, String)
			lines[#lines + 1] = { kind = "text", text = text, style = person.style(12), color = colors.pale, halo = colors.halo, whole = true }
		end
		local says, of_place, path = says_now(), program.says_of(mine.at), program.path_of(mine.at)
		if of_place then line(of_place) end
		if says then line(says) end
		if on == "name" and path then line(end_of(path)) end
		if on and on ~= "handle" then line(hint_of(on)) end
		return { kind = "group", arrange = PADDED, is = { role = "button", name = mine.name, cursor = "text" }, children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = { colors.fill, colors.line, colors.round } }, { kind = "group", arrange = arranges.column(2), children = lines } } }
	end
	--: is_function(name_near, { String }, { elements.Element })
	local function said_near()
		noted:read("said")
		return text_near(said, { role = "status", name = said })
	end
	--: is_function(said_near, { String }, { elements.Element })
	local function typed_near()
		noted:read("typed")
		local now = typed
		if not now then return { kind = "drawing", w = 1, h = 1, draw = function() end, args = {} } end
		local style, colors = person.style(15), colors_now()
		local ed = typing.wear(now.field, style)
		local field = { kind = "text", key = "field", text = now.field.on:text(), style = style, color = colors.ink, halo = colors.halo, editor = ed, stamp = now.field:shown(), selection = colors.marked, caret = colors.ink,
			is = typing.edit({ name = now.label, field = now.field, done = function(how)
				if how == "left" then return end
				local text = now.field:text()
				typed = nil
				noted:wrote("typed")
				now.got(how == "enter" and text ~= "" and text or nil)
			end }) } --: is(field, elements.Element)
		return { kind = "group", arrange = PADDED, children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = { colors.fill, colors.line, colors.round } },
			{ kind = "group", arrange = now.is_wide and WIDE_PATH or WIDE, children = { { kind = "group", arrange = arranges.column(4), children = { { kind = "text", text = now.label, style = person.style(12), color = colors.pale, halo = colors.halo, whole = true }, field } } } } } }
	end
	--: is_function(typed_near, { String }, { elements.Element })
	local function done_near()
		local label, hint = people.apply and people.apply.label or "", bindings.shown(program.bindings, "apply")
		return text_near(hint and label .. "  " .. hint or label, { role = "button", name = label, cursor = "pointer" })
	end
	--: is_function(done_near, { String }, { elements.Element })
	local function stand()
		local out = {} --: is(out, List(besides.Control))
		local now = typed
		if now then out[#out + 1] = { key = "typed", side = now.at and "over_bottom" or "bottom_left", at = now.at, make = typed_near, raw = false, is_kept = true }
		elseif said ~= "" then out[#out + 1] = { key = "said", side = "bottom_left", make = said_near, raw = false, is_kept = true }
		elseif mine.name ~= "" then out[#out + 1] = { key = "name", side = "bottom_left", make = name_near, raw = true, is_kept = program.says_of(mine.at) ~= nil or says_now() ~= nil } end
		out[#out + 1] = { key = "handle", side = "top_right", make = handle, raw = true, is_kept = false }
		if editing then out[#out + 1] = { key = "apply", side = "bottom_end", make = done_near, raw = true, is_kept = true } end
		return out
	end
	--: is_function(stand, {}, { List(besides.Control) })

	local function with(given)
		--: is(given, ui_windows.Inside)
		inside = given
		local win = given.win
		local function open_near(root, place, pointer)
			--: is(root, Function({ String }, { elements.Element }))
			--: is(place, nears.Place)
			--: is(pointer, Optional(nears.Pointer))
			local near, why = nears.open({ win = win, person = person, now_ms = given.now_ms, kept = beside_kept:under("near " .. tostring(root)), root = root, place = place, cursor = given.cursor, pointer = pointer })
			if why and why ~= "what it belongs to isn't shown yet" then program.log(why) end
			return near
		end
		--: is_function(open_near, { Function({ String }, { elements.Element }), nears.Place, Optional(nears.Pointer) }, { Optional(nears.Near) })
		local marks = markings.new({ person = person, colors = colors_now, now_ms = given.now_ms, open = function(root, x, y, pointer)
			return open_near(root, { rect = { x = x * win.scale, y = y * win.scale, w = 1, h = 1 }, anchor = "center", gravity = "center", adjust = { "slide_x", "slide_y" } }, pointer)
		end })
		menu = marks
		local stands = besides.new({ controls = stand, now_ms = given.now_ms, open = function(control, pointer)
			local at, box, scale = SIDES[control.side] or {}, control.at, win.scale
			return open_near(control.make, { rect = box and { x = box.x * scale, y = box.y * scale, w = box.w * scale, h = box.h * scale } or { x = 0, y = 0, w = win.w, h = win.h }, anchor = at[1] or "bottom", gravity = at[2] or "bottom", adjust = { "slide_x", "slide_y" } }, pointer)
		end, told = function(what, key, x, y)
			local word = key:match("^%a+") or key
			if what == "enter" or what == "leave" then
				if what == "enter" then on_control = key elseif on_control == key then on_control = nil end
				return noted:wrote("on")
			end
			local event = { x = x, y = y, is_held = false, on = key } --: is(event, bindings.Event)
			if what == "click" or what == "drag" then
				local is_taken = press("thing", word .. ":" .. what, false, event)
				-- The compositor has the pointer from here on, unless the window is moved another way: then what was pressed has to stay, as the button counts as released once it goes.
				if what == "drag" and is_taken and beside and not stays_here then beside:let_go() end
				stays_here = false
			end
		end })
		beside = stands
		-- Transparent parts of a picture let the pointer through. While the controls are shown, the resize border takes it, too. Recomputed after SETTLED_MS without changes, but immediately when the whole window or the
		-- border is affected.
		local function take_pointer()
			local takes = view and view.takes
			local w, h = math.floor(win.w / win.scale), math.floor(win.h / win.scale)
			local where = takes and not marks:is_open() and not given.is_over() and takes(w, h) or nil
			local has_edges = stands.are_shown
			local now = where and (where.says or ("%d %d %d"):format(given.drawn(), w, h)) or ""
			if now ~= wants_taken then wants_taken, wanted_since = now, program.now_ms() end
			local is_new = wants_taken ~= taken and (not where or program.now_ms() >= wanted_since + SETTLED_MS)
			if not is_new and (has_edges == had_edges or not places) then return end
			had_edges = has_edges
			if is_new then
				taken = wants_taken
				if not where then places = nil
				elseif where.rects then places = where.rects()
				else
					local list = given.list()
					places = list and filled(program.picture_of(list, win.w, win.h, win.scale), win.scale, MOST_PLACES)
				end
			end
			local rects = nil --: is(rects, Optional(List(popups.Rect)))
			if places then
				local all = {} --: is(all, List(popups.Rect))
				for i, one in ipairs(places) do all[i] = one end
				rects = all
			end
			if rects and has_edges then
				local rects = rects
				local function add(x, y, wide, high)
					local one = { x = x, y = y, w = wide, h = high } --: is(one, popups.Rect)
					rects[#rects + 1] = one
				end
				--: is_function(add, { Number, Number, Number, Number }, {})
				add(0, 0, w, EDGES)
				add(0, h - EDGES, w, EDGES)
				add(0, 0, EDGES, h)
				add(w - EDGES, 0, EDGES, h)
			end
			win:takes(rects)
		end
		--: is_function(take_pointer, {}, {})
		local size = ""
		local function key_event(e)
			--: is(e, windows.Key)
			local key = { key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super, again = e["repeat"] or false, time = e.time }
			--: is(key, controls.Key)
			local name, by_text = bindings.of_key(key), bindings.of_text(key)
			local event = { x = nil, y = nil, is_held = false, on = nil } --: is(event, bindings.Event)
			if marks:is_open() then
				if name then press("menu", name, false, event) end
				return true
			end
			local near = typed and stands:near("typed")
			if near then
				if not near:key(key) and name then press("thing", name, true, event) end
				return true
			end
			if not given.input:field() and given.input:uses(key) then return false end
			-- Who types wants to see what is typed.
			if key.text and not key.ctrl then stands:hide() end
			local is_in_text = given.input:field() ~= nil
			return name ~= nil and press("thing", name, is_in_text, event) or by_text ~= nil and press("thing", by_text, is_in_text, event)
		end
		--: is_function(key_event, { windows.Key }, { Boolean })
		-- A wheel with a modifier is pressed once for each step, which a touchpad comes to in many small ones (logical pixels).
		local WHEEL_STEP, turned = 60, 0
		local function wheel_event(e)
			--: is(e, windows.Scroll)
			local shift, ctrl, alt, super = win:modifiers()
			local x, y, steps = e.x / win.scale, e.y / win.scale, e.steps_y
			if not (ctrl or alt or super) or given.input:zooms(x, y) then
				turned = 0
				return false
			end
			turned = turned + (steps or e.dy / win.scale / WHEEL_STEP)
			local name = bindings.of_key({ key = turned < 0 and "wheel:up" or "wheel:down", text = nil, shift = shift, ctrl = ctrl, alt = alt, super = super, again = false, time = 0 })
			if not name or #(program.bindings.by_press["thing " .. name] or {}) == 0 then return false end
			local event = { x = x, y = y, is_held = false, on = nil } --: is(event, bindings.Event)
			while math.abs(turned) >= 1 do
				turned = turned - (turned < 0 and -1 or 1)
				press("thing", name, given.input:field() ~= nil, event)
			end
			return true
		end
		--: is_function(wheel_event, { windows.Scroll }, { Boolean })
		return { event = function(e)
			if e.type == "resize" and not e.popup then
				local now = ("%d %d"):format(e.w, e.h)
				if now ~= size then
					size = now
					marks:close()
					stands:moved()
				end
				return false
			elseif e.type == "key" then return key_event(e)
			elseif e.type == "scroll" and not e.popup and not marks:is_open() then return wheel_event(e)
			elseif e.type == "focus" then
				if e.focused then
					if own then program.came_forward(own) end
				else
					marks:close()
					stands:over(false)
				end
				return false
			elseif e.type == "pointer_move" and not e.popup then
				local x, y = e.x / win.scale, e.y / win.scale
				if marks:is_open() then
					marks:move(x, y)
					return true
				end
				stands:over(true)
				return false
			elseif e.type == "pointer_leave" and not e.popup then
				stands:over(false)
				return false
			elseif e.type == "pointer_button" and not e.popup then
				local x, y, event = e.x / win.scale, e.y / win.scale, nil
				--: is(event, Optional(bindings.Event))
				if marks:is_open() then
					if e.down then marks:press(x, y) else marks:release(x, y) end
					return true
				end
				if not e.down then return false end
				local asked = program.asked
				if e.button == 1 and asked then
					local one = what_at(given.at(x, y))[1]
					local folder = one and thing.part(types, one, KIND)
					if folder then asked.got(folder.seen) else say("That isn't a folder. To cancel, press " .. (bindings.shown(program.bindings, "cancel") or "Esc") .. ".") end
					return true
				end
				event = { x = x, y = y, is_held = true, on = nil }
				return e.button == 3 and press("thing", "right:down", false, event)
			end
			local near = marks.near
			if near and near:event(e) then
				if near.gone then marks:close() end
				return true
			end
			return stands:event(e)
		end, after = function() end, show = function()
			if said ~= "" and program.now_ms() >= said_until then
				said = ""
				noted:wrote("said")
			end
			marks:wait()
			local near = marks.near
			if near then near:show() end
			stands:show()
			take_pointer()
		end, is_drawn = function()
			local near = marks.near
			return (not near or near:is_drawn()) and stands:is_drawn()
		end, next_ms = function()
			local least = nil --: is(least, Optional(Number))
			for _, one in ipairs({ marks:next_ms() or math.huge, stands:next_ms() or math.huge, marks.near and marks.near:next_ms() or math.huge, said ~= "" and math.max(0, said_until - program.now_ms()) or math.huge, wants_taken ~= taken and math.max(0, wanted_since + SETTLED_MS - program.now_ms()) or math.huge }) do
				if one < (least or math.huge) then least = one end
			end
			return least
		end, close = function()
			marks:close()
			stands:close()
		end, field = function()
			local near = typed and stands:near("typed")
			if not near then return nil, 0, 0, nil end
			local field, x, y = near:field()
			return field, x, y, near.popup
		end }
	end
	--: is_function(with, { ui_windows.Inside }, { ui_windows.With })

	-- The window ------------------------------------------------------------------------------------------------------

	-- Which one is seen here: asked for again whenever something else is shown, as whatever is done is done to that one.
	local reads = false
	local function see_again()
		local own_thing = mine
		reach.find(own_thing.at, function(found)
			if found.is ~= "done" then return end
			local one = thing.read(types, found.value.type, found.value.value)
			if one then own_thing.seen, own_thing.value = found.value.at, one.value end
		end)
	end

	local function show(new, by)
		--: is(new, way.View)
		--: is(by, way.Way)
		view, view_way = new, by
		-- One after the other, as each only makes sense after those before it.
		local function text_of(one)
			--: is(one, Json)
			return values.text(values.fields(one).text)
		end
		local function again(name, list)
			--: is(name, String); is(list, List(Change))
			attempt(function()
				for _, one in ipairs(values.items(own_fields[name])) do
					local step = program.look.again_from(one)
				local change = step and look_change(text_of(one), step) or program.doing.again(one) or new.again and new.again(one)
					if not change then return false end
					list[#list + 1] = change
				end
				return true
			end)
		end
		again("done", done)
		again("undone", undone)
		local session = nil --: is(session, Optional(String))
		local said_session = own_fields.session
		if type(said_session) == "string" then session = said_session end
		local place = placed.read(own_fields.place)
		local function items()
			local all, here, scores, out = {}, { mine }, {}, {}
			--: is(all, List(String)); is(here, List(Thing)); is(scores, Map(String, Number)); is(out, List(palettes.Item))
			local picked = chosen()
			if #picked == 0 then picked = here end
			local function add(what, is_wanted)
				--: is(what, List(Thing))
				--: is(is_wanted, Function({ String }, { Boolean }))
				local contexts, _, ids = contexts_of(what), actions_for(what)
				for i, id in ipairs(ids) do
					if id == "find" or scores[id] or not is_wanted(id) then continue end
					-- What is done often comes first, and else the order stays.
					all[#all + 1], scores[id] = id, program.usage.score(contexts, id) - i * 1e-6
				end
			end
			local function is_here(id)
				--: is(id, String)
				local person = people[id]
				return person ~= nil and person.is_here == true
			end
			add(picked, function(id) return not is_here(id) end)
			add(here, is_here)
			table.sort(all, function(a, b) return (scores[a] or 0) > (scores[b] or 0) end)
			for _, id in ipairs(all) do
				local what = is_here(id) and here or picked
				local one = what[1]
				out[#out + 1] = { key = "do " .. id, is_last = people[id] and people[id].is_last, label = label_of(id), words = people[id] and people[id].words, note = one and (#what > 1 and #what .. " items" or one.name) or "", hint = bindings.shown(program.bindings, id), run = function() run(id, what, { via = "palette", at = nil }, nil) end }
			end
			return out
		end
		--: is_function(items, {}, { List(palettes.Item) })
		count = count + 1
		local stop_following = nil --: is(stop_following, Optional(Function({}, {})))
		-- What is there under its name can be another one by now.
		local function looked()
			new.looked()
			-- One that reads the thing sees it when that is there.
			if not reads then see_again() end
		end
		--: is(looked, following.Hear)
		local function follow()
			local before = stop_following
			if before then before() end
			local folder_at, name = thing.place_of(mine.at)
			stop_following = folder_at and program.follow(folder_at, name, looked) or nil
		end
		local now_own = { id = count, thing = mine, moved = function(at, name)
			mine = { at = at, seen = at, type = mine.type, name = name, value = mine.value, can = mine.can }
			if own then own.thing = mine end
			see_again()
			noted:wrote("name")
			if opened then opened.set_title(name) end
			follow()
		end, renamed = function(from, to) if new.things then new.things.renamed(from, to) end end, looked = looked, go_to = function()
			local window = opened
			if window then window.go_to() end
		end, come_forward = function()
			local window = opened
			if window then window.come_forward() end
		end, view = new.out, out = function()
			local out, spots = new.out(), kept:out()
			-- What is typed is written down by itself (everything.written).
			spots.fields = {}
			local fields_out = { at = mine.at, kept = kept_json.write(spots) } --: is(fields_out, Map(String, Json))
			if out ~= nil then fields_out.view = out end
			fields_out.done, fields_out.undone, fields_out.session = told_of(done), told_of(undone), session
			local last_place = place
			if last_place then fields_out.place = placed.out(last_place) end
			local now_open = opened
			if now_open then
				local w, h = now_open.size()
				fields_out.w, fields_out.h = w, h
			end
			return { is = "object", fields = fields_out }
		end, close = function() if opened then opened.close() end end, say = say, did = did, actions = items, folder = function() return thing.part(types, mine, KIND) end } --: is(now_own, Own)
		own = now_own
		local over_paths = {} --: is(over_paths, List(String))
		local function target()
			-- What it would go into: a folder that is seen here, or this one.
			local own_things = new.things
			local one = own_things and own_things.at(over_paths)
			return one and thing.part(types, one, KIND) or thing.part(types, mine, KIND)
		end
		--: is_function(target, {}, { Optional(Thing) })
		local first_size, w, h = nil, own_fields.w, own_fields.h --: is(first_size, Optional(ui_windows.Size))
		if type(w) == "number" and type(h) == "number" and w >= 1 and h >= 1 then
			first_size = { w = math.floor(w), h = math.floor(h) }
		end
		local window, why = program.windows:open({ title = mine.name, person = person, kept = kept, bare = true, floats = true, size = new.size, first = first_size, session = { id = session, began = function(id)
				session = id
				program.save()
			end, place = place, moved = function(now)
				place = now
				program.save()
			end, restored = function(workspace) if workspace then program.restored(now_own, workspace) end end }, shape = new.shape and function()
				local win = inside and inside.win
				if win then
					local shift, ctrl, alt, super = win:modifiers()
					for name, is_held in pairs({ shift = shift, ctrl = ctrl, alt = alt, super = super }) do
						if is_held and bindings.has(program.bindings, "any shape", "resize", name) then return nil end
					end
				end
				return new.shape and new.shape()
			end or nil, min_w = 24, min_h = 24, with = with,
			edge = edged(function()
				local seen = seen_now()
				return new.is_paper and seen.line or nil, new.is_shaped and new.is_shaped() and 0 or seen.round.window
			end), behind = function(can, is_free)
				program.look.blurs(can)
				local seen, win = seen_now(), inside and inside.win
				if win then win:edgeless(new.is_shaped ~= nil and new.is_shaped()) end
				if not new.is_paper or seen.window >= 1 or not seen.blurs.window then return nil end
				return is_free and seen.round.window or 0
			end, frame = function(root) return root end, paused = program.save, used = program.save, log = program.log,
			root = shown.new({ person = person, kept = kept, page = function() return program.layout(new.page(), items) end, large = new.large, pictures = new.pictures, documents = new.documents }),
			passing = { under = function(paths)
				over_paths = paths
				local own_things = new.things
				if own_things then own_things.over(paths) end
			end, lifted = function(paths)
				-- While it's edited, the hand is for that.
				if editing or not bindings.has(program.bindings, "carry", "thing", "thing:drag") then return nil, nil end
				local what = what_at(paths)
				local where = what[1] ~= mine and paths[1] or ""
				return offered_of(what, "carry"), where
			end, copied = function() return nil end, takes = function(given, is_dragged)
				if not is_dragged then return nil end
				return program.takes(given)
			end, over = function(is_over)
				local own_things = new.things
				if own_things and not is_over then own_things.over(nil) end
			end, take = function(given)
				program.take(given, target(), now_own, nil)
				if new.things then new.things.over(nil) end
			end },
			closed = function(lost)
				local closing = new.closing
				if closing then closing() end
				local out, stop = now_own.out(), stop_following
				if stop then stop() end
				for _, each in ipairs(stops) do each() end
				local is_unsaved = new.unsaved ~= nil and new.unsaved()
				if program.gone(now_own, lost ~= nil, out, is_unsaved, is_unsaved or #done > 0 or #undone > 0) and opened then opened.forget() end
				new.close(function() program.left(now_own) end)
			end })
		if not window then
			new.close(way.nothing)
			return told(nil, why or "there is no window")
		end
		opened = window
		kept:hear(function(name, how, edit, field) program.edited(now_own, name, how, edit, field) end)
		follow()
		told(now_own, "")
	end
	--: is_function(show, { way.View, way.Way }, {})

	local content, readers = nil, {}
	--: is(content, Optional(results.Result(String))); is(readers, List(results.Told(String)))
	local function ask_way(i)
		--: is(i, Number)
		local by = program.ways[i]
		if not by then return told(nil, "Can't show “" .. mine.name .. "”: unsupported file type.") end
		local part = thing.part(types, mine, by.shows)
		if not part then return ask_way(i + 1) end
		-- Which one it is that was read or written here last: only that one is ever replaced.
		local exact_at = nil --: is(exact_at, Optional(String))
		reads = false
		local function read_again(hear)
			--: is(hear, results.Told(String))
			reads = true
			local own_thing = mine
			reach.find(own_thing.at, function(found)
				if found.is ~= "done" then return hear(found) end
				local one = thing.read(types, found.value.type, found.value.value)
				local now = one and thing.part(types, one, by.shows)
				local at = now and now.value.at
				if type(at) ~= "string" then return hear(results.failed("The file was replaced by something else.")) end
				reach.call(at, "read", nil, function(got)
					if got.is ~= "done" then return hear(got) end
					local value = got.value.value
					if type(value) ~= "string" then return hear(results.failed("It has no readable content.")) end
					exact_at = at
					if one then own_thing.seen, own_thing.value = found.value.at, one.value end
					hear(results.done(value))
				end)
			end)
		end
		--: is_function(read_again, { results.Told(String) }, {})
		local frame = { reshape = function(within, cannot)
			local one = opened
			if one then one.reshape(within, cannot) else cannot() end
		end, after = function(ms, f) kept:timers():after(ms, f) end } --: is(frame, planes.Frame)
		by.open({ frame = frame, applied = program.applied(mine.at), thing = mine, part = part, saved = own_fields.view, reach = reach, types = types, person = program.person, kept = kept, now_ms = program.now_ms, log = program.log, say = say, did = add_done, seen = function(id, one) return program.look.seen(id, look_key(one.at)) end, keep = program.save, edited = edit, copy = function(offered) if opened then opened.copy(offered) end end,
			read_again = read_again, replace = function(bytes, hear)
				local at = exact_at
				if not at then return hear(results.failed("The file hasn't been loaded.")) end
				reach.call(at, "replace", bytes, function(got)
					if got.is ~= "done" then return hear(got) end
					local value = got.value.value
					local new_at = type(value) == "table" and value.is == "object" and value.fields.at or nil
					exact_at = type(new_at) == "string" and new_at or nil
					see_again()
					hear(results.done(true))
				end)
			end, note = function() if own then program.kept_at_once(own) end end, key = function(id) return bindings.shown(program.bindings, id) end, label = function(id)
				local one = people[id]
				return one and one.label or id
			end, key = function(id) return bindings.shown(program.bindings, id) end, at = function() return mine.at end, follow = function(folder_at, hear) stops[#stops + 1] = program.follow(folder_at, nil, function() hear() end) end, add = function(name, bytes) program.add(name, bytes, (thing.place_of(mine.at)), own) end,
			put_in_trash = function(bytes, hear) program.doing.put_in_trash(mine.at, bytes, function(why) hear(why) end) end,
			small = program.small, small_again = program.small_again, run = function(id, what) run(id, what, { via = "key", at = nil }, nil) end, begins = function(hear)
				reach.call(part.at, "read_part", { is = "object", fields = { from_byte = 0, count_bytes = way.BEGINS } }, function(got)
					if got.is ~= "done" then return hear(got) end
					local value = got.value.value
					if type(value) ~= "string" then return hear(results.failed("It has no readable content.")) end
					hear(results.done(value))
				end)
			end, read = function(hear)
				local there = content
				if there then return hear(there) end
				readers[#readers + 1] = hear
				if #readers > 1 then return end
				read_again(function(result)
					content = result
					for _, each in ipairs(readers) do each(result) end
				end)
			end }, function(new)
				if new then return show(new, by) end
				ask_way(i + 1)
			end)
	end
	--: is_function(ask_way, { Number }, {})
	ask_way(1)
end
--: is_function(M.open, { Program, Thing, Optional(Json), Function({ Optional(Own), String }, {}) }, {})

return M
