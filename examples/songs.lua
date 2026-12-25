-- 100,000 songs in one window or several, and in pages on other devices: search, choose, rename and delete them, and take each
-- of that back. All show the same songs. What there is to see is described in example.song_page, how it looks in example.song_looks;
-- this has no windows of its own.
--
--   program(options) -> { songs, place, handing, windows, page, out }
--     open: called for each window, also for those that the person asks for later; without it there are none. saved: what out() gave some time.
--     handed: what windows get in place of what is handed out, for tests.
--     songs: the thing, which knows of no UI. place: that of the windows. handing: example.song_handing, what pages are handed and what belongs to each
--       device. page(place, window) -> form, page(look) of ui.things: what there is to see for that device in that window of it. windows: those that are open, each { title, root, frame, kept, view, closed }
--       for ui.window or ui.trial; closed() has to be called when it was
--     out() -> all that the person has done and where they are, as plain data
local elements = require("ui.elements")
local frames = require("example.frame")
local handed_out = require("example.song_handed")
local handings = require("example.song_handing")
local histories = require("things.history")
local keeping = require("ui.kept")
local shown = require("ui.shown")
local song_looks = require("example.song_looks")
local song_page = require("example.song_page")
local song_view = require("example.song_view")
local songs_of = require("example.songs")

-- How much the history of each place may take before the oldest steps go, bytes.
local HISTORY = 4e6
-- The place of all windows, as somebody sits before all of them. Devices have ids of hex digits.
local HERE = "window"

--: Root = Function({ String }, { elements.Element })
--: Window = { title = String, name = String, root = Root, frame = Function({ elements.Element, Function({}, {}) }, { elements.Element }), kept = keeping.Kept, view = song_view.View, closed = Function({}, {}) }
--: Shape = { name = String, form = String }
-- history: only of an older version, which had a single one.
--: Saved = { songs = songs_of.Saved, history = Optional(histories.Saved), places = Optional(handings.Saved), ui = keeping.Saved, windows = List(Shape) }
--: Options = { person = elements.Person, now_ms = Function({}, { Number }), count = Number, saved = Optional(Saved), open = Optional(Function({ Window }, {})), handed = Optional(Function({ handed_out.Songs }, { handed_out.Songs })) }

-- Where things were in the first two looks, which were written by hand and each had names of its own.
local BEFORE = { ["/undo/button"] = "/actions/undo", ["/redo/button"] = "/actions/redo", ["/form/button"] = "/actions/form",
	["/again/button"] = "/actions/again", ["/List"] = "/actions/form", ["/New window"] = "/actions/again" }
--: is(BEFORE, Map(String, String))

-- What was kept by an older version of this program, with the names of today.
local function brought_over(ui)
	--: is(ui, keeping.Saved)
	for _, focus in pairs(ui.focus) do
		focus.path = BEFORE[focus.path] or focus.path:match("^/list/.*/title/rename$") and focus.path .. "/field" or focus.path
	end
	return ui
end

return function(o)
	--: is(o, Options)
	local person, saved, open = o.person, o.saved, o.open
	local songs, kept, places = songs_of.new(songs_of.invented(o.count)), keeping.new(saved and brought_over(saved.ui)), saved and saved.places
	if saved and saved.history and not places then
		local windows = {}
		--: is(windows, Map(String, handings.Open))
		local one = { history = saved.history, windows = windows }
		--: is(one, handings.SavedPlace)
		places = { [HERE] = one }
	end
	local handing = handings.new({ songs = songs, most = HISTORY, saved = places })
	-- Only now, so that it's known where the songs were that are deleted.
	if saved then songs:restore(saved.songs) end
	handing:let_in(HERE)
	local handed = o.handed and o.handed(handing.handed.songs) or handing.handed.songs
	local windows = {}
	--: is(windows, List(Window))

	local frame = frames(person, "Songs")

	local function window(name, form, again)
		--: is(name, String)
		--: is(form, String)
		--: is(again, Function({}, {}))
		local its_own = kept:under(name)
		local view = song_view.new({ songs = handed, place = HERE, kept = its_own, now_ms = o.now_ms, form = form, again = again })
		local page = song_page(view)
		local root = shown.new({ person = person, kept = its_own, page = function()
			return page(view:form() == "tiles" and song_looks.tiles or song_looks.list)
		end })
		local one = { title = "Songs", name = name, root = root, frame = frame, kept = its_own, view = view, closed = function()
			-- The last one is there again next time.
			if #windows == 1 then return end
			for i, other in ipairs(windows) do
				if other.name == name then
					table.remove(windows, i)
					break
				end
			end
			kept:forget(name)
		end }
		--: is(one, Window)
		windows[#windows + 1] = one
		return one
	end
	--: is_function(window, { String, String, Function({}, {}) }, { Window })

	-- It starts anew: nothing chosen, nothing searched, at the start.
	local function again()
		local highest = 0
		for _, one in ipairs(windows) do highest = math.max(highest, tonumber(one.name) or 0) end
		local one = window(tostring(highest + 1), "list", again)
		one.view:search():ask()
		if open then open(one) end
	end
	--: is_function(again, {}, {})

	if open then
		for _, shape in ipairs(saved and saved.windows or {}) do window(shape.name, shape.form, again) end
		for _, one in ipairs(windows) do open(one) end
		if #windows == 0 then again() end
	end

	return { songs = songs, place = HERE, handing = handing, windows = windows, page = function(place, name)
		--: is(place, String)
		--: is(name, String)
		local form, its = handing:open(place, name)
		local its_own = keeping.new(its)
		local view = song_view.new({ songs = handing.handed.songs, place = place, kept = its_own, now_ms = o.now_ms, form = form, again = function() end })
		-- As in a new window.
		if not its then view:search():ask() end
		return form, song_page(view)
	end, out = function()
		local shapes = {}
		--: is(shapes, List(Shape))
		for i, one in ipairs(windows) do shapes[i] = { name = one.name, form = one.view.as } end
		local out = { songs = songs:out(), places = handing:out(), ui = kept:out(), windows = open and shapes or saved and saved.windows or shapes }
		--: is(out, Saved)
		return out
	end }
end
