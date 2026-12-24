-- 100,000 songs in one window or several: search, choose, rename and delete them, and take each of that back. What there is
-- to see is described in example.song_page, how it looks in example.song_looks; this has no windows of its own.
--
--   program(options) -> { songs, windows, out }
--     open: called for each window, also for those that the person asks for later. saved: what out() gave some time.
--     songs: the thing, which knows of no UI. windows: those that are open, each { title, root, frame, kept, view, closed }
--       for ui.window or ui.trial; closed() has to be called when it was
--     out() -> all that the person has done and where they are, as plain data
local elements = require("ui.elements")
local frames = require("example.frame")
local histories = require("things.history")
local keeping = require("ui.kept")
local shown = require("ui.shown")
local song_looks = require("example.song_looks")
local song_page = require("example.song_page")
local song_view = require("example.song_view")
local songs_of = require("example.songs")

-- How much the history may take before the oldest steps go, bytes.
local HISTORY = 4e6

--: Root = Function({ String }, { elements.Element })
--: Window = { title = String, name = String, root = Root, frame = Function({ elements.Element, Function({}, {}) }, { elements.Element }), kept = keeping.Kept, view = song_view.View, closed = Function({}, {}) }
--: Shape = { name = String, form = String }
--: Saved = { songs = songs_of.Saved, history = histories.Saved, ui = keeping.Saved, windows = List(Shape) }
--: Options = { person = elements.Person, now_ms = Function({}, { Number }), count = Number, saved = Optional(Saved), open = Function({ Window }, {}) }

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
	local person, saved = o.person, o.saved
	local songs, kept = songs_of.new(songs_of.invented(o.count), histories.new(HISTORY, saved and saved.history)),
		keeping.new(saved and brought_over(saved.ui))
	local windows = {}
	--: is(windows, List(Window))

	local frame = frames(person, "Songs")

	local function window(name, form, again)
		--: is(name, String)
		--: is(form, String)
		--: is(again, Function({}, {}))
		local its_own = kept:under(name)
		local view = song_view.new({ songs = songs, kept = its_own, now_ms = o.now_ms, form = form, style = person.style(16),
			again = again })
		local page = song_page(view)
		local root = shown.new({ person = person, kept = its_own, now_ms = o.now_ms, page = function()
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
		o.open(one)
	end
	--: is_function(again, {}, {})

	for _, shape in ipairs(saved and saved.windows or {}) do window(shape.name, shape.form, again) end
	-- Only now, so that the views know where the songs were that are deleted.
	if saved then songs:restore(saved.songs) end
	for _, one in ipairs(windows) do o.open(one) end
	if #windows == 0 then again() end

	return { songs = songs, windows = windows, out = function()
		local history, shapes = songs.history, {}
		--: is(shapes, List(Shape))
		for i, one in ipairs(windows) do shapes[i] = { name = one.name, form = one.view.as } end
		local out = { songs = songs:out(), history = history and history:out() or { done = {}, undone = {} }, ui = kept:out(),
			windows = shapes }
		--: is(out, Saved)
		return out
	end }
end
