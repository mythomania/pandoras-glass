-- Mods of games that store in a text file which mods are on. Turning a mod on or off only changes its entry in that file.
local folders = require("folders.folder")
local games = require("games.game")
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local shared_text_file = require("folders.shared_text_file")

local M = {}

-- The entry of a mod in the file. start_position, end_position: The positions of its first and last byte in the file's text.
--: ParsedMod = { name = String, description = String, is_on = Boolean, start_position = Number, end_position = Number }
-- set_state_in_text(mod_text, is_on): Returns the text of a mod's entry with the new state.
--: ModListFormat = { parse_mods = Function({ String }, { List(ParsedMod) }), set_state_in_text = Function({ String, Boolean }, { String }) }
--: ListMods = Function({ results.ResultCallback(List(games.Mod)) }, { results.Operation })

local function create_mod_lister(folder, file_name, format)
	--: is(folder, folders.Folder)
	--: is(file_name, String)
	--: is(format, ModListFormat)
	--: returns(ListMods)
	local mod_list_file = shared_text_file.open(folder, file_name)
	local create_mod
	local function create_state_setter(parsed_mod, mod_text, is_on)
		--: is(parsed_mod, ParsedMod)
		--: is(mod_text, String)
		--: is(is_on, Boolean)
		--: returns(Function({ results.ResultCallback(games.Mod) }, { results.Operation }))
		return function(callback)
			--: is(callback, results.ResultCallback(games.Mod))
			local new_mod_text = format.set_state_in_text(mod_text, is_on)
			return mod_list_file.edit_text(function(file_text)
				for _, current_mod in ipairs(format.parse_mods(file_text)) do
					if current_mod.name == parsed_mod.name and file_text:sub(current_mod.start_position, current_mod.end_position) == mod_text then return file_text:sub(1, current_mod.start_position - 1) .. new_mod_text .. file_text:sub(current_mod.end_position + 1), nil end
				end
				return nil, "the file has changed since it was loaded"
			end, function(result)
				if result.discriminator ~= "done" then return callback(result) end
				callback(results.success(create_mod({ name = parsed_mod.name, description = parsed_mod.description, is_on = is_on, start_position = 0, end_position = 0 }, new_mod_text)))
			end)
		end
	end
	create_mod = function(parsed_mod, mod_text)
		--: is(parsed_mod, ParsedMod)
		--: is(mod_text, String)
		--: returns(games.Mod)
		return { name = parsed_mod.name, description = parsed_mod.description, is_on = parsed_mod.is_on, turn_on = create_state_setter(parsed_mod, mod_text, true), turn_off = create_state_setter(parsed_mod, mod_text, false) }
	end
	return function(callback)
		--: is(callback, results.ResultCallback(List(games.Mod)))
		return mod_list_file.read(function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local mods = {}
			--: is(mods, List(games.Mod))
			for i, parsed_mod in ipairs(format.parse_mods(result.value)) do mods[i] = create_mod(parsed_mod, result.value:sub(parsed_mod.start_position, parsed_mod.end_position)) end
			callback(results.success(mods))
		end)
	end
end

local RPG_MAKER_FORMAT = { parse_mods = function(text)
	local parsed_mods = {}
	--: is(parsed_mods, List(ParsedMod))
	-- The RPG Maker editor writes each plugin as a JSON object on a line of its own.
	for start_position, line, next_position in text:gmatch("()({[^\r\n]*})()") do
		local json_value = json.parse(line)
		local plugin_fields = json_value ~= nil and schema.fields_from_json(json_value) or nil
		if plugin_fields then
			local name, description = plugin_fields.name, plugin_fields.description
			if type(name) == "string" then parsed_mods[#parsed_mods + 1] = { name = name, description = type(description) == "string" and description or "", is_on = plugin_fields.status == true, start_position = start_position, end_position = next_position - 1 } end
		end
	end
	return parsed_mods
end, set_state_in_text = function(text, is_on) return (text:gsub('("status"%s*:%s*)%a+', "%1" .. tostring(is_on), 1)) end }
--: is(RPG_MAKER_FORMAT, ModListFormat)
local BETHESDA_FORMAT = { parse_mods = function(text)
	local parsed_mods = {}
	--: is(parsed_mods, List(ParsedMod))
	for start_position, line, next_position in text:gmatch("()([^\r\n]+)()") do
		local enabled_mark, name = line:match("^(%*?)([^#*].*)$")
		if enabled_mark and name then parsed_mods[#parsed_mods + 1] = { name = name, description = "", is_on = enabled_mark == "*", start_position = start_position, end_position = next_position - 1 } end
	end
	return parsed_mods
end, set_state_in_text = function(text, is_on) return (is_on and "*" or "") .. text:gsub("^%*", "") end }
--: is(BETHESDA_FORMAT, ModListFormat)

-- Returns LibraryEntry.list_mods for a game made with RPG Maker MV or MZ. js_folder: The game's folder "js", which contains plugins.js.
function M.create_rpg_maker_mod_lister(js_folder)
	--: is(js_folder, folders.Folder)
	--: returns(ListMods)
	return create_mod_lister(js_folder, "plugins.js", RPG_MAKER_FORMAT)
end
-- Returns LibraryEntry.list_mods for a plugins.txt as in Skyrim Special Edition and Fallout 4, which has a mod on each line, with "*"
-- before it if it's on.
function M.create_bethesda_mod_lister(folder, file_name)
	--: is(folder, folders.Folder); is(file_name, String)
	--: returns(ListMods)
	return create_mod_lister(folder, file_name, BETHESDA_FORMAT)
end

return M
