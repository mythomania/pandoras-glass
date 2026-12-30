-- What FFmpeg can read while it happens: a camera, a microphone, a screen, a stream, or a source of its own that is made up.
--
--   ffmpeg_live({ tools, memory, program, place, environment }, inputs, wanted) -> a Live (media.live_media). program: `ffmpeg`. place: where it runs; nothing is written there. Each time that somebody
--     follows it, it's started
--     inputs: arguments: of commands.made.ffmpeg, for one input, such as f("v4l2") and i("/dev/video0"). gives: what it has that is wanted. The first that gives it is taken
--     wanted: { pictures, sound }: as what is there is to come. Pictures are stretched to this size, and have 8 bits. Leave out what the source doesn't have, or it fails
--   Pictures that were missed are told only as the same one again: FFmpeg doesn't say. Unlike the others here,
--   it takes a program that isn't shut in, as no device can be reached from inside: then it opens whatever the inputs say with the user's rights. For a stream, give it one that is
local commands = require("commands.process_runner")
local ffmpeg = require("commands.made.ffmpeg")
local images = require("media.pixel_buffer")
local live = require("media.live_media")
local memories = require("bind.memory")
local mixing = require("media.audio_mixing")
local places = require("commands.path_capabilities")
local results = require("results")
local workshops = require("media.media_tool_sandbox")

local floor = math.floor

--: Options = { tools = results.EventLoop, memory = memories.Memory, program = commands.Program, place = places.PathCapability, environment = List(String) }
--: Arguments = List(ffmpeg.OfFfmpeg)
--: Input = { arguments = Arguments, gives = OneOf("pictures", "sound", "both") }
--: LivePictures = { width_px = Number, height_px = Number, pictures_per_second = Number }
--: Wanted = { pictures = Optional(LivePictures), sound = Optional(live.LiveSound) }

local command = ffmpeg.itself

local function number_at(text, at)
	--: is(text, String)
	--: is(at, Number)
	--: returns(Number)
	local a, b, c, d = text:byte(at, at + 3)
	return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
end

-- Takes AVI apart as it comes: "RIFF" size "AVI ", in it "LIST" size "movi", and in that the chunks "00dc" and "01wb".
local function reader(take)
	--: is(take, Function({ String, String }, {}))
	--: returns(Function({ String }, {}))
	local pieces, there, needed = {}, 0, 12
	--: is(pieces, List(String))
	return function(bytes)
		pieces[#pieces + 1] = bytes
		there = there + #bytes
		if there < needed then return end
		local all, at = table.concat(pieces), 1
		while true do
			local left = #all - at + 1
			if left < 12 then
				needed = 12
				break
			end
			local name = all:sub(at, at + 3)
			if name == "RIFF" or name == "LIST" and all:sub(at + 8, at + 11) == "movi" then at = at + 12
			else
				local size = number_at(all, at + 4)
				needed = 8 + size + size % 2
				if left < needed then break end
				take(name, all:sub(at + 8, at + 7 + size))
				at = at + needed
			end
		end
		pieces = { all:sub(at) }
		there = #all - at + 1
	end
end

return function(options, inputs, wanted)
	--: is(options, Options)
	--: is(inputs, List(Input))
	--: is(wanted, Wanted)
	local tools, shown, sounding = options.tools, wanted.pictures, wanted.sound
	return { pictures = shown, sound = sounding, follow = function(on, told)
		--: is(on, live.On)
		--: is(told, results.ResultCallback(results.NoValue))
		local list = { command.hide_banner(), command.loglevel("error"), command.raw("-nostdin") } --: is(list, Arguments)
		local function add(...)
			--: is(..., String)
			--: returns()
			for _, one in ipairs({ ... }) do list[#list + 1] = command.raw(one) end
		end
		local with_pictures, with_sound = 0, 0
		for i = #inputs, 1, -1 do
			local input = inputs[i]
			if input and input.gives ~= "sound" then with_pictures = i - 1 end
			if input and input.gives ~= "pictures" then with_sound = i - 1 end
		end
		for _, input in ipairs(inputs) do for _, one in ipairs(input.arguments) do list[#list + 1] = one end end
		if shown then
			add("-map", ("%d:v:0"):format(with_pictures), "-vf", ("scale=%d:%d:flags=bicubic+accurate_rnd+full_chroma_int,format=bgra"):format(shown.width_px, shown.height_px), "-r", ("%.9g"):format(shown.pictures_per_second), "-fps_mode", "cfr", "-c:v", "rawvideo")
		end
		-- Clocks of cameras and microphones differ, so sound that is 20 ms off is stretched a little until it fits again.
		if sounding then add("-map", ("%d:a:0"):format(with_sound), "-af", "aresample=async=1:first_pts=0:min_comp=0.02", "-ar", ("%d"):format(sounding.samples_per_second), "-c:a", "pcm_f32le") end
		add("-flush_packets", "1", "-f", "avi", "pipe:1")

		local said, is_stopped, is_over, count_of_pictures, count_of_samples, channels = {}, false, false, 0, 0, 1
		--: is(said, List(String))
		local take = reader(function(name, content)
			if is_stopped then return end
			local kind = name:sub(3)
			-- What is said of the sound before all, a WAVEFORMATEX, has the number of channels in its second two bytes. FFmpeg would make others of them by rules of its own.
			if name == "LIST" then channels = (content:match("auds.-strf......(.)") or "\1"):byte() or 1 end
			if (kind == "db" or kind == "dc") and shown then
				local at = count_of_pictures / shown.pictures_per_second
				count_of_pictures = count_of_pictures + 1
				-- An empty one: the same as before. Whoever wants to know what is seen has that already.
				local hear = on.picture
				if #content == 0 or not hear then return end
				local image = images.new(options.memory, { left_px = 0, top_px = 0, width_px = shown.width_px, height_px = shown.height_px })
				local bytes = options.memory.Bytes(#content)
				bytes:write_string(0, content)
				-- From blue to red.
				for i = 0, shown.width_px * shown.height_px * 4 - 4, 4 do
					image.values:set(i, bytes:get(i + 2) * 257)
					image.values:set(i + 1, bytes:get(i + 1) * 257)
					image.values:set(i + 2, bytes:get(i) * 257)
					image.values:set(i + 3, bytes:get(i + 3) * 257)
				end
				hear({ image = image, at_seconds = at })
			elseif kind == "wb" and sounding then
				local count, at = floor(#content / 4 / channels), count_of_samples / sounding.samples_per_second
				count_of_samples = count_of_samples + count
				local hear = on.sound
				if count == 0 or not hear then return end
				local samples = mixing.new(options.memory, sounding.samples_per_second, channels, count)
				samples.values:bytes():write_string(0, content:sub(1, count * channels * 4))
				hear({ samples = mixing.with_channels(options.memory, samples, sounding.channels), at_seconds = at })
			end
		end)
		local run, why, refusal = options.program:run(command.call(list), { process_working_directory = options.place, environment = options.environment, accepts_input = nil, allows_network = true, records_file_changes = nil, resource_limits = { max_memory_bytes = workshops.MOST_MEMORY_BYTES, max_duration_seconds = nil } }, {
			on_output = take, on_stderr = function(bytes) if #said < 100 then said[#said + 1] = bytes end end, on_exit = function(ending)
				if is_over then return end
				is_over = true
				local words = table.concat(said):gsub("%s+$", "")
				if is_stopped then told({ discriminator = "stopped" }) elseif ending.process_exit_code == 0 then told(results.success_without_value) else told(results.failed(words ~= "" and words or "FFmpeg ended")) end
			end })
		if not run then return results.deliver_later(tools, told, refusal == "not_now" and { discriminator = "not now", error_message = why or "", retry_after_ms = nil } or results.failed(why or "it can't be started")) end
		local own = run
		return { cancel = function()
			if is_stopped or is_over then return end
			is_stopped = true
			own:stop()
		end }
	end }
end
