-- The lines of this program that record right now, for a way where nothing but the program itself could end them, as with ALSA.
--
--   own_recordings() -> a Recordings, which is handed to those who open such lines (audio_io.alsa_card_streams) and to those who list who records (audio_io.alsa_devices)
--     begun(own) -> a function for when it has ended. own: process: the number of the process that has the device; place: which, as "PCH, 0"; end_it(): ends the line, whose follower is told why
--     find(process, place) -> one that this process has there now, or nil
--: Own = { process = Number, place = String, end_it = Function({}, {}) }
--: Recordings = { begun = Function({ Own }, { Function({}, {}) }), find = Function({ Number, String }, { Optional(Own) }) }

return function()
	local all = {} --: is(all, List(Own))
	local own = { begun = function(one)
		--: is(one, Own)
		all[#all + 1] = one
		return function()
			for i, other in ipairs(all) do if other == one then table.remove(all, i) break end end
		end
	end, find = function(process, place)
		--: is(process, Number); is(place, String)
		for _, one in ipairs(all) do if one.process == process and one.place == place then return one end end
		return nil
	end }
	--: is(own, Recordings)
	return own
end
