-- The names that items, edits and boards have where they're saved and on the clipboard. They stay as they are when the fields of boards.board get other names, so what people have saved stays readable, and
-- another version of the program can read what this one copies.
--
--   saved_board.write_text(json) -> the text of what boards.board_codec made, with the saved names
--   saved_board.to_saved(json) -> the same as Json
--   saved_board.from_saved(json) -> what boards.board_codec reads
local json = require("web.json")

local M = {}

--: local Json = json.Json

-- By the name in boards.board. No name is there twice, and none of either side is another field of a board.
local SAVED_NAMES = {
	rectangle = "place", style = "look", content = "what", metadata = "belongs", above_item_id = "above", relative_points = "points", subpath = "part", source_end = "from", target_end = "to",
	connected_item_id = "thing", supported_features = "holds", discriminator = "is",
} --: is(SAVED_NAMES, Map(String, String))
local NAMES = {} --: is(NAMES, Map(String, String))
for name, saved in pairs(SAVED_NAMES) do NAMES[saved] = name end

local function renamed(value, names)
	--: is(value, Json); is(names, Map(String, String))
	--: returns(Json)
	if type(value) ~= "table" then return value end
	if value.discriminator == "list" then
		local items = {} --: is(items, List(Json))
		for i, one in ipairs(value.items) do items[i] = renamed(one, names) end
		return { discriminator = "list", items = items }
	elseif value.discriminator == "object" then
		local fields = {} --: is(fields, Map(String, Json))
		for name, one in pairs(value.fields) do fields[names[name] or name] = renamed(one, names) end
		return { discriminator = "object", fields = fields }
	end
	return value
end

function M.to_saved(value)
	--: is(value, Json)
	--: returns(Json)
	return renamed(value, SAVED_NAMES)
end

function M.from_saved(value)
	--: is(value, Json)
	--: returns(Json)
	return renamed(value, NAMES)
end

function M.write_text(value)
	--: is(value, Json)
	--: returns(String)
	return json.serialize_surrogateescape(renamed(value, SAVED_NAMES))
end

return M
