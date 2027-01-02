-- Tracks the capture streams of this app that are recording, for sound systems where only the app itself can end them, such as ALSA.
-- The code that opens streams (audio_io.alsa_card_streams) and the code that lists recording programs (audio_io.alsa_devices) share one AppRecordings.

-- process_id: of the process that has the device open. device_name: as in audio_io.alsa_card_streams.format_device_name().
-- stop(): ends the stream. Its listener's on_interrupted gets the reason.
local AppRecording = {} --: is_interface(AppRecording)
AppRecording.process_id = {} --: is_interface_field(AppRecording.process_id, Number)
AppRecording.device_name = {} --: is_interface_field(AppRecording.device_name, String)
function AppRecording.stop()
	--: returns()
end
-- add(recording): returns a function that removes it again.
--: AppRecordings = { add = Function({ AppRecording }, { Function({}, {}) }), find = Function({ Number, String }, { Optional(AppRecording) }) }

return function()
	--: returns(AppRecordings)
	local recordings = {} --: is(recordings, List(AppRecording))
	local function add(recording)
		--: is(recording, AppRecording)
		--: returns(Function({}, {}))
		recordings[#recordings + 1] = recording
		return function()
			for index, other in ipairs(recordings) do if other == recording then table.remove(recordings, index) break end end
		end
	end
	local function find(process_id, device_name)
		--: is(process_id, Number); is(device_name, String)
		--: returns(Optional(AppRecording))
		for _, recording in ipairs(recordings) do if recording.process_id == process_id and recording.device_name == device_name then return recording end end
		return nil
	end
	return { add = add, find = find }
end
