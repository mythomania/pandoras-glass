-- A sound, which plays where it is.
--
--   sound_view(options) -> view (loose.view); options:
--     open(done): gives the sound (film.film), which the view closes; play(film) -> a player of it
--     length: in seconds, if it's known; label: what it is called
--     after() -> what happens when it has finished playing, in words, or nil; it's asked again when something that it read has changed
--     finished(): it has played to its end by itself
local changes = require("things.changes")
local films = require("film.film")
local look = require("loose.look")
local players = require("film.player")
local things = require("ui.things")
local views = require("loose.view")

--: Options = { around = views.Around, open = Function({ Function({ Optional(films.Film), Optional(String) }, {}) }, { films.Request }), play = Function({ films.Film }, { players.Player }), length = Optional(Number), label = String, after = Function({}, { Optional(String) }), finished = Function({}, {}) }

-- How often the time is looked at (ms), and how far an arrow goes (s), as in ARIA's sliders for media.
local LOOK, STEP = 200, 5

local function clock(seconds)
	--: is(seconds, Number)
	local whole = math.max(0, math.floor(seconds))
	return whole >= 3600 and ("%d:%02d:%02d"):format(whole / 3600, whole / 60 % 60, whole % 60) or ("%d:%02d"):format(whole / 60, whole % 60)
end

local function sound_view(o)
	--: is(o, Options)
	local kept, noted, film, player, why, request, is_over, is_gone = o.around.kept, changes.new(), nil, nil, nil, nil, false, false
	--: is(film, Optional(films.Film))
	--: is(player, Optional(players.Player))
	--: is(why, Optional(String))
	--: is(request, Optional(films.Request))
	local function at()
		local now = player
		if not now then return 0 end
		local _, seconds = now:now()
		return seconds
	end
	--: is_function(at, {}, { Number })
	local function watch()
		kept:timers():after(LOOK, function()
			local now = player
			noted:wrote("")
			if not now then return end
			-- What nobody could hear isn't done.
			if now.is_over and not now.problem then return o.finished() end
			if now.is_playing then watch() end
		end)
	end
	local function start()
		local now = player
		if not now then return end
		now:play()
		watch()
		noted:wrote("")
	end
	local function toggle()
		local now = player
		if now and now.is_playing then
			now:pause()
			noted:wrote("")
		elseif now then
			start()
		elseif not request and not why then
			-- Only what is played needs a process.
			request = o.open(function(opened, problem)
				request, film, why = nil, opened, not opened and (problem or "it can't be read") or nil
				if opened and not is_gone then player = o.play(opened) end
				start()
				noted:wrote("")
			end)
		end
	end
	local function go(by)
		--: is(by, Number)
		local now = player
		if now then now:go(math.max(0, math.min(o.length or math.huge, at() + by))) end
		noted:wrote("")
	end
	local function page()
		noted:read("")
		local now, seconds, after = player, at(), o.after()
		local is_playing = now ~= nil and now.is_playing
		local whole = film and film.length or o.length
		local trouble = why or now and now.problem
		local time = clock(seconds) .. (whole and " / " .. clock(whole) or "")
		local words = { { kind = "text", key = "title", look = look.sound.title, text = o.label },
			{ kind = "text", key = "when", look = look.sound.when, text = time, label = "Played", done = whole and whole > 0 and math.min(1, seconds / whole) or nil } }
		--: is(words, List(things.Thing))
		words[#words + 1] = { kind = "text", key = "after", look = look.sound.after, text = trouble or after or "", live = "status" }
		local play = { kind = "button", key = "play", look = look.sound.play, text = is_playing and "Pause" or "Play", press = toggle, keys = { "space" }, off = why ~= nil }
		--: is(play, things.Thing)
		return { title = o.label, look = look.sound, top = {}, main = { kind = "group", key = "all", look = look.sound.all, states = { is_over and "over" or nil }, children = {
			{ kind = "group", key = "line", look = look.sound.line, children = { play, { kind = "group", key = "words", look = look.sound.words, children = words } } } } } }
	end
	--: is_function(page, {}, { things.Page })
	return { page = page, size = function() return 348, 104 end, items = function()
			local now = player
			return { { key = "play", text = now and now.is_playing and "Pause" or "Play", press = toggle },
				{ key = "back", text = "5 seconds back", press = function() go(-STEP) end, keys = { "left" }, off = not now },
				{ key = "on", text = "5 seconds on", press = function() go(STEP) end, keys = { "right" }, off = not now } }
		end, over = function(now)
			--: is(now, Boolean)
			if now ~= is_over then
				is_over = now
				noted:wrote("")
			end
		end, close = function()
			is_gone = true
			if request then request:cancel() end
			if player then player:close() end
			player = nil
			if film then film:close() end
		end }
end
--: is_function(sound_view, { Options }, { views.View })

return sound_view
