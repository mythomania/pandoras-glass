-- Plays an audio file of a folder in a page for everything.playing_here, with the browser's own <audio>. On the desktop it's everything.sound_voices.
--
--   playing_here.new(browser, types, sound) -> playing_here.Voices. sound: the computer's settings sound.default_volume_percent, from 0 to 1, and sound.after_playing, as they were when the page was loaded.
--     Each file that plays has an <audio> of its own, which isn't in the document: the row and the bar are its controls.
local browsers = require("web.browser")
local contents = require("in_page.contents")
local described = require("web.described")
local playing_here = require("everything.playing_here")
local thing = require("everything.thing")

local M = {}

--: Sound = {
--:   first_volume = Function({}, { Number }),
--:   after = Function({}, { String }),
--: }

-- MediaError's.
local NETWORK = 2

function M.new(browser, types, sound)
	--: is(browser, browsers.Window); is(types, described.Types); is(sound, Sound)
	-- TODO: an AnalyserNode for what moves with the sound; until then a page shows none.
	local own = { first_volume = sound.first_volume, after = sound.after, display = function() return { kind = "none", bars = 0, scale = "log", fall_ms = 0, hold_ms = 0 } end, show = function() end, open = function(one, wanted, hear, told)
		local part, type_ = thing.part(types, one, "files.file.File"), contents.media_type(one.name)
		local node = browser.document.createElement("audio")
		local audio = browser.HTMLAudioElement.of(node)
		if not part or not type_ or not audio then return told(nil, "this browser can't play it") end
		local trouble = nil --: is(trouble, Optional(String))
		audio.preload = "metadata"
		audio.src = contents.address(browser, part, type_)
		if wanted.at > 0 then audio.currentTime = wanted.at end
		audio.volume, audio.playbackRate = wanted.volume, wanted.speed
		audio.listen.loadedmetadata(hear)
		audio.listen.durationchange(hear)
		audio.listen.play(hear)
		audio.listen.pause(hear)
		audio.listen.timeupdate(hear)
		audio.listen.ended(hear)
		audio.listen.error(function()
			local why = audio.error
			trouble = why and why.code == NETWORK and "the connection was lost" or "this browser can't play it"
			hear()
		end)
		local voice = { play = function()
			if audio.ended then audio.currentTime = 0 end
			-- A browser can refuse to play before the person has done something in the page: then it stays paused, and the row offers to play.
			audio.play()["then"](function() end, hear)
		end, pause = function() audio.pause() end, go = function(at) audio.currentTime = at end, set_volume = function(volume) audio.volume = volume end, close = function()
			audio.pause()
			-- Ends the connection.
			node.removeAttribute("src")
			audio.load()
		end, is_playing = function() return not audio.paused and not audio.ended end, is_over = function() return audio.ended end, position = function() return audio.currentTime end, length = function()
			-- Not a number until the metadata is there, and without end for a stream.
			local seconds = audio.duration
			return seconds == seconds and seconds < math.huge and seconds or 0
		end, problem = function() return trouble end, look = function() return nil end, peaks = function() return nil end } --: is(voice, playing_here.Voice)
		told(voice, "")
	end } --: is(own, playing_here.Voices)
	return own
end
--: is_function(M.new, { browsers.Window, described.Types, Sound }, { playing_here.Voices })

return M
