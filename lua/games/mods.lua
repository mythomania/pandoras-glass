-- Mods of games that say in a file which are on. Turning one on or off changes nothing but that in the file.
--
--   mods.rpg_maker(js) -> list_mods, as in game.Entry. js: the folder "js" of a game made with RPG Maker MV or MZ, with plugins.js in it
--   mods.bethesda(folder, name) -> list_mods. For plugins.txt as Skyrim Special Edition and Fallout 4 have it: a line for each, with "*" before it if it's on
local folders = require("folders.folder")
local games = require("games.game")
local json = require("web.json")
local results = require("results")
local schema = require("net.schema")
local text_file = require("folders.shared_text_file")

local M = {}

-- What a form of file says of one: from_byte, to_byte: where in the file it is
--: Found = { name = String, description = String, is_on = Boolean, from_byte = Number, to_byte = Number }
-- write(text, is_on): the same piece of the file, on or off
--: Form = { read = Function({ String }, { List(Found) }), write = Function({ String, Boolean }, { String }) }
--: ListMods = Function({ results.ResultCallback(List(games.Mod)) }, { results.Operation })

local function listing(folder, name, form)
	--: is(folder, folders.Folder)
	--: is(name, String)
	--: is(form, Form)
	--: returns(ListMods)
	local file = text_file.open(folder, name)
	local make
	local function set(found, before, is_on)
		--: is(found, Found)
		--: is(before, String)
		--: is(is_on, Boolean)
		--: returns(Function({ results.ResultCallback(games.Mod) }, { results.Operation }))
		return function(told)
			--: is(told, results.ResultCallback(games.Mod))
			local new = form.write(before, is_on)
			return file.change(function(text)
				for _, one in ipairs(form.read(text)) do
					if one.name == found.name and text:sub(one.from_byte, one.to_byte) == before then return text:sub(1, one.from_byte - 1) .. new .. text:sub(one.to_byte + 1), nil end
				end
				return nil, "it has changed since it was loaded"
			end, function(result)
				if result.discriminator ~= "done" then return told(result) end
				told(results.success(make({ name = found.name, description = found.description, is_on = is_on, from_byte = 0, to_byte = 0 }, new)))
			end)
		end
	end
	make = function(found, text)
		--: is(found, Found)
		--: is(text, String)
		--: returns(games.Mod)
		return { name = found.name, description = found.description, is_on = found.is_on, turn_on = set(found, text, true), turn_off = set(found, text, false) }
	end
	return function(told)
		--: is(told, results.ResultCallback(List(games.Mod)))
		return file.read(function(result)
			if result.discriminator ~= "done" then return told(result) end
			local all = {}
			--: is(all, List(games.Mod))
			for i, one in ipairs(form.read(result.value)) do all[i] = make(one, result.value:sub(one.from_byte, one.to_byte)) end
			told(results.success(all))
		end)
	end
end

local RPG_MAKER = { read = function(text)
	local all = {}
	--: is(all, List(Found))
	-- One on each line, as the editor writes it.
	for from, line, to in text:gmatch("()({[^\r\n]*})()") do
		local value = json.read(line)
		local own = value ~= nil and schema.fields(value) or nil
		if own then
			local name, description = own.name, own.description
			if type(name) == "string" then all[#all + 1] = { name = name, description = type(description) == "string" and description or "", is_on = own.status == true, from_byte = from, to_byte = to - 1 } end
		end
	end
	return all
end, write = function(text, is_on) return (text:gsub('("status"%s*:%s*)%a+', "%1" .. tostring(is_on), 1)) end }
--: is(RPG_MAKER, Form)
local BETHESDA = { read = function(text)
	local all = {}
	--: is(all, List(Found))
	for from, line, to in text:gmatch("()([^\r\n]+)()") do
		local mark, name = line:match("^(%*?)([^#*].*)$")
		if mark and name then all[#all + 1] = { name = name, description = "", is_on = mark == "*", from_byte = from, to_byte = to - 1 } end
	end
	return all
end, write = function(text, is_on) return (is_on and "*" or "") .. text:gsub("^%*", "") end }
--: is(BETHESDA, Form)

function M.rpg_maker(js)
	--: is(js, folders.Folder)
	--: returns(ListMods)
	return listing(js, "plugins.js", RPG_MAKER)
end
function M.bethesda(folder, name)
	--: is(folder, folders.Folder); is(name, String)
	--: returns(ListMods)
	return listing(folder, name, BETHESDA)
end

return M
