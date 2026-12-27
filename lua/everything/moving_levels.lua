-- What moves with a sound that plays: the bars of its spectrum or the line of an oscilloscope, made anew some times a second, for the folder's bar (everything.playing_here)
-- and an audio file's own window (everything.ways.film).
--
--   moving_levels.new({ timers, now_ms, display, look, sounds, changed }) -> Moving
--     display() -> Display: the settings. look() -> Look or nil: the sound that is heard now. sounds(): whether something plays. changed(): values() gives something else
--   Moving.values(): what is drawn now, for ui.toolbar's `levels`: the bars and then the marks of their peaks, or the samples of the line. Whoever draws calls it each time:
--     it's made anew only if it was drawn since the last time, so nothing is measured for what nobody sees, and none while nothing sounds and no bar is left to fall.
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
-- kind: "spectrum", "oscilloscope" or "none". bars, scale, fall_ms, hold_ms: of a spectrum, as sound.bars takes them.
--: Display = {
--:   kind = String,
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

-- How often it is made anew (ms): 30 times a second, as each time a window draws something again, which took 4 ms in a trial. How many points an oscilloscope's line has.
local FRAME, POINTS = 33, 96
M.KINDS = { "spectrum", "oscilloscope", "none" }

-- The kind after this one, for something that goes through them.
function M.next_kind(kind)
	--: is(kind, String)
	local after = "spectrum"
	for i, one in ipairs(M.KINDS) do if one == kind then after = M.KINDS[i % #M.KINDS + 1] or after end end
	return after
end
--: is_function(M.next_kind, { String }, { String })

function M.new(o)
	--: is(o, Options)
	local falling, moving, is_seen, is_ticking, ticked_ms = sound_bars.falling(), {}, false, false, 0 --: is(moving, List(Number))
	local tick = nil --: is(tick, Optional(Function({}, {})))
	tick = function()
		is_ticking = false
		local again = tick
		if not is_seen or not again then return end
		is_seen = false
		local display, time = o.display(), o.now_ms()
		local look = display.kind ~= "none" and o.look() or nil
		local out, moves = {}, false --: is(out, List(Number))
		if display.kind == "spectrum" then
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
		ticked_ms, moving = time, out
		o.changed()
		if look or moves then
			is_ticking = true
			o.timers:after(FRAME, again)
		end
	end
	local own = { values = function()
		is_seen = true
		local again = tick
		if not is_ticking and again and o.sounds() then
			is_ticking, ticked_ms = true, o.now_ms()
			o.timers:after(FRAME, again)
		end
		return moving
	end } --: is(own, Moving)
	return own
end
--: is_function(M.new, { Options }, { Moving })

return M
