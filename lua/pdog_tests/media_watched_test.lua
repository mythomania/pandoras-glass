-- What a log has of pictures, sounds and films. That the wrappers are what they wrap, the tests of each interface check.
local images = require("media.pixel_buffer")
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local support = ...
local memory, eq = support.memory, support.eq
local live_media_observer, rendering_observer, playing_observer, saving_observer = require("media.live_media_observer"), require("media.rendering_observer"), require("media.playing_observer"), require("media.saving_observer")

local function image_of(size) return images.new(memory, { left_px = 0, top_px = 0, width_px = size, height_px = size }) end
local T = {}

function T.pixels_are_left_out_but_for_their_size(world)
	local painter = require("media.lua_renderer")(world.tools, memory, nil)
	local step = { discriminator = "blurred", frame = { left_px = 0, top_px = 0, width_px = 10, height_px = 10 }, image = image_of(10), standard_deviation_px = 1, mixing = "light" }
	local own = rendering_observer.Painter(painter, world.watcher)
	world.value(function(told) return own.paint(step, told) end)
	eq(#world.log, 2)
	local call = world.log[2].call
	eq(call.does, "rendering.Painter.paint")
	eq(call.given.standard_deviation_px, 1)
	eq(call.given.image.values.discriminator, "left out")
	eq(call.given.image.values.size_bytes, 800)
	eq(call.result.value.values.size_bytes, 800)
	local text = rendering_observer.to_text(call)
	assert(text:find("(800 bytes)", 1, true) and text:find("standard_deviation_px = 1", 1, true) and text:find("-> done", 1, true), text)
	-- Whoever asks for it gets it, as the bytes that it is.
	local all = {}
	own = rendering_observer.Painter(painter, { began = require("call_observer").create_call_log_callback(world.tools, function(entry) all[#all + 1] = entry.call end), keeps_content = function(where) return where == "Image.values" end })
	local result = world.value(function(told) return own.paint(step, told) end)
	eq(#all[2].given.image.values.text, 800)
	eq(all[2].result.value.values.text, images.text(result))
end

function T.what_answers_at_once(world)
	local painter = rendering_observer.Painter({ name = "no", most_off = 0, why_not = function(step) return step.discriminator == "SVG" and "no SVG" or nil end, paint = function() end }, world.watcher)
	eq(painter.why_not({ discriminator = "SVG", frame = { left_px = 0, top_px = 0, width_px = 1, height_px = 1 }, content = "<svg/>" }), "no SVG")
	eq(#world.log, 2)
	eq(world.log[1].call.answer, nil)
	eq(world.log[2].call.answer.value, "no SVG")
	assert(rendering_observer.to_text(world.log[2].call):find('-> "no SVG"', 1, true))
	assert(not world.texts_in_log():find("<svg", 1, true), "content is in the log")
	eq(painter.why_not({ discriminator = "noise", frame = { left_px = 0, top_px = 0, width_px = 1, height_px = 1 }, seed = 1, mean = 0, standard_deviation = 1 }), nil)
	eq(world.log[4].call.answer.value, nil)
	-- What a Player does: some of it returns nothing.
	local went_to
	local player = playing_observer.Player({ seconds = 3, sounds = {}, subtitles = {}, chapters = {}, look = function() return { image = image_of(2), lines = { { at_seconds = 0, text = "a secret" } }, at_seconds = 1, is_playing = true, is_over = false } end,
		play = function() end, pause = function() end, go_to = function(seconds) went_to = seconds end, set_speed = function() end, set_volume = function() end, choose_sound = function() end, choose_subtitles = function() end, close = function() end }, world.watcher)
	player.go_to(2)
	eq(went_to, 2)
	eq(#world.log, 5)
	eq(playing_observer.to_text(world.log[5].call), "Player { seconds = 3 }: go_to(2)")
	eq(player.look().lines[1].text, "a secret")
	eq(world.log[7].call.answer.value.lines[1].text.size_bytes, 8)
	assert(not world.texts_in_log():find("secret", 1, true))
end

function T.what_comes_from_inside(world)
	local source = { pictures = { width_px = 4, height_px = 4 }, follow = function(on, told)
		on.picture({ image = image_of(4), at_seconds = 0.5 })
		on.missed({ what = "pictures", seconds = 0.1 })
		return results.deliver_later(world.tools, told, results.success_without_value)
	end }
	local seen = 0
	world.value(function(told) return live_media_observer.Live(source, world.watcher).follow({ picture = function(now) seen = seen + now.at_seconds end, missed = function() end }, told) end)
	eq(seen, 0.5)
	local does = {}
	for i, entry in ipairs(world.log) do does[i] = entry.call.does end
	eq(table.concat(does, ", "), "live_media.Live.follow, live_media.On.picture, live_media.On.missed, live_media.Live.follow")
	eq(world.log[2].call.given.image.values.size_bytes, 128)
end

-- A film is handed over as it was, and what it has from elsewhere isn't wrapped twice.
function T.a_film_goes_in_and_out(world)
	local source = { width_px = 4, height_px = 4, read = function(_, told) return results.deliver_later(world.tools, told, results.success(image_of(4))) end }
	local film = { seconds = 1, picture = { discriminator = "blurred", picture = { discriminator = "given", source = source }, standard_deviation_px = 1 }, sounds = { { sound = { discriminator = "tone", hz = 100 }, title = "T" } }, subtitles = {}, chapters = {}, about = { title = "a secret" } }
	local given
	local saver = saving_observer.FilmSaver({ name = "no", formats = {}, save = function(wanted, told)
		given = wanted.film
		return results.deliver_later(world.tools, told, results.failed("no"))
	end }, world.watcher)
	local own = require("media.images_observer").PictureSource(source, world.watcher)
	film.picture.picture.source = own
	world.ask(function(told) return saver.save({ film = film, to = { begin_writing = function() end }, format = { name = "F" }, quality = { discriminator = "exact" } }, told) end)
	eq(given.picture.picture.source, source)
	eq(given.sounds[1].title, "T")
	eq(given.about.title, "a secret")
	assert(not world.texts_in_log():find("secret", 1, true))
	eq(world.log[1].call.given.film.about.title.size_bytes, 8)
end

return neighbors.each(support, { of_media = function() end }, T)
