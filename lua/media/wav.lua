-- WAV files, written, cut and joined here, without any program: samples as floats of 32 bits, and what INFO can say of them.
--
--   wav.saver({ tools, memory, mixer }) -> a FilmSaver (media.saving), for sound alone. mixer: what mixes it
--   wav.cutter(tools) -> a FilmCutter. It can cut at every sample
--   wav.recorder(tools, memory) -> a Recorder (media.recording), for sound alone. The piece that is being recorded is in memory
--   A file can't have 4 GB or more: six hours in stereo
local films = require("media.films")
local files = require("files.file")
local memories = require("bind.memory")
local mixing = require("media.mixing")
local pieces = require("media.pieces")
local recording = require("media.recording")
local results = require("results")
local saving = require("media.saving")
local sounds = require("media.sounds")

local floor, max, min = math.floor, math.max, math.min

local M = {}

--: Options = { tools = results.Tools, memory = memories.Memory, mixer = mixing.Mixer }
-- Where the samples of a file are, and all else that they need: `form`, the content of its "fmt " chunk.
--: Found = { form = String, rate = Number, block = Number, from = Number, count = Number }

local WAV = { name = "WAV", ending = "wav", has_picture = false, has_opacity = false, most_sounds = 1, has_subtitles = false, has_chapters = false, has_cover = false, can_be_exact = true, can_be_smaller = false, picture_bits = 0, sample_bits = 32 } --: is(WAV, saving.FilmFormat)
-- Multimedia Programming Interface and Data Specifications 1.0, "INFO List Chunk".
local INFO = { title = "INAM", artist = "IART", comment = "ICMT", date = "ICRD", genre = "IGNR", copyright = "ICOP", album = "IPRD" } --: is(INFO, Map(String, String))
local SECONDS, PIECE = 5, 2 ^ 22

local function number(value, bytes)
	--: is(value, Number)
	--: is(bytes, Number)
	local out = {} --: is(out, List(String))
	for i = 1, bytes do
		out[i] = string.char(value % 256)
		value = floor(value / 256)
	end
	return table.concat(out)
end
--: is_function(number, { Number, Number }, { String })
local function read_number(text, at, bytes)
	--: is(text, String)
	--: is(at, Number)
	--: is(bytes, Number)
	local value = 0
	for i = bytes - 1, 0, -1 do value = value * 256 + (text:byte(at + i) or 0) end
	return value
end
--: is_function(read_number, { String, Number, Number }, { Number })
local function chunk(name, content) return name .. number(#content, 4) .. content .. (#content % 2 == 1 and "\0" or "") end
--: is_function(chunk, { String, String }, { String })
-- All before the samples. size: of these.
local function head(form, about, size)
	--: is(form, String)
	--: is(about, films.About)
	--: is(size, Number)
	local info = {} --: is(info, List(String))
	for name, id in pairs(INFO) do
		local value = about[name]
		if value then info[#info + 1] = chunk(id, value .. "\0") end
	end
	table.sort(info)
	local before = chunk("fmt ", form) .. (#info > 0 and chunk("LIST", "INFO" .. table.concat(info)) or "")
	return "RIFF" .. number(4 + #before + 8 + size + size % 2, 4) .. "WAVE" .. before .. "data" .. number(size, 4)
end
--: is_function(head, { String, films.About, Number }, { String })
-- "WAVE_FORMAT_IEEE_FLOAT" is 3.
local function form_of(channels, rate) return number(3, 2) .. number(channels, 2) .. number(rate, 4) .. number(rate * channels * 4, 4) .. number(channels * 4, 2) .. number(32, 2) .. number(0, 2) end
--: is_function(form_of, { Number, Number }, { String })

function M.saver(options)
	--: is(options, Options)
	local tools, formats = options.tools, { WAV }
	--: is(formats, List(saving.FilmFormat))
	return { name = "our own WAV", formats = formats, save = function(how, told)
		--: is(how, saving.FilmToSave)
		local film = how.film
		local problem, track, rate = saving.problem_of_film(how, formats), film.sounds[1], how.samples_per_second or 48000
		if rate % 1 ~= 0 then problem = "a file needs a whole rate" end
		if problem or not track then return results.later(tools, told, results.failed(problem or "there's nothing to save")) end
		local channels = how.channels or sounds.channels_of(track.sound)
		local total, at = floor(film.seconds * rate + 0.5), -1
		local size, quality = total * channels * 4, how.quality
		local most = quality.is == "at most" and quality.bytes or math.huge
		if size > 2 ^ 32 - 2 ^ 16 or size + 60 > most then return results.later(tools, told, results.failed("it would be larger than " .. (size + 60 > most and "wanted" or "a WAV file can be"))) end
		local losses, steps = saving.losses_of_film(how), results.steps_with_progress()
		for name in pairs(film.about) do if not INFO[name] then losses[#losses + 1] = { what = name, why = "it can't be written into WAV" } end end
		local function finish(result)
			--: is(result, results.Result(files.File))
			if result.is ~= "done" then return told(result) end
			told(results.with_losses(result.value, losses))
		end
		--: is(finish, results.Told(files.File))
		local first = head(form_of(channels, rate), film.about, size)
		local writing = pieces.write(how.to, { size_bytes = #first + size }, function(give)
			if at < 0 then
				at = 0
				return give(first, nil)
			end
			if at >= total then return give(nil, nil) end
			local count = min(total - at, SECONDS * rate)
			steps.now(mixing.mix({ tools = tools, memory = options.memory, mixer = options.mixer }, { sound = track.sound, samples_per_second = rate, channels = channels, first = at, count = count }, function(result)
				if result.is ~= "done" then return give(nil, result) end
				at = at + count
				steps.tell_progress({ done = at / rate, total = film.seconds, unit = "seconds" })
				give(result.value.values:bytes():text(0, count * channels * 4), nil)
			end))
		end, finish)
		return { stop = function()
			writing.stop()
			steps.running.stop()
		end, follow_progress = steps.running.follow_progress }
	end }
end
--: is_function(M.saver, { Options }, { saving.FilmSaver })

function M.recorder(tools, memory)
	--: is(tools, results.Tools)
	--: is(memory, memories.Memory)
	return { name = "our own WAV", has_pictures = false, record = function(wanted, told)
		return recording.record(tools, memory, wanted, { ending = "wav", has_pictures = false, begin = function(piece)
			local parts, size, sounding = {}, 0, piece.sounding
			--: is(parts, List(String))
			return { add_picture = function() end, is_full = function() return false end, add_samples = function(samples)
				local bytes = samples.values:bytes():text(0, samples.count * samples.channels * 4)
				parts[#parts + 1], size = bytes, size + #bytes
			end, finish = function(finished)
				local none, i = {}, 0
				--: is(none, films.About)
				if not sounding then return end
				local first = head(form_of(sounding.channels, sounding.samples_per_second), none, size)
				pieces.write(pieces.in_folder(piece.place), { size_bytes = #first + size }, function(give)
					i = i + 1
					if i == 1 then return give(first, nil) end
					local part = parts[i - 1]
					parts[i - 1] = ""
					give(part, nil)
				end, finished)
			end, give_up = function(left)
				parts = {}
				results.later(tools, left, results.nothing)
			end }
		end }, told)
	end }
end
--: is_function(M.recorder, { results.Tools, memories.Memory }, { recording.Recorder })

local function files_size(steps, file, fail, next_)
	--: is(steps, results.Steps)
	--: is(file, files.File)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Number }, {}))
	steps.now(files.find_size(file, function(found)
		if found.is ~= "done" then return fail(found) end
		next_(found.value)
	end))
end
--: is_function(files_size, { results.Steps, files.File, Function({ results.Trouble }, {}), Function({ Number }, {}) }, {})

-- Looks through the chunks until the samples begin.
local function find(steps, file, fail, next_)
	--: is(steps, results.Steps)
	--: is(file, files.File)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Found }, {}))
	local at, form = 12, nil
	--: is(form, Optional(String))
	local function go_on()
		if steps.is_stopped() then return fail({ is = "stopped" }) end
		steps.now(file.read_part({ from_byte = at, count_bytes = 4096 }, function(part)
			if part.is ~= "done" then return fail(part) end
			local name, size = part.value:sub(1, 4), read_number(part.value, 5, 4)
			if #part.value < 8 then return fail(results.failed("there are no samples in it")) end
			if name == "fmt " then form = part.value:sub(9, 8 + size) end
			local known = form
			if name == "data" and known then
				local block = read_number(known, 13, 2)
				if block < 1 then return fail(results.failed("this WAV file is broken")) end
				-- Some programs that couldn't go back wrote 0, or all ones.
				local bytes = size == 0 and math.huge or size
				return files_size(steps, file, fail, function(all)
					bytes = min(bytes, all - at - 8)
					next_({ form = known, rate = read_number(known, 5, 4), block = block, from = at + 8, count = floor(bytes / block) })
				end)
			end
			at = at + 8 + size + size % 2
			go_on()
		end))
	end
	--: is_function(go_on, {}, {})
	steps.now(file.read_part({ from_byte = 0, count_bytes = 12 }, function(part)
		if part.is ~= "done" then return fail(part) end
		if part.value:sub(1, 4) ~= "RIFF" or part.value:sub(9, 12) ~= "WAVE" then return fail(results.failed("this is no WAV file")) end
		go_on()
	end))
end
--: is_function(find, { results.Steps, files.File, Function({ results.Trouble }, {}), Function({ Found }, {}) }, {})

--: Range = { file = files.File, from = Number, count = Number }
local function copy(form, ranges, to, told)
	--: is(form, String)
	--: is(ranges, List(Range))
	--: is(to, saving.NewFile)
	--: is(told, results.Told(files.File))
	local size, done, i, at, is_begun, steps = 0, 0, 1, 0, false, results.steps_with_progress()
	for _, one in ipairs(ranges) do size = size + one.count end
	if size > 2 ^ 32 - 2 ^ 16 then size = -1 end
	local none = {} --: is(none, films.About)
	local first = head(form, none, max(size, 0))
	local writing = pieces.write(to, { size_bytes = #first + max(size, 0) }, function(give)
		if size < 0 then return give(nil, results.failed("it would be larger than a WAV file can be")) end
		if not is_begun then
			is_begun = true
			return give(first, nil)
		end
		local range = ranges[i]
		while range and at >= range.count do
			i, at = i + 1, 0
			range = ranges[i]
		end
		if not range then return give(nil, nil) end
		local current = range
		local count = min(PIECE, current.count - at)
		steps.now(current.file.read_part({ from_byte = current.from + at, count_bytes = count }, function(part)
			if part.is ~= "done" then return give(nil, part) end
			if #part.value ~= count then return give(nil, results.failed("a file is shorter than expected")) end
			at, done = at + count, done + count
			steps.tell_progress({ done = done, total = size, unit = "bytes" })
			give(part.value, nil)
		end))
	end, told)
	return { stop = function()
		writing.stop()
		steps.running.stop()
	end, follow_progress = steps.running.follow_progress }
end
--: is_function(copy, { String, List(Range), saving.NewFile, results.Told(files.File) }, { results.Running })

function M.cutter(tools)
	--: is(tools, results.Tools)
	local formats = { WAV.name } --: is(formats, List(String))
	local nothing = {} --: is(nothing, List(results.Loss))
	return { name = "our own WAV", formats = formats, cut = function(wanted, told)
		--: is(wanted, saving.FileToCut)
		local steps, file, from_seconds, to_seconds = results.steps(), wanted.file, wanted.from_seconds, wanted.to_seconds
		find(steps, file, told, function(found)
			local from = max(0, min(found.count, floor(from_seconds * found.rate + 1e-6)))
			local to = max(from, min(found.count, math.ceil(to_seconds * found.rate - 1e-6)))
			if from == to then return told(results.failed("there's nothing between these times")) end
			steps.now(copy(found.form, { { file = file, from = found.from + from * found.block, count = (to - from) * found.block } }, wanted.to, function(result)
				if result.is ~= "done" then return told(result) end
				local cut = { file = result.value, from_seconds = from / found.rate, to_seconds = to / found.rate } --: is(cut, saving.Cut)
				told(results.with_losses(cut, nothing))
			end))
		end)
		return steps.running
	end, join = function(wanted, told)
		--: is(wanted, saving.FilesToJoin)
		local steps, ranges, form = results.steps(), {}, nil
		--: is(ranges, List(Range))
		--: is(form, Optional(String))
		local function go_on()
			local file, known = wanted.files[#ranges + 1], form
			if file then
				return find(steps, file, told, function(found)
					if known and known ~= found.form then return told(results.failed(("number %d of these has samples of another kind than those before"):format(#ranges + 1))) end
					form = found.form
					ranges[#ranges + 1] = { file = file, from = found.from, count = found.count * found.block }
					go_on()
				end)
			end
			steps.now(copy(known or "", ranges, wanted.to, function(result)
				if result.is ~= "done" then return told(result) end
				told(results.with_losses(result.value, nothing))
			end))
		end
		--: is_function(go_on, {}, {})
		if #wanted.files == 0 then return results.later(tools, told, results.failed("there's nothing to join")) end
		go_on()
		return steps.running
	end }
end
--: is_function(M.cutter, { results.Tools }, { saving.FilmCutter })

return M
