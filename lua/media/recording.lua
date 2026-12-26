-- Recording what is there only now (media.live) for as long as wanted. docs/making.md
--
--   Recorder: has_pictures: whether it can record them; otherwise they are lost, and only the sound is recorded
--     record({ live, folder, seconds_per_piece, quality, pictures_per_second }, told): writes files into the folder, one after the other: each is a whole film of so many seconds, and is there
--       once it's finished and not before. So whatever happens, all but the last seconds_per_piece can be read, and no more than that is in memory. stop() is how a recording normally ends:
--       what came until then is told as done, as when the source ends by itself. If it fails in the middle, that is a loss: what came before is there
--       quality: of the pictures: "exact", or "bits per second". Sound is always exact
--       pictures_per_second: nil: the source's own. The files have that many; where one was missed, the one before stays
--       seconds_per_piece: it can become a little more, as a piece has whole pictures
--     Its Running has progress in seconds
--       folder: only for this: it fails if there's something with the names of the pieces, "000001.mkv" and so on
--   recording.list_pieces(folder, told): the pieces of a recording, in their order, also of one that somebody stopped by pulling the plug. FilmCutter.join makes one film of them
--
-- For impls:
--   recording.record(tools, memory, wanted, impl, told) -> a Running: takes what comes apart into pieces. impl: { ending, has_pictures, begin(piece) -> a Writer }
--     Writer: add_picture(image, number): that is seen from picture `number` of the piece on, from 0: larger each time, the first is 0, and the last is its last.
--       add_samples(samples): what follows those before. is_full(): it can't keep up: pictures are left out until it can. finish(told): the File is there. give_up(told): it
--       isn't
local files = require("files.file")
local folders = require("folders.folder")
local images = require("media.images")
local live = require("media.live")
local memories = require("bind.memory")
local mixing = require("media.mixing")
local results = require("results")
local saving = require("media.saving")
local sounds = require("media.sounds")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

--: PictureBits = { is = "bits per second", pictures = Number }
--: RecordingQuality = OneOf(saving.Exact, PictureBits)
--: Recording = { live = live.Live, folder = folders.Folder, seconds_per_piece = Number, quality = RecordingQuality, pictures_per_second = Optional(Number) }
--: Recorded = { seconds = Number, count_pieces = Number }
--: Recorder = { name = String, has_pictures = Boolean, record = Function({ Recording, results.Told(results.WithLosses(Recorded)) }, { results.Running }) }

-- place: where it's to be. shown, sounding: what it has, if any. count_pictures, count_samples: how many it will have, or fewer at the end of a recording
--: local LivePictures = live.LivePictures
--: local LiveSound = live.LiveSound
--: local Piece = { place = folders.NewPlace, shown = Optional(LivePictures), pictures_per_second = Number, sounding = Optional(LiveSound), quality = RecordingQuality }
--: local Writer = { add_picture = Function({ images.Image, Number }, {}), add_samples = Function({ sounds.Samples }, {}), is_full = Function({}, { Boolean }), finish = Function({ results.Told(files.File) }, {}), give_up = Function({ results.Told(results.Nothing) }, {}) }
--: local Impl = { ending = String, has_pictures = Boolean, begin = Function({ Piece }, { Writer }) }
-- One that isn't finished. pictures: how many it has a picture for. last: the newest of them
--: local Open = { number = Number, writer = Writer, pictures = Number, last = Optional(images.Image) }

-- What comes only from one of both can be so much later than the other (seconds), before it's given up for this piece.
local PATIENCE = 2
-- So many pieces may be under way before pictures are left out.
local MOST_OPEN = 3

function M.record(tools, memory, wanted, impl, told)
	--: is(tools, results.Tools)
	--: is(memory, memories.Memory)
	--: is(wanted, Recording)
	--: is(impl, Impl)
	--: is(told, results.Told(results.WithLosses(Recorded)))
	local source, steps, losses = wanted.live, results.steps_with_progress(), {}
	--: is(losses, List(results.Loss))
	local shown, sounding = source.pictures, source.sound
	if shown and not impl.has_pictures then
		losses[1] = { what = "the pictures", why = "this recorder has only sound" }
		shown = nil
	end
	local pictures_per_second = shown and (wanted.pictures_per_second or shown.pictures_per_second) or 0
	local why = not shown and not sounding and "there's nothing that can be recorded" or shown and pictures_per_second <= 0 and "nobody says how many pictures a second it needs"
		or not (wanted.seconds_per_piece > 0) and "a piece needs some time" or nil
	if why then return results.later(tools, told, results.failed(why)) end
	local rate = sounding and sounding.samples_per_second or 0
	-- Without pictures, a piece has whole samples.
	local pictures_in_piece = shown and max(1, ceil(wanted.seconds_per_piece * pictures_per_second - 1e-6)) or 0
	local seconds_in_piece = shown and pictures_in_piece / pictures_per_second or max(1, floor(wanted.seconds_per_piece * rate + 0.5)) / rate
	local function first_sample(number) return floor(number * seconds_in_piece * rate + 0.5) end
	--: is_function(first_sample, { Number }, { Number })

	local open, first_open, count_open = {}, 0, 0
	--: is(open, Map(Number, Open))
	-- What comes next: a picture and a sample since the beginning. last: the newest picture, which is seen until there's another one. last_finished: the newest in what is finished
	local next_picture, next_sample, last, last_finished, missed, trouble = 0, 0, nil, nil, {}, nil
	--: is(last, Optional(images.Image))
	--: is(last_finished, Optional(images.Image))
	--: is(missed, Map(live.Kind, Number))
	--: is(trouble, Optional(String))
	local is_ending, has_ended, count_done, broken_at, stop_source, has_come = false, false, 0, nil, nil, false
	--: is(broken_at, Optional(Number))
	--: is(stop_source, Optional(Function({}, {})))

	local function miss(what, seconds) missed[what] = (missed[what] or 0) + seconds end
	--: is_function(miss, { live.Kind, Number }, {})
	local function time() return max(shown and next_picture / pictures_per_second or 0, sounding and next_sample / rate or 0) end
	--: is_function(time, {}, { Number })
	local function look_for_end()
		if not is_ending or count_open > 0 or has_ended then return end
		has_ended = true
		for what, seconds in pairs(missed) do if seconds > 0 then losses[#losses + 1] = { what = ("%.2f s of %s"):format(seconds, what), why = "they didn't come in time" } end end
		local broken = broken_at
		local seconds = broken and broken * seconds_in_piece or time()
		local words = trouble
		if words then losses[#losses + 1] = { what = ("what came after %.2f s"):format(seconds), why = words } end
		local recorded = { seconds = seconds, count_pieces = broken or count_done } --: is(recorded, Recorded)
		if recorded.count_pieces == 0 then return told(results.failed(words or "nothing came")) end
		told(results.with_losses(recorded, losses))
	end
	--: is_function(look_for_end, {}, {})

	local function begin(number)
		--: is(number, Number)
		local there = open[number]
		if there then return there end
		count_open = count_open + 1
		local own = { number = number, pictures = 0, writer = impl.begin({ place = { folder = wanted.folder, name = ("%06d.%s"):format(number + 1, impl.ending) }, shown = shown, pictures_per_second = pictures_per_second, sounding = sounding, quality = wanted.quality }) } --: is(own, Open)
		open[number] = own
		return own
	end
	--: is_function(begin, { Number }, { Open })
	local function add_picture(own, image, number)
		--: is(own, Open)
		--: is(image, images.Image)
		--: is(number, Number)
		-- What is seen at its beginning is what was seen before.
		if own.pictures == 0 and number > 0 then own.writer.add_picture(last or image, 0) end
		own.writer.add_picture(image, number)
		own.pictures, own.last = number + 1, image
	end
	--: is_function(add_picture, { Open, images.Image, Number }, {})
	local function add_silence(own, count)
		--: is(own, Open)
		--: is(count, Number)
		if sounding and count > 0 then own.writer.add_samples(mixing.new(memory, rate, sounding.channels, count)) end
	end
	--: is_function(add_silence, { Open, Number }, {})

	-- count_pictures, until_sample: how long this piece is
	local function finish(number, count_pictures, until_sample)
		--: is(number, Number)
		--: is(count_pictures, Number)
		--: is(until_sample, Number)
		local own = begin(number)
		if shown and own.pictures < count_pictures then
			local image = own.last or last_finished
			if not image then
				local width, height = shown.width_px, shown.height_px
				image = images.new(memory, { left_px = 0, top_px = 0, width_px = width, height_px = height })
				for i = 0, width * height - 1 do image.values:set(i * 4 + 3, 65535) end
			end
			add_picture(own, image, count_pictures - 1)
		end
		last_finished = own.last or last_finished
		if sounding and next_sample < until_sample then
			add_silence(own, until_sample - next_sample)
			if not is_ending then miss("sound", (until_sample - next_sample) / rate) end
			next_sample = until_sample
		end
		next_picture = max(next_picture, number * pictures_in_piece + count_pictures)
		open[number] = nil
		first_open = number + 1
		own.writer.finish(function(result)
			--: is(result, results.Result(files.File))
			count_open = count_open - 1
			if result.is == "done" then count_done = count_done + 1
			else
				-- Those after it are there or not: without this one, they are no whole any more.
				if not broken_at or number < broken_at then broken_at, trouble = number, results.why(result) end
				is_ending = true
				if stop_source then stop_source() end
				for one, other in pairs(open) do
					open[one] = nil
					other.writer.give_up(function()
						count_open = count_open - 1
						look_for_end()
					end)
				end
			end
			look_for_end()
		end)
	end
	--: is_function(finish, { Number, Number, Number }, {})
	-- Finishes what both have gone past.
	local function look_for_whole_ones()
		while not is_ending do
			local ends = (first_open + 1) * seconds_in_piece
			local pictures_are = not shown or next_picture >= (first_open + 1) * pictures_in_piece
			local sound_is = not sounding or next_sample >= first_sample(first_open + 1)
			if not (pictures_are and sound_is) and time() < ends + PATIENCE then return end
			finish(first_open, pictures_in_piece, first_sample(first_open + 1))
		end
	end
	--: is_function(look_for_whole_ones, {}, {})

	local function end_all()
		if is_ending then return end
		is_ending = true
		local seconds = time()
		if has_come then
			local most = shown and max(1, ceil(seconds * pictures_per_second - 1e-6)) or 0
			while next(open) ~= nil or shown and first_open * pictures_in_piece < most or sounding and next_sample < floor(seconds * rate + 0.5) do
				local before = first_open * pictures_in_piece
				local ends = min(seconds, (first_open + 1) * seconds_in_piece)
				finish(first_open, min(pictures_in_piece, most - before), sounding and min(floor(ends * rate + 0.5), first_sample(first_open + 1)) or 0)
			end
		end
		look_for_end()
	end
	--: is_function(end_all, {}, {})

	local on = { picture = nil, sound = nil, missed = function(one) miss(one.what, one.seconds) end } --: is(on, live.On)
	if shown then
		on.picture = function(now)
			if is_ending then return end
			has_come = true
			local number = floor(now.at_seconds * pictures_per_second + 0.5)
			-- Two for one time: the first stays. It's too late for a piece that is finished.
			if number < max(next_picture, first_open * pictures_in_piece) then return end
			local own = begin(floor(number / pictures_in_piece))
			if own.writer.is_full() or count_open > MOST_OPEN then miss("pictures", 1 / pictures_per_second)
			else
				add_picture(own, now.image, number % pictures_in_piece)
				last = now.image
			end
			next_picture = number + 1
			look_for_whole_ones()
			steps.tell_progress({ done = time(), total = nil, unit = "seconds" })
		end
	end
	if sounding then
		on.sound = function(now)
			if is_ending then return end
			has_come = true
			local samples, first = now.samples, floor(now.at_seconds * rate + 0.5)
			-- Times are rounded.
			if math.abs(first - next_sample) <= rate * 0.005 then first = next_sample end
			while next_sample < first and not is_ending do
				local number = first_open
				while first_sample(number + 1) <= next_sample do number = number + 1 end
				local count = min(first, first_sample(number + 1)) - next_sample
				add_silence(begin(number), count)
				next_sample = next_sample + count
				look_for_whole_ones()
			end
			local from = next_sample - first
			while from < samples.count and not is_ending do
				local number = first_open
				while first_sample(number + 1) <= next_sample do number = number + 1 end
				local count = min(samples.count - from, first_sample(number + 1) - next_sample)
				local part = samples
				if from > 0 or count < samples.count then
					part = mixing.new(memory, rate, samples.channels, count)
					part.values:copy(0, samples.values, from * samples.channels, count * samples.channels)
				end
				begin(number).writer.add_samples(part)
				from, next_sample = from + count, next_sample + count
				look_for_whole_ones()
			end
			steps.tell_progress({ done = time(), total = nil, unit = "seconds" })
		end
	end
	local running = source.follow(on, function(result)
		if result.is == "failed" or result.is == "not now" or result.is == "unclear" then trouble = trouble or results.why(result) else return end_all() end
		end_all()
	end)
	stop_source = running.stop
	steps.now(running)
	return { follow_progress = steps.running.follow_progress, stop = function()
		running.stop()
		tools.wake(end_all, tools.now_ms())
	end }
end
--: is_function(M.record, { results.Tools, memories.Memory, Recording, Impl, results.Told(results.WithLosses(Recorded)) }, { results.Running })

function M.list_pieces(folder, told)
	--: is(folder, folders.Folder)
	--: is(told, results.Told(List(files.File)))
	return results.list_all(folder.list, function(listed)
		--: is(listed, results.Result(List(folders.Entry)))
		if listed.is ~= "done" then return told(listed) end
		local all, pieces = {}, {}
		--: is(all, List(folders.PlacedFile))
		--: is(pieces, List(files.File))
		for _, one in ipairs(listed.value) do
			if one.is == "file" then
				if one.name:find("^%d%d%d%d%d%d%d*%.%w+$") then all[#all + 1] = one end
			else continue end
		end
		table.sort(all, function(a, b) return (tonumber(a.name:match("^%d+")) or 0) < (tonumber(b.name:match("^%d+")) or 0) end)
		-- What comes after one that is missing doesn't belong to them.
		for i, one in ipairs(all) do
			if tonumber(one.name:match("^%d+")) ~= i then break end
			pieces[i] = one.file
		end
		told(results.done(pieces))
	end)
end
--: is_function(M.list_pieces, { folders.Folder, results.Told(List(files.File)) }, { results.Running })

return M
