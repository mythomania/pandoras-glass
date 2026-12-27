-- An audio file as its spectrogram: another view in the window of everything.ways.film (an Other of everything.ways.also), which goes on playing it. The picture is
-- everything.sound_spectrograms', on a plane like any image (everything.on_plane), so zoom and place are the window's. docs/media.md, "The spectrogram", has the reasons.
--
--   spectrograms({ tiles, look }) -> { other, plays, restyle }
--     tiles: everything.sound_spectrograms' Service. look() -> scale, colors: what the settings say (sound.spectrogram's)
--     other: the Other. It's offered for a file with sound and without video
--     plays(around, playing): the film's view in the window with this `around` is open: a Playing
--     restyle(): look() gives something else
--   Playing: view: the film's View, whose controls and actions this one has, too. changes: "now" is written when it plays, pauses or is somewhere else
--     open(done): another film.film Film of the file. track(): which of its sounds is heard; nil: it has none, or it has video
--     length(), position(): seconds. is_playing(). go(seconds)
--
-- A click goes to that time. The position is a line that is drawn over the tiles, so nothing is made again while it moves.
local changes = require("things.changes")
local controls = require("ui.control")
local display_list = require("draw.list")
local films = require("film.film")
local invoking = require("actions.invoking")
local larges = require("picture.large")
local on_plane = require("everything.on_plane")
local also = require("everything.ways.also")
local shown = require("ui.shown")
local sound_spectrograms = require("everything.sound_spectrograms")
local spectrogram = require("sound.spectrogram")
local timers = require("ui.timer")
local way = require("everything.way")

--: Playing = {
--:   view = way.View,
--:   changes = changes.Changes,
--:   open = Function({ films.Opened }, {}),
--:   track = Function({}, { Optional(Number) }),
--:   length = Function({}, { Number }),
--:   position = Function({}, { Number }),
--:   is_playing = Function({}, { Boolean }),
--:   go = Function({ Number }, {}),
--: }
--: Options = {
--:   tiles = sound_spectrograms.Service,
--:   look = Function({}, { String, String }),
--: }
--: Spectrograms = {
--:   other = also.Other,
--:   plays = Function({ way.Around, Playing }, {}),
--:   restyle = Function({}, {}),
--: }

local ceil, max, min = math.ceil, math.max, math.min

-- The position's line is drawn again when it's a device pixel further, but no more often and no more rarely than this (ms).
local SOONEST, LATEST = 16, 250
-- The line, and what is on both sides of it so that it's seen on light colors (logical pixels).
local LINE, EDGE, DARK = 0xFFFFFFFF, 1, 0x99000000

local Drawn = {}
Drawn.__index = Drawn
--: Paint = Function({ display_list.DisplayList, Number, Number, controls.Box, Number }, {})

function Drawn:draw(list, w, h, seen, scale)
	--: is(list, display_list.DisplayList); is(w, Number); is(h, Number); is(seen, controls.Box); is(scale, Number)
	self.paint(list, w, h, seen, scale)
end
--: extends(Drawn, shown.Large)

return function(o)
	--: is(o, Options)
	local playing_of = weak_map() --: is(playing_of, Map(way.Around, Playing))
	local styles = changes.new()

	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local playing = playing_of[around]
		local track = playing and playing.track()
		if not playing or not track then return told(nil) end
		playing.open(function(film)
			local sound = film and film.sounds[track]
			local seconds = playing.length()
			if sound and not (seconds > 0) then seconds = sound.length or 0 end
			if not film or not sound or not (seconds > 0) then
				if film then film:close() end
				return told(nil)
			end
			local all = around.kept:timers()
			local of = o.tiles.of(film, track, ceil(seconds * sound.rate), all)
			local width, height = of.width, of.height
			local seen = changes.new()
			local placed = nil --: is(placed, Optional(on_plane.OnPlane))
			local function go_to(p)
				--: is(p, controls.Press)
				local plane = placed and placed.plane
				if not plane then return end
				local column = (p.x - plane.left) / plane:shows()
				if column >= 0 and column <= width then playing.go(column * of.per / of.rate) end
			end
			--: is_function(go_to, { controls.Press }, {})
			-- As `around`, but with a plane and a state of its own, and a click that goes to a time instead of what "content:click" is bound to.
			local derived = { is_draft = around.is_draft, tried_background = around.tried_background, timers = around.timers, click = go_to, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock,
				opens = around.opens, link_to = around.link_to, follow_link = around.follow_link, confirm = around.confirm, frame = around.frame, make_room = around.make_room, window_size = around.window_size,
				press = around.press, thing = around.thing, part = around.part, saved = also.saved_of(around, "spectrogram"), reach = around.reach, types = around.types, person = around.person,
				kept = around.kept:under("spectrogram"), now_ms = around.now_ms, log = around.log, say = around.say, begins = around.begins, read = around.read, read_again = around.read_again,
				replace = around.replace, note = around.note, label = around.label, key = around.key, at = around.at, follow = around.follow, add = around.add, put_in_trash = around.put_in_trash,
				seen = around.seen, small = around.small, small_again = around.small_again, did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited,
				run = around.run } --: is(derived, way.Around)
			local on = on_plane.new(derived, "film", nil)
			placed = on

			-- inner: the tiles with the rows and colors `look` names. timer: draws the line again.
			local look, inner, timer, is_closed = "", nil, nil, false --: is(inner, Optional(larges.Large)); is(timer, Optional(timers.Timer))
			local follower = changes.reader(function() seen:wrote("") end)
			local is_followed = false
			local function tiles(rows, colors)
				--: is(rows, String); is(colors, String)
				local now = inner
				if now and look == rows .. " " .. colors then return now end
				if now then now:stop() end
				local new = larges.new(of.picture(rows, colors), all)
				inner, look, is_followed = new, rows .. " " .. colors, false
				return new
			end
			--: is_function(tiles, { String, String }, { larges.Large })
			local function paint(list, w, h, part, scale)
				--: is(list, display_list.DisplayList); is(w, Number); is(h, Number); is(part, controls.Box); is(scale, Number)
				if is_closed or w <= 0 or h <= 0 then return end
				local rows, colors = o.look()
				local now = tiles(rows, colors)
				if follower.changed or not is_followed then
					is_followed = true
					changes.reading(follower, function()
						now.changes:read("")
						playing.changes:read("now")
						styles:read("")
						return true
					end)
				end
				-- Silence has this color, and so has what isn't measured yet.
				list:fill(0, 0, w, h, spectrogram.colors(colors)[1] or 0)
				now:draw(list, w, h, part, scale)
				local x, wide = playing.position() * of.rate / of.per * w / width, 1 / max(1, scale)
				list:fill(x - EDGE - wide / 2, 0, wide + 2 * EDGE, h, DARK)
				list:fill(x - wide / 2, 0, wide, h, LINE)
				if playing.is_playing() and not timer then
					local ms_a_pixel = 1000 * width * of.per / of.rate / (w * scale)
					timer = all:after(max(SOONEST, min(LATEST, ms_a_pixel)), function()
						timer = nil
						seen:wrote("")
					end)
				end
			end
			--: is(paint, Paint)
			local large = setmetatable({ changes = seen, paint = paint }, Drawn)

			local film_view = playing.view
			local view = { page = function() return on.page(width, height, "nothing", nil) end, size = function(w, h) return on.size(width, height, width, height, w, h) end,
				shape = function() return on.shape(width, height) end, zoom = on.zoom, large = function() return large end, about = film_view.about, toolbars = film_view.toolbars,
				choosers = film_view.choosers, label = film_view.label, says = film_view.says, actions = function()
					-- All but what changes the live display, which isn't seen here.
					local out = {} --: is(out, List(invoking.Action))
					for _, one in ipairs(film_view.actions()) do if one.id ~= "next_visualization" then out[#out + 1] = one end end
					return out
				end, out = function() return nil end, looked = way.nothing, close = function(done)
					is_closed = true
					local waiting, now = timer, inner
					if waiting then all:stop(waiting) end
					if now then now:stop() end
					timer, inner = nil, nil
					changes.forget(follower)
					of.close()
					on.close()
					done()
				end, is_paper = false } --: is(view, way.View)
			told(view)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})

	local other = { as = "spectrogram", action = "as_spectrogram", open = open, offers = function(around, _, hear)
		local playing = playing_of[around]
		hear(playing ~= nil and playing.track() ~= nil)
	end, shares = false, blocked = "", cant = "Can't show the file as a spectrogram: the audio can't be read.", first = nil } --: is(other, also.Other)
	local own = { other = other, plays = function(around, playing) playing_of[around] = playing end, restyle = function() styles:wrote("") end } --: is(own, Spectrograms)
	return own
end
