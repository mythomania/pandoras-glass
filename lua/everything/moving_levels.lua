-- What moves with a sound that plays: the bars of its spectrum or the line of an oscilloscope, made anew some times a second, for the folder's bar (everything.playing_here)
-- and an audio file's own window (everything.ways.film).
--
--   moving_levels.new({ timers, now_ms, display, look, sounds, changed }) -> Moving
--     display() -> Display: the settings. look() -> Look or nil: the sound that is heard now. sounds(): whether something plays. changed(): values() gives something else
--   Moving.values(): what is drawn now, for ui.toolbar's `levels`: the bars and then the marks of their peaks, or the samples of the line. Whoever draws calls it each time:
--     it's made then, of the sound at that moment, and changed() follows a few milliseconds later while something sounds or a bar is left to fall. A surface draws again
--     when its screen has shown the last frame, so it moves at the screen's refresh rate, and nothing is measured for what nobody draws.
local sound_bars = require("sound.bars")
local timers = require("ui.timer")

local M = {}

local floor, max = math.floor, math.max

-- wave: the last samples, from -1 to 1. decibels: as sound.bars takes them. rate: samples a second.
--: Look = {
--:   wave = List(Number),
--:   decibels = List(Number),
--:   rate = Number,
--: }
-- kind: "spectrum" (bars), "smooth" (a spectrum as one curve, with the same values), "oscilloscope" or "none". shape: sound.spectrum_shape where kind is
-- still sound.visualization, for whoever makes the kind of both (kind_of); nothing here reads it. bars, scale, fall_ms, hold_ms: of a spectrum, as sound.bars takes them.
--: Display = {
--:   kind = String,
--:   shape = Optional(String),
--:   bars = Number,
--:   scale = String,
--:   fall_ms = Number,
--:   hold_ms = Number,
--: }
--: Options = {
--:   timers = timers.Timers,
--:   now_ms = Function({}, { Number }),
--:   display = Function({}, { Display }),
--:   look = Function({}, { Optional(Look) }),
--:   sounds = Function({}, { Boolean }),
--:   changed = Function({}, {}),
--: }
--: Moving = {
--:   values = Function({}, { List(Number) }),
--: }

-- How long after it was drawn it says that it's different (ms): the screen's next frame is later than that, up to 250 a second. How many points an oscilloscope's line has.
local FRAME, POINTS = 4, 96
-- How long after it was drawn without samples of something that plays it says so (ms): they come once the output has begun, and nothing tells when.
local WAIT = 50
M.KINDS = { "smooth", "spectrum", "oscilloscope", "none" }
-- What a person reads for each.
M.NAMES = { smooth = "smooth spectrum", spectrum = "spectrum bars", oscilloscope = "oscilloscope", none = "none" } --: is(M.NAMES, Map(String, String))
-- The kind for the settings sound.visualization and sound.spectrum_shape, and back.
function M.kind_of(visualization, shape)
	--: is(visualization, String); is(shape, String)
	return visualization == "spectrum" and shape == "smooth" and "smooth" or visualization
end
--: is_function(M.kind_of, { String, String }, { String })
function M.settings_of(kind)
	--: is(kind, String)
	if kind == "smooth" then return "spectrum", "smooth" end
	return kind, kind == "spectrum" and "bars" or nil
end
--: is_function(M.settings_of, { String }, { String, Optional(String) })

-- The kind after this one, for something that goes through them.
function M.next_kind(kind)
	--: is(kind, String)
	local after = "smooth"
	for i, one in ipairs(M.KINDS) do if one == kind then after = M.KINDS[i % #M.KINDS + 1] or after end end
	return after
end
--: is_function(M.next_kind, { String }, { String })

function M.new(o)
	--: is(o, Options)
	local falling, moving, is_ticking, made_ms, goes_on, pace = sound_bars.falling(), {}, false, nil, false, FRAME --: is(moving, List(Number)); is(made_ms, Optional(Number))
	local function make()
		local display, time = o.display(), o.now_ms()
		local ticked_ms = made_ms or time
		local look = display.kind ~= "none" and o.look() or nil
		local out, moves = {}, false --: is(out, List(Number))
		if display.kind == "spectrum" or display.kind == "smooth" then
			falling.take(look and sound_bars.of(look.decibels, look.rate, display.bars, display.scale) or {}, time - ticked_ms, display.fall_ms, display.hold_ms)
			for _, level in ipairs(falling.levels()) do out[#out + 1] = level end
			for _, peak in ipairs(falling.peaks()) do
				out[#out + 1] = peak
				moves = moves or peak > 0
			end
		elseif display.kind == "oscilloscope" and look then
			-- From where the wave rises through zero, so that a tone stands still.
			local wave, from = look.wave, 1
			local half = floor(#wave / 2)
			for i = 2, half do
				if (wave[i - 1] or 0) < 0 and (wave[i] or 0) >= 0 then
					from = i
					break
				end
			end
			local step = max(1, floor(half / POINTS))
			for i = 1, POINTS do out[#out + 1] = wave[from + (i - 1) * step] or 0 end
		end
		-- Something plays and its samples aren't there yet, as before the first ones are heard: drawn again until they are.
		local waits = look == nil and not moves and display.kind ~= "none" and o.sounds()
		made_ms, moving, goes_on, pace = time, out, look ~= nil or moves or waits, waits and WAIT or FRAME
	end
	local function tick()
		is_ticking = false
		o.changed()
	end
	local own = { values = function()
		local last = made_ms
		-- Not twice for one frame, when two things draw it.
		if not last or o.now_ms() - last >= FRAME then
			if not goes_on and not o.sounds() then
				made_ms = nil
				-- Before anything has sounded, as in a window that opens paused: the empty display, and not nothing, which in a window would be an empty frame.
				local display = o.display()
				local count = (display.kind == "spectrum" or display.kind == "smooth") and 2 * display.bars or display.kind == "oscilloscope" and POINTS or 0
				if #moving ~= count then
					moving = {}
					for i = 1, count do moving[i] = 0 end
				end
				return moving
			end
			make()
		end
		if goes_on and not is_ticking then
			is_ticking = true
			o.timers:after(pace, tick)
		end
		return moving
	end } --: is(own, Moving)
	return own
end
--: is_function(M.new, { Options }, { Moving })

return M
