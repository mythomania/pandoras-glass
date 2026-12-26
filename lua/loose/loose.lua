-- Things that are simply there: pasted or dropped, shown as themselves, kept until somebody deletes them. This file puts the others together, which don't know
-- each other: loose.taking (what comes from other programs), telling (what it is), holding (where it is kept), the views (how it's shown and what can
-- be done with it there), handing (how other programs get it), finding (all of it), and ui.window, which shows any of that.
--
--   loose(options) -> { open(), sync() }; open(): the list of all things. sync(): shows what is to be shown according to the store, and nothing else;
--     it's done by itself from then on
--   options: system: what linux.system gives, as far as it's used here; windows: ui.window's; passed: linux.passing's; frame: for the
--     list, where the compositor draws no title bar
local card_view = require("loose.card_view")
local changes = require("things.changes")
local elements = require("ui.elements")
local films = require("film.film")
local finding = require("loose.finding")
local handing = require("loose.handing")
local holding = require("loose.holding")
local keeping = require("ui.kept")
local look = require("loose.look")
local looks = require("ui.looks")
local memories = require("bind.memory")
local paints = require("draw.paint")
local picture_view = require("loose.picture_view")
local pictures = require("picture.picture")
local players = require("film.player")
local png_file = require("draw.png_file")
local selections = require("window.selections")
local shown = require("ui.shown")
local smalls = require("loose.smalls")
local sound_view = require("loose.sound_view")
local sources = require("film.source")
local taking = require("loose.taking")
local text_view = require("loose.text_view")
local things = require("ui.things")
local views = require("loose.view")
local windows = require("ui.window")

--: System = { now_ms = Function({}, { Number }), memory = memories.Memory, wake = Function({ Function({}, {}), Optional(Number) }, {}), open_picture = Function({ sources.From, pictures.Opened }, { pictures.Request }),
--:     read_picture = Function({ sources.From, pictures.Wanted, pictures.Shown }, { pictures.Request }), open_film = Function({ films.From, Function({ Optional(films.Film), Optional(String) }, {}) }, { films.Request }), problem_with_films = Function({}, { Optional(String) }), play_film = Function({ films.Film, Optional(players.Wanted) }, { players.Player }) }
--: Passed = { put = Function({ String, String }, { Optional(String), Optional(String) }) }
--: Options = { system = System, windows = windows.Windows, person = elements.Person, held = holding.Holding, passed = Passed, is_file = Function({ String }, { Boolean }), read_file = Function({ String }, { Optional(String), Optional(String) }), frame = Function({ elements.Element, Function({}, {}) }, { elements.Element }), log = Function({ String }, {}) }
--: Shown = { opened = Optional(windows.Opened), item = String }

-- What nobody else needs to understand: that it's one of these things, so that it isn't dropped on itself, and which field a tool sets, as only the types can
-- be seen while it's held over something.
local OURS, SETS = "application/x-everything-thing", "application/x-everything-sets."
-- What a file is called that has no name, and how names end.
local NAMES = { picture = "Picture", film = "Film", sound = "Sound", file = "File", text = "Text", tool = "Tool" }
--: is(NAMES, Map(String, String))
local ENDINGS = { ["image/png"] = ".png", ["image/jpeg"] = ".jpg", ["image/gif"] = ".gif", ["image/webp"] = ".webp", ["image/avif"] = ".avif", ["image/bmp"] = ".bmp", ["image/tiff"] = ".tiff",
	["audio/wav"] = ".wav", ["audio/flac"] = ".flac", ["audio/ogg"] = ".ogg", ["audio/mpeg"] = ".mp3", ["audio/mp4"] = ".m4a", ["audio/webm"] = ".webm", ["audio/x-matroska"] = ".mka", ["image/heic"] = ".heic",
	["video/mp4"] = ".mp4", ["video/quicktime"] = ".mov", ["video/webm"] = ".webm", ["video/x-matroska"] = ".mkv", ["application/pdf"] = ".pdf", ["application/zip"] = ".zip" }
--: is(ENDINGS, Map(String, String))
-- A copy is made in memory.
local MOST = 256 * 2 ^ 20

return function(o)
	--: is(o, Options)
	local sys, held, encode, problem, noted = o.system, o.held, png_file(o.system.memory), "", changes.new()
	--: is(problem, String)
	local open_all = nil
	--: is(open_all, Optional(Function({}, {})))

	local function name_of(item) return item.title or NAMES[item.shows] or "Thing" end
	--: is_function(name_of, { holding.Item }, { String })
	local function says(text)
		--: is(text, String)
		if text ~= "" then o.log(text) end
		problem = text
		noted:wrote("said")
	end

	-- What goes to other programs --------------------------------------------------------------------

	local function offered_of(id)
		--: is(id, String)
		local item = held:item(id)
		if not item then return nil end
		local sets, path, offered = item.sets, item.path, nil
		--: is(offered, Optional(selections.Offered))
		if sets then
			offered = { types = { SETS .. sets }, write = function(_, give) give(item.to) end }
		elseif item.text then
			offered = handing.text(item.text)
		elseif path then
			local crop, more, name = item.crop, {}, name_of(item)
			--: is(more, List(handing.Other))
			local function png(done)
				--: is(done, Function({ Optional(String), Optional(String) }, {}))
				local wanted = { part = crop }
				--: is(wanted, pictures.Wanted)
				sys.read_picture({ path = path, bytes = nil }, wanted, function(image, why)
					if image then done(encode(image), nil) else done(nil, why) end
				end)
			end
			if (item.shows == "picture" or item.shows == "film") and (crop or item.type ~= "image/png") then more[1] = { type = "image/png", bytes = png } end
			local function put(ending, bytes, done, why)
				--: is(ending, String)
				--: is(bytes, Optional(String))
				--: is(done, Function({ Optional(String), Optional(String) }, {}))
				--: is(why, Optional(String))
				if not bytes then return done(nil, why) end
				local whole = name:lower():sub(-#ending) == ending and name or ending == ".png" and crop and name:gsub("%.%w+$", "") .. ending or name:find("%.%w+$") and name or name .. ending
				done(o.passed.put(whole, bytes))
			end
			offered = handing.file({ type = not crop and item.type or nil, read = o.read_file, more = more, log = says, path = function(done)
				if crop then return png(function(bytes, why) put(".png", bytes, done, why) end) end
				if item.size > MOST then return done(nil, name .. " is too large to be handed to other programs") end
				local bytes, why = o.read_file(path)
				put(ENDINGS[item.type or ""] or "", bytes, done, why)
			end })
		end
		if not offered then return nil end
		local types, write = { OURS }, offered.write
		--: is(types, List(String))
		for _, one in ipairs(offered.types) do types[#types + 1] = one end
		return { types = types, write = function(mime, give)
			if mime == OURS then give(id) else write(mime, give) end
		end }
	end
	--: is_function(offered_of, { String }, { Optional(selections.Offered) })

	-- What comes from them ---------------------------------------------------------------------------

	local function takes(given, is_dragged)
		--: is(given, selections.Given)
		--: is(is_dragged, Boolean)
		for one in pairs(given.types) do if one:find(SETS, 1, true) == 1 then return nil end end
		if is_dragged and given.types[OURS] then return nil end
		return taking.type_of(given.types)
	end
	--: is_function(takes, { selections.Given, Boolean }, { Optional(String) })
	local function take(given)
		--: is(given, selections.Given)
		taking.take(given, { is_there = o.is_file, later = function() end }, function(came, why)
			held:bring(came, function(ids, trouble) says(trouble or why or #ids == 0 and "There was nothing in it that can be kept." or "") end)
		end)
	end

	-- One thing --------------------------------------------------------------------------------------

	local function view_of(item, around)
		--: is(item, holding.Item)
		--: is(around, views.Around)
		local id, path, label = item.id, item.path or "", name_of(item)
		-- As it is by then.
		local function now() return held:item(id) or item end
		--: is_function(now, {}, { holding.Item })
		-- Of a film, its first picture. Nothing here plays it yet.
		if item.shows == "picture" or item.shows == "film" and item.width > 1 then
			return picture_view({ around = around, open = function(done) return sys.open_picture({ path = path, bytes = nil }, done) end, width = item.width, height = item.height,
				part = function() return now().crop end, crop = function(part) held:crop(id, part) end, label = label })
		elseif item.shows == "text" then
			return text_view({ around = around, text = function() return now().text or "" end, write = function(text) held:write(id, text) end, label = label })
		elseif item.shows == "sound" then
			return sound_view({ around = around, open = function(done) return sys.open_film({ path = path }, done) end, play = function(film) return sys.play_film(film, nil) end,
				length = item.length, label = label, after = function() return now().when_done == "delete" and "Deleted when done" or nil end,
				finished = function() if now().when_done == "delete" then held:delete({ id }) end end })
		elseif item.shows == "tool" then
			return card_view({ around = around, title = label, line = "Drag this over a sound", is_tool = true })
		end
		return card_view({ around = around, title = label, line = item.shows == "film" and (sys.problem_with_films() or "This film can't be opened.") or item.type or "File", is_tool = false })
	end
	--: is_function(view_of, { holding.Item, views.Around }, { views.View })

	-- What can be set there, by the field; anything else a tool is for nothing.
	local function can_set(item, field) return item.shows == "sound" and field == "when_done" end
	--: is_function(can_set, { holding.Item, String }, { Boolean })
	local function toggle_delete(item)
		--: is(item, holding.Item)
		local is_on = item.when_done == "delete"
		held:set(item.id, "when_done", not is_on and "delete" or nil, is_on and "keeping it when done" or "“delete when done”")
	end

	local function show_one(view)
		--: is(view, holding.View)
		local found = held:item(view.item)
		if not found then return nil end
		local item, kept = found, keeping.new(nil)
		--: is(item, holding.Item)
		local id, opened = item.id, nil
		--: is(opened, Optional(windows.Opened))
		local one, undoing = view_of(item, { person = o.person, kept = kept, now_ms = sys.now_ms, log = says }), held:undoing(id)
		local win = nil
		--: is(win, Optional(Function({ selections.Offered }, {})))
		local function put_away() if opened then opened.close() end end
		local function items()
			local back, forth = undoing.says()
			local now, out = held:item(id) or item, one.items()
			local function add(all)
				--: is(all, things.Item)
				out[#out + 1] = all
			end
			if can_set(now, "when_done") then
				add({ key = "when done", text = "Delete when done", checked = now.when_done == "delete" and "true" or "false", press = function() toggle_delete(now) end })
			end
			add({ key = "undo", text = back and "Undo " .. back or "Undo", off = not back, press = function() undoing.step(false) end, keys = { "ctrl+z" }, line = #out > 0 })
			add({ key = "redo", text = forth and "Redo " .. forth or "Redo", off = not forth, press = function() undoing.step(true) end, keys = { "ctrl+shift+z", "ctrl+y" } })
			add({ key = "copy", text = "Copy", line = true, press = function()
				local offered = offered_of(id)
				if offered and win then win(offered) end
			end })
			add({ key = "away", text = "Put away", press = put_away, keys = { "ctrl+w" } })
			add({ key = "delete", text = "Delete", press = function() held:delete({ id }) end, keys = { "delete" } })
			add({ key = "all", text = "All things", press = function() if open_all then open_all() end end, keys = { "ctrl+f" }, line = true })
			return out
		end
		--: is_function(items, {}, { List(things.Item) })
		local function page()
			local described = one.page()
			return { title = described.title, look = described.look, top = described.top, main = described.main, menu = items }
		end
		--: is_function(page, {}, { things.Page })
		local is_closed = false
		local new, why = o.windows:open({ title = name_of(item), person = o.person, kept = kept, bare = true, floats = true, size = one.size, min_w = 24, min_h = 24,
			frame = o.frame, paused = function() end, log = o.log, menu = { look = one.page().look, items = items },
			root = shown.new({ person = o.person, kept = kept, page = page, large = one.large, pictures = one.pictures }),
			closed = function(lost)
				is_closed = true
				one.close()
				-- At the end of a session nobody put it away.
				if not lost then held:put_away(view.id) end
			end,
			passing = { lifted = function() return offered_of(id), "" end, copied = function() return offered_of(id) end, takes = function(given, is_dragged)
					local now = held:item(id)
					for field in pairs(given.types) do
						local sets = field:sub(1, #SETS) == SETS and field:sub(#SETS + 1)
						if sets and now and can_set(now, sets) then return field end
					end
					return takes(given, is_dragged)
				end, over = function(is_over) one.over(is_over) end, take = function(given)
					for field in pairs(given.types) do
						if field:sub(1, #SETS) == SETS then
							return given.read(field, function(value)
								given.done()
								if value then held:set(id, field:sub(#SETS + 1), value, "“delete when done”") end
							end)
						end
					end
					take(given)
				end } })
		if not new then
			one.close()
			says(why or "it can't be shown")
			return nil
		end
		opened, win = new, new.copy
		return { close = function() if not is_closed then new.close() end end, put = new.put, copy = new.copy, copied = new.copied, set_title = new.set_title, size = new.size, forget = new.forget, go_to = new.go_to, reshape = new.reshape, come_forward = new.come_forward, pass_on = new.pass_on }
	end
	--: is_function(show_one, { holding.View }, { Optional(windows.Opened) })

	-- Which are shown --------------------------------------------------------------------------------

	local out, is_due = {}, false
	--: is(out, Map(String, Shown))
	local reader = nil
	--: is(reader, Optional(changes.Reader))
	-- Opening a window waits for the compositor, and meanwhile what is due elsewhere is done.
	local is_opening = false
	local function sync()
		if is_opening then return sys.wake(sync, sys.now_ms() + 10) end
		is_due, is_opening = false, true
		local wanted = reader and changes.reading(reader, function() return held:views() end) or held:views()
		local still = {}
		--: is(still, Map(String, Boolean))
		for _, view in ipairs(wanted) do
			still[view.id] = true
			-- One that can't be shown isn't tried again and again.
			if not out[view.id] then
				local opened, why = attempt(function() return show_one(view) end)
				if why then o.log(why) end
				out[view.id] = { opened = opened, item = view.item }
			end
		end
		for id, one in pairs(out) do
			if not still[id] then
				out[id] = nil
				if one.opened then one.opened.close() end
			end
		end
		is_opening = false
	end
	reader = changes.reader(function()
		-- Not in the middle of a change.
		if not is_due then sys.wake(sync, sys.now_ms()) end
		is_due = true
	end)

	-- All of them ------------------------------------------------------------------------------------

	local list = nil
	--: is(list, Optional(windows.Opened))
	local blank = { px = sys.memory.UInt32s(1), w = 1, h = 1 }
	--: is(blank, paints.Image)
	local function open_list()
		-- No program can bring its window to the front by itself, but a new one comes there.
		if list then list.close() end
		local kept = keeping.new(nil)
		local small, stop = smalls({ read = sys.read_picture, side = function() return math.floor(look.SIDE * o.person.style(16).size * 2) end, log = o.log })
		local found = finding({ person = o.person, kept = kept, now_ms = sys.now_ms, find = function(words) return held:find(words) end, item = function(id) return held:item(id) end,
			small = small, blank = blank, delete = function(ids) held:delete(ids) end, undoing = held:undoing(nil), said = function()
				noted:read("said")
				return problem
			end, show = function(ids) for _, id in ipairs(ids) do held:show(id) end end })
		local mine = nil
		--: is(mine, Optional(windows.Opened))
		local new, why = o.windows:open({ title = "Things", person = o.person, kept = kept, frame = o.frame, paused = function() end, log = o.log,
			root = shown.new({ person = o.person, kept = kept, page = found.page, pictures = found.pictures }), closed = function()
				stop()
				if list == mine then list = nil end
			end, passing = { lifted = function(paths)
					local id, path = found.item_at(paths)
					if not id then return nil, nil end
					return offered_of(id), path
				end, copied = function()
					local id = found.chosen()[1]
					return id and offered_of(id) or nil
				end, takes = takes, over = found.over, take = take } })
		mine = new
		list = new
		if not new then o.log(why or "there is no window") end
	end
	open_all = open_list
	return { open = open_list, sync = sync }
end
