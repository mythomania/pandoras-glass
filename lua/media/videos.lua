-- A film as a value: a Picture that changes with time, Sounds, subtitles, and what belongs to it. One that was opened and one that was cut together are the same, and so is
-- a file with sound alone: it has no picture. docs/making.md
--
--   Film: seconds: how long. A film that never ends can't be saved
--     picture: nil if there's only sound. pictures_per_second: how often it changes, on average, if that's known. A film from pictures of its own needs it to be saved
--     sounds: Tracks, of which one is heard at a time, such as languages. language: as in the file, mostly three letters of ISO 639-2
--     subtitles: the same. texts: Texts. chapters: in the order of their times
--     about: what the file says of itself, by lower-case names such as "title" and "artist". cover: a picture that belongs to it, such as that of an album
--   Texts: "lines": they are there; "given": read({ from_seconds, to_seconds }, told): those that are seen at some moment in between, in their order; "in time", "sequence": as with sounds
--   Line: seconds: how long it's seen, or nil: until the next one
--
--   films.lines_between(tools, texts, from_seconds, to_seconds, told) -> a Running: Lines of any Texts
--   films.part(film, from_seconds, to_seconds) -> the film from then to then, with what belongs to it. Chapters that begin before are left out, but for the last one, which begins with it
--   films.joined(films, fade_seconds) -> a film: one after the other. The next one comes in during the last fade_seconds of each, which can be 0. It has the size of the first, and what belongs to
--     that. The first sound of each follows that of the one before, and so on. Where one has fewer, there's silence
--   films.problem_of(film) -> why it makes no sense, or nil
local images = require("media.pixel_buffer")
local pictures = require("media.images")
local results = require("results")
local sounds = require("media.sounds")

local max, min = math.max, math.min

local M = {}

--: Line = { at_seconds = Number, seconds = Optional(Number), text = results.Content(String) }
--: TextLines = { discriminator = "lines", lines = List(Line) }
--: Between = { from_seconds = Number, to_seconds = Number }
--: GivenTexts = { discriminator = "given", read = results.ReadOnly(Function({ Between, results.ResultCallback(List(Line)) }, { results.Operation })) }
--: TextsInTime = { discriminator = "in time", texts = Texts, from_seconds = Number }
--: TextsPart = { texts = Texts, seconds = Number }
--: TextSequence = { discriminator = "sequence", parts = List(TextsPart) }
--: Texts = OneOf(TextLines, GivenTexts, TextsInTime, TextSequence)
--: Track = { sound = sounds.Sound, language = Optional(String), title = Optional(String) }
--: Subtitles = { texts = Texts, language = Optional(String), title = Optional(String) }
--: Chapter = { at_seconds = Number, title = String }
--: About = Map(String, results.Content(String))
--: Film = { seconds = Number, picture = Optional(pictures.Picture), pictures_per_second = Optional(Number), sounds = List(Track), subtitles = List(Subtitles), chapters = List(Chapter), about = About, cover = Optional(pictures.Picture) }

local function collect(tools, steps, texts, from, to, fail, next_)
	--: is(tools, results.EventLoop)
	--: is(steps, results.OperationSequence)
	--: is(texts, Texts)
	--: is(from, Number)
	--: is(to, Number)
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ List(Line) }, {}))
	--: returns()
	if texts.discriminator == "lines" then
		local out = {} --: is(out, List(Line))
		for i, line in ipairs(texts.lines) do
			local following = texts.lines[i + 1]
			local seconds = line.seconds or following and following.at_seconds - line.at_seconds or math.huge
			if line.at_seconds < to and line.at_seconds + seconds > from then out[#out + 1] = line end
		end
		return next_(out)
	elseif texts.discriminator == "given" then
		steps.set_current_operation(texts.read({ from_seconds = from, to_seconds = to }, function(result)
			if result.discriminator ~= "done" then return fail(result) end
			next_(result.value)
		end))
	elseif texts.discriminator == "in time" then
		local shift = texts.from_seconds
		collect(tools, steps, texts.texts, from + shift, to + shift, fail, function(lines)
			local out = {} --: is(out, List(Line))
			for i, line in ipairs(lines) do out[i] = { at_seconds = line.at_seconds - shift, seconds = line.seconds, text = line.text } end
			next_(out)
		end)
	else
		local out, begin, i = {}, 0, 0
		--: is(out, List(Line))
		local function next_part()
			--: returns()
			i = i + 1
			local part = texts.parts[i]
			if not part or begin >= to then return next_(out) end
			local start = begin
			begin = begin + part.seconds
			if begin <= from or part.seconds <= 0 then return next_part() end
			collect(tools, steps, part.texts, max(0, from - start), min(part.seconds, to - start), fail, function(lines)
				for _, line in ipairs(lines) do
					-- What goes on beyond its part is cut off.
					local first, last = max(0, line.at_seconds), min(part.seconds, line.seconds and line.at_seconds + line.seconds or math.huge)
					out[#out + 1] = { at_seconds = start + first, seconds = (line.seconds or i < #texts.parts) and last - first or nil, text = line.text }
				end
				next_part()
			end)
		end
		next_part()
	end
end

function M.lines_between(tools, texts, from_seconds, to_seconds, told)
	--: is(tools, results.EventLoop)
	--: is(texts, Texts)
	--: is(from_seconds, Number)
	--: is(to_seconds, Number)
	--: is(told, results.ResultCallback(List(Line)))
	--: returns(results.Operation)
	local steps, is_over = results.create_operation_sequence(), false
	-- What is there already is told after this has returned, too.
	steps.set_current_operation(results.deliver_later(tools, function(started)
		if started.discriminator ~= "done" then return told(started) end
		collect(tools, steps, texts, from_seconds, to_seconds, function(trouble) told(trouble) end, function(lines)
			if is_over then return end
			is_over = true
			told(results.success(lines))
		end)
	end, results.success_without_value))
	return steps.operation
end

function M.trim_video(film, from_seconds, to_seconds)
	--: is(film, Film)
	--: is(from_seconds, Number)
	--: is(to_seconds, Number)
	--: returns(Film)
	local from, to = max(0, from_seconds), min(film.seconds, to_seconds)
	local seconds, picture = max(0, to - from), film.picture
	local tracks, subtitles, chapters, before = {}, {}, {}, nil
	--: is(tracks, List(Track))
	--: is(subtitles, List(Subtitles))
	--: is(chapters, List(Chapter))
	--: is(before, Optional(Chapter))
	for i, track in ipairs(film.sounds) do
		tracks[i] = { sound = { discriminator = "sequence", parts = { { sound = { discriminator = "in time", sound = track.sound, from_seconds = from, speed = nil }, seconds = seconds } } }, language = track.language, title = track.title }
	end
	for i, one in ipairs(film.subtitles) do
		subtitles[i] = { texts = { discriminator = "sequence", parts = { { texts = { discriminator = "in time", texts = one.texts, from_seconds = from }, seconds = seconds } } }, language = one.language, title = one.title }
	end
	for _, chapter in ipairs(film.chapters) do
		if chapter.at_seconds <= from then before = chapter elseif chapter.at_seconds < to then chapters[#chapters + 1] = { at_seconds = chapter.at_seconds - from, title = chapter.title } end
	end
	if before then table.insert(chapters, 1, { at_seconds = 0, title = before.title }) end
	return { seconds = seconds, picture = picture and { discriminator = "sequence", parts = { { picture = { discriminator = "in time", picture = picture, from_seconds = from, speed = 1 }, seconds = seconds } } } or nil,
		pictures_per_second = film.pictures_per_second, sounds = tracks, subtitles = subtitles, chapters = chapters, about = film.about, cover = film.cover }
end

-- The second in the frame of the first: as large as it fits in there, in the middle, with nothing around it.
local function fitted(picture, frame)
	--: is(picture, pictures.Picture)
	--: is(frame, images.Frame)
	--: returns(pictures.Picture)
	local own = pictures.frame_of(picture)
	if not own or own.width_px == frame.width_px and own.height_px == frame.height_px and own.left_px == frame.left_px and own.top_px == frame.top_px then return picture end
	local times = min(frame.width_px / own.width_px, frame.height_px / own.height_px)
	local width, height = max(1, math.floor(own.width_px * times + 0.5)), max(1, math.floor(own.height_px * times + 0.5))
	local resized = times == 1 and picture or { discriminator = "resized", picture = picture, width_px = width, height_px = height, kernel = nil, mixing = nil } --: is(resized, pictures.Picture)
	local now = pictures.frame_of(resized) or frame
	return { discriminator = "framed", left_px = frame.left_px, top_px = frame.top_px, width_px = frame.width_px, height_px = frame.height_px, picture = { discriminator = "moved", picture = resized, mixing = nil,
		right_px = math.floor(frame.left_px + (frame.width_px - width) / 2 - now.left_px + 0.5), down_px = math.floor(frame.top_px + (frame.height_px - height) / 2 - now.top_px + 0.5) } }
end

local function two(a, b, fade)
	--: is(a, Film)
	--: is(b, Film)
	--: is(fade, Number)
	--: returns(Film)
	fade = max(0, min(fade, a.seconds, b.seconds))
	local begin, tracks, subtitles, chapters = a.seconds - fade, {}, {}, {}
	--: is(tracks, List(Track))
	--: is(subtitles, List(Subtitles))
	--: is(chapters, List(Chapter))
	local quiet = { discriminator = "silence" } --: is(quiet, sounds.Sound)
	for i = 1, max(#a.sounds, #b.sounds) do
		local first, second = a.sounds[i], b.sounds[i]
		local one, other = first and first.sound or quiet, second and second.sound or quiet
		local sound = fade > 0 and sounds.crossfaded(one, a.seconds, other, fade) or { discriminator = "sequence", parts = { { sound = one, seconds = a.seconds }, { sound = other, seconds = nil } } } --: is(sound, sounds.Sound)
		tracks[i] = { sound = sound, language = first and first.language or second and second.language or nil, title = first and first.title or second and second.title or nil }
	end
	for i = 1, max(#a.subtitles, #b.subtitles) do
		local first, second = a.subtitles[i], b.subtitles[i]
		local none = { discriminator = "lines", lines = {} } --: is(none, Texts)
		subtitles[i] = { texts = { discriminator = "sequence", parts = { { texts = first and first.texts or none, seconds = begin }, { texts = second and second.texts or none, seconds = b.seconds } } },
			language = first and first.language or second and second.language or nil, title = first and first.title or second and second.title or nil }
	end
	for _, chapter in ipairs(a.chapters) do if chapter.at_seconds < begin then chapters[#chapters + 1] = chapter end end
	for _, chapter in ipairs(b.chapters) do chapters[#chapters + 1] = { at_seconds = begin + chapter.at_seconds, title = chapter.title } end
	local first, second, picture = a.picture, b.picture, nil
	--: is(picture, Optional(pictures.Picture))
	if first or second then
		local clear = { discriminator = "color", color = { red = 0, green = 0, blue = 0, opacity = 1 } } --: is(clear, pictures.Picture)
		local frame = first and pictures.frame_of(first) or second and pictures.frame_of(second) or nil
		local one, other = first or clear, second or clear
		if frame then other = fitted(other, frame) end
		picture = fade > 0 and pictures.crossfaded(one, a.seconds, other, fade) or { discriminator = "sequence", parts = { { picture = one, seconds = a.seconds }, { picture = other, seconds = nil } } } --: is(picture, pictures.Picture)
	end
	return { seconds = begin + b.seconds, picture = picture, pictures_per_second = a.pictures_per_second or b.pictures_per_second, sounds = tracks, subtitles = subtitles, chapters = chapters, about = a.about, cover = a.cover }
end

function M.concatenate_videos(films, fade_seconds)
	--: is(films, List(Film))
	--: is(fade_seconds, Number)
	--: returns(Film)
	local all = films[1] or { seconds = 0, picture = nil, pictures_per_second = nil, sounds = {}, subtitles = {}, chapters = {}, about = {}, cover = nil } --: is(all, Film)
	for i = 2, #films do
		local one = films[i]
		if one then all = two(all, one, fade_seconds) end
	end
	return all
end

function M.problem_of(film)
	--: is(film, Film)
	--: returns(Optional(String))
	if not (film.seconds >= 0 and film.seconds < math.huge) then return "a film needs an end" end
	local rate, picture = film.pictures_per_second, film.picture
	if rate and not (rate > 0 and rate < math.huge) then return "a film needs more than 0 pictures a second" end
	if picture then
		local why = pictures.problem_of(picture)
		if why then return why end
		if not pictures.frame_of(picture) then return "the picture goes on for ever: frame it first" end
	end
	local cover = film.cover
	if cover then
		local why = pictures.problem_of(cover)
		if why then return why end
		if not pictures.frame_of(cover) then return "the cover goes on for ever: frame it first" end
	end
	for _, track in ipairs(film.sounds) do
		local why = sounds.problem_of(track.sound)
		if why then return why end
	end
	return nil
end

return M
