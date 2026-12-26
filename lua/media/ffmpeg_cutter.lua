-- Cuts and joins files with FFmpeg, without encoding anything again.
--
--   ffmpeg_cutter({ workshop, looking }) -> a FilmCutter (media.saving). workshop, looking: media.workshop's in the same folder, with the programs `ffmpeg` and `ffprobe`
--   It can only begin at pictures that stand for themselves, and ends before one of these, or at the end. So what was cut can be joined again. Files with sound alone are cut between
--   packets, mostly 20 to 30 ms. It reads files with the user's rights, so it isn't for those of strangers
local ffmpeg = require("commands.made.ffmpeg")
local ffprobe = require("commands.made.ffprobe")
local folders = require("folders.folder")
local results = require("results")
local saving = require("media.saving")
local workshops = require("media.workshop")

local M = {}

--: Options = { workshop = workshops.Workshop, looking = workshops.Workshop }
--: Arguments = List(ffmpeg.OfFfmpeg)
--: Packet = { at = Number, ends = Number }
-- encoded: how each of its streams is, in words that are the same only if they can be joined. stands_alone: whether each packet of its sound can be decoded without the one before
--: Facts = { encoded = String, stream = Number, is_sound = Boolean, stands_alone = Boolean, starts_at = Number }

local command, look = ffmpeg.itself, ffprobe.itself
local ENDINGS = { "mp4", "m4a", "mov", "mkv", "webm", "mp3", "opus", "ogg", "flac", "wav" } --: is(ENDINGS, List(String))
-- Codecs without a memory.
local ALONE = { flac = true, alac = true } --: is(ALONE, Set(String))

return function(options)
	--: is(options, Options)
	local workshop, looking = options.workshop, options.looking
	local tools = workshop.tools
	local nothing = {} --: is(nothing, List(results.Loss))

	-- Another program, in the same folder.
	local function ask(steps, call_arguments, fail, next_)
		--: is(steps, results.Steps)
		--: is(call_arguments, List(ffprobe.OfFfprobe))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ String }, {}))
		steps.now(workshops.work(looking, {}, function(bench)
			--: is(bench, workshops.Bench(String))
			local list = { look.hide_banner(), look.loglevel("error") } --: is(list, List(ffprobe.OfFfprobe))
			for _, one in ipairs(call_arguments) do list[#list + 1] = one end
			bench.run(look.call(list), nil, function(output) bench.tell(results.done(output)) end)
		end, function(result)
			--: is(result, results.Result(String))
			if result.is ~= "done" then return fail(result) end
			next_(result.value)
		end))
	end
	--: is_function(ask, { results.Steps, List(ffprobe.OfFfprobe), Function({ results.Trouble }, {}), Function({ String }, {}) }, {})

	local function facts_of(steps, name, fail, next_)
		--: is(steps, results.Steps)
		--: is(name, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Facts }, {}))
		ask(steps, { look.raw("-show_data_hash"), look.raw("md5"), look.of("compact=p=0"), look.show_entries("stream=index,codec_type,codec_name,profile,width,height,pix_fmt,sample_fmt,sample_rate,channels,channel_layout,extradata_hash:stream_disposition=attached_pic:format=start_time"), look.raw(name) }, fail, function(output)
			local encoded, stream, sound, codec, start = {}, nil, nil, "", 0
			--: is(encoded, List(String))
			--: is(stream, Optional(Number))
			--: is(sound, Optional(Number))
			for line in output:gmatch("[^\n]+") do
				local index, kind = tonumber(line:match("index=(%d+)") or ""), line:match("codec_type=(%a+)")
				-- MP4 has the titles of its chapters in a stream, too, which is made anew.
				if index and (kind == "video" or kind == "audio" or kind == "subtitle") then
					encoded[#encoded + 1] = line
					if kind == "video" and not line:find("attached_pic=1", 1, true) then stream = stream or index
					elseif kind == "audio" and not sound then sound, codec = index, line:match("codec_name=([%w_]+)") or "" end
				else start = tonumber(line:match("start_time=([%d.-]+)") or "") or start end
			end
			local main = stream or sound
			if not main then return fail(results.failed("there is neither a picture nor a sound in it")) end
			next_({ encoded = table.concat(encoded, "\n"), stream = main, is_sound = not stream, stands_alone = not sound or ALONE[codec] or codec:find("^pcm_") ~= nil, starts_at = start })
		end)
	end
	--: is_function(facts_of, { results.Steps, String, Function({ results.Trouble }, {}), Function({ Facts }, {}) }, {})

	-- Copies them there, does this, and takes everything away again.
	local function with_files(files, start, told)
		--: is(files, List(folders.File))
		--: is(start, Function({ workshops.Bench(T), List(String) }, {}))
		--: is(told, results.Told(T))
		return workshops.work(workshop, {}, function(bench)
			local names = {} --: is(names, List(String))
			local function go_on()
				local file = files[#names + 1]
				if not file then return start(bench, names) end
				local ending, is_known = (file.name:match("%.(%w+)$") or ""):lower(), false
				for _, one in ipairs(ENDINGS) do if one == ending then is_known = true end end
				if not is_known then return bench.tell(results.failed(file.name .. " has an ending that isn't known here")) end
				local name = bench.name(ending)
				bench.steps.now(folders.copy_file(file, { folder = bench.folder, name = name }, function(copied)
					if copied.is ~= "done" then return bench.tell(copied) end
					names[#names + 1] = name
					go_on()
				end))
			end
			--: is_function(go_on, {}, {})
			go_on()
		end, told)
	end
	--: is_function(with_files, { List(folders.File), Function({ workshops.Bench(T), List(String) }, {}), results.Told(T) }, { results.Running })

	local function put(bench, name, place, next_)
		--: is(bench, workshops.Bench(T))
		--: is(name, String)
		--: is(place, folders.NewPlace)
		--: is(next_, Function({ folders.File }, {}))
		bench.find(name, function(file)
			bench.steps.now(folders.copy_file(file, place, function(copied)
				if copied.is ~= "done" then return bench.tell(copied) end
				next_(copied.value.value)
			end))
		end)
	end
	--: is_function(put, { workshops.Bench(T), String, folders.NewPlace, Function({ folders.File }, {}) }, {})

	return { name = "FFmpeg", endings = ENDINGS, cut = function(file, from_seconds, to_seconds, place, told)
		if to_seconds <= from_seconds then return results.later(tools, told, results.failed("there's nothing between these times")) end
		return with_files({ file }, function(bench, names)
			local name = names[1] or ""
			facts_of(bench.steps, name, bench.tell, function(facts)
				ask(bench.steps, { look.select_streams(("%d"):format(facts.stream)), look.of("csv=p=0"), look.show_entries("packet=pts_time,duration_time,flags"), look.raw(name) }, bench.tell, function(output)
					local from, to, last = 0, nil, 0
					--: is(to, Optional(Number))
					for at, takes, flags in output:gmatch("([%d.-]+),([%d.]*)[^,\n]*,(%a*)[^\n]*\n") do
						local shown = (tonumber(at) or 0) - facts.starts_at
						last = math.max(last, shown + (tonumber(takes) or 0))
						if flags:sub(1, 1) == "K" then
							if shown <= from_seconds + 1e-6 then from = math.max(from, shown) end
							if shown >= to_seconds - 1e-6 and (not to or shown < to) then to = shown end
						end
					end
					if last <= from_seconds then return bench.tell(results.failed("it's over by then")) end
					local ends, own = to or last, bench.name(name:match("%.(%w+)$") or "")
					local list = { command.hide_banner(), command.loglevel("error") } --: is(list, Arguments)
					-- A little later, as its times are rounded: it takes the last one before.
					if from > 0 then list[#list + 1] = command.ss(("%.6f"):format(from + 1e-5)) end
					list[#list + 1] = command.i(name)
					if to then list[#list + 1] = command.t(("%.6f"):format(ends - from - 2e-5)) end
					for _, one in ipairs({ command.map("0:v?"), command.map("0:a?"), command.map("0:s?"), command.raw("-c"), command.raw("copy"), command.map_metadata("0", nil), command.map_chapters("0") }) do list[#list + 1] = one end
					-- Pictures aren't in their order in the file: some that belong after the end are there before others that don't.
					if to and not facts.is_sound then for _, one in ipairs({ "-bsf:v", ("noise=drop='gte(pts*tb,%.6f)'"):format(ends - from - 1e-3) }) do list[#list + 1] = command.raw(one) end end
					-- It would keep some sound from before the pictures, hidden, which would be heard once this is joined to something.
					if from > 0 and not facts.is_sound then for _, one in ipairs({ "-bsf:a", "noise=drop='lt(pts*tb,-0.001)'" }) do list[#list + 1] = command.raw(one) end end
					list[#list + 1] = command.raw(own)
					bench.run(command.call(list), nil, function()
						put(bench, own, place, function(there)
							local cut = { file = there, from_seconds = from, to_seconds = ends } --: is(cut, saving.Cut)
							local losses = {} --: is(losses, List(results.Loss))
							if from > 0 and not facts.stands_alone then losses[1] = { what = "the first hundredth or so of a second of its sound", why = "it can't be decoded without what was before" } end
							bench.tell(results.with_losses(cut, losses))
						end)
					end)
				end)
			end)
		end, told)
	end, join = function(files, place, told)
		if #files == 0 then return results.later(tools, told, results.failed("there's nothing to join")) end
		return with_files(files, function(bench, names)
			local checked, encoded = 0, nil
			--: is(encoded, Optional(String))
			local function join()
				local list = {} --: is(list, List(String))
				for i, name in ipairs(names) do list[i] = "file " .. name end
				local own, listed = bench.name((names[1] or ""):match("%.(%w+)$") or ""), bench.name("txt")
				bench.steps.now(bench.folder.add_file({ name = listed, content = table.concat(list, "\n") .. "\n" }, function(added)
					if added.is ~= "done" then return bench.tell(added) end
					bench.run(command.call({ command.hide_banner(), command.loglevel("error"), command.f("concat"), command.i(listed), command.map("0:v?"), command.map("0:a?"), command.map("0:s?"), command.raw("-c"), command.raw("copy"), command.raw(own) }), nil, function()
						put(bench, own, place, function(there) bench.tell(results.with_losses(there, nothing)) end)
					end)
				end))
			end
			--: is_function(join, {}, {})
			local function go_on()
				local name = names[checked + 1]
				if not name then return join() end
				facts_of(bench.steps, name, bench.tell, function(facts)
					local known = encoded
					if known and known ~= facts.encoded then
						local file = files[checked + 1]
						return bench.tell(results.failed((file and file.name or name) .. " isn't encoded in the same way as those before"))
					end
					encoded, checked = facts.encoded, checked + 1
					go_on()
				end)
			end
			--: is_function(go_on, {}, {})
			go_on()
		end, told)
	end }
end
