-- Plays videos, and audio files. docs/media.md, "Films in the app", has the reasons.
--
--   film({ open, play, small, path_of, beside, memory, takes_planes }) -> a Way
--     open, play: linux.system's open_film and play_film. small(from, side, told): told(a frame of the video, at most `side` device pixels large, or nil)
--     takes_planes: film.player's
--     path_of(at): pdog.disk's. beside(path): the subtitle files for this video
--     facts(at, told): told(film.facts' Facts of the file there), or told(nil); nil: nothing is said about the video
--     volumes: nil: a video begins as loud as it is. first(): the volume of one that is opened for the first time; master(): what everything is multiplied by; both from 0 to 1.
--       set_master(volume), set_first(volume): write the settings
--     display(), show(kind): the settings of what moves with the sound of an audio file (pdog.moving_levels' Display), and writes its kind; nil: nothing moves
--     stage: pdog.one_playing's; nil: none. A file that plays in a folder goes on in the window that opens it, where it is
--     shared(around, playing): called when a view is open, with what another view of the file in the same window does with what plays here (pdog.ways.spectrogram's Playing); nil: there is none
local changes = require("things.changes")
local choosers = require("ui.chooser")
local controls = require("ui.control")
local display_list = require("draw.list")
local film_facts = require("film.facts")
local films = require("film.film")
local invoking = require("actions.invoking")
local json = require("web.json")
local languages = require("text.language")
local lines_drawn = require("film.lines_drawn")
local memories = require("bind.memory")
local moving_levels = require("pdog.moving_levels")
local each_frame = require("pdog.each_frame")
local on_plane = require("pdog.on_plane")
local one_playing = require("pdog.one_playing")
local player_look = require("pdog.player_look")
local players = require("film.player")
local raster = require("draw.raster")
local recognized = require("pdog.recognized")
local results = require("results")
local shown = require("ui.shown")
local timers = require("ui.timer")
local toolbars = require("ui.toolbar")
local turned = require("film.turned")
local values = require("web.values")
local way = require("pdog.way")
local sound_peaks = require("pdog.sound_peaks")
local spectrograms = require("pdog.ways.spectrogram")
local kinds = require("files.kinds")

--: local Json = json.Json
--: Options = {
--:   open = Function({ films.From, films.Opened }, {}),
--:   play = Function({ films.Film, Optional(players.Wanted) }, { players.Player }),
--:   small = Function({ films.From, Number, Function({ Optional(raster.Image) }, {}) }, {}),
--:   path_of = Function({ String }, { Optional(String) }),
--:   beside = Function({ String }, { List(Beside) }),
--:   facts = Optional(Function({ String, Function({ Optional(film_facts.Facts) }, {}) }, {})),
--:   volumes = Optional(Volumes),
--:   memory = memories.Memory,
--:   takes_planes = Optional(Function({}, { Boolean })),
--:   stage = Optional(one_playing.Stage),
--:   display = Optional(Function({}, { moving_levels.Display })),
--:   show = Optional(Function({ String }, {})),
--:   peaks_of = Optional(Function({ String, Optional(Function({}, {})) }, { Optional(films.Peaks), Boolean })),
--:   wave_color = Optional(Function({}, { Number })),
--:   peaks = Optional(Function({ String, Number, Optional(Function({}, {})) }, { Optional(toolbars.Wave) })),
--:   shared = Optional(Function({ way.Around, spectrograms.Playing }, {})),
--: }
--: Volumes = { first = Function({}, { Number }), master = Function({}, { Number }), set_master = Function({ Number }, {}), set_first = Function({ Number }, {}) }
--: Named = { title = String, language = String }
--: extends(films.Sound, Named); extends(films.Text, Named)
-- tag: what its name has between that of the film and the ending, such as "en".
--: Beside = { path = String, name = String, tag = String }
-- id: "own 2" for the second one in the film, or "file NAME" for one beside it.
--: Text = { id = String, label = String, n = Number, path = Optional(String) }
-- What is kept after a restart. sound: 0 for the first one. text: "" for none; nil: nobody has chosen one
--: Kept = { at = Number, volume = Number, is_muted = Boolean, speed = Number, sound = Number, text = Optional(String) }

-- How long before it's visible a frame is drawn, as the compositor doesn't say (ms).
local SEEN = 10
-- After the size has changed, this long without another change before FFmpeg is asked for pictures of that size; and how long something new can remain undrawn before the window counts as hidden (ms).
local SETTLED, HIDDEN = 150, 1000
-- Volume, and seeking with keys that are held down: after this time without another key, the exact picture is shown (ms).
local LOUDER, HELD = 0.05, 250
-- The position is saved this often while the film plays (ms).
local KEEP = 30000
-- The pixels of so many drawn pictures, and the last one, stay as they are.
local DRAWN = 3
-- The picture at the pointer on the timeline: its largest sides (logical pixels), and how long its process stays when the pointer has left (ms).
local TIP_W, TIP_H, TIP_STAYS = 176, 132, 3000
-- Seconds.
local SHORT, USUAL, LONG = 1, 5, 10
local SPEEDS = { 0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 3, 4 }
-- More pixels than this are only drawn by the program: those of 7680x4320.
local MOST = 7680 * 4320
-- Of a file with sound alone (logical pixels).
local PLAIN_W, PLAIN_H = 360, 72
-- An audio file without a cover that shows what moves with its sound (logical pixels), and the share of a cover's height that it takes at the bottom.
local LEVELS_W, LEVELS_H, OVER_COVER = 480, 160, 0.3
-- As pdog.playing_here's.
local FINEST = 2000
-- The color of a waveform on a tile where nothing says the look's: a gray that is seen on light and on dark (0xAARRGGBB).
local WAVE = 0xCC666C76

local floor, max, min = math.floor, math.max, math.min

local function clock(seconds)
	--: is(seconds, Number)
	local whole = floor(max(0, seconds))
	local minutes = floor(whole / 60) % 60
	if whole >= 3600 then return ("%d:%02d:%02d"):format(floor(whole / 3600), minutes, whole % 60) end
	return ("%d:%02d"):format(minutes, whole % 60)
end
--: is_function(clock, { Number }, { String })
local function speed_text(speed) return ("%g×"):format(speed) end
--: is_function(speed_text, { Number }, { String })
local function percent(part) return floor(part * 100 + 0.5) .. " %" end
--: is_function(percent, { Number }, { String })

-- Of a track with sound or subtitles; nil: the file doesn't say.
local function name_of(one)
	--: is(one, Named)
	local language, title = languages.name(one.language), one.title
	if not language or title:lower():find(language:lower(), 1, true) then return title ~= "" and title or language end
	return title ~= "" and language .. " – " .. title or language
end
--: is_function(name_of, { Named }, { Optional(String) })

local function kept_of(saved)
	--: is(saved, Optional(Json))
	local kept = attempt(function()
		local f = values.fields(saved)
		local text = f.text
		local out = { at = values.number(f.at), volume = values.number(f.volume), is_muted = values.boolean(f.is_muted), speed = values.number(f.speed), sound = values.number(f.sound), text = type(text) == "string" and text or nil } --: is(out, Kept)
		if not (out.at >= 0 and out.volume >= 0 and out.volume <= 1 and out.speed >= 0.25 and out.speed <= 4 and out.sound >= 0 and out.sound % 1 == 0) then return nil end
		return out
	end)
	return kept
end
--: is_function(kept_of, { Optional(Json) }, { Optional(Kept) })

-- The film in its window. paint: draws it
local Large = {}
Large.__index = Large
--: Paint = Function({ display_list.DisplayList, Number, Number, controls.Box, Number }, {})

function Large:draw(list, w, h, seen, scale)
	--: is(list, display_list.DisplayList); is(w, Number); is(h, Number); is(seen, controls.Box); is(scale, Number)
	self.paint(list, w, h, seen, scale)
end
--: extends(Large, shown.Large)

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		around.begins(function(begins)
			-- Some picture formats use the containers of films.
			if begins.is ~= "done" or not recognized.is(begins.value, "film") or recognized.is(begins.value, "picture") then return told(nil) end
			local noted, all, now_ms, last_kept = changes.new(), around.kept:timers(), around.now_ms, kept_of(around.saved)
			-- Without it, the user has just opened the film, and it plays.
			local volumes = o.volumes
			local state = last_kept or { at = 0, volume = volumes and volumes.first() or 1, is_muted = false, speed = 1, sound = 0, text = nil } --: is(state, Kept)
			local plays = last_kept == nil and not around.starts_still
			-- It played in the window that it was moved here from.
			if around.goes_on and attempt(function() return values.fields(around.saved).is_playing == true end) then plays = true end
			local stage = o.stage
			local handed = stage and not around.starts_still and stage.hand(around.at()) or nil
			if handed then
				state, plays = { at = handed.position, volume = handed.volume, is_muted = handed.is_muted, speed = handed.speed, sound = state.sound, text = state.text }, handed.is_playing
			end
			local film, player, trouble, gone, is_closed = nil, nil, nil, nil, false
			--: is(film, Optional(films.Film)); is(player, Optional(players.Player)); is(trouble, Optional(String)); is(gone, Optional(String)); is(is_closed, Boolean)
			local texts, others = {}, {} --: is(texts, List(Text)); is(others, List(films.Film))
			local placed = on_plane.new(around, "film", nil)

			local function from()
				--: is_function(from, {}, { films.From })
				return { path = o.path_of(around.at()), bytes = nil }
			end
			-- A file that isn't on the disk is read as a whole.
			local function open_film(done)
				--: is(done, films.Opened)
				local given = from() --: is(given, films.From)
				if given.path then return o.open(given, done) end
				around.read(function(content)
					if content.is ~= "done" then return done(nil, results.why(content)) end
					o.open({ path = nil, bytes = content.value }, done)
				end)
			end
			--: is_function(open_film, { films.Opened }, {})

			-- What is seen --------------------------------------------------------------------------------------

			-- image: what is drawn of `picture`, or the cover. lines: the subtitles. waits_since: when something new was there that isn't drawn yet
			local picture, image, lines, waits_since = nil, nil, {}, nil
			--: is(picture, Optional(films.Picture)); is(image, Optional(raster.Image)); is(lines, List(films.Line)); is(waits_since, Optional(Number))
			-- The pixels of the last pictures that were drawn. A window can draw its last list again while it makes the next one, and so can a magnifier that shows it.
			local drawn = {} --: is(drawn, List(memories.UInt32s))
			local seen_changes, state_text, kept_at, scale_now = changes.new(), "", 0, 1
			-- What moves with the sound of a file without video: alone in the window (shows_levels), or over the lower part of its cover.
			local look, shows_levels, display = nil, false, o.display --: is(look, Optional(Function({}, { Optional(moving_levels.Look) })))
			-- Whether it played when hear() last looked: what moves is only made when it's drawn, so it's drawn when playing begins.
			local was_playing = false
			-- The same file may play elsewhere, as in the folder beside its side preview: then what moves here is of that sound. There it has another address.
			local function is_this(at)
				--: is(at, String)
				local here = around.at()
				if at == here then return true end
				local path = o.path_of(at)
				return path ~= nil and path == o.path_of(here)
			end
			--: is_function(is_this, { String }, { Boolean })
			local moving = display and moving_levels.new({ timers = all, now_ms = now_ms, display = display, look = function()
				local own = look
				return own and own() or stage and stage.look(is_this) or nil
			end, sounds = function() return player ~= nil and player.is_playing or stage ~= nil and stage.sounds(is_this) end, changed = function() seen_changes:wrote("") end }) or nil
			-- Drawn when it begins or ends there, as nothing here says so.
			local sounds_elsewhere = false
			local stop_watching = stage and moving and stage.watch(function()
				local sounds = stage.sounds(is_this)
				if sounds == sounds_elsewhere then return end
				sounds_elsewhere = sounds
				seen_changes:wrote("")
			end) or nil
			-- As it's seen: the film's own size, turned.
			local wide, high = 1, 1
			-- Whether an audio file without a cover shows what moves, by the setting as it is now: the window is the small one with the name while the kind is none.
			local function settle_levels()
				local own = film
				local shows = own ~= nil and not own.pictures and not own.has_cover and own.sounds[1] ~= nil and display ~= nil and display().kind ~= "none"
				if shows == shows_levels then return end
				shows_levels = shows
				if shows then wide, high = LEVELS_W, LEVELS_H end
				noted:wrote("")
				seen_changes:wrote("")
			end
			local function position()
				local now = player
				if not now then return state.at end
				local _, at = now:now(SEEN)
				return at
			end
			--: is_function(position, {}, { Number })
			-- What the container says: the length where the library knows none, as of a WebM that was recorded, and what is said about the film.
			local facts = nil --: is(facts, Optional(film_facts.Facts))
			-- What the controls outside the app's windows are told (the stage's Remote), once it can play.
			local remote_told = nil --: is(remote_told, Optional(one_playing.Told))
			local function tell_remote(is_seek)
				--: is(is_seek, Boolean)
				local told = remote_told
				if told then told.changed(is_seek) end
			end
			--: is_function(tell_remote, { Boolean }, {})
			local announce_remote = nil --: is(announce_remote, Optional(Function({}, {})))
			local function length() return film and (film.length or facts and facts.length_seconds) or 0 end
			--: is_function(length, {}, { Number })
			-- Something may be different: what is seen, or what the controls say.
			local function hear()
				local now, own = player, film
				if not now or not own then return end
				settle_levels()
				local new, at = now:now(SEEN)
				local new_lines, time = now:lines(SEEN), now_ms()
				if new and new ~= picture or new_lines ~= lines then
					if new and new ~= picture then
						picture, image = new, new
						local degrees = own.pictures and own.pictures.turned or 0
						if degrees ~= 0 and not new.planes then image = turned(function(count) return own:room(count) end, new, degrees) own:give(new.px) end
					end
					lines = new_lines
					seen_changes:wrote("")
					waits_since = waits_since or time
				end
				if waits_since and time - waits_since > HIDDEN then now:see(false) end
				if not now.is_playing then drawn = { drawn[#drawn] } end
				if now.is_playing ~= was_playing then
					was_playing = now.is_playing
					if shows_levels or own.has_cover then seen_changes:wrote("") end
				end
				local text = ("%s %s %d %s"):format(tostring(now.is_playing), tostring(now.is_over), floor(at * 4), now.problem or "")
				if text ~= state_text then
					state_text = text
					noted:wrote("now")
					tell_remote(false)
				end
				if now.is_playing and time - kept_at > KEEP then
					kept_at = time
					around.keep()
				end
			end

			-- A file without video plays on the stage; a video goes on beside whatever plays there.
			local holder = { at = around.at(), state = function()
				local now = player
				return { position = position(), volume = state.volume, is_muted = state.is_muted, speed = state.speed, is_playing = now ~= nil and now.is_playing }
			end, stop = function()
				local now = player
				if not now or not now.is_playing then return end
				now:pause()
				hear()
				noted:wrote("now")
				around.keep()
			end, look = function()
				local own = look
				return own and own() or nil
			end } --: is(holder, one_playing.Holder)
			local function play(now)
				--: is(now, players.Player)
				if stage and film and not film.pictures then
					holder.at = around.at()
					stage.begin(holder)
				end
				now:play()
			end
			--: is_function(play, { players.Player }, {})

			local size, size_timer = nil, nil --: is(size, Optional(films.Size)); is(size_timer, Optional(timers.Timer))
			local function read_text(id)
				--: is(id, String)
				local now, chosen = player, nil --: is(chosen, Optional(Text))
				if not now then return end
				for _, one in ipairs(texts) do if one.id == id then chosen = one end end
				if not chosen then return now:read(nil) end
				local n, path = chosen.n, chosen.path
				if not path then return now:read(n) end
				o.open({ path = path, bytes = nil }, function(other, why)
					if other then
						if is_closed or player ~= now then return other:close() end
						others[#others + 1] = other
						if state.text == id and other.texts[1] then now:read(1, other) end
						return
					end
					around.say("Can't read “" .. (path:match("[^/]*$") or path) .. "”: " .. (why or ""))
				end)
			end
			local function begin()
				local own = film
				if not own or player then return end
				if not own.pictures and not own.sounds[1] then return end
				local wanted = { at = state.at, volume = state.is_muted and 0 or state.volume, speed = state.speed, sound = own.sounds[state.sound + 1] and state.sound + 1 or nil, size = own.pictures and size or nil, text = nil, takes_planes = o.takes_planes } --: is(wanted, players.Wanted)
				local new = o.play(own, wanted)
				player, new.changed = new, hear
				look = player_look(new)
				local text = state.text
				if text and text ~= "" then read_text(text) end
				if plays then play(new) end
				plays = false
				noted:wrote("now")
				local announce = announce_remote
				if announce then announce() end
			end
			local function cover_at(new)
				--: is(new, films.Size)
				local own = film
				if not own or own.pictures or not own.has_cover then return end
				own:cover(function(cover)
					image = cover or image
					seen_changes:wrote("")
				end, new)
			end
			-- Has FFmpeg make the pictures as large as they are shown.
			local function fit(w, h, seen, scale)
				--: is(w, Number); is(h, Number); is(seen, controls.Box); is(scale, Number)
				local to_w, to_h = max(1, floor(w * scale + 0.5)), max(1, floor(h * scale + 0.5))
				local is_part = seen.w < w - 1 or seen.h < h - 1
				if to_w * to_h > (is_part and wide * high or MOST) then to_w, to_h = wide, high end
				local own = film and film.pictures
				if own and own.turned % 180 ~= 0 then to_w, to_h = to_h, to_w end
				local before = size
				if before and before.width == to_w and before.height == to_h then return end
				local new = { width = to_w, height = to_h } --: is(new, films.Size)
				size = new
				if not before then
					cover_at(new)
					return begin()
				end
				local waiting = size_timer
				if waiting then all:stop(waiting) end
				size_timer = all:after(SETTLED, function()
					size_timer = nil
					if player and film and film.pictures then player:resize(size) end
					cover_at(new)
				end)
			end
			local function paint(list, w, h, seen, scale)
				--: is(list, display_list.DisplayList); is(w, Number); is(h, Number); is(seen, controls.Box); is(scale, Number)
				if w <= 0 or h <= 0 then return end
				scale_now, waits_since = scale, nil
				fit(w, h, seen, scale)
				if player then player:see(true) end
				local one = image
				local planes = picture and one == picture and picture.planes or nil
				local coming = planes and player and player:coming() or nil
				if planes then
					list:shape({ x = 0, y = 0, w = w, h = h }, { kind = "planes", of = planes, next_planes = coming and coming.planes, x = 0, y = 0, w = w, h = h })
				elseif one then
					if one.w == floor(w * scale + 0.5) and one.h == floor(h * scale + 0.5) then list:image(one, 0, 0, w, h, picture ~= nil and not picture.has_alpha)
					else list:shape({ x = 0, y = 0, w = w, h = h }, { kind = "picture", image = one, x = 0, y = 0, w = w, h = h }) end
				end
				if one and one.px ~= drawn[#drawn] then drawn[#drawn + 1] = one.px end
				local oldest = #drawn > DRAWN and table.remove(drawn, 1)
				if oldest and film then film:give(oldest) end
				local own = film
				if moving and display and own and not own.pictures and display().kind ~= "none" then
					local colors, top = around.seen("film", around.thing).opaque, one and h * (1 - OVER_COVER) or 0
					-- Also without a cover: alone in its window it would be the ink on whatever is behind the window, which can't be seen on something as dark.
					list:fill(0, top, w, h - top, colors.fill)
					toolbars.draw_levels(list, 8, top + 8, w - 16, h - top - 16, display().kind, colors.ink, colors.line, moving.values(), 0)
				end
				if #lines > 0 then lines_drawn.draw(list, lines, { x = max(0, seen.x), y = max(0, seen.y), w = min(w, seen.w), h = min(h, seen.h), style = function(letters) return around.person.style(letters) end }) end
			end
			--: is(paint, Paint)
			local large = setmetatable({ changes = seen_changes, paint = paint }, Large)

			-- What is done with it --------------------------------------------------------------------------------

			local function changed()
				hear()
				noted:wrote("now")
				noted:wrote("settings")
				around.keep()
				tell_remote(false)
			end
			local function close_film()
				local now, own = player, film
				if stage then stage.leave(holder) end
				if now then now:close() end
				if own then own:close() end
				for _, each in ipairs(others) do each:close() end
				film, player, others = nil, nil, {}
			end
			local held, was_sought = nil, -math.huge --: is(held, Optional(timers.Timer)); is(was_sought, Number)
			local function go_to(at)
				--: is(at, Number)
				local now = player
				if not now then return end
				at = max(0, min(length() > 0 and length() or at, at))
				local time, waiting = now_ms(), held
				if waiting then all:stop(waiting) end
				held = nil
				if time - was_sought < HELD then
					now:go(at, true)
					held = all:after(HELD, function()
						held = nil
						if player == now then
							now:go(position())
							changed()
						end
					end)
				else now:go(at) end
				was_sought = time
				changed()
				tell_remote(true)
			end
			local function set_volume(to, is_final)
				--: is(to, Number); is(is_final, Boolean)
				state.volume, state.is_muted = max(0, min(1, to)), false
				if player then player:set_volume(state.volume) end
				noted:wrote("now")
				tell_remote(false)
				if is_final then around.keep() end
			end
			announce_remote = function()
				if remote_told or not stage then return end
				local function set_playing(is_on)
					--: is(is_on, Boolean)
					local now = player
					if not now or now.is_playing == is_on then return end
					if is_on then play(now) else now:pause() end
					changed()
				end
				--: is_function(set_playing, { Boolean }, {})
				local remote = { at = around.at(), name = around.thing.name, state = function()
					local now = player
					return { position = position(), volume = state.volume, is_muted = state.is_muted, speed = state.speed, is_playing = now ~= nil and now.is_playing }
				end, length = length, about = function()
					local own = film
					return own and own.about or {}
				end, play = function() set_playing(true) end, pause = function() set_playing(false) end, go = go_to, set_volume = function(volume) set_volume(volume, true) end,
					stop = function()
						set_playing(false)
						go_to(0)
					end } --: is(remote, one_playing.Remote)
				remote_told = stage.announce(remote)
			end
			local function set_speed(to)
				--: is(to, Number)
				state.speed = max(0.25, min(4, to))
				if player then player:set_speed(state.speed) end
				changed()
			end
			local function set_sound(n)
				--: is(n, Number)
				state.sound = n
				if player then player:listen(n + 1) end
				changed()
			end
			local function set_text(id)
				--: is(id, String)
				state.text = id
				read_text(id)
				changed()
			end
			-- The next speed of SPEEDS.
			local function next_speed(is_faster)
				--: is(is_faster, Boolean)
				local now, to = state.speed, state.speed
				for _, one in ipairs(SPEEDS) do
					if is_faster and one > now + 0.001 then to = one break end
					if not is_faster and one < now - 0.001 then to = one end
				end
				set_speed(to)
			end
			local function sound_label(n)
				--: is(n, Number)
				local one = film and film.sounds[n + 1]
				return one and name_of(one) or "Track " .. n + 1
			end
			--: is_function(sound_label, { Number }, { String })
			local function text_label(id)
				--: is(id, String)
				for _, one in ipairs(texts) do if one.id == id then return one.label end end
				return "Off"
			end
			--: is_function(text_label, { String }, { String })

			-- The picture at the pointer on the timeline --------------------------------------------------------------

			local is_dragging, tip_film, is_tip_opening, tip_image, tip_at, tip_asked, tip_timer = false, nil, false, nil, nil, nil, nil
			--: is(tip_film, Optional(films.Film)); is(tip_image, Optional(raster.Image)); is(tip_at, Optional(Number)); is(tip_asked, Optional(Number)); is(tip_timer, Optional(timers.Timer))
			local function ask_tip()
				local at, own = tip_at, tip_film
				local about = own and own.pictures
				if not at or tip_asked or is_closed then return end
				if not own then
					if is_tip_opening then return end
					is_tip_opening = true
					return open_film(function(new)
						is_tip_opening = false
						if is_closed and new then return new:close() end
						tip_film = new
						if new then ask_tip() end
					end)
				end
				if not about then return end
				tip_asked = at
				local w, h = about.width, about.height
				local most_w, most_h = TIP_W, TIP_H
				if about.turned % 180 ~= 0 then most_w, most_h = most_h, most_w end
				local by = min(most_w / w, most_h / h) * scale_now
				own:key_picture(at, function(new)
					tip_asked = nil
					if new then tip_image = about.turned ~= 0 and turned(o.memory.UInt32s, new, about.turned) or new end
					noted:wrote("tip")
					if tip_at and tip_at ~= at then ask_tip() end
				end, { width = max(1, floor(w * by + 0.5)), height = max(1, floor(h * by + 0.5)) })
			end
			local function tip(value)
				--: is(value, Number)
				noted:read("tip")
				local at = value * length()
				if is_dragging or not film or not film.pictures then return { text = clock(at), picture = nil } end
				local waiting = tip_timer
				if waiting then all:stop(waiting) end
				tip_timer = nil
				if tip_at ~= at then
					tip_at = at
					ask_tip()
				end
				return { text = clock(at), picture = tip_image }
			end
			--: is_function(tip, { Number }, { toolbars.Tip })
			local function leave_tip()
				tip_at, tip_image = nil, nil
				local waiting = tip_timer
				if waiting then all:stop(waiting) end
				tip_timer = all:after(TIP_STAYS, function()
					tip_timer = nil
					if tip_film then tip_film:rest() end
				end)
			end

			-- Controls ----------------------------------------------------------------------------------------------

			local function sign_label(id, label)
				--: is(id, String); is(label, String)
				local key = around.key(id)
				return key and label .. " (" .. key .. ")" or label
			end
			--: is_function(sign_label, { String, String }, { String })
			local function label(id)
				--: is(id, String)
				if id == "play_pause" and player then return player.is_playing and "Pause" or player.is_over and "Play again" or "Play" end
				if id == "mute" and state.is_muted then return "Unmute" end
				return nil
			end
			--: is_function(label, { String }, { Optional(String) })
			local function button(id, sign, least)
				--: is(id, String); is(sign, String); is(least, Optional(Number))
				local new = { is = "button", id = id, sign = sign, label = sign_label(id, label(id) or around.label(id)), least = least } --: is(new, toolbars.Button)
				return new
			end
			--: is_function(button, { String, String, Optional(Number) }, { toolbars.Button })
			-- As pdog.playing_here's share_now.
			local next_frame = each_frame.new(all, function() noted:wrote("position") end)
			local function share_now()
				noted:read("now")
				noted:read("position")
				local whole, now = length(), player
				if whole <= 0 then return 0 end
				if now and now.is_playing and not is_dragging then next_frame(whole * 1000 / FINEST) end
				return min(1, position() / whole)
			end
			--: is_function(share_now, {}, { Number })
			local timeline = { is = "slider", id = "timeline", label = "Position", live = share_now, value = function() return length() > 0 and min(1, position() / length()) or 0 end, text = function() return clock(position()) end,
				set = function(value, is_dragged)
					local now = player
					if not now or length() <= 0 then return end
					is_dragging = is_dragged
					now:go(value * length(), is_dragged)
					noted:wrote("position")
					if is_dragged then hear() else changed() end
				end, tip = tip, left = leave_tip, peaks = function()
					-- Of an audio file: a video's timeline shows its frames.
					local path = o.peaks and film and not film.pictures and o.path_of(around.at())
					return path and o.peaks and o.peaks(path, length(), nil) or nil
				end } --: is(timeline, toolbars.Slider)
			local volume = { is = "slider", id = "volume", label = "Volume", wide = 72, value = function() return state.is_muted and 0 or state.volume end, text = function() return percent(state.is_muted and 0 or state.volume) end,
				set = function(value, is_dragged) set_volume(value, not is_dragged) end, tip = function(value) return { text = percent(value), picture = nil } end, least = 330 } --: is(volume, toolbars.Slider)
			local bar = { id = "player", label = "Player", is_idle_hidden = function() return player ~= nil and player.is_playing and film ~= nil and film.pictures ~= nil end, parts = function()
				noted:read("now")
				local now, own = player, film
				if not now or not own then return {} end
				local out = { button("play_pause", now.is_playing and "pause" or now.is_over and "again" or "play") } --: is(out, List(toolbars.Part))
				if own.pictures then out[2], out[3] = button("previous_picture", "step_back", 440), button("next_picture", "step_forward", 440) end
				out[#out + 1] = timeline
				local whole = clock(length())
				out[#out + 1] = { is = "text", id = "time", text = clock(position()) .. " / " .. whole, widest = whole:gsub("%d", "0") .. " / " .. whole:gsub("%d", "0") }
				if own.sounds[1] then
					out[#out + 1] = button("mute", (state.is_muted or state.volume == 0) and "no_sound" or "sound")
					out[#out + 1] = volume
				end
				-- Shown from the same width as the volume, below PLAIN_W: the row is as wide as the window, which is PLAIN_W wide while the kind is none, and the button is what leaves that kind.
				if not own.pictures and own.sounds[1] and display and o.show then out[#out + 1] = button("next_visualization", "levels", 330) end
				return out
			end } --: is(bar, toolbars.Toolbar)
			local function chooser(id, says, choices, pick)
				--: is(id, String); is(says, Optional(String)); is(choices, List(choosers.Choice)); is(pick, Function({ String }, {}))
				local new = { id = id, label = around.label(id), says = function() return says end, is_kept = function() return false end, clear = nil, field = nil, groups = function() return { { label = "", is = "one", choices = choices } } end, pick = pick } --: is(new, choosers.Chooser)
				return new
			end
			--: is_function(chooser, { String, Optional(String), List(choosers.Choice), Function({ String }, {}) }, { choosers.Chooser })
			local function settings()
				noted:read("settings")
				noted:read("now")
				local own, out = film, {} --: is(out, List(choosers.Chooser))
				if not own or not player then return out end
				local speeds = {} --: is(speeds, List(choosers.Choice))
				for _, one in ipairs(SPEEDS) do speeds[#speeds + 1] = { id = tostring(one), label = speed_text(one), is_on = one == state.speed } end
				out[1] = chooser("speed", state.speed ~= 1 and speed_text(state.speed) or nil, speeds, function(id) set_speed(tonumber(id) or 1) end)
				if #own.sounds > 1 then
					local tracks = {} --: is(tracks, List(choosers.Choice))
					for i in ipairs(own.sounds) do tracks[i] = { id = tostring(i - 1), label = sound_label(i - 1), is_on = i - 1 == state.sound } end
					out[#out + 1] = chooser("sound_track", sound_label(state.sound), tracks, function(id) set_sound(tonumber(id) or 0) end)
				end
				if texts[1] then
					local current = state.text or ""
					local offered = { { id = "", label = "Off", is_on = current == "" } } --: is(offered, List(choosers.Choice))
					for _, one in ipairs(texts) do offered[#offered + 1] = { id = one.id, label = one.label, is_on = one.id == current } end
					out[#out + 1] = chooser("subtitles", current ~= "" and text_label(current) or nil, offered, set_text)
				end
				return out
			end
			--: is_function(settings, {}, { List(choosers.Chooser) })
			local function actions()
				noted:read("now")
				local now, own, out = player, film, {} --: is(out, List(invoking.Action))
				if not now or not own then return out end
				-- says: what is told, as with a key or the menu nothing else shows it.
				local function add(id, run, says)
					--: is(id, String); is(run, Function({}, {})); is(says, Optional(Function({}, { String })))
					out[#out + 1] = { id = id, needs = {}, run = function(_, context)
						run()
						if says and context.trigger.via ~= "control" then around.say(says()) end
						context.finish()
					end }
				end
				--: is_function(add, { String, Function({}, {}), Optional(Function({}, { String })) }, {})
				add("play_pause", function()
					if now.is_playing then now:pause() else play(now) end
					changed()
				end)
				local function seek(id, by) add(id, function() go_to(position() + by) end) end
				--: is_function(seek, { String, Number }, {})
				seek("back", -USUAL)
				seek("forward", USUAL)
				seek("back_short", -SHORT)
				seek("forward_short", SHORT)
				seek("back_long", -LONG)
				seek("forward_long", LONG)
				add("to_start", function() go_to(0) end)
				if own.pictures then
					local function step(id, by)
						--: is(id, String); is(by, Number)
						add(id, function()
							now:step(by)
							changed()
						end)
					end
					step("previous_picture", -1)
					step("next_picture", 1)
				end
				local function volume_says() return state.is_muted and "Muted" or "Volume: " .. percent(state.volume) end
				--: is_function(volume_says, {}, { String })
				if own.sounds[1] then
					add("mute", function()
						state.is_muted = not state.is_muted
						now:set_volume(state.is_muted and 0 or state.volume)
						changed()
					end, volume_says)
					add("louder", function() set_volume(state.volume + LOUDER, true) end, volume_says)
					add("quieter", function() set_volume(state.volume - LOUDER, true) end, volume_says)
					local all = volumes
					if all then
						local function master_says() return "Master volume: " .. percent(all.master()) end
						--: is_function(master_says, {}, { String })
						add("master_louder", function() all.set_master(min(1, all.master() + LOUDER)) end, master_says)
						add("master_quieter", function() all.set_master(max(0, all.master() - LOUDER)) end, master_says)
						add("use_as_default_volume", function() all.set_first(state.volume) end, function() return "Default volume: " .. percent(state.volume) end)
					end
				end
				local function speed_says() return "Speed: " .. speed_text(state.speed) end
				--: is_function(speed_says, {}, { String })
				add("faster", function() next_speed(true) end, speed_says)
				local show = o.show
				if display and show and not own.pictures then add("next_visualization", function()
					show(moving_levels.next_kind(display().kind))
					settle_levels()
				end, function() return "Visualization: " .. (moving_levels.NAMES[display().kind] or display().kind) end) end
				add("slower", function() next_speed(false) end, speed_says)
				if state.speed ~= 1 then add("usual_speed", function() set_speed(1) end, speed_says) end
				if #own.sounds > 1 then add("next_sound_track", function() set_sound((state.sound + 1) % #own.sounds) end, function() return "Audio track: " .. sound_label(state.sound) end) end
				if texts[1] then add("next_subtitles", function()
					local at = 0
					for i, one in ipairs(texts) do if one.id == state.text then at = i end end
					local after = texts[at + 1]
					set_text(after and after.id or "")
				end, function() return "Subtitles: " .. text_label(state.text or "") end) end
				return out
			end
			--: is_function(actions, {}, { List(invoking.Action) })

			-- Opening ---------------------------------------------------------------------------------------------------

			local function load(done)
				--: is(done, Function({ Optional(String) }, {}))
				open_film(function(new, why)
					if is_closed then
						if new then new:close() end
						return done(nil)
					end
					close_film()
					film, trouble, size, picture, image, lines, texts = new, nil, nil, nil, nil, {}, {}
					shows_levels = false
					if not new then trouble = why or "it can't be read"
					else
						for i, one in ipairs(new.texts) do
							local text = { id = "own " .. i, label = name_of(one) or "Track " .. i, n = i, path = nil } --: is(text, Text)
							texts[i] = text
						end
						local path = o.path_of(around.at())
						for _, one in ipairs(path and o.beside(path) or {}) do
							local language = languages.name(one.tag)
							local text = { id = "file " .. one.name, label = language and language .. " (separate file)" or one.name, n = 1, path = one.path } --: is(text, Text)
							texts[#texts + 1] = text
							if state.text == nil then state.text = "file " .. one.name end
						end
						local about = new.pictures
						if about then
							wide, high = about.width, about.height
							if about.turned % 180 ~= 0 then wide, high = high, wide end
						elseif new.has_cover then
							-- Its size isn't known before it's read.
							return new:cover(function(cover)
								if cover then image, wide, high = cover, cover.w, cover.h end
								begin()
								noted:wrote("")
								done(nil)
							end)
						else
							settle_levels()
							begin()
						end
					end
					noted:wrote("")
					noted:wrote("settings")
					seen_changes:wrote("")
					done(trouble)
				end)
			end
			local function has_picture() return film ~= nil and (film.pictures ~= nil or image ~= nil or shows_levels) end
			--: is_function(has_picture, {}, { Boolean })
			local function has_alpha() return picture ~= nil and picture.has_alpha end
			--: is_function(has_alpha, {}, { Boolean })
			-- After it was opened again, it can have pictures that it didn't have before.
			local offered = nil --: is(offered, Optional(way.View))
			load(function()
				if is_closed then return end
				local path = o.peaks and film and not film.pictures and o.path_of(around.at())
				if path and o.peaks then
					o.peaks(path, 0, function()
						if not is_closed then noted:wrote("now") end
					end)
				end
				if o.facts then
					o.facts(around.at(), function(found)
						if is_closed then return end
						facts = found
						noted:wrote("")
					end)
				end
				local is_plain = not has_picture()
				local view = { page = function()
					noted:read("")
					if has_picture() then return placed.page(wide, high, "nothing", nil) end
					return { title = around.thing.name, look = around.seen("unknown", around.thing).unknown, top = {}, main = { kind = "text", key = "name", text = around.thing.name } }
				end, size = function(w, h)
					noted:read("")
					if not has_picture() then return PLAIN_W, PLAIN_H end
					return placed.size(wide, high, wide, high, w, h)
				end, shape = function()
					noted:read("")
					return has_picture() and placed.shape(wide, high) or nil
				end, zoom = (not is_plain or film ~= nil and film.sounds[1] ~= nil and display ~= nil) and placed.zoom or nil, large = function()
					noted:read("")
					return has_picture() and large or nil
				end, about = function()
					noted:read("")
					local known = facts
					if not known then return nil end
					local out = {} --: is(out, List(String))
					local seconds, w, h, codec = known.length_seconds, known.width_px, known.height_px, known.video_codec or known.audio_codec
					if seconds then out[#out + 1] = film_facts.clock(seconds) end
					if w and h then out[#out + 1] = w .. " × " .. h end
					if codec then out[#out + 1] = codec end
					return out[1] and table.concat(out, " · ") or nil
				end, toolbars = function() return player and { bar } or {} end, choosers = settings, actions = actions, label = label, says = function()
					noted:read("")
					noted:read("now")
					return gone or trouble and "Can't play the file: " .. trouble .. (trouble:find("%.%s*$") and "" or ".") or player and player.problem and "Some of it can't be played: " .. player.problem .. (player.problem:find("%.%s*$") and "" or ".") or nil
				end, out = function()
					state.at = position()
					-- Near the end, there's nothing left to go on with.
					local fields = { at = player and player.is_over and 0 or state.at, volume = state.volume, is_muted = state.is_muted, speed = state.speed, sound = state.sound } --: is(fields, Map(String, Json))
					if state.text then fields.text = state.text end
					-- Only for a view that goes on elsewhere (way.Around's goes_on): after a restart nothing plays by itself.
					if player and player.is_playing then fields.is_playing = true end
					return { is = "object", fields = fields }
				end, is_shaped = has_alpha, takes = function() return has_alpha() and {} or nil end, looked = function()
					around.reach.find(around.at(), function(found)
						local now = found.is ~= "done" and results.why(found) or nil
						if now == gone or is_closed then return end
						gone = now
						noted:wrote("")
					end)
				end, reload = function(done)
					state.at = position()
					plays = player ~= nil and player.is_playing
					load(function(why)
						local now = offered
						if now then now.is_paper, now.zoom = not has_picture(), has_picture() and placed.zoom or nil end
						done(why)
					end)
				end, close = function(done)
					is_closed = true
					local told = remote_told
					remote_told = nil
					if told then told.leave() end
					if stop_watching then stop_watching() end
					close_film()
					if tip_film then tip_film:close() end
					done()
				end, is_paper = is_plain } --: is(view, way.View)
				offered = view
				local share = o.shared
				if share then
					local playing = { view = view, changes = noted, open = open_film, length = length, position = position, go = go_to, is_playing = function() return player ~= nil and player.is_playing end,
						track = function()
							local own = film
							return own and not own.pictures and own.sounds[state.sound + 1] and state.sound + 1 or nil
						end } --: is(playing, spectrograms.Playing)
					share(around, playing)
				end
				told(view)
			end)
		end)
	end
	local function small(begins, read, side, told, of)
		--: is(begins, String); is(read, Function({ results.Told(String) }, {})); is(side, Number); is(told, Function({ Optional(way.Small) }, {})); is(of, way.SmallOf)
		if not recognized.is(begins, "film") then return told(nil) end
		local function got(image) told(image and { picture = image } or nil) end
		--: is_function(got, { Optional(raster.Image) }, {})
		local path = o.path_of(of.at)
		-- An audio file without a cover is seen as its waveform, once it covers the whole file: of a long file coarsely at first, and then again each time more of it is known.
		local function wave()
			local peaks_of = o.peaks_of
			if not path or not peaks_of or kinds.of(of.name) ~= "audio" then return told(nil) end
			local shown, is_told = nil, false --: is(shown, Optional(films.Peaks))
			local function look(hear)
				--: is(hear, Optional(Function({}, {})))
				local peaks, is_settled = peaks_of(path, hear)
				if peaks and peaks.is_whole and peaks ~= shown then
					shown, is_told = peaks, true
					told({ picture = sound_peaks.picture(o.memory, peaks, side, side, o.wave_color and o.wave_color() or WAVE), is_shaped = true })
				elseif is_settled and not is_told then
					is_told = true
					told(nil)
				end
			end
			look(function() look(nil) end)
		end
		if path then
			return o.small({ path = path, bytes = nil }, side, function(image)
				if image then got(image) else wave() end
			end)
		end
		read(function(content)
			if content.is ~= "done" then return told(nil) end
			o.small({ path = nil, bytes = content.value }, side, got)
		end)
	end
	local own = { id = "film", shows = "files.file.File", open = open, small = small, keeps_small = function(begins, name) return recognized.is(begins, "film") and kinds.of(name) ~= "audio" end } --: is(own, way.Way)
	return own
end
