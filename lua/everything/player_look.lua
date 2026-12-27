-- The sound that a film.player has heard just now, with its spectrum, for what moves with it (everything.moving_levels).
--
--   player_look(player) -> look: look() -> moving_levels.Look, or nil while it doesn't play or the samples aren't there
local moving_levels = require("everything.moving_levels")
local players = require("film.player")
local spectrum = require("sound.spectrum")

-- How many samples a spectrum is made of: 46 ms at 44.1 kHz, which tells apart tones that are 43 Hz from each other.
local SIZE = 2048
local measure = spectrum.new(SIZE)

return function(player)
	--: is(player, players.Player)
	local wave = {} --: is(wave, List(Number))
	local function look()
		if not player.is_playing then return nil end
		local heard, rate = player:recent(SIZE, wave)
		if not heard then return nil end
		local new = { wave = heard, decibels = measure(heard), rate = rate } --: is(new, moving_levels.Look)
		return new
	end
	--: is_function(look, {}, { Optional(moving_levels.Look) })
	return look
end
