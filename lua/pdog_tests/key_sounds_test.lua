-- key_sounds/: what the config.json of a sound pack says in both formats, what becomes of one that is wrong or hostile, and which recording a key plays.
local decoded_sounds = require("key_sounds.decoded_sounds")
local key_places = require("key_sounds.key_places")
local packs = require("key_sounds.mechvibes_pack")
local results = require("results")
local support = ...
local typed_sounds = require("key_sounds.typed_sounds")
local zip_beginning = require("key_sounds.zip_beginning")
local eq = support.eq

local T = {}

local function said(pack) return table.concat(pack.pack_faults, "\n") end

function T.the_first_format_has_a_start_and_a_length()
	local pack = assert(packs.read([=[{"name":"One","key_define_type":"single","sound":"all.wav","defines":{"30":[100,50],"3612":[200,50],"58":null}}]=]))
	eq(pack.format_number, 1)
	local own = pack.sounds_of_keys.KeyA
	eq(own.sound_path, "all.wav")
	eq(own.key_takes[1].press_span.begins_ms, 100) eq(own.key_takes[1].press_span.ends_at_ms, 150)
	eq(own.key_takes[1].release_span, nil)
	assert(pack.sounds_of_keys.NumpadEnter)
	eq(pack.sounds_of_keys.CapsLock, nil)
	eq(#pack.pack_faults, 0)
end

function T.the_first_format_with_a_file_for_each_key()
	local pack = assert(packs.read([=[{"name":"One","key_define_type":"multi","defines":{"30":"a.wav","030":"a.wav","31":"","32":"null","999999":"b.wav"}}]=]))
	eq(pack.sounds_of_keys.KeyA.key_takes[1].press_span.ends_at_ms, nil)
	assert(pack.sounds_of_keys.KeyA.key_takes[1].release_span)
	eq(pack.sounds_of_keys.KeyS, nil) eq(pack.sounds_of_keys.KeyD, nil)
	eq(said(pack), "999999: no key with this number is known here.")
end

function T.the_second_format_has_a_start_and_an_end()
	local pack = assert(packs.read([=[{"config_version":"2","name":"Two","author":"Me","definition_method":"single","audio_file":"./all.ogg","options":{"recommended_volume":9,"random_pitch":true},
		"definitions":{"KeyA":{"timing":[[10,20],[20,45.5]],"variants":[{"timing":[[50,60]]},{"timing":[[9,3]]}]},"KeyB":{"timing":[[1,2],[3,4],[5,6]]}}}]=]))
	eq(pack.format_number, 2) eq(pack.pack_author, "Me") eq(pack.recommended_volume, 2) eq(pack.varies_pitch, true)
	local own = pack.sounds_of_keys.KeyA
	eq(#own.key_takes, 2) eq(own.key_takes[1].release_span.ends_at_ms, 45.5)
	eq(pack.sounds_of_keys.KeyB, nil)
	assert(said(pack):find("KeyA: a further recording has wrong times", 1, true))
	assert(said(pack):find("KeyB: there are more than two times", 1, true))
end

function T.the_second_format_with_a_file_for_each_key()
	local pack = assert(packs.read([=[{"config_version":2,"name":"Two","author":"Me","definition_method":"multi","audio_file":"rest.wav","definitions":{"KeyA":{"audio_file":"a.wav"},"KeyB":{"audio_file":"","timing":[]}}}]=]))
	eq(pack.sounds_of_keys.KeyA.sound_path, "a.wav") eq(pack.sounds_of_keys.KeyA.key_takes[1].press_span.begins_ms, 0)
	eq(pack.sounds_of_keys.KeyB.sound_path, "rest.wav")
end

function T.the_first_folder_of_a_zip_is_known_from_its_first_bytes()
	local function entry(path, content, flags)
		return "PK\3\4\20\0" .. string.char(flags) .. "\0\0\0" .. ("\0"):rep(8) .. string.char(#content, 0, 0, 0, #content, 0, 0, 0, #path, 0, 2, 0) .. path .. "xx" .. content
	end
	eq(zip_beginning.first_folder(entry("My pack/config.json", "{}", 0)), "My pack")
	eq(zip_beginning.first_folder(entry("My pack/", "", 8)), "My pack")
	eq(zip_beginning.first_folder(entry("read me.txt", "hello", 0) .. entry("__MACOSX/x", "y", 0) .. entry("a/b/c", "", 0)), "a")
	eq(zip_beginning.first_folder(entry("read me.txt", "hello", 0)), nil)
	eq(zip_beginning.first_folder(entry("read me.txt", "hello", 8) .. entry("a/b", "", 0)), nil)
	eq(zip_beginning.first_folder(entry("My pack/config.json", "", 0):sub(1, 40)), nil)
	eq(zip_beginning.first_folder(""), nil)
end

function T.the_config_of_something_else_is_no_pack()
	for _, text in ipairs({ "", "{}", "[]", [=[{"name":"x","sound":true}]=], [=[{"definitions":{"a":1},"$schema":"x"}]=], [=[{"defines":[1],"sound":"a"}]=], [=["defines sound"]=] }) do
		local pack, why = packs.read(text)
		eq(pack, nil) eq(why, nil)
	end
end

function T.what_cannot_be_used_says_why()
	local _, why = packs.read([=[{"config_version":3,"definitions":{},"definition_method":"single"}]=])
	assert(why and why:find("format 3", 1, true))
	_, why = packs.read([=[{"defines":{"30":[1,2]},"sound":]=])
	assert(why and why:find("can't be read", 1, true))
	eq(packs.may_be_pack('"defines" "sound"' .. (" "):rep(packs.MOST_BYTES)), false)
end

function T.paths_that_lead_out_are_refused()
	for _, path in ipairs({ "../a.wav", "a/../../b.wav", "/etc/passwd", "a\\..\\b.wav", "C:/a.wav", "a\0b.wav", "", "." }) do eq(packs.path_names(path), nil, path) end
	eq(table.concat(packs.path_names("./sounds//a.wav"), "|"), "sounds|a.wav")
	local pack = assert(packs.read([=[{"name":"x","key_define_type":"multi","defines":{"30":"../../secret.wav","31":"/etc/passwd"}}]=]))
	eq(next(pack.sounds_of_keys), nil)
	assert(said(pack):find("leads out of the pack", 1, true))
end

function T.wrong_times_are_left_out()
	local pack = assert(packs.read([=[{"name":"x","sound":"a.wav","defines":{"30":[-5,10],"31":[5,0],"32":[5,-10],"33":["1",2],"34":[1],"35":{"a":1},"37":[1,2]}}]=]))
	local names = {}
	for name in pairs(pack.sounds_of_keys) do names[#names + 1] = name end
	eq(table.concat(names, " "), "KeyK")
end

function T.each_key_has_one_place()
	eq(key_places.by_kernel_number[30].code_name, "KeyA") eq(key_places.by_hook_number[57416].code_name, "ArrowUp")
	eq(key_places.of_typed("page_up").code_name, "PageUp") eq(key_places.of_typed("7").code_name, "Digit7") eq(key_places.of_typed("ä"), nil)
	local boxes = {}
	for _, one in ipairs(key_places.ALL) do
		if one.box_x then
			assert(one.box_x + one.box_wide <= key_places.WIDE and one.box_y + one.box_high <= key_places.HIGH, one.code_name)
			for _, other in ipairs(boxes) do
				assert(one.box_x >= other.box_x + other.box_wide or other.box_x >= one.box_x + one.box_wide or one.box_y >= other.box_y + other.box_high or other.box_y >= one.box_y + one.box_high, one.code_name .. " lies on " .. other.code_name)
			end
			boxes[#boxes + 1] = one
		end
	end
end

-- Floats as far as decoding needs them: how many there are.
local function floats(count)
	local own = { size = function() return count end, get = function() return 0.5 end, set = function() end, copy = function() end }
	function own.part(_, _, many) return floats(many) end
	return own
end
-- A decoder of made-up files: a table for one that can be opened, a text for why it can't, nil for one that never answers.
local function decoded(pack, files)
	local asked, timers, closed = {}, {}, 0
	local tools = { sound_decoder = { new_floats = floats, open_sound_file = function(from, told)
		local file = files[from.bytes]
		if type(file) ~= "table" then return file and told(nil, file) end
		told({ sounds = file.tracks or { file }, sound = function(_, _, from_sample, count, done)
			asked[#asked + 1] = from_sample .. "+" .. count
			done(floats(count * file.channels))
		end, close = function() closed = closed + 1 end })
	end }, read_pack_file = function(names, told) told(results.done(names[#names])) end, call_after = function(ms, run)
		local one = { ms = ms, run = run }
		timers[one] = true
		return function() timers[one] = nil end
	end }
	local own = decoded_sounds.decode(tools, pack, function() end)
	return own, { asked = asked, timers = timers, closed = function() return closed end }
end
local function pack_of(defines) return assert(packs.read([=[{"name":"x","key_define_type":"multi","defines":]=] .. defines .. "}")) end

function T.only_what_keys_use_is_decoded_and_once()
	local pack = assert(packs.read([=[{"name":"x","sound":"a","defines":{"30":[100,50],"31":[100,50],"32":[0,10],"33":[5000,10],"34":[990,100]}}]=]))
	local own, seen = decoded(pack, { a = { rate = 1000, channels = 1, length = 1, is_measured = true } })
	eq(own.has_decoded_all(), true)
	eq(table.concat(seen.asked, " "), "0+10 100+50 990+10")
	eq(own.samples_bytes(), 280)
	eq(table.concat(own.decoding_faults()), "“a”: 1 sound begins after its end.")
	eq(seen.closed(), 1) eq(next(seen.timers), nil)
end

function T.times_beyond_all_bounds_do_no_harm()
	local pack = assert(packs.read([=[{"name":"x","sound":"a","defines":{"30":[1e308,1e308],"31":[0,1e308],"32":[1e300,1e300]}}]=]))
	local own, seen = decoded(pack, { a = { rate = 1000, channels = 1, length = 1, is_measured = true } })
	eq(own.has_decoded_all(), true)
	eq(table.concat(seen.asked, " "), "0+1000")
end

function T.files_that_are_broken_or_huge_do_no_harm()
	local own = decoded(pack_of([=[{"30":"broken","31":"film","32":"odd","33":"long","34":"good"}]=]), { broken = "it's broken", film = { tracks = {}, channels = 1 }, odd = { rate = 48000, channels = 77 },
		long = { rate = 48000, channels = 2, length = 1e9 }, good = { rate = 48000, channels = 2, length = 0.1, is_measured = true } })
	eq(own.has_decoded_all(), true)
	local text = table.concat(own.decoding_faults(), "\n")
	for _, part in ipairs({ "“broken”: it's broken.", "“film”: there is no sound in it.", "77 channels", "“long”: 1 sound is longer than 10 seconds" }) do assert(text:find(part, 1, true), part .. " in " .. text) end
	assert(own.sound_of("good", { begins_ms = 0 }))
	eq(own.sound_of("long", { begins_ms = 0 }).sample_count, 480000)
end

function T.memory_has_a_limit()
	local defines, files = {}, {}
	local number = 0
	for hook_number in pairs(key_places.by_hook_number) do
		number = number + 1
		defines[number], files["f" .. number] = ('"%d":"f%d"'):format(hook_number, number), { rate = 192000, channels = 8, length = 100 }
	end
	local own = decoded(pack_of("{" .. table.concat(defines, ",") .. "}"), files)
	eq(own.has_decoded_all(), true)
	assert(own.samples_bytes() <= decoded_sounds.MOST_KEPT_BYTES, own.samples_bytes())
	assert(#own.decoding_faults() > 0)
end

function T.a_file_that_never_answers_is_given_up()
	local own, seen = decoded(pack_of([=[{"30":"never","31":"good"}]=]), { good = "x", never = nil })
	local function run_shortest()
		local first
		for one in pairs(seen.timers) do if not first or one.ms < first.ms then first = one end end
		seen.timers[first] = nil
		first.run()
	end
	-- Files are in the order of their names.
	eq(own.has_decoded_all(), false)
	run_shortest()
	eq(own.has_decoded_all(), true)
	assert(table.concat(own.decoding_faults()):find("“never”: decoding it took too long", 1, true))
end

local function typing(pack, draw)
	local played, stopped = {}, {}
	local output = { play = function(_, sound)
		local one = { is_over = false, number = #played + 1 }
		function one.stop() one.is_over = true stopped[#stopped + 1] = one.number end
		played[#played + 1] = sound.rate
		return one
	end }
	-- The rate says which sound it is.
	local sounds = { sound_of = function(_, span) return { sample_rate = span.begins_ms, channel_count = 1, sample_count = 1, all_samples = floats(1) } end }
	return typed_sounds.new(output, pack, sounds, draw or function() return 1 end), played, stopped
end

function T.a_held_key_sounds_once_and_again_when_let_go()
	local pack = assert(packs.read([=[{"config_version":2,"name":"x","author":"y","definition_method":"single","audio_file":"a","definitions":{"KeyA":{"timing":[[1,2],[2,3]]}}}]=]))
	local keys, played = typing(pack)
	eq(keys.press_key("KeyA"), true) eq(keys.press_key("KeyA"), false) eq(keys.is_key_down("KeyA"), true)
	keys.release_key("KeyA")
	keys.release_key("KeyA")
	eq(table.concat(played, " "), "1 2")
	keys.press_key("KeyA")
	keys.forget_keys()
	eq(keys.is_key_down("KeyA"), false) eq(#played, 3)
end

function T.no_recording_is_heard_twice_in_a_row()
	local variants = {}
	for i = 2, 5 do variants[i - 1] = ('{"timing":[[%d,%d],[%d,%d]]}'):format(i, i + 1, i + 100, i + 101) end
	local pack = assert(packs.read([=[{"config_version":2,"name":"x","author":"y","definition_method":"single","audio_file":"a","definitions":{"KeyA":{"timing":[[1,2],[101,102]],"variants":[]=] .. table.concat(variants, ",") .. "]}}}"))
	eq(#pack.sounds_of_keys.KeyA.key_takes, 5)
	local seed = 7
	local keys, played = typing(pack, function(count)
		seed = (seed * 1103515245 + 12345) % 2 ^ 31
		return math.floor(seed / 65536) % count + 1
	end)
	for _ = 1, 300 do keys.press_key("KeyA") keys.release_key("KeyA") end
	local seen = {}
	for i = 1, #played, 2 do
		seen[played[i]] = true
		eq(played[i + 1], played[i] + 100, "the end belongs to the recording")
		if i > 4 then assert(played[i] ~= played[i - 2] and played[i] ~= played[i - 4]) end
	end
	eq(#seen, 5)
end

function T.many_sounds_at_once_have_a_limit()
	local pack = pack_of([=[{"30":"a"}]=])
	local keys, played, stopped = typing(pack)
	for _ = 1, typed_sounds.MOST_AT_ONCE + 3 do keys.press_key("KeyA") keys.release_key("KeyA") end
	eq(#played, typed_sounds.MOST_AT_ONCE + 3)
	eq(table.concat(stopped, " "), "1 2 3")
end

return T
