-- The SoundDevices of the kernel's sound cards, by ALSA alone, without a sound server.
--
--   alsa_devices({ alsa, files, tools }) -> a SoundDevices. alsa: a sounds.alsa_library.Alsa. files: linux.files
--
-- levels: the card's own control of all that comes out or goes in, for the first device of a card only, as nothing says that its others, such as HDMI, go through it. Loudness is counted as alsamixer does.
-- plugs: what a card lets choose to record from. ALSA doesn't say which of its other switches are plugs, nor whether something is plugged in in a way that fits their names
-- make_usual: nil. Which card is usual is only in a file, .asoundrc, that each program reads once when it opens one
-- What plays has a name, but no volume of its own, and can't be moved. A program in a container can have none
local alsa_library = require("sounds.alsa_library")
local results = require("results")
local sound_devices = require("sounds.sound_devices")
local values = require("apart.values")

local number_in, text_in, boolean_in, fields_of, items_of = alsa_library.number_in, alsa_library.text_in, alsa_library.boolean_in, alsa_library.fields_of, alsa_library.items_of

--: local Value = values.Value
--: Options = { alsa = alsa_library.Alsa, files = alsa_library.Files, tools = results.Tools }

local AGAIN_MS = 2000
local PROC = "/proc/asound/"

return function(options)
	--: is(options, Options)
	local alsa, tools, files = options.alsa, options.tools, options.files

	local function change(name, list, told)
		--: is(name, String); is(list, List(Value)); is(told, results.Told(results.Nothing))
		return alsa.ask(name, list, true, function(result)
			if result.is == "done" then told(results.nothing) else told(result) end
		end)
	end
	--: is_function(change, { String, List(Value), results.Told(results.Nothing) }, { results.Running })

	local function levels_of(card, is_recording, control)
		--: is(card, String); is(is_recording, Boolean); is(control, values.Fields)
		local function find_level(told)
			--: is(told, results.Told(sound_devices.Level))
			return alsa.ask("level", { card, is_recording, control }, false, function(result)
				if result.is ~= "done" then return told(result) end
				local level = fields_of(result.value[1])
				local own = { volume = number_in(level, "volume"), is_muted = not boolean_in(level, "is_on") } --: is(own, sound_devices.Level)
				told(results.done(own))
			end)
		end
		local function change_volume(volume, told)
			--: is(volume, Number); is(told, results.Told(results.Nothing))
			if not (volume >= 0 and volume < math.huge) then return results.later(tools, told, results.failed("a volume can't be below 0")) end
			return change("set_volume", { card, is_recording, control, volume }, told)
		end
		local change_is_muted = nil --: is(change_is_muted, Optional(Function({ Boolean, results.Told(results.Nothing) }, { results.Running })))
		if boolean_in(control, "has_switch") then
			change_is_muted = function(is_muted, told)
				--: is(is_muted, Boolean); is(told, results.Told(results.Nothing))
				return change("set_switch", { card, is_recording, control, not is_muted }, told)
			end
		end
		return { find_level = find_level, change_volume = change_volume, change_is_muted = change_is_muted }
	end
	--: is_function(levels_of, { String, Boolean, values.Fields }, { sound_devices.Levels })

	local function plugs_of(card)
		--: is(card, values.Fields)
		local plugs = {} --: is(plugs, List(sound_devices.Plug))
		for _, one in ipairs(items_of(card.fields.sources)) do
			local source = fields_of(one)
			for i, name in ipairs(items_of(source.fields.items)) do
				plugs[#plugs + 1] = { name = tostring(name), is_plugged_in = nil, is_used = number_in(source, "chosen") == i, choose = function(told)
					--: is(told, results.Told(results.Nothing))
					return change("choose", { text_in(card, "id"), source, i }, told)
				end }
			end
		end
		return plugs
	end
	--: is_function(plugs_of, { values.Fields }, { List(sound_devices.Plug) })

	local function list(is_recording)
		--: is(is_recording, Boolean)
		return function(told)
			--: is(told, results.Told(List(sound_devices.SoundDevice)))
			local all = {} --: is(all, List(sound_devices.SoundDevice))
			if not alsa.has_cards() then return results.later(tools, told, results.done(all)) end
			return alsa.ask("cards", {}, false, function(result)
				if result.is ~= "done" then return told(result) end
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
				told(results.done(all))
			end)
		end
	end
	--: is_function(list, { Boolean }, { Function({ results.Told(List(sound_devices.SoundDevice)) }, { results.Running }) })

	-- The names of the directories in one of them that look like this.
	local function below(path, pattern)
		--: is(path, String); is(pattern, String)
		local all = {} --: is(all, List(String))
		for _, one in ipairs(files.list(path) or {}) do if one.name:find(pattern) then all[#all + 1] = path .. one.name .. "/" end end
		return all
	end
	--: is_function(below, { String, String }, { List(String) })
	local function name_of(thread)
		--: is(thread, String)
		local process = (files.read_file("/proc/" .. thread .. "/status") or ""):match("\nTgid:%s*(%d+)")
		return process and (files.read_file("/proc/" .. process .. "/comm") or ""):match("^[^\n]+") or nil
	end
	--: is_function(name_of, { String }, { Optional(String) })

	local function list_playing(told)
		--: is(told, results.Told(List(sound_devices.Playing)))
		local all = {} --: is(all, List(sound_devices.Playing))
		for _, card in ipairs(below(PROC, "^card%d+$")) do
			for _, device in ipairs(below(card, "^pcm%d+p$")) do
				for _, stream in ipairs(below(device, "^sub%d+$")) do
					local status = files.read_file(stream .. "status") or ""
					local state = status:match("^state:%s*(%u+)")
					if state == "RUNNING" or state == "DRAINING" then all[#all + 1] = { program_name = name_of(status:match("owner_pid%s*:%s*(%d+)") or "0"), about = nil, levels = nil, move_to = nil } end
				end
			end
		end
		return results.later(tools, told, results.done(all))
	end

	local hearing = {} --: is(hearing, Map(Function({ String }, {}), Boolean))
	alsa.on_gone(function(why)
		local all = {} --: is(all, List(Function({ String }, {})))
		for lost in pairs(hearing) do all[#all + 1] = lost end
		for _, lost in ipairs(all) do lost(why) end
	end)
	local function follow(follower)
		--: is(follower, results.Follower(sound_devices.SomethingChanged))
		local steady, is_stopped, has_been = results.steady(follower), false, false
		local hearer = alsa.hearer(function() if not is_stopped then steady.heard({}) end end)
		local begin = function() end
		local function lost(why)
			--: is(why, String)
			if is_stopped then return end
			steady.interrupted(why)
			tools.wake(begin, tools.now_ms() + AGAIN_MS)
		end
		begin = function()
			if is_stopped then return end
			alsa.ask("follow", { hearer }, false, function(result)
				if result.is ~= "done" then return lost(results.why(result)) end
				if is_stopped then return end
				steady.started({ can_have_missed_some = has_been })
				has_been = true
			end)
		end
		hearing[lost] = true
		begin()
		return { stop = function()
			if is_stopped then return end
			is_stopped = true
			hearing[lost] = nil
			tools.wake(begin, nil)
			alsa.forget(hearer)
			if has_been and alsa.has_cards() then alsa.ask("unfollow", { hearer }, false, function() end) end
		end }
	end
	return { list_outputs = list(false), list_inputs = list(true), list_playing = list_playing, follow = follow }
end
