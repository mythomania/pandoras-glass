-- The waveform of whole audio files on a disk (video.video_reader's Peaks), for a timeline and a tile: measured once in a decoding process of its own, one file at a
-- time, and kept in the cache folder by the file's path, size and modification time. A long file, which is whole after its first round (video.peak_finder), gives way
-- to files of which nothing is known yet: its measuring is ended and begun anew when no such file waits, and what is shown of it meanwhile stays.
--
--   sound_peaks.new({ open, files, memory, place_of, cache, most_bytes, now_unix_seconds, log }) -> Service
--     open: linux.system's open_film. cache: the app's cache folder, or nil: nothing is kept. place_of: linux.system's: nothing is kept of a file on an
--       encrypted or removable disk, as with thumbnails
--     most_bytes(): the limit for the cache folder's files together. Above it the least recently used are removed; 0: none are kept
--   Service.wave(path, length, hear) -> the same as ui.toolbar's Wave, for a slider that goes through `length` seconds
--   sound_peaks.picture(memory, peaks, w, h, color) -> their picture, for a tile, as high as the file's own loudness allows (see there). color: 0xAARRGGBB,
--     not multiplied by its alpha
--   sound_peaks.is_clipped(peaks, i) -> whether a sample that was looked at in the i-th stretch (0 is the first) was at full scale
--   Service.of(path, hear) -> Peaks, or nil while nothing is known. Until is_complete it may cover only the beginning of the file, or all of it coarsely (is_whole). The same table is given until more is
--     known. Also: whether nothing more will come, which without Peaks means that the file can't be read. hear (optional): called each time more of this
--     file is known, and when nothing more will come
local films = require("video.video_reader")
local media_source = require("video.media_source")
local hash = require("web.hash")
local indexed = require("search.indexed_source")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local pixel_images = require("draw.pixel_image")
local toolbars = require("ui.toolbar")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Options = {
--:   open = Function({ media_source.MediaSource, films.VideoOpenedCallback }, {}),
--:   files = on_disk.FileSystem,
--:   memory = memories.Memory,
--:   place_of = indexed.GetStorageProperties,
--:   cache = Optional(String),
--:   most_bytes = Function({}, { Number }),
--:   now_unix_seconds = Function({}, { Number }),
--:   log = Function({ String }, {}),
--: }
--: is_data_type(Options)
--: Service = {
--:   of = Function({ String, Optional(Function({}, {})) }, { Optional(films.WaveformPeaks), Boolean }),
--:   wave = Function({ String, Number, Optional(Function({}, {})) }, { Optional(toolbars.Waveform) }),
--: }
-- stamp: the file's size and modification time when it was asked for. used: the service's count when it was last asked for.
--: Entry = {
--:   stamp = String,
--:   peaks = Optional(films.WaveformPeaks),
--:   is_settled = Boolean,
--:   used = Number,
--:   hearing = List(Function({}, {})),
--:   wave = Optional(toolbars.Waveform),
--:   wave_of = Optional(films.WaveformPeaks),
--:   wave_length = Number,
--: }

-- A file of the cache folder. seen_at: when it was last read or written (Unix seconds), as noted at most once a day.
--: Kept = {
--:   bytes = Number,
--:   seen_at = Number,
--: }

-- How many files' peaks stay in memory (25 kB each).
local KEPT = 256
-- 3: after the pairs a bit for each (video.video_reader's Peaks.clipped), and then the pairs as int16 (Peaks.fine). A file with another head is measured again.
local HEAD = "pdog peaks 3"
-- A tile's waveform is enlarged so that its loudest stretch just reaches the tile's edge, so nothing of it is cut off. Only where that stretch is more than
-- CUT_FROM times as loud as what all stretches but SHARE_ABOVE of them stay below, such as a click in quiet material, the scale is by those, and what is
-- louder ends at the edge. And it is enlarged at most MOST_GAIN times (60 dB), so that the noise of a silent recording isn't shown as sound.
local SHARE_ABOVE, CUT_FROM, MOST_GAIN = 0.01, 2, 1000
-- The share of the limit that is left after files were removed, so that not each new file removes another.
local LEFT = 0.9
-- In seconds.
local A_DAY = 86400

-- What ui.toolbar's Slider draws of them, in a file of `length` seconds.
function M.waveform_from_peaks(peaks, length)
	--: is(peaks, films.WaveformPeaks); is(length, Number)
	--: returns(toolbars.Waveform)
	local wave = { sample_pairs = peaks.int8_pairs, pair_count = peaks.pair_count, known_fraction = length > 0 and peaks.pair_count * peaks.samples_per_pair / peaks.samples_per_second / length or 1 } --: is(wave, toolbars.Waveform)
	return wave
end

function M.is_clipped(peaks, i)
	--: is(peaks, films.WaveformPeaks); is(i, Number)
	--: returns(Boolean)
	local byte = peaks.clipped_bits:byte(floor(i / 8) + 1) or 0
	return floor(byte / 2 ^ (i % 8)) % 2 == 1
end

-- Their picture, `w` times `h` pixels, in that color (0xAARRGGBB, not multiplied by its alpha) on nothing, for a tile. The levels aren't the true ones, as a
-- timeline's are: they are enlarged by one factor for the whole file, so that the shape fills the height (SHARE_ABOVE, CUT_FROM, MOST_GAIN).
function M.picture(memory, peaks, w, h, color)
	--: is(memory, memories.Memory); is(peaks, films.WaveformPeaks); is(w, Number); is(h, Number); is(color, Number)
	--: returns(pixel_images.PixelImage)
	local px, fine, count = memory.UInt32s(w * h), peaks.int16_pairs, peaks.pair_count
	-- A pixel_images.PixelImage has its pixels multiplied by their alpha.
	local alpha = floor(color / 0x1000000) % 256
	local function part(shift)
		--: is(shift, Number)
		--: returns(Number)
		return floor(floor(color / shift) % 256 * alpha / 255 + 0.5) * shift
	end
	color = alpha * 0x1000000 + part(0x10000) + part(0x100) + part(1)
	-- The least and the largest sample of the stretch `at` (0 is the first), from -32767 to 32767.
	local function pair(at)
		--: is(at, Number)
		--: returns(Number, Number)
		local low, high = (fine:byte(4 * at + 1) or 0) + 256 * (fine:byte(4 * at + 2) or 0), (fine:byte(4 * at + 3) or 0) + 256 * (fine:byte(4 * at + 4) or 0)
		return low >= 32768 and low - 65536 or low, high >= 32768 and high - 65536 or high
	end
	local loudness = {} --: is(loudness, List(Number))
	for at = 0, count - 1 do
		local low, high = pair(at)
		loudness[at + 1] = max(-low, high)
	end
	table.sort(loudness)
	-- What fills the height: the loudest stretch, or, if that is far above the rest, the loudness that all stretches but SHARE_ABOVE of them stay below.
	local most, usual = loudness[count] or 0, loudness[max(1, ceil(count * (1 - SHARE_ABOVE)))] or 0
	local whole = max(most > CUT_FROM * usual and usual or most, 32767 / MOST_GAIN)
	local middle = (h - 1) / 2
	for x = 0, w - 1 do
		local low, high = 32767, -32767
		for at = floor(x * count / w), max(floor(x * count / w), floor((x + 1) * count / w) - 1) do
			local least, most = pair(at)
			low, high = min(low, least), max(high, most)
		end
		if count == 0 then low, high = 0, 0 end
		for y = max(0, floor(middle - high * middle / whole)), min(h - 1, ceil(middle - low * middle / whole)) do px:set(y * w + x, color) end
	end
	local image = { pixels = px, width = w, height = h } --: is(image, pixel_images.PixelImage)
	return image
end

function M.new(o)
	--: is(o, Options)
	--: returns(Service)
	local files, folder = o.files, o.cache and o.cache .. "/peaks" or nil
	local entries, count, uses = {}, 0, 0 --: is(entries, Map(String, Entry)); is(count, Number); is(uses, Number)
	-- Paths that wait, the last one first: that is what the person looks at now.
	local waiting, is_busy = {}, false --: is(waiting, List(String)); is(is_busy, Boolean)
	-- Paths whose whole waveform is known coarsely and whose measuring gave way, the first one first. give_way: ends the measuring that goes on now, if
	-- it is of such a file, and puts it there.
	local coarse, give_way = {}, nil --: is(coarse, List(String)); is(give_way, Optional(Function({}, {})))

	local function name_of(path)
		--: is(path, String)
		--: returns(String)
		return hash.hex_from_bytes(hash.md5(path))
	end
	-- The cache folder's files by name, in a list of its own (peaks/list: a line "<name> <bytes> <seen_at>" each; the last line about a name counts, and 0 bytes
	-- mean that it's gone), so that a read or a write costs one line, and the folder is only gone through when there is no list.
	local known, total, list, is_tried = nil, 0, nil, false
	--: is(known, Optional(Map(String, Kept))); is(total, Number); is(list, Optional(on_disk.OpenFile)); is(is_tried, Boolean)
	local function line(name, bytes, seen_at)
		--: is(name, String); is(bytes, Number); is(seen_at, Number)
		--: returns(String)
		return ("%s %d %d\n"):format(name, bytes, floor(seen_at))
	end
	local function all()
		--: returns(Map(String, Kept))
		local there = known
		if there then return there end
		local out = {} --: is(out, Map(String, Kept))
		local text = folder and files.read_file(folder .. "/list")
		if text then
			for name, bytes, seen_at in text:gmatch("(%x+) (%d+) (%d+)\n") do
				local count, when = tonumber(bytes), tonumber(seen_at)
				if name and count and when then out[name] = count > 0 and { bytes = count, seen_at = when } or nil end
			end
		elseif folder then
			-- Files from before there was a list, or whose list is lost.
			for _, one in ipairs(files.list_directory(folder) or {}) do
				local status = #one.name == 32 and not one.name:find("%X") and files.status(folder .. "/" .. one.name)
				if status then out[one.name] = { bytes = status.size, seen_at = status.mtime } end
			end
		end
		for _, one in pairs(out) do total = total + one.bytes end
		known = out
		return out
	end
	-- The list, open at its end, once per run: written anew without the lines that later ones replaced.
	local function open_list()
		--: returns(Optional(on_disk.OpenFile))
		if is_tried or not folder then return list end
		is_tried = true
		local lines = {} --: is(lines, List(String))
		for name, one in pairs(all()) do lines[#lines + 1] = line(name, one.bytes, one.seen_at) end
		local new = folder .. "/list.new"
		local ok, why = files.create_private_directories(folder)
		local file = nil --: is(file, Optional(on_disk.OpenFile))
		if ok then
			if files.status(new) then files.remove_file_or_link(new) end
			file, why = files.create_private_file(new)
		end
		if file then
			ok, why = file:write(o.memory.view(table.concat(lines)))
			if ok then ok, why = files.rename_and_replace(new, folder .. "/list") end
			if ok then list = file else file:close() end
		end
		if not list then o.log("can't save the list of waveforms: " .. tostring(why)) end
		return list
	end
	local function note(name, one)
		--: is(name, String); is(one, Optional(Kept))
		--: returns()
		-- Opened before the change, as opening writes what is known.
		local there, file = all(), open_list()
		local before = there[name]
		there[name], total = one, total - (before and before.bytes or 0) + (one and one.bytes or 0)
		if file then file:write(o.memory.view(line(name, one and one.bytes or 0, one and one.seen_at or 0))) end
	end
	-- made: the name of the file that was just written, which stays.
	local function make_room(made)
		--: is(made, Optional(String))
		--: returns()
		local most, there = o.most_bytes(), all()
		if total <= most or not folder then return end
		local names = {} --: is(names, List(String))
		for name in pairs(there) do names[#names + 1] = name end
		table.sort(names, function(a, b)
			local one, other = there[a], there[b]
			return (one and one.seen_at or 0) < (other and other.seen_at or 0)
		end)
		for _, name in ipairs(names) do
			if total <= most * LEFT then return end
			if name ~= made then
				files.remove_file_or_link(folder .. "/" .. name)
				note(name, nil)
			end
		end
	end

	local function kept(path, stamp)
		--: is(path, String); is(stamp, String)
		--: returns(Optional(films.WaveformPeaks))
		local name = name_of(path)
		local bytes = folder and files.read_file(folder .. "/" .. name)
		if not bytes then return nil end
		local head, of, its, per, rate, pairs_count, from = bytes:match("^([^\n]*)\n([^\n]*)\n([^\n]*)\n(%d+) (%d+) (%d+)\n()")
		local each, a_second, pairs = tonumber(per), tonumber(rate), tonumber(pairs_count)
		if head ~= HEAD or of ~= path or its ~= stamp or not each or not a_second or not pairs or not from then return nil end
		local bits = ceil(pairs / 8)
		if each < 1 or a_second < 1 or pairs > 4096 or #bytes - from + 1 ~= 6 * pairs + bits then return nil end
		local found = { int8_pairs = bytes:sub(from, from + 2 * pairs - 1), clipped_bits = bytes:sub(from + 2 * pairs, from + 2 * pairs + bits - 1), int16_pairs = bytes:sub(from + 2 * pairs + bits), pair_count = pairs, samples_per_pair = each, samples_per_second = a_second, is_complete = true, covers_whole_track = true, decoded_pair_count = pairs } --: is(found, films.WaveformPeaks)
		local before, now = all()[name], o.now_unix_seconds()
		if not before or now - before.seen_at >= A_DAY then note(name, { bytes = #bytes, seen_at = now }) end
		return found
	end
	local function keep(path, stamp, peaks)
		--: is(path, String); is(stamp, String); is(peaks, films.WaveformPeaks)
		--: returns()
		local cache = o.cache
		if not folder or not cache then return end
		if o.most_bytes() <= 0 then return make_room(nil) end
		local place = o.place_of(path, cache, nil)
		if place.is_encrypted ~= false or place.is_removable ~= false or place.needs_password ~= false then return end
		local name = name_of(path)
		-- Read before the file is there: without a list, the folder's files are what is known, and this one is noted below.
		all()
		local to, bytes = folder .. "/" .. name, ("%s\n%s\n%s\n%d %d %d\n"):format(HEAD, path, stamp, peaks.samples_per_pair, peaks.samples_per_second, peaks.pair_count) .. peaks.int8_pairs .. peaks.clipped_bits .. peaks.int16_pairs
		local ok, why = files.create_private_directories(folder)
		local file = nil --: is(file, Optional(on_disk.OpenFile))
		if ok then
			if files.status(to .. ".new") then files.remove_file_or_link(to .. ".new") end
			file, why = files.create_private_file(to .. ".new")
		end
		if file then
			ok, why = file:write(o.memory.view(bytes))
			file:close()
			if ok then ok, why = files.rename_and_replace(to .. ".new", to) end
			if not ok then files.remove_file_or_link(to .. ".new") end
		end
		if not file or not ok then return o.log("can't save a waveform: " .. tostring(why)) end
		note(name, { bytes = #bytes, seen_at = o.now_unix_seconds() })
		make_room(name)
	end

	local function tell(entry)
		--: is(entry, Entry)
		--: returns()
		local hearing = entry.hearing
		if entry.is_settled then entry.hearing = {} end
		for _, hear in ipairs(hearing) do hear() end
	end
	local go_on = nil --: is(go_on, Optional(Function({}, {})))
	local function measure(path)
		--: is(path, String)
		--: returns()
		local entry = entries[path]
		local function settle()
			is_busy = false
			if entry then
				entry.is_settled = true
				tell(entry)
			end
			if go_on then go_on() end
		end
		if not entry or entry.is_settled then return settle() end
		-- is_over: this measuring has ended, or was ended to give way.
		local is_over = false
		o.open({ path = path, bytes = nil }, function(film, why)
			if not film or not film.sound_tracks[1] then
				if film then film:close() end
				if why then o.log("can't read the waveform of " .. path .. ": " .. why) end
				return settle()
			end
			local request = film:read_waveform_peaks(1, function(peaks, trouble)
				if is_over then return end
				-- A measuring that was begun anew is coarser at first than what is known from the one before.
				local known = entry.peaks
				local is_more = peaks and (peaks.is_complete or not known or not known.covers_whole_track or peaks.covers_whole_track and peaks.decoded_pair_count > known.decoded_pair_count)
				if peaks and is_more then entry.peaks = peaks end
				if not peaks or peaks.is_complete then
					is_over, give_way = true, nil
					film:close()
					if peaks then keep(path, entry.stamp, peaks) elseif trouble then o.log("can't read the waveform of " .. path .. ": " .. trouble) end
					return settle()
				end
				if is_more then tell(entry) end
				if peaks.covers_whole_track and waiting[1] and give_way then give_way() end
			end)
			give_way = function()
				local known = entry.peaks
				if is_over or not known or not known.covers_whole_track then return end
				is_over, give_way, is_busy = true, nil, false
				request:cancel()
				film:close()
				coarse[#coarse + 1] = path
				if go_on then go_on() end
			end
		end)
	end
	go_on = function()
		if is_busy then return end
		local path = table.remove(waiting) or table.remove(coarse, 1)
		if not path then return end
		is_busy = true
		measure(path)
	end

	local function forget_oldest()
		local oldest, least = nil, math.huge --: is(oldest, Optional(String))
		for path, entry in pairs(entries) do
			if entry.is_settled and entry.used < least then oldest, least = path, entry.used end
		end
		if oldest then entries[oldest], count = nil, count - 1 end
	end

	local function of(path, hear)
		--: is(path, String); is(hear, Optional(Function({}, {})))
		--: returns(Optional(films.WaveformPeaks), Boolean)
		local entry = entries[path]
		uses = uses + 1
		if not entry then
			local status = files.stat(path)
			if not status then return nil, true end
			local stamp = ("%d %d"):format(status.mtime, status.size)
			local found = kept(path, stamp)
			local new = { stamp = stamp, peaks = found, is_settled = found ~= nil, used = uses, hearing = {}, wave = nil, wave_of = nil, wave_length = 0 } --: is(new, Entry)
			entries[path], count = new, count + 1
			entry = entries[path]
			if count > KEPT then forget_oldest() end
			if not found then
				waiting[#waiting + 1] = path
				if give_way then give_way() end
				if go_on then go_on() end
			end
		end
		entry.used = uses
		if hear and not entry.is_settled then
			entry.hearing[#entry.hearing + 1] = hear
			-- Whoever listens plays it: before the tiles that wait.
			for i, one in ipairs(waiting) do
				if one == path then
					table.remove(waiting, i)
					waiting[#waiting + 1] = path
					break
				end
			end
		end
		return entry.peaks, entry.is_settled
	end
	local own = { of = of, wave = function(path, length, hear)
		local peaks, entry = of(path, hear), entries[path]
		if not peaks or not entry then return nil end
		if entry.wave_of ~= peaks or entry.wave_length ~= length then entry.wave, entry.wave_of, entry.wave_length = M.waveform_from_peaks(peaks, length), peaks, length end
		return entry.wave
	end } --: is(own, Service)
	return own
end

return M
