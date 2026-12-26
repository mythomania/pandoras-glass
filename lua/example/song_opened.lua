-- What is open in the windows of each place that somebody uses the songs in, for the next start, in the program's own store
-- (docs/store.md, "A program's own store"): on a thing for the place, one for each window.
--
--   song_opened.new(own) -> song_handing's Opened, for the places of others
--   song_opened.windows(own) -> what keep_windows was given last, or nil: which windows this program has open, and what in them
local handings = require("example.song_handing")
local keeping = require("ui.kept")
local owns = require("example.own")

local M = {}

--: Shape = { name = String, form = String }
--: Windows = { ui = keeping.Saved, windows = List(Shape) }

function M.windows(own)
	--: is(own, owns.Own)
	local thing, shapes = own.program.named("windows"), {}
	--: is(shapes, List(Shape))
	local ui = own:ui(thing)
	if not ui then return nil end
	for name, form in (thing.text("windows") or ""):gmatch("(%S+) (%S+)") do shapes[#shapes + 1] = { name = name, form = form } end
	return { ui = ui, windows = shapes }
end
--: is_function(M.windows, { owns.Own }, { Optional(Windows) })

function M.keep_windows(own, all)
	--: is(own, owns.Own)
	--: is(all, Windows)
	local list = {}
	--: is(list, List(String))
	for i, one in ipairs(all.windows) do list[i] = one.name .. " " .. one.form end
	own:put_ui(own.program.named("windows"), all.ui, { kind = "windows", windows = table.concat(list, "\n") }, nil)
end

function M.new(own)
	--: is(own, owns.Own)
	local program = own.program
	local places = program.named("places")
	local function place_of(name)
		--: is(name, String)
		return program.named("place " .. name)
	end
	local function window_of(place, window)
		--: is(place, String)
		--: is(window, String)
		return program.named("open " .. window .. " in " .. place)
	end
	return {
		all = function()
			local all = {}
			--: is(all, Map(String, Map(String, handings.Open)))
			for _, place in ipairs(places.parts()) do
				local windows, name = {}, place.text("place")
				--: is(windows, Map(String, handings.Open))
				for _, thing in ipairs(place.parts()) do
					local window, saved = thing.text("window"), own:ui(thing)
					if window and saved then windows[window] = { form = thing.text("form") or "list", saved = saved, used = thing.number("used") or 0 } end
				end
				if name and next(windows) ~= nil then all[name] = windows end
			end
			return all
		end,
		put = function(place, window, open)
			own:put(place_of(place), { kind = "place", place = place }, places)
			own:put_ui(window_of(place, window), open.saved, { kind = "open", window = window, form = open.form, used = open.used }, place_of(place))
		end,
		forget = function(place, window) own:forget(window_of(place, window)) end,
	}
end
--: is_function(M.new, { owns.Own }, { handings.Opened })

return M
