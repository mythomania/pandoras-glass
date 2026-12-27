-- Plays films and sound in a page, with the browser's own player and its controls. On the desktop it's everything.ways.film.
--
--   playing.new(browser, put_there) -> a Way with the id "film". put_there(put): a document that is a <div> of the page, and put(node) when it's there
local browsers = require("web.browser")
local changes = require("things.changes")
local contents = require("in_page.contents")
local invoking = require("actions.invoking")
local json = require("web.json")
local shown = require("ui.shown")
local texts = require("unicode.texts")
local values = require("web.values")
local way = require("everything.way")

local M = {}

--: local Json = json.Json

-- By the ending of the name, as the bytes of a file aren't looked at in a page. Not ".ts", which is mostly TypeScript.
local TYPES = { mov = "video/quicktime", m4a = "audio/mp4", mp4 = "video/mp4", webm = "video/webm", mkv = "video/x-matroska", opus = "audio/ogg", ogg = "video/ogg", avi = "video/x-msvideo", wmv = "video/x-ms-wmv", flv = "video/x-flv",
	m4v = "video/mp4", oga = "audio/ogg", ogv = "video/ogg", aac = "audio/aac", mpg = "video/mpeg", mpeg = "video/mpeg", m2ts = "video/mp2t", flac = "audio/flac", wav = "audio/wav", mp3 = "audio/mpeg" } --: is(TYPES, Map(String, String))
-- Until its own size is known, and of sound (CSS pixels).
local WIDE, HIGH, SOUND_WIDE, SOUND_HIGH = 640, 360, 420, 90
-- MediaError's.
local NETWORK = 2

function M.new(browser, put_there)
	--: is(browser, browsers.Window); is(put_there, Function({ Function({ browsers.Element }, {}) }, { shown.Shown }))
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local type_ = TYPES[texts.fold(around.thing.name:match("%.([^.]*)$") or "")]
		local node = browser.document.createElement("video")
		local video = browser.HTMLVideoElement.of(node)
		if not type_ or not video then return told(nil) end
		local noted, trouble = changes.new(), nil --: is(trouble, Optional(String))
		local at = attempt(function() return values.number(values.fields(around.saved).at) end) or 0
		node.setAttribute("aria-label", around.thing.name)
		video.controls, video.preload = true, "metadata"
		video.src = contents.address(browser, around.part, type_)
		if at > 0 then video.currentTime = at end
		video.listen.loadedmetadata(function() noted:wrote("size") end)
		video.listen.play(function() noted:wrote("playing") end)
		video.listen.pause(function()
			noted:wrote("playing")
			around.keep()
		end)
		video.listen.volumechange(function() noted:wrote("playing") end)
		video.listen.error(function()
			local why = video.error
			trouble = why and why.code == NETWORK and "The connection was lost while playing." or "This browser can't play this file. “Download” saves it on this device."
			noted:wrote("says")
		end)
		local function toggle()
			-- A browser can refuse to play before the user has done something in the page. Then its controls are there to begin.
			if video.paused then video.play()["then"](function() end, function() end) else video.pause() end
		end
		local function action(id, run)
			--: is(id, String); is(run, Function({}, {}))
			return { id = id, needs = {}, run = function(_, context)
				run()
				context.finish()
			end }
		end
		--: is_function(action, { String, Function({}, {}) }, { invoking.Action })
		local actions = { action("play_pause", toggle), action("mute", function() video.muted = not video.muted end) } --: is(actions, List(invoking.Action))
		local document = put_there(function(place) place.replaceChildren(node) end)
		local is_sound = type_:find("^audio/") ~= nil
		local function size()
			noted:read("size")
			if video.videoWidth > 0 and video.videoHeight > 0 then return video.videoWidth, video.videoHeight end
			if is_sound or video.readyState > 0 then return SOUND_WIDE, SOUND_HIGH end
			return WIDE, HIGH
		end
		--: is_function(size, {}, { Number, Number })
		told({ page = function()
			local name = around.thing.name
			return { title = name, look = around.seen("unknown", around.thing).unknown, top = {}, main = { kind = "document", key = "film", document = "film", label = name } }
		end, documents = function() return document end, size = function(w, h)
			local wide, high = size()
			local by = math.min(1, (w or wide) / wide, (h or high) / high)
			return wide * by, high * by
		end, shape = function()
			local wide, high = size()
			return video.videoWidth > 0 and wide / high or nil
		end, says = function()
			noted:read("says")
			return trouble
		end, actions = function() return actions end, label = function(id)
			noted:read("playing")
			if id == "play_pause" then return video.paused and "Play" or "Pause" end
			return id == "mute" and video.muted and "Unmute" or nil
		end, out = function()
			local now = video.ended and 0 or video.currentTime --: is(now, Number)
			return { is = "object", fields = { at = now } }
		end, looked = way.nothing, close = function(done)
			video.pause()
			-- Ends the connection.
			node.removeAttribute("src")
			video.load()
			done()
		end })
		if around.saved == nil then toggle() end
	end
	local own = { id = "film", shows = "files.file.File", open = open, small = nil } --: is(own, way.Way)
	return own
end
--: is_function(M.new, { browsers.Window, Function({ Function({ browsers.Element }, {}) }, { shown.Shown }) }, { way.Way })

return M
