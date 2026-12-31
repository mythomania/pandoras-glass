-- Playback and capture devices of a sound card, through ALSA without a sound server. An open stream occupies the card, or one of its subdevices if it can play several streams at once.
--
-- Streams have the first sample rate of those in library_process/alsa.lua that the card supports. Formats and channels are converted.
local alsa_pcm_streams = require("audio_io.alsa_pcm_streams")
local alsa_process = require("audio_io.alsa_process")
local app_recordings = require("audio_io.app_recordings")
local memories = require("bind.memory")
local pcm_stream = require("audio_io.pcm_stream")
local results = require("results")

-- card_id: as in /proc/asound/cards, such as "PCH". device_number: on this card, usually 0.
--: CardDevice = { card_id = String, device_number = Number }
-- process: not used for anything else.
--: CardPlaybackDeviceOptions = { process = alsa_process.AlsaProcess, device = CardDevice, event_loop = results.EventLoop, memory = memories.Memory }
--: CardCaptureDeviceOptions = { process = alsa_process.AlsaProcess, device = CardDevice, event_loop = results.EventLoop, memory = memories.Memory, recordings = app_recordings.AppRecordings }

local M = {}

-- "PCH, 0"
function M.format_device_name(device)
	--: is(device, CardDevice)
	--: returns(String)
	return ("%s, %d"):format(device.card_id, device.device_number)
end

local function create_find_pcm(device)
	--: is(device, CardDevice)
	--: returns(Function({ Number }, { Optional(alsa_pcm_streams.AlsaPcm), Optional(String) }))
	-- "plughw" is the card with only these conversions in between.
	local pcm = { pcm_name = ("plughw:CARD=%s,DEV=%d"):format(device.card_id, device.device_number), definition = "", jack_ports = "" } --: is(pcm, alsa_pcm_streams.AlsaPcm)
	return function() return pcm, nil end
end

function M.create_playback_device(options)
	--: is(options, CardPlaybackDeviceOptions)
	--: returns(pcm_stream.PlaybackDevice)
	return alsa_pcm_streams.create_playback_device({ process = options.process, name = M.format_device_name(options.device), find_pcm = create_find_pcm(options.device), is_sound_server = false, event_loop = options.event_loop, memory = options.memory })
end

function M.create_capture_device(options)
	--: is(options, CardCaptureDeviceOptions)
	--: returns(pcm_stream.CaptureDevice)
	return alsa_pcm_streams.create_capture_device({ process = options.process, name = M.format_device_name(options.device), find_pcm = create_find_pcm(options.device), is_sound_server = false, event_loop = options.event_loop, memory = options.memory, recordings = options.recordings })
end

return M
