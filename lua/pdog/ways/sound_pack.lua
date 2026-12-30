-- Shows a sound pack for Mechvibes (docs/key_sounds.md) as a page with a keyboard: a key that is pressed in its window, or clicked there, sounds. A pack is a folder with a config.json that is one of a
-- pack, or a ZIP with that at its top or in the only folder there. It has no ending of its own, so that file is looked for in each folder and each ZIP that is opened, and read if it isn't too long.
--
--   sound_pack.new(here) -> { pack_folders_way, pack_files_way, folder_view }
--     here: SoundPacksHere: sound_output: a sounds.sound_output.SoundOutput. pack_decoder: a decoded_sounds.SoundDecoder. read_pack_icon(bytes, side, told): told(the picture, at most `side` pixels), or
--       told(nil). draw_bytes(count). folder_way: pdog.ways.folder's Way
--     pack_folders_way, pack_files_way: two Ways. folder_view: the pdog.ways.also Other that shows the folder as any other
--
-- What a pack names is only looked up among the entries of the folder, which never lead out of it (pdog.reach). Links aren't followed.
local also = require("pdog.ways.also")
local changes = require("things.changes")
local decoded_sounds = require("key_sounds.decoded_sounds")
local disk = require("pdog.disk")
local key_places = require("key_sounds.key_places")
local looks = require("ui.looks")
local mechvibes_pack = require("key_sounds.mechvibes_pack")
local paints = require("draw.paint")
local planes = require("ui.plane")
local results = require("results")
local seens = require("pdog.seen")
local sound_outputs = require("sounds.sound_output")
local thing = require("pdog.thing")
local things = require("ui.things")
local typed_sounds = require("key_sounds.typed_sounds")
local values = require("web.values")
local way = require("pdog.way")
local zip_beginning = require("key_sounds.zip_beginning")

local M = {}

--: local KeyPlace = key_places.KeyPlace
--: SoundPacksHere = {
--:   sound_output = sound_outputs.SoundOutput,
--:   pack_decoder = decoded_sounds.SoundDecoder,
--:   read_pack_icon = Function({ String, Number, Function({ Optional(paints.Image) }, {}) }, {}),
--:   draw_bytes = Function({ Number }, { String }),
--:   folder_way = way.Way,
--: }
--: SoundPackWays = {
--:   pack_folders_way = way.Way,
--:   pack_files_way = way.Way,
--:   folder_view = also.Other,
--: }
--: PackRules = {
--:   rules_of = seens.Document,
--:   pack_sheet = looks.Sheet,
--: }
-- A key as it's drawn. drawn_at: in units of the plane.
--: DrawnKey = {
--:   key_place = KeyPlace,
--:   drawn_at = planes.Area,
--: }

local FOLDER, FILE, CONFIG = "folders.folder.Folder", "files.file.File", "config.json"
-- Units of the plane: how wide a letter's key is, with the space around it; that space; between the keyboard and the keys below it; above and below all of them.
local UNIT, GAP, BELOW, EDGE = 40, 4, 16, 8
-- Pixels, and bytes.
local ICON_SIDE, MOST_ICON_BYTES = 128, 8 * 2 ^ 20
local ZIP = "PK\3\4"

-- told(the content of the file that the names lead to from the folder).
local function read_inside(around, folder_at, names, most_bytes, told)
	--: is(around, way.Around); is(folder_at, String); is(names, List(String)); is(most_bytes, Number); is(told, results.Told(String))
	--: returns()
	local at = folder_at
	for _, name in ipairs(names) do at = thing.in_folder(around.reach, at, name) end
	around.reach.find(at, function(found)
		if found.is ~= "done" then return told(results.failed("it isn't in the pack")) end
		local one = thing.read(around.types, found.value.type, found.value.value)
		local file = one and thing.part(around.types, one, FILE)
		if not file then return told(results.failed("it isn't a file")) end
		local size = file.value.size_bytes
		local too_large = results.failed("it's larger than " .. most_bytes / 2 ^ 20 .. " MB")
		if type(size) == "number" and size > most_bytes then return told(too_large) end
		around.reach.call(file.seen, "read_part", { is = "object", fields = { from_byte = 0, count_bytes = most_bytes + 1 } }, function(got)
			local bytes = got.is == "done" and got.value.value or nil
			if type(bytes) ~= "string" then return told(results.failed("it can't be read")) end
			if #bytes > most_bytes then return told(too_large) end
			told(results.done(bytes))
		end)
	end)
end

-- told(the address of the only folder at the top of a ZIP), if the config.json of a pack is in it, or told(nil). The one that macOS adds doesn't count, as in Mechvibes (is_archive_noise in soundpack_validator.rs).
-- The archive is only listed once there is such a file, as that takes long for one with many entries.
local function find_pack_folder(around, archive_at, begins, told)
	--: is(around, way.Around); is(archive_at, String); is(begins, String); is(told, Function({ Optional(String) }, {}))
	--: returns()
	local first = zip_beginning.first_folder(begins)
	if not first then return told(nil) end
	read_inside(around, archive_at, { first, CONFIG }, mechvibes_pack.MOST_BYTES, function(got)
		if got.is ~= "done" or not mechvibes_pack.may_be_pack(got.value) then return told(nil) end
		around.reach.call(archive_at, "list", nil, function(listed)
			local fields = listed.is == "done" and values.fields(listed.value.value) or nil
			if not fields or fields.more then return told(nil) end
			for _, one in ipairs(values.items(fields.items)) do
				local entry = values.fields(one)
				if entry.is == "folder" and entry.name ~= first and entry.name ~= "__MACOSX" then return told(nil) end
			end
			told(thing.in_folder(around.reach, archive_at, first))
		end)
	end)
end

local function thin(color, share)
	--: is(color, Number); is(share, Number)
	--: returns(Number)
	local alpha = math.floor(color / 0x1000000)
	return color - alpha * 0x1000000 + math.floor(alpha * share + 0.5) * 0x1000000
end

local function draw_places(pack)
	--: is(pack, mechvibes_pack.KeySoundPack)
	--: returns(List(DrawnKey), Number)
	local out, x, y, has_more = {}, 0, EDGE + key_places.HIGH * UNIT + BELOW, false --: is(out, List(DrawnKey))
	for _, place in ipairs(key_places.ALL) do
		local box_x, box_y = place.box_x, place.box_y
		local wide, high = place.box_wide * UNIT, place.box_high * UNIT
		if box_x and box_y then out[#out + 1] = { key_place = place, drawn_at = { x = box_x * UNIT, y = EDGE + box_y * UNIT, w = wide - GAP, h = high - GAP } }
		-- Most keyboards don't have these, so they're only there if the pack does something with them.
		elseif pack.sounds_of_keys[place.code_name] then
			if x + wide > key_places.WIDE * UNIT then x, y = 0, y + UNIT end
			out[#out + 1] = { key_place = place, drawn_at = { x = x, y = y, w = wide - GAP, h = high - GAP } }
			x, has_more = x + wide, true
		end
	end
	return out, (has_more and y + UNIT or EDGE + key_places.HIGH * UNIT) + EDGE
end

function M.new(here)
	--: is(here, SoundPacksHere)
	--: returns(SoundPackWays)
	local output, open_count = here.sound_output, 0
	local function draw(count)
		--: is(count, Number)
		--: returns(Number)
		local bytes = here.draw_bytes(4)
		return ((bytes:byte(1) or 0) * 65536 + (bytes:byte(2) or 0) * 256 + (bytes:byte(3) or 0)) % count + 1
	end

	-- files_action: the id of the action that shows the files. told(nil): it isn't a pack.
	local function show(around, folder_at, files_action, told)
		--: is(around, way.Around); is(folder_at, String); is(files_action, String); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		local noted, is_closed, load_count = changes.new(), false, 0
		local plane = around.kept:plane("keyboard")
		local pack, why_not, icon = nil, nil, nil --: is(pack, Optional(mechvibes_pack.KeySoundPack)); is(why_not, Optional(String)); is(icon, Optional(paints.Image))
		local decoded, typed = nil, nil --: is(decoded, Optional(decoded_sounds.DecodedSounds)); is(typed, Optional(typed_sounds.TypedSounds))
		local drawn, high = {}, 0 --: is(drawn, List(DrawnKey))
		-- In a part of another thing's window, key_moved is told of that thing's view instead.
		local how_to_hear = around.starts_still and "Click a key to hear it." or "Press a key, or click one, to hear it."
		local clicked, rules = nil, nil --: is(clicked, Optional(String)); is(rules, Optional(PackRules))
		local function changed()
			--: returns()
			if not is_closed then noted:wrote("") end
		end
		local function stop()
			--: returns()
			local sounds, keys = decoded, typed
			if sounds then sounds.stop_decoding() end
			if keys then keys.silence() end
			decoded, typed, clicked = nil, nil, nil
		end
		-- done(whether it's a pack).
		local function load(done)
			--: is(done, Function({ Boolean }, {}))
			--: returns()
			load_count = load_count + 1
			local own_load = load_count
			read_inside(around, folder_at, { CONFIG }, mechvibes_pack.MOST_BYTES, function(got)
				if is_closed or own_load ~= load_count then return end
				if got.is ~= "done" then return done(false) end
				local read, why = mechvibes_pack.read(got.value)
				if not read and not why then return done(false) end
				stop()
				pack, why_not, icon = read, why, nil
				if read then
					drawn, high = draw_places(read)
					local tools = { sound_decoder = here.pack_decoder, read_pack_file = function(names, hear) read_inside(around, folder_at, names, decoded_sounds.MOST_FILE_BYTES, hear) end, call_after = function(ms, run)
						local timer = around.timers:after(ms, run)
						return function() around.timers:stop(timer) end
					end } --: is(tools, decoded_sounds.DecodingTools)
					local sounds = decoded_sounds.decode(tools, read, changed)
					decoded, typed = sounds, typed_sounds.new(output, read, sounds, draw)
					local names = read.icon_path and mechvibes_pack.path_names(read.icon_path)
					if names then
						read_inside(around, folder_at, names, MOST_ICON_BYTES, function(image)
							if image.is ~= "done" or is_closed or own_load ~= load_count then return end
							here.read_pack_icon(image.value, ICON_SIDE, function(picture)
								if is_closed or own_load ~= load_count then return end
								icon = picture
								changed()
							end)
						end)
					end
				end
				changed()
				done(true)
			end)
		end

		local function has_sound(code_name)
			--: is(code_name, String)
			--: returns(Boolean, Boolean)
			local own, sounds = pack and pack.sounds_of_keys[code_name], decoded
			if not own or not sounds then return false, false end
			local presses, releases = false, false
			for _, take in ipairs(own.key_takes) do
				local press, release = take.press_span, take.release_span
				-- Until all are decoded, what the pack says counts.
				presses = presses or press ~= nil and (not sounds.has_decoded_all() or sounds.sound_of(own.sound_path, press) ~= nil)
				releases = releases or release ~= nil and (not sounds.has_decoded_all() or sounds.sound_of(own.sound_path, release) ~= nil)
			end
			return presses, releases
		end
		local function press(code_name)
			--: is(code_name, String)
			--: returns()
			local keys = typed
			if keys then keys.press_key(code_name) end
			changed()
		end
		local function release(code_name)
			--: is(code_name, String)
			--: returns()
			local keys = typed
			if keys then keys.release_key(code_name) end
			changed()
		end
		local function key_at(x, y)
			--: is(x, Number); is(y, Number)
			--: returns(Optional(String))
			for _, one in ipairs(drawn) do
				local box = one.drawn_at
				if x >= box.x and y >= box.y and x < box.x + box.w and y < box.y + box.h then return one.key_place.code_name end
			end
			return nil
		end
		local function let_go()
			--: returns()
			local code_name = clicked
			clicked = nil
			if code_name then release(code_name) end
		end
		local hand = { begin = function(at)
			local code_name, keys = key_at(at.x, at.y), typed
			let_go()
			-- One that is held on the keyboard goes on as it is.
			if not code_name or not keys or keys.is_key_down(code_name) then return end
			clicked = code_name
			press(code_name)
		end, move = function() end, done = let_go, cancel = function()
			local was = clicked ~= nil
			let_go()
			return was
		end, cursor = function() return nil end } --: is(hand, planes.Hand)

		local function rules_now()
			--: returns(looks.Sheet, seens.Document)
			local document, known = around.seen("sound_pack", around.thing).document, rules
			if known and known.rules_of == document then return known.pack_sheet, document end
			local ink, pale = looks.color("pack-ink", document.ink), looks.color("pack-pale", document.pale)
			local sheet = looks.sheet({
				pack_key = { of = "mark", size = 0.75, color = ink, align = "center", top = 0.8 },
				pack_key_silent = { of = "mark", size = 0.75, color = pale, align = "center", top = 0.8, solid = 0.6 },
				pack_top = { of = "group", lay = { kind = "down", gap = 0.375 }, top = 0.75 },
				pack_head = { of = "group", lay = { kind = "across", gap = 0.75 } },
				pack_said = { of = "group", lay = { kind = "down", gap = 0.125 } },
				pack_icon = { of = "picture", most_w = 4, most_h = 4 },
				pack_note = { of = "text", size = 0.875, color = pale },
				-- All that can be long is in this one, so that a pack can't push the keyboard out of the window.
				pack_details = { of = "group", lay = { kind = "down", gap = 0.125 }, most_h = 4.5 },
				pack_keyboard = { of = "plane" },
			})
			rules = { rules_of = document, pack_sheet = sheet }
			return sheet, document
		end
		local over = { version = 0, draw = function(list_, w)
			local _, document = rules_now()
			local scale, keys = w / (key_places.WIDE * UNIT), typed
			for _, one in ipairs(drawn) do
				local code_name, box = one.key_place.code_name, one.drawn_at
				local presses, releases = has_sound(code_name)
				local is_down = keys ~= nil and keys.is_key_down(code_name)
				local fill = is_down and thin(document.accent, 0.5) or (presses or releases) and document.raised or nil
				local line = is_down and document.accent or thin(document.line, (presses or releases) and 1 or 0.4)
				list_:round_rect(box.x * scale, box.y * scale, box.w * scale, box.h * scale, 5 * scale, fill, math.max(1, scale), line)
			end
		end } --: is(over, planes.Over)

		local function said_of(own)
			--: is(own, mechvibes_pack.KeySoundPack)
			--: returns(String)
			local boxes, with_press, with_release, others = 0, 0, 0, 0
			for _, one in ipairs(drawn) do
				local presses, releases = has_sound(one.key_place.code_name)
				if one.key_place.box_x then
					boxes = boxes + 1
					if presses or releases then with_press = with_press + 1 end
					if releases then with_release = with_release + 1 end
				elseif presses or releases then others = others + 1 end
			end
			local out = with_press .. " of " .. boxes .. " keys have a sound"
			if with_release > 0 then out = out .. ", " .. with_release .. " of them also when let go" end
			if others > 0 then out = out .. ". " .. others .. (with_press == 0 and "" or " more") .. " below the keyboard" end
			return out .. "."
		end
		local function page()
			--: returns(things.Page)
			noted:read("")
			local sheet, document = rules_now()
			if plane.hand ~= hand then
				plane:use(hand)
				plane:fit("whole")
				plane:ask()
			end
			local own, sounds, keys = pack, decoded, typed
			local name = own and own.pack_title or around.thing.name
			local said = { { kind = "heading", key = "name", text = name } } --: is(said, List(things.Thing))
			local function note(key, text)
				--: is(key, String); is(text, String)
				--: returns()
				said[#said + 1] = { kind = "text", key = key, look = sheet.pack_note, text = text }
			end
			if own then
				note("author", own.pack_author and "By " .. own.pack_author or "It doesn't say who made it")
				note("format", "Sound pack for Mechvibes, format " .. own.format_number .. (own.pack_version and ". Version " .. own.pack_version or ""))
			end
			local head = {} --: is(head, List(things.Thing))
			if icon then head[1] = { kind = "picture", key = "icon", look = sheet.pack_icon, picture = "icon", label = "" } end
			head[#head + 1] = { kind = "group", key = "said", look = sheet.pack_said, children = said }
			local top = { { kind = "group", key = "head", look = sheet.pack_head, children = head } } --: is(top, List(things.Thing))
			local about, details = own and own.pack_about, {} --: is(details, List(things.Thing))
			if own and sounds then
				top[#top + 1] = { kind = "text", key = "covers", text = said_of(own) }
				top[#top + 1] = { kind = "text", key = "state", live = "status", look = sheet.pack_note, text = sounds.has_decoded_all() and how_to_hear or "Reading the sounds…" }
			end
			local function fault(text)
				--: is(text, String)
				--: returns()
				details[#details + 1] = { kind = "text", key = "fault " .. #details, text = text }
			end
			local silent = keys and keys.why_silent()
			if why_not then fault("Can't use this pack: " .. (why_not:gsub("%.$", "")) .. ".") end
			if silent then fault("Nothing can be heard: " .. (silent:gsub("%.$", "")) .. ".") end
			for _, one in ipairs(own and own.pack_faults or {}) do fault(one) end
			for _, one in ipairs(sounds and sounds.decoding_faults() or {}) do fault(one) end
			if own and own.varies_pitch then fault("The pack asks for a slightly different pitch each time, which isn't done here.") end
			if about then details[#details + 1] = { kind = "text", key = "about", text = about } end
			if #details > 0 then top[#top + 1] = { kind = "group", key = "details", label = "Details", look = sheet.pack_details, children = details } end
			top[#top + 1] = { kind = "group", key = "buttons", look = document.sheet.both, children = { { kind = "button", key = "files", look = document.sheet.choice, text = "Show files", press = function() around.run(files_action, { around.thing }) end } } }
			local above = { { kind = "group", key = "", look = sheet.pack_top, children = top } } --: is(above, List(things.Thing))
			if not own then return { title = name, look = document.sheet, top = above, main = { kind = "text", key = "none", text = "" } } end
			local marks = {} --: is(marks, List(planes.Mark))
			for i, one in ipairs(drawn) do
				local presses, releases = has_sound(one.key_place.code_name)
				local box = one.drawn_at
				marks[i] = { key = one.key_place.code_name, look = (presses or releases) and sheet.pack_key or sheet.pack_key_silent, x = box.x, y = box.y, w = box.w, h = box.h, text = one.key_place.cap_text }
			end
			over.version = over.version + 1
			return { title = name, look = document.sheet, top = above, main = { kind = "plane", key = "keyboard", look = sheet.pack_keyboard, label = "Keyboard. " .. how_to_hear, w = key_places.WIDE * UNIT, h = high, plane = plane, over = over, marks = marks } }
		end

		load(function(is_pack)
			if not is_pack then
				is_closed = true
				return told(nil)
			end
			open_count = open_count + 1
			output:keep_ready(true)
			local view = { page = page, pictures = function(name)
				noted:read("")
				return name == "icon" and icon or nil
			end, size = function(w, h) return math.min(w or 960, 960), math.min(h or 560, 560) end, zoom = function(by) if by then plane:by(by) else plane:be_original() end end, out = function() return nil end, actions = way.no_actions, looked = way.nothing, reload = function(done)
				load(function(is_pack_now) done(not is_pack_now and "It's no longer a sound pack." or nil) end)
			end, key_moved = function(kernel_number, is_down)
				local keys = typed
				if not kernel_number then
					clicked = nil
					if keys then
						keys.forget_keys()
						keys.silence()
					end
					return changed()
				end
				local place = key_places.by_kernel_number[kernel_number]
				if not place then return end
				if is_down then press(place.code_name) else release(place.code_name) end
			end, uses_key = function(key, tells_moved)
				local name = key.key
				-- What leads away from here, opens the menu or closes something keeps its meaning.
				if key.ctrl or key.alt or key.super or name == "tab" or name == "escape" or name == "menu" or name == "f10" and key.shift then return false end
				local place = not tells_moved and not key.again and name and key_places.of_typed(name)
				if place then
					press(place.code_name)
					-- Nobody says here when it's let go.
					if typed then typed.forget_keys() end
				end
				local focus = around.kept:focus()
				return not (focus and focus.path:find("files", 1, true) and (name == "enter" or name == "space"))
			end, close = function(done)
				if not is_closed then
					is_closed = true
					stop()
					open_count = open_count - 1
					output:keep_ready(open_count > 0)
				end
				done()
			end } --: is(view, way.View)
			told(view)
		end)
	end

	local pack_folders_way = { id = "sound_pack", shows = FOLDER, open = function(around, told)
		show(around, thing.place(around.part.at), "as_folder", function(view)
			-- A folder has no first bytes, which pdog.ways.also asks for. This table was made for this call alone.
			if view then around.begins = function(hear) hear(results.done("")) end end
			told(view)
		end)
	end } --: is(pack_folders_way, way.Way)
	local pack_files_way = { id = "sound_pack_file", shows = FILE, open = function(around, told)
		around.begins(function(begins)
			local folder_at = begins.is == "done" and begins.value:sub(1, #ZIP) == ZIP and disk.inside_at_of(around.reach, thing.place(around.thing.at)) or nil
			if not folder_at then return told(nil) end
			show(around, folder_at, "as_archive", function(view)
				if view then return told(view) end
				find_pack_folder(around, folder_at, begins.is == "done" and begins.value or "", function(inner_at)
					if inner_at then show(around, inner_at, "as_archive", told) else told(nil) end
				end)
			end)
		end)
	end } --: is(pack_files_way, way.Way)
	local folder_view = { as = "folder", action = "as_folder", open = function(around, told)
		around.saved, around.kept = also.saved_of(around, "folder"), around.kept:under("folder")
		here.folder_way.open(around, told)
	end, offers = function(_, _, hear) hear(true) end, shares = false, blocked = "", cant = "The folder can't be read.", first = nil, kind = nil } --: is(folder_view, also.Other)
	return { pack_folders_way = pack_folders_way, pack_files_way = pack_files_way, folder_view = folder_view }
end

return M
