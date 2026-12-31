-- The SoundDevices of the kernel's sound cards, by ALSA alone, without a sound server.
--
--   alsa_devices({ alsa, files, tools, recordings }) -> a SoundDevices. alsa: a audio_io.alsa_library.Alsa. files: linux.files
--
--     recordings: a audio_io.app_recordings.Recordings, by which our own lines can be ended, or nil
--
-- levels: the card's own control of all that comes out or goes in, for the first device of a card only, as nothing says that its others, such as HDMI, go through it. Loudness is counted as alsamixer does.
-- plugs: what a card lets choose to record from. ALSA doesn't say which of its other switches are plugs, nor whether something is plugged in in a way that fits their names
-- make_usual: nil. Which card is usual is only in a file, .asoundrc, that each program reads once when it opens one
-- What plays has a name, but no volume of its own, and can't be moved. A program in a container can have none
-- What records is each process that has a card, so of a sound server only the server. Another program's can't be ended, only the program could, which would be more than was asked for
local alsa_library = require("audio_io.alsa_process")
local own_recordings = require("audio_io.app_recordings")
local results = require("results")
local sound_devices = require("audio_io.sound_devices")
local values = require("library_process.protocol")

local number_in, text_in, boolean_in, fields_of, items_of = alsa_library.number_in, alsa_library.text_in, alsa_library.boolean_in, alsa_library.fields_of, alsa_library.items_of

--: local Value = values.Value
--: Options = { alsa = alsa_library.Alsa, files = alsa_library.Files, tools = results.EventLoop, recordings = Optional(own_recordings.Recordings) }

-- place: as "PCH, 0", which card and which of its devices
--: User = { process = String, place = String, name = Optional(String), card_name = Optional(String) }

local AGAIN_MS = 2000
local PROC = "/proc/asound/"

return function(options)
	--: is(options, Options)
	local alsa, tools, files = options.alsa, options.tools, options.files

	local function change(name, list, told)
		--: is(name, String); is(list, List(Value)); is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		return alsa.ask(name, list, true, function(result)
			if result.discriminator == "done" then told(results.success_without_value) else told(result) end
		end)
	end

	local function levels_of(card, is_recording, control)
		--: is(card, String); is(is_recording, Boolean); is(control, values.Fields)
		--: returns(sound_devices.Levels)
		local function find_level(told)
			--: is(told, results.ResultCallback(sound_devices.Level))
			--: returns(results.Operation)
			return alsa.ask("level", { card, is_recording, control }, false, function(result)
				if result.discriminator ~= "done" then return told(result) end
				local level = fields_of(result.value[1])
				local own = { volume = number_in(level, "volume"), is_muted = not boolean_in(level, "is_on") } --: is(own, sound_devices.Level)
				told(results.success(own))
			end)
		end
		local function change_volume(volume, told)
			--: is(volume, Number); is(told, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			if not (volume >= 0 and volume < math.huge) then return results.deliver_later(tools, told, results.failed("a volume can't be below 0")) end
			return change("set_volume", { card, is_recording, control, volume }, told)
		end
		local change_is_muted = nil --: is(change_is_muted, Optional(Function({ Boolean, results.ResultCallback(results.NoValue) }, { results.Operation })))
		if boolean_in(control, "has_switch") then
			change_is_muted = function(is_muted, told)
				--: is(is_muted, Boolean); is(told, results.ResultCallback(results.NoValue))
				--: returns(results.Operation)
				return change("set_switch", { card, is_recording, control, not is_muted }, told)
			end
		end
		return { find_level = find_level, change_volume = change_volume, change_is_muted = change_is_muted }
	end

	local function plugs_of(card)
		--: is(card, values.Fields)
		--: returns(List(sound_devices.Plug))
		local plugs = {} --: is(plugs, List(sound_devices.Plug))
		for _, one in ipairs(items_of(card.fields.sources)) do
			local source = fields_of(one)
			for i, name in ipairs(items_of(source.fields.items)) do
				plugs[#plugs + 1] = { name = tostring(name), is_plugged_in = nil, is_used = number_in(source, "chosen") == i, choose = function(told)
					--: is(told, results.ResultCallback(results.NoValue))
					return change("choose", { text_in(card, "id"), source, i }, told)
				end }
			end
		end
		return plugs
	end

	local function list(is_recording)
		--: is(is_recording, Boolean)
		--: returns(Function({ results.ResultCallback(List(sound_devices.SoundDevice)) }, { results.Operation }))
		return function(told)
			--: is(told, results.ResultCallback(List(sound_devices.SoundDevice)))
			local all = {} --: is(all, List(sound_devices.SoundDevice))
			if not alsa.has_cards() then return results.deliver_later(tools, told, results.success(all)) end
			return alsa.ask("cards", {}, false, function(result)
				if result.discriminator ~= "done" then return told(result) end
				for _, one in ipairs(items_of(result.value[1])) do
					local card = fields_of(one)
					local own = items_of(card.fields[is_recording and "inputs" or "outputs"])
					local control = card.fields[is_recording and "recording" or "playing"]
					for i, other in ipairs(own) do
						local device = fields_of(other)
						local name, number = text_in(card, "name"), number_in(device, "device")
						all[#all + 1] = { name = #own > 1 and ("%s, %s (%d)"):format(name, text_in(device, "name"), number) or name,
							is_usual = boolean_in(card, "is_usual") and number_in(card, "usual_device") == number, plugs = is_recording and i == 1 and plugs_of(card) or {},
							levels = i == 1 and control and levels_of(text_in(card, "id"), is_recording, fields_of(control)) or nil, make_usual = nil }
					end
				end
				told(results.success(all))
			end)
		end
	end

	-- The names of the directories in one of them that look like this.
	local function below(path, pattern)
		--: is(path, String); is(pattern, String)
		--: returns(List(String))
		local all = {} --: is(all, List(String))
		for _, one in ipairs(files.list(path) or {}) do if one.name:find(pattern) then all[#all + 1] = path .. one.name .. "/" end end
		return all
	end
	-- What the kernel says of who uses the streams now, for playing or for recording. process: "" if nobody knows
	local function list_users(direction)
		--: is(direction, String)
		--: returns(List(User))
		local all = {} --: is(all, List(User))
		local names = {} --: is(names, Map(String, String))
		for line in (files.read_file(PROC .. "cards") or ""):gmatch("[^\n]+") do
			local id, name = line:match("^%s*%d+ %[([^%s%]]+)%s*%]:.- %- (.+)$")
			if id and name then names[tostring(id)] = tostring(name) end
		end
		for _, card in ipairs(below(PROC, "^card%d+$")) do
			local id = tostring((files.read_file(card .. "id") or ""):match("^%S+") or "")
			for _, device in ipairs(below(card, "^pcm%d+" .. direction .. "$")) do
				for _, stream in ipairs(below(device, "^sub%d+$")) do
					local status = files.read_file(stream .. "status") or ""
					local state = status:match("^state:%s*(%u+)")
					if state == "RUNNING" or state == "DRAINING" then
						local thread = status:match("owner_pid%s*:%s*(%d+)") or "0"
						local process = (files.read_file("/proc/" .. thread .. "/status") or ""):match("\nTgid:%s*(%d+)") or ""
						local name = process ~= "" and (files.read_file("/proc/" .. process .. "/comm") or ""):match("^[^\n]+") or nil
						all[#all + 1] = { process = process, place = id .. ", " .. tostring(device:match("pcm(%d+)") or ""), name = name, card_name = names[id] }
					end
				end
			end
		end
		return all
	end

	local function list_playing(told)
		--: is(told, results.ResultCallback(List(sound_devices.Playing)))
		--: returns(results.Operation)
		local all = {} --: is(all, List(sound_devices.Playing))
		for _, one in ipairs(list_users("p")) do all[#all + 1] = { program_name = one.name, about = nil, levels = nil, move_to = nil } end
		return results.deliver_later(tools, told, results.success(all))
	end
	local function list_recording(told)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(sound_devices.Recording))))
		--: returns(results.Operation)
		local all, losses = {}, {} --: is(all, List(sound_devices.Recording)); is(losses, List(results.DataLoss))
		for _, one in ipairs(list_users("c")) do
			local own = options.recordings and options.recordings.find(tonumber(one.process) or 0, one.place)
			all[#all + 1] = { program_name = one.name, about = nil, from_name = one.card_name, is_of_output = nil, stop = own and function(done)
				--: is(done, results.ResultCallback(results.NoValue))
				own.end_it()
				return results.deliver_later(tools, done, results.success_without_value)
			end or nil }
			if not own and not losses[1] then losses[1] = { lost_item_description = "programs that record through one of these, if it is a sound server", reason = "the kernel only knows who has the card" } end
		end
		if alsa.has_cards() and not files.stat(PROC) then losses[1] = { lost_item_description = "all programs that record", reason = "this kernel doesn't say who uses its sound cards" } end
		return results.deliver_later(tools, told, results.success_with_data_losses(all, losses))
	end

	local hearing = {} --: is(hearing, Map(Function({ String }, {}), Boolean))
	alsa.on_gone(function(why)
		local all = {} --: is(all, List(Function({ String }, {})))
		for lost in pairs(hearing) do all[#all + 1] = lost end
		for _, lost in ipairs(all) do lost(why) end
	end)
	local function follow(follower)
		--: is(follower, results.EventListener(sound_devices.SomethingChanged))
		local steady, is_stopped, has_been = results.create_order_enforcing_listener(follower), false, false
		local hearer = alsa.hearer(function() if not is_stopped then steady.on_event({}) end end)
		local begin = function() end
		local function lost(why)
			--: is(why, String)
			--: returns()
			if is_stopped then return end
			steady.on_interrupted(why)
			tools.schedule(begin, tools.now_ms() + AGAIN_MS)
		end
		begin = function()
			if is_stopped then return end
			alsa.ask("follow", { hearer }, false, function(result)
				if result.discriminator ~= "done" then return lost(results.error_message_from_result(result)) end
				if is_stopped then return end
				steady.on_started({ can_have_missed_events = has_been })
				has_been = true
			end)
		end
		hearing[lost] = true
		begin()
		return { cancel = function()
			if is_stopped then return end
			is_stopped = true
			hearing[lost] = nil
			tools.schedule(begin, nil)
			alsa.forget(hearer)
			if has_been and alsa.has_cards() then alsa.ask("unfollow", { hearer }, false, function() end) end
		end }
	end
	return { list_outputs = list(false), list_inputs = list(true), list_playing = list_playing, list_recording = list_recording, follow = follow }
end
