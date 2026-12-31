-- The SoundLines of a sound card, by ALSA alone: whoever opens one has the card, or one of its streams if it plays several by itself.
--
--   alsa_lines({ alsa, card, device, is_recording, tools, memory, recordings }) -> a SoundLines. alsa: a audio_io.alsa_library.Alsa, whose process has nothing else to do. card: its id, as in /proc/asound/cards: "PCH".
--     device: its number on this card, mostly 0. recordings: a audio_io.app_recordings.Recordings, which knows of these lines while they record, or nil
--
-- The card keeps its rate, the first that it has of those in library_process/alsa.lua; the format and the channels are converted for it.
local alsa_library = require("audio_io.alsa_process")
local alsa_streams = require("audio_io.alsa_pcm_streams")
local memories = require("bind.memory")
local own_recordings = require("audio_io.app_recordings")
local results = require("results")

--: Options = { alsa = alsa_library.Alsa, card = String, device = Number, is_recording = Boolean, tools = results.EventLoop, memory = memories.Memory, recordings = Optional(own_recordings.Recordings) }

return function(options)
	--: is(options, Options)
	-- "plughw" is the card itself with these conversions; no server and nothing else that could be set up in between.
	local stream = { name = ("plughw:CARD=%s,DEV=%d"):format(options.card, options.device), definition = "", ports = "" } --: is(stream, alsa_streams.Stream)
	return alsa_streams({ alsa = options.alsa, name = options.card .. ", " .. options.device, find_stream = function() return stream, nil end, is_server = false, is_recording = options.is_recording,
		tools = options.tools, memory = options.memory, recordings = options.recordings })
end
