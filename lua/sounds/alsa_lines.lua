-- The SoundLines of a sound card, by ALSA alone: whoever opens one has the card, or one of its streams if it plays several by itself.
--
--   alsa_lines({ alsa, card, device, is_recording, tools, memory }) -> a SoundLines. alsa: a sounds.alsa_library.Alsa, whose process has nothing else to do. card: its id, as in /proc/asound/cards: "PCH".
--     device: its number on this card, mostly 0
--
-- The card keeps its rate, the first that it has of those in apart/alsa.lua; the format and the channels are converted for it.
local alsa_library = require("sounds.alsa_library")
local alsa_streams = require("sounds.alsa_streams")
local memories = require("bind.memory")
local results = require("results")

--: Options = { alsa = alsa_library.Alsa, card = String, device = Number, is_recording = Boolean, tools = results.Tools, memory = memories.Memory }

return function(options)
	--: is(options, Options)
	-- "plughw" is the card itself with these conversions; no server and nothing else that could be set up in between.
	local stream = { name = ("plughw:CARD=%s,DEV=%d"):format(options.card, options.device), definition = "" } --: is(stream, alsa_streams.Stream)
	return alsa_streams({ alsa = options.alsa, name = options.card .. ", " .. options.device, find_stream = function() return stream, nil end, is_server = false, is_recording = options.is_recording,
		tools = options.tools, memory = options.memory })
end
