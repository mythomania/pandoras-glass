-- What the config.json of a sound pack for Mechvibes says, in either of its two formats. A pack comes from a stranger: whatever isn't as it should be is said in `pack_faults`, and the rest still counts.
--
--   mechvibes_pack.may_be_pack(text) -> whether this is worth reading as one. Cheap, as each folder with a config.json is asked
--   mechvibes_pack.read(text) -> a KeySoundPack; or nil and why it can't be used; or nil alone if it's the config.json of something else
--   mechvibes_pack.path_names(path) -> the names that lead to a file in the pack, or nil if the path isn't one inside it
--   mechvibes_pack.MOST_BYTES: a longer config.json is none of a pack
--
--   KeySoundPack:
--     format_number: 1 or 2. pack_title, pack_author, pack_about, pack_version, icon_path: as it says; nil: it doesn't
--     recommended_volume: from 0 to 2. varies_pitch: it asks for a slightly different pitch each time
--     sounds_of_keys: by the code_name of a key_places.KeyPlace. pack_faults: a sentence each
--   KeyTakes: sound_path: the file. key_takes: the recordings, of which each press plays one
--   KeyTake: press_span, release_span: what is heard when the key goes down and when it's let go; nil: nothing then
--   SoundSpan: begins_ms, ends_at_ms, in the file; ends_at_ms nil: up to its end
--
-- Sources, all in https://github.com/hainguyents13/mechvibes at a39e0b8a (MIT); docs/key_sounds.md has what they say:
--   the second format: docs/soundpack-config-v2.md, src/state/soundpack.rs, src/utils/soundpack_validator.rs; what is played of it: src/libs/audio/key_playback.rs, soundpack_loader.rs
--   the first: convert_v1_to_v2 in src/utils/config_converter.rs, as nothing there describes it
local json = require("web.json")
local key_places = require("key_sounds.key_places")

local M = {}

--: local Json = json.Json
--: SoundSpan = {
--:   begins_ms = Number,
--:   ends_at_ms = Optional(Number),
--: }
--: KeyTake = {
--:   press_span = Optional(SoundSpan),
--:   release_span = Optional(SoundSpan),
--: }
--: KeyTakes = {
--:   sound_path = String,
--:   key_takes = List(KeyTake),
--: }
--: KeySoundPack = {
--:   format_number = Number,
--:   pack_title = Optional(String),
--:   pack_author = Optional(String),
--:   pack_about = Optional(String),
--:   pack_version = Optional(String),
--:   icon_path = Optional(String),
--:   recommended_volume = Number,
--:   varies_pitch = Boolean,
--:   sounds_of_keys = Map(String, KeyTakes),
--:   pack_faults = List(String),
--: }
-- The keys with one fault, as they are named in the file.
--: FaultyKeys = {
--:   fault_text = String,
--:   blamed_keys = List(String),
--: }

-- As soundpack_validator.rs has it (MAX_CONFIG_BYTES).
M.MOST_BYTES = 2 ^ 20
-- Bytes of a text that is shown, and of one that has to fit into a line; recordings of one key; keys that are named in one sentence.
local LONGEST, LONGEST_IN_LINE, MOST_TAKES, MOST_NAMED = 300, 80, 32, 4
local WHOLE = { begins_ms = 0, ends_at_ms = nil } --: is(WHOLE, SoundSpan)
local PLAYS_WHOLE = { press_span = WHOLE, release_span = nil } --: is(PLAYS_WHOLE, KeyTake)

local function fields_of(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Json)))
	return type(value) == "table" and value.is == "object" and value.fields or nil
end
local function items_of(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Json)))
	return type(value) == "table" and value.is == "list" and value.items or nil
end
local function text_of(value, most_bytes)
	--: is(value, Optional(Json)); is(most_bytes, Number)
	--: returns(Optional(String))
	if type(value) ~= "string" then return nil end
	local line = value:gsub("%c+", " "):match("^%s*(.-)%s*$") or ""
	if line == "" then return nil end
	if #line <= most_bytes then return line end
	-- Not within a character: the bytes after its first are 0x80 to 0xBF.
	local ends = most_bytes
	while ends > 0 and line:find("^[\128-\191]", ends + 1) do ends = ends - 1 end
	return line:sub(1, ends) .. "…"
end
local function path_of(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value:find("%S") and value or nil
end

function M.path_names(path)
	--: is(path, String)
	--: returns(Optional(List(String)))
	local names = {} --: is(names, List(String))
	if path:find("^/") or path:find("[%z\\]") or path:find("^%a:") then return nil end
	for name in path:gmatch("[^/]+") do
		if name == ".." then return nil end
		if name ~= "." then names[#names + 1] = name end
	end
	return names[1] and names or nil
end

-- In both formats the names of these fields are together in no other file that is known here.
function M.may_be_pack(text)
	--: is(text, String)
	--: returns(Boolean)
	if #text > M.MOST_BYTES then return false end
	local function has(name)
		--: is(name, String)
		--: returns(Boolean)
		return text:find('"' .. name .. '"', 1, true) ~= nil
	end
	return has("defines") and (has("sound") or has("key_define_type")) or (has("definitions") or has("defs")) and (has("timing") or has("definition_method"))
end

function M.read(text)
	--: is(text, String)
	--: returns(Optional(KeySoundPack), Optional(String))
	if not M.may_be_pack(text) then return nil end
	if not json.is_utf8(text) then return nil, "config.json isn't UTF-8" end
	local parsed, why = json.read(text)
	if parsed == nil then return nil, "config.json can't be read: " .. (why or "it isn't JSON") end
	local fields = fields_of(parsed)
	if not fields then return nil end
	local defines, definitions = fields_of(fields.defines), fields_of(fields.definitions or fields.defs)
	local version = tonumber(type(fields.config_version) == "string" and fields.config_version:match("^%s*%+?(%d+)%s*$") or type(fields.config_version) == "number" and fields.config_version or nil)
	if version and version > 2 then return nil, "It's in format " .. version .. " of Mechvibes' packs, and only 1 and 2 are known here" end
	local is_first = defines ~= nil and version ~= 2 and definitions == nil
	if not is_first and not definitions then return nil end

	local faults, faulty, order = {}, {}, {} --: is(faults, List(String)); is(faulty, Map(String, FaultyKeys)); is(order, List(FaultyKeys))
	-- One sentence for all keys with the same fault.
	local function blame(key_name, fault_text)
		--: is(key_name, String); is(fault_text, String)
		--: returns()
		local one = faulty[fault_text]
		local blamed = one and one.blamed_keys or {} --: is(blamed, List(String))
		blamed[#blamed + 1] = text_of(key_name, LONGEST_IN_LINE) or "?"
		if one then return end
		local new = { fault_text = fault_text, blamed_keys = blamed } --: is(new, FaultyKeys)
		faulty[fault_text], order[#order + 1] = new, new
	end
	local sounds = {} --: is(sounds, Map(String, KeyTakes))
	local shared_path = path_of(is_first and fields.sound or fields.audio_file)
	local names = {} --: is(names, List(String))
	for name in pairs(is_first and defines or definitions or {}) do names[#names + 1] = name end
	table.sort(names)

	local function span_of(value, has_length)
		--: is(value, Json); is(has_length, Boolean)
		--: returns(Optional(SoundSpan))
		local pair = items_of(value)
		local from, second = pair and pair[1], pair and pair[2]
		if not pair or #pair < 2 or not has_length and #pair > 2 or type(from) ~= "number" or type(second) ~= "number" then return nil end
		local to = has_length and from + second or second
		if from < 0 or to <= from then return nil end
		return { begins_ms = from, ends_at_ms = to }
	end
	local function is_usable(key_name, path)
		--: is(key_name, String); is(path, Optional(String))
		--: returns(Boolean)
		if not path then blame(key_name, "no sound file is named") elseif not M.path_names(path) then blame(key_name, "the path of the sound file leads out of the pack") else return true end
		return false
	end

	if is_first then
		local is_multi = fields.key_define_type == "multi"
		-- Keys before the codes of the number pad without Num Lock, which stand for the same ones.
		table.sort(names, function(one, other)
			local a, b = tonumber(one) or 0, tonumber(other) or 0
			if a ~= b then return a < b end
			return #one < #other
		end)
		for _, name in ipairs(names) do
			local value = defines and defines[name]
			local number = name:find("^%d+$") and tonumber(name) or nil
			local place = number and key_places.by_hook_number[number]
			-- With a zero before it, it's what is heard when the key is let go.
			local is_release = #name > 1 and name:sub(1, 1) == "0"
			local is_silent = value == nil or value == "" or value == "null" or type(value) == "table" and value.is == "null"
			if is_silent then continue end
			if not place then
				blame(name, "no key with this number is known here")
				continue
			end
			local code_name = place.code_name
			local known = sounds[code_name]
			local path = is_multi and path_of(value) or not is_multi and shared_path or nil
			local span = is_multi and WHOLE or not is_multi and value ~= nil and span_of(value, true) or nil
			if not span then blame(name, "the times aren't a start and a length")
			elseif is_usable(name, path) and path then
				if is_release and is_multi then
					local take = known and known.key_takes[1]
					if take and known and known.sound_path == path then take.release_span = span elseif not known then sounds[code_name] = { sound_path = path, key_takes = { { press_span = nil, release_span = span } } } else blame(name, "the sound for letting go is in another file than the one for pressing, which isn't played here") end
				elseif not known then sounds[code_name] = { sound_path = path, key_takes = { { press_span = span, release_span = nil } } } end
			end
		end
	else
		local is_multi = fields.definition_method == "multi"
		local method = text_of(fields.definition_method, LONGEST_IN_LINE)
		if not is_multi and fields.definition_method ~= "single" then faults[#faults + 1] = method and "“" .. method .. "” isn't a definition_method that is known here. It's read as “single”." or "It doesn't say its definition_method. It's read as “single”." end
		local function take_of(value)
			--: is(value, Optional(Json))
			--: returns(Optional(KeyTake))
			local spans = items_of(value)
			if not spans or #spans < 1 or #spans > 2 then return nil end
			local first, second = spans[1], spans[2]
			local press, release = first and span_of(first, false), second and span_of(second, false) or nil
			if not press or second and not release then return nil end
			return { press_span = press, release_span = release }
		end
		for _, name in ipairs(names) do
			local value = definitions and definitions[name]
			local own = fields_of(value)
			local place = key_places.by_code[name]
			if not place then
				blame(name, "no key with this name is known here")
				continue
			end
			-- The validator also takes the times without an object around them.
			local timing = own and own.timing or not own and value or nil
			local path = is_multi and own and path_of(own.audio_file) or shared_path
			local spans, take = items_of(timing), take_of(timing)
			local plays_all = is_multi and own ~= nil and (own.timing == nil or spans ~= nil and #spans == 0)
			if plays_all then take = PLAYS_WHOLE end
			if not take then
				blame(name, spans and #spans > 2 and "there are more than two times, and Mechvibes plays none then" or "the times aren't pairs of a start and an end")
			elseif is_usable(name, path) and path then
				local takes = { take } --: is(takes, List(KeyTake))
				local variants = not is_multi and name:sub(1, 5) ~= "Mouse" and own and items_of(own.variants) or {}
				for i, variant in ipairs(variants) do
					local more = fields_of(variant)
					local other = more and take_of(more.timing)
					if #takes >= MOST_TAKES then
						blame(name, "there are more than " .. MOST_TAKES .. " recordings, and only so many are played here")
						break
					end
					if other then takes[#takes + 1] = other else blame(name, "a further recording has wrong times") end
					if i > 10 * MOST_TAKES then break end
				end
				sounds[name] = { sound_path = path, key_takes = takes }
			end
		end
	end

	for _, one in ipairs(order) do
		-- A key can have the same fault several times.
		local said, seen, count = {}, {}, 0 --: is(said, List(String)); is(seen, Set(String))
		for _, name in ipairs(one.blamed_keys) do
			if not seen[name] then
				seen[name], count = true, count + 1
				if count <= MOST_NAMED then said[#said + 1] = name end
			end
		end
		faults[#faults + 1] = table.concat(said, ", ") .. (count > MOST_NAMED and " and " .. count - MOST_NAMED .. " more" or "") .. ": " .. one.fault_text .. "."
	end
	if #names == 0 then faults[#faults + 1] = "It has no sounds for any key." end
	local title = text_of(fields.name, LONGEST_IN_LINE)
	if not title then faults[#faults + 1] = "It has no name, without which Mechvibes doesn't take it." end
	local options = fields_of(fields.options) or {} --: is(options, Map(String, Json))
	local volume = options.recommended_volume
	local pack = { format_number = is_first and 1 or 2, pack_title = title, pack_author = text_of(fields.author, LONGEST_IN_LINE) or text_of(fields.m_author, LONGEST_IN_LINE), pack_about = text_of(fields.description, LONGEST), pack_version = text_of(fields.version, LONGEST_IN_LINE), icon_path = path_of(fields.icon),
		recommended_volume = type(volume) == "number" and math.max(0, math.min(2, volume)) or 1, varies_pitch = options.random_pitch == true, sounds_of_keys = sounds, pack_faults = faults } --: is(pack, KeySoundPack)
	return pack
end

return M
