-- What moves with a sound that plays: the bars of its spectrum or the line of an oscilloscope, made anew some times a second, for the folder's bar (pdog.inline_playback)
-- and an audio file's own window (pdog.viewers.video).
--
--   moving_levels.new({ timers, now_ms, display, look, sounds, changed }) -> Moving
--     display() -> Display: the settings. look() -> Look or nil: the sound that is heard now. sounds(): whether something plays. changed(): values() gives something else
--   Moving.values(): what is drawn now, for ui.toolbar's `levels`: the bars and then the marks of their peaks, or the samples of the line. Whoever draws calls it each time:
--     it's made then, of the sound at that moment, and changed() follows a few milliseconds later while something sounds or a bar is left to fall. A surface draws again
--     when its screen has shown the last frame, so it moves at the screen's refresh rate, and nothing is measured for what nobody draws.
local sound_bars = require("audio_analysis.spectrum_bars")
local timers = require("ui.timer")

local M = {}

local floor, max = math.floor, math.max

-- wave: the last samples, from -1 to 1. decibels: as audio_analysis.spectrum_bars takes them. rate: samples a second.
--: AudioAnalysis = {
--:   samples = List(Number),
--:   decibels = List(Number),
--:   rate = Number,
--: }
-- kind: "spectrum" (bars), "smooth" (a spectrum as one curve, with the same values), "oscilloscope" or "none". shape: sound.spectrum_shape where kind is
-- still sound.visualization, for whoever makes the kind of both (kind_of); nothing here reads it. bars, scale, fall_ms, hold_ms: of a spectrum, as audio_analysis.spectrum_bars takes them.
--: Display = {
--:   visualization_type = String,
--:   shape = Optional(String),
--:   bars = Number,
--:   scale = String,
--:   fall_ms = Number,
--:   hold_ms = Number,
--: }
--: Options = {
--:   timers = timers.TimerQueue,
--:   now_ms = Function({}, { Number }),
--:   display = Function({}, { Display }),
--:   read_audio_analysis = Function({}, { Optional(AudioAnalysis) }),
--:   sounds = Function({}, { Boolean }),
--:   on_values_changed = Function({}, {}),
--: }
--: is_data_type(Options)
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
function M.visualization_type_from_settings(visualization, shape)
	--: is(visualization, String); is(shape, String)
	--: returns(String)
	return visualization == "spectrum" and shape == "smooth" and "smooth" or visualization
end
function M.settings_of(kind)
	--: is(kind, String)
	--: returns(String, Optional(String))
	if kind == "smooth" then return "spectrum", "smooth" end
	return kind, kind == "spectrum" and "bars" or nil
end

-- The kind after this one, for something that goes through them.
function M.next_kind(kind)
	--: is(kind, String)
	--: returns(String)
	local after = "smooth"
	for i, one in ipairs(M.KINDS) do if one == kind then after = M.KINDS[i % #M.KINDS + 1] or after end end
	return after
end

function M.new(o)
	--: is(o, Options)
	--: returns(Moving)
	local falling, moving, is_ticking, made_ms, goes_on, pace = sound_bars.create_falling_bars(), {}, false, nil, false, FRAME --: is(moving, List(Number)); is(made_ms, Optional(Number))
	local function make()
		local display, time = o.display(), o.now_ms()
		local ticked_ms = made_ms or time
		local look = display.visualization_type ~= "none" and o.read_audio_analysis() or nil
		local out, moves = {}, false --: is(out, List(Number))
		if display.visualization_type == "spectrum" or display.visualization_type == "smooth" then
			falling.update_levels(look and sound_bars.levels_from_spectrum(look.decibels, look.rate, display.bars, display.scale) or {}, time - ticked_ms, display.fall_ms, display.hold_ms)
			for _, level in ipairs(falling.get_levels()) do out[#out + 1] = level end
			for _, peak in ipairs(falling.get_peaks()) do
				out[#out + 1] = peak
				moves = moves or peak > 0
			end
		elseif display.visualization_type == "oscilloscope" and look then
			-- From where the wave rises through zero, so that a tone stands still.
			local wave, from = look.samples, 1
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
		local waits = look == nil and not moves and display.visualization_type ~= "none" and o.sounds()
		made_ms, moving, goes_on, pace = time, out, look ~= nil or moves or waits, waits and WAIT or FRAME
	end
	local function tick()
		is_ticking = false
		o.on_values_changed()
	end
	local own = { values = function()
		local last = made_ms
		-- Not twice for one frame, when two things draw it.
		if not last or o.now_ms() - last >= FRAME then
			if not goes_on and not o.sounds() then
				made_ms = nil
				-- Before anything has sounded, as in a window that opens paused: the empty display, and not nothing, which in a window would be an empty frame.
				local display = o.display()
				local count = (display.visualization_type == "spectrum" or display.visualization_type == "smooth") and 2 * display.bars or display.visualization_type == "oscilloscope" and POINTS or 0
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
			o.timers:schedule_after(pace, tick)
		end
		return moving
	end } --: is(own, Moving)
	return own
end

return M
