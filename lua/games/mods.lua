-- Mods of games that say in a file which are on. Turning one on or off changes nothing but that in the file.
--
--   mods.rpg_maker(js) -> list_mods, as in game.Entry. js: the folder "js" of a game made with RPG Maker MV or MZ, with plugins.js in it
--   mods.bethesda(folder, name) -> list_mods. For plugins.txt as Skyrim Special Edition and Fallout 4 have it: a line for each, with "*" before it if it's on
local folders = require("folders.folder")
local games = require("games.game")
local json = require("web.json")
local results = require("results")
local schema = require("net.schema")
local shared_text_file = require("folders.shared_text_file")

local M = {}

-- What a form of file says of one: from_byte, to_byte: where in the file it is
--: ParsedMod = { name = String, description = String, is_on = Boolean, start_position = Number, end_position = Number }
-- write(text, is_on): the same piece of the file, on or off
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
			return mod_list_file.change(function(file_text)
				for _, current_mod in ipairs(format.parse_mods(file_text)) do
					if current_mod.name == parsed_mod.name and file_text:sub(current_mod.start_position, current_mod.end_position) == mod_text then return file_text:sub(1, current_mod.start_position - 1) .. new_mod_text .. file_text:sub(current_mod.end_position + 1), nil end
				end
				return nil, "it has changed since it was loaded"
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
	-- One on each line, as the editor writes it.
	for start_position, line, next_position in text:gmatch("()({[^\r\n]*})()") do
		local json_value = json.read(line)
		local plugin_fields = json_value ~= nil and schema.fields(json_value) or nil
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

function M.create_rpg_maker_mod_lister(js_folder)
	--: is(js_folder, folders.Folder)
	--: returns(ListMods)
	return create_mod_lister(js_folder, "plugins.js", RPG_MAKER_FORMAT)
end
function M.create_bethesda_mod_lister(folder, file_name)
	--: is(folder, folders.Folder); is(file_name, String)
	--: returns(ListMods)
	return create_mod_lister(folder, file_name, BETHESDA_FORMAT)
end

return M
