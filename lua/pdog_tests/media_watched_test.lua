-- What a log has of pictures, sounds and films. That the wrappers are what they wrap, the tests of each interface check.
local images = require("media.pixel_buffer")
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local support = ...
local memory, eq = support.memory, support.eq
local live_media_observer, rendering_observer, playing_observer, saving_observer = require("media.live_media_observer"), require("media.rendering_observer"), require("media.composition_player_observer"), require("media.saving_observer")

local function image_of(size) return images.create_image(memory, { left_px = 0, top_px = 0, width_px = size, height_px = size }) end
local T = {}

function T.pixels_are_left_out_but_for_their_size(world)
	local painter = require("media.lua_renderer")(world.tools, memory, nil)
	local step = { discriminator = "blurred", bounds = { left_px = 0, top_px = 0, width_px = 10, height_px = 10 }, image = image_of(10), standard_deviation_px = 1, mixing_space = "linear" }
	local own = rendering_observer.StepRenderer(painter, world.watcher)
	world.value(function(told) return own.render_step(step, told) end)
	eq(#world.log, 2)
	local call = world.log[2].call
	eq(call.does, "rendering.StepRenderer.render_step")
	eq(call.given.standard_deviation_px, 1)
	eq(call.given.image.rgba_values.discriminator, "left out")
	eq(call.given.image.rgba_values.size_bytes, 800)
	eq(call.result.value.rgba_values.size_bytes, 800)
	local text = rendering_observer.to_text(call)
	assert(text:find("(800 bytes)", 1, true) and text:find("standard_deviation_px = 1", 1, true) and text:find("-> done", 1, true), text)
	-- Whoever asks for it gets it, as the bytes that it is.
	local all = {}
	own = rendering_observer.StepRenderer(painter, { began = require("call_observer").create_call_log_callback(world.tools, function(entry) all[#all + 1] = entry.call end), keeps_content = function(where) return where == "RgbaImage.rgba_values" end })
	local result = world.value(function(told) return own.render_step(step, told) end)
	eq(#all[2].given.image.rgba_values.text, 800)
	eq(all[2].result.value.rgba_values.text, images.rgba16_bytes_from_image(result))
end

function T.what_answers_at_once(world)
	local painter = rendering_observer.StepRenderer({ name = "no", max_error = 0, find_unsupported_reason = function(step) return step.discriminator == "SVG" and "no SVG" or nil end, render_step = function() end }, world.watcher)
	eq(painter.find_unsupported_reason({ discriminator = "SVG", bounds = { left_px = 0, top_px = 0, width_px = 1, height_px = 1 }, content = "<svg/>" }), "no SVG")
	eq(#world.log, 2)
	eq(world.log[1].call.answer, nil)
	eq(world.log[2].call.answer.value, "no SVG")
	assert(rendering_observer.to_text(world.log[2].call):find('-> "no SVG"', 1, true))
	assert(not world.texts_in_log():find("<svg", 1, true), "content is in the log")
	eq(painter.find_unsupported_reason({ discriminator = "noise", bounds = { left_px = 0, top_px = 0, width_px = 1, height_px = 1 }, seed = 1, mean = 0, standard_deviation = 1 }), nil)
	eq(world.log[4].call.answer.value, nil)
	-- What a Player does: some of it returns nothing.
	local went_to
	local player = playing_observer.CompositionPlayer({ duration_seconds = 3, sound_tracks = {}, subtitle_tracks = {}, chapters = {}, get_snapshot = function() return { image = image_of(2), subtitle_lines = { { start_seconds = 0, text = "a secret" } }, position_seconds = 1, is_playing = true, has_ended = false } end,
		play = function() end, pause = function() end, seek_to = function(seconds) went_to = seconds end, set_speed = function() end, set_volume = function() end, select_sound_track = function() end, select_subtitle_track = function() end, close = function() end }, world.watcher)
	player.seek_to(2)
	eq(went_to, 2)
	eq(#world.log, 5)
	eq(playing_observer.to_text(world.log[5].call), "CompositionPlayer { duration_seconds = 3 }: seek_to(2)")
	eq(player.get_snapshot().subtitle_lines[1].text, "a secret")
	eq(world.log[7].call.answer.value.subtitle_lines[1].text.size_bytes, 8)
	assert(not world.texts_in_log():find("secret", 1, true))
end

function T.what_comes_from_inside(world)
	local source = { image_format = { width_px = 4, height_px = 4 }, receive = function(on, told)
		on.on_image({ image = image_of(4), timestamp_seconds = 0.5 })
		on.on_samples_lost({ media_kind = "images", duration_seconds = 0.1 })
		return results.deliver_later(world.tools, told, results.success_without_value)
	end }
	local seen = 0
	world.value(function(told) return live_media_observer.LiveMedia(source, world.watcher).receive({ on_image = function(now) seen = seen + now.timestamp_seconds end, on_samples_lost = function() end }, told) end)
	eq(seen, 0.5)
	local does = {}
	for i, entry in ipairs(world.log) do does[i] = entry.call.does end
	eq(table.concat(does, ", "), "live_media.LiveMedia.receive, live_media.LiveMediaListener.on_image, live_media.LiveMediaListener.on_samples_lost, live_media.LiveMedia.receive")
	eq(world.log[2].call.given.image.rgba_values.size_bytes, 128)
end

-- A film is handed over as it was, and what it has from elsewhere isn't wrapped twice.
function T.a_film_goes_in_and_out(world)
	local source = { width_px = 4, height_px = 4, read_image = function(_, told) return results.deliver_later(world.tools, told, results.success(image_of(4))) end }
	local film = { duration_seconds = 1, image = { discriminator = "blurred", input = { discriminator = "source", source = source }, standard_deviation_px = 1 }, sound_tracks = { { sound = { discriminator = "tone", frequency_hz = 100 }, title = "T" } }, subtitle_tracks = {}, chapters = {}, metadata_tags = { title = "a secret" } }
	local given
	local saver = saving_observer.VideoSaver({ name = "no", formats = {}, save_video = function(wanted, told)
		given = wanted.video
		return results.deliver_later(world.tools, told, results.failed("no"))
	end }, world.watcher)
	local own = require("media.images_observer").MediaImageSource(source, world.watcher)
	film.image.input.source = own
	world.ask(function(told) return saver.save_video({ video = film, destination = { begin_writing = function() end }, format = { name = "F" }, quality = { discriminator = "lossless" } }, told) end)
	eq(given.image.input.source, source)
	eq(given.sound_tracks[1].title, "T")
	eq(given.metadata_tags.title, "a secret")
	assert(not world.texts_in_log():find("secret", 1, true))
	eq(world.log[1].call.given.video.metadata_tags.title.size_bytes, 8)
end

return neighbors.each(support, { of_media = function() end }, T)
