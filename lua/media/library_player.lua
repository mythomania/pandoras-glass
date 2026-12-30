-- This repository's player (video.player) as a Player (media.playing).
--
--   library_player(memory, player, film, turned, numbers) -> a Player. player: of video.player, for the film that `film` was made of. turned: by how much its pictures have to be turned clockwise
--     (degrees), as it gives them as they are in the file. numbers: those that the film's subtitles have in the file
local films = require("media.videos")
local images = require("media.pixel_buffer")
local library = require("video.video")
local memories = require("bind.memory")
local players = require("video.player")
local playing = require("media.playing")

local function turned_by(memory, image, degrees)
	--: is(memory, memories.Memory)
	--: is(image, images.Image)
	--: is(degrees, Number)
	--: returns(images.Image)
	local quarters = math.floor(degrees / 90 + 0.5) % 4
	if quarters == 0 then return image end
	local width, height, old = image.frame.width_px, image.frame.height_px, image.values
	local new_width, new_height = width, height
	if quarters ~= 2 then new_width, new_height = height, width end
	local out = images.new(memory, { left_px = 0, top_px = 0, width_px = new_width, height_px = new_height })
	for y = 0, height - 1 do
		for x = 0, width - 1 do
			local new_x, new_y = width - 1 - x, height - 1 - y
			if quarters == 1 then new_x, new_y = height - 1 - y, x elseif quarters == 3 then new_x, new_y = y, width - 1 - x end
			for channel = 0, 3 do out.values:set((new_y * new_width + new_x) * 4 + channel, old:get((y * width + x) * 4 + channel)) end
		end
	end
	return out
end

return function(memory, player, film, turned, numbers)
	--: is(memory, memories.Memory)
	--: is(player, players.Player)
	--: is(film, films.Film)
	--: is(turned, Number)
	--: is(numbers, List(Number))
	local shown, image, known, lines = nil, nil, nil, {}
	--: is(shown, Optional(library.Picture))
	--: is(image, Optional(images.Image))
	--: is(known, Optional(List(library.Line)))
	--: is(lines, List(films.Line))
	local tracks, subtitles = playing.choices(film)
	local out = { seconds = film.seconds, sounds = tracks, subtitles = subtitles, chapters = film.chapters, look = function()
		local picture, at = player:get_current_frame()
		if picture and picture ~= shown then shown, image = picture, turned_by(memory, images.of_screen(memory, picture, 0, 0), turned) end
		local now = player:lines()
		if now ~= known then
			known, lines = now, {}
			for i, line in ipairs(now) do lines[i] = { at_seconds = line.start_seconds, seconds = line.length, text = line.text } end
		end
		return { image = image, lines = lines, at_seconds = at, is_playing = player.is_playing, is_over = player.has_playback_ended, problem = player.problem }
	end, play = function() player:play() end, pause = function() player:pause() end, go_to = function(seconds)
		shown, image = nil, nil
		player:seek(math.max(0, math.min(film.seconds, seconds)))
	end, drag_to = function(seconds) player:seek(math.max(0, math.min(film.seconds, seconds)), true) end, step = film.picture and function(count) player:step_frames(math.floor(count + 0.5)) end or nil, set_speed = function(times) player:set_speed(math.max(playing.SLOWEST, math.min(playing.FASTEST, times))) end, set_volume = function(share) player:set_volume(math.max(0, math.min(1, share))) end,
		choose_sound = function(number) player:listen(number) end, choose_subtitles = function(number) player:read(number and numbers[number], nil) end, close = function() player:close() end } --: is(out, playing.Player)
	return out
end
