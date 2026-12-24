-- 100,000 songs in one window or several: search, choose, rename and delete them, and take each of that back. It has no
-- looks and no windows of its own.
--
--   program(options) -> { songs, windows, out }
--     looks: how a window can look, by the name that song_view calls the form; "list" is what one begins with. open:
--       called for each window, also for those that the person asks for later. saved: what out() gave some time.
--     songs: the thing, which knows of no UI. windows: those that are open, each { title, root, frame, kept, view, closed }
--       for ui.window or ui.trial; closed() has to be called when it was
--     out() -> all that the person has done and where they are, as plain data
local elements = require("ui.elements")
local frames = require("example.frame")
local histories = require("things.history")
local keeping = require("ui.kept")
local song_view = require("example.song_view")
local songs_of = require("example.songs")

-- How much the history may take before the oldest steps go, bytes.
local HISTORY = 4e6

--: Root = Function({ String }, { elements.Element })
--: Look = Function({ elements.Person, song_view.View }, { Root })
--: Window = { title = String, name = String, root = Root, frame = Function({ elements.Element, Function({}, {}) }, { elements.Element }), kept = keeping.Kept, view = song_view.View, closed = Function({}, {}) }
--: Shape = { name = String, form = String }
--: Saved = { songs = songs_of.Saved, history = histories.Saved, ui = keeping.Saved, windows = List(Shape) }
--: Options = { person = elements.Person, now_ms = Function({}, { Number }), count = Number, saved = Optional(Saved), looks = Map(String, Look), open = Function({ Window }, {}) }

return function(o)
	--: is(o, Options)
	local person, saved = o.person, o.saved
	local songs, kept = songs_of.new(songs_of.invented(o.count), histories.new(HISTORY, saved and saved.history)),
		keeping.new(saved and saved.ui)
	local windows = {}
	--: is(windows, List(Window))

	local frame = frames(person, "Songs")

	local function window(name, form, again)
		--: is(name, String)
		--: is(form, String)
		--: is(again, Function({}, {}))
		local its_own = kept:under(name)
		local view, roots = song_view.new({ songs = songs, kept = its_own, now_ms = o.now_ms, form = form, style = person.style(16),
			again = again }), {}
		--: is(roots, Map(String, Root))
		-- Each look is made when it is asked for, and then stays.
		local function root()
			local as = view:form()
			local make = roots[as]
			if not make then
				local look = o.looks[as] or error("there is no look called " .. as, 0)
				make = look(person, view)
				roots[as] = make
			end
			return { kind = "part", make = make, given = "" }
		end
		--: is_function(root, { String }, { elements.Element })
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
		one.view:search(person.style(16)):ask()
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
