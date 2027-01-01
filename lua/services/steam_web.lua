-- From steam-web.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: GetOwnedGames_arguments = { key = String, steamid = String, include_appinfo = Optional(Boolean), include_played_free_games = Optional(Boolean) }
--: GetOwnedGames_result_response_games_item = { appid = Number, name = Optional(String), playtime_forever = Optional(Number), rtime_last_played = Optional(Number) }
--: GetOwnedGames_result_response = { game_count = Optional(Number), games = Optional(List(GetOwnedGames_result_response_games_item)) }
--: GetOwnedGames_result = { response = GetOwnedGames_result_response }

function M.is_not_null(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	return value ~= nil and not (type(value) == "table" and value.discriminator == "null")
end
function M.json_from_any(value)
	--: is(value, Json)
	--: returns(Json)
	return value
end
function M.any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Json))
	return value
end
function M.json_from_text(value)
	--: is(value, String)
	--: returns(Json)
	return value
end
M.text_from_json = schema.text_from_json
function M.json_from_number(value)
	--: is(value, Number)
	--: returns(Json)
	return value
end
M.number_from_json = schema.number_from_json
function M.json_from_boolean(value)
	--: is(value, Boolean)
	--: returns(Json)
	return value
end
function M.boolean_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Boolean))
	if type(value) == "boolean" then return value end
	return nil
end

function M.json_from_GetOwnedGames_result_response_games_item(value)
	--: is(value, GetOwnedGames_result_response_games_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.appid = M.json_from_number(value.appid)
	local value_2 = value.name
	if value_2 ~= nil then fields.name = M.json_from_text(value_2) end
	local value_3 = value.playtime_forever
	if value_3 ~= nil then fields.playtime_forever = M.json_from_number(value_3) end
	local value_4 = value.rtime_last_played
	if value_4 ~= nil then fields.rtime_last_played = M.json_from_number(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.GetOwnedGames_result_response_games_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetOwnedGames_result_response_games_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.appid)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.name)
	if value_2 == nil and M.is_not_null(fields.name) then return nil end
	local value_3 = M.number_from_json(fields.playtime_forever)
	if value_3 == nil and M.is_not_null(fields.playtime_forever) then return nil end
	local value_4 = M.number_from_json(fields.rtime_last_played)
	if value_4 == nil and M.is_not_null(fields.rtime_last_played) then return nil end
	return { appid = value_1, name = value_2, playtime_forever = value_3, rtime_last_played = value_4 }
end

function M.json_from_List_of_GetOwnedGames_result_response_games_item(value)
	--: is(value, List(GetOwnedGames_result_response_games_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_GetOwnedGames_result_response_games_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_GetOwnedGames_result_response_games_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(GetOwnedGames_result_response_games_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(GetOwnedGames_result_response_games_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.GetOwnedGames_result_response_games_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_GetOwnedGames_result_response(value)
	--: is(value, GetOwnedGames_result_response)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.game_count
	if value_1 ~= nil then fields.game_count = M.json_from_number(value_1) end
	local value_2 = value.games
	if value_2 ~= nil then fields.games = M.json_from_List_of_GetOwnedGames_result_response_games_item(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.GetOwnedGames_result_response_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetOwnedGames_result_response))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.game_count)
	if value_1 == nil and M.is_not_null(fields.game_count) then return nil end
	local value_2 = M.List_of_GetOwnedGames_result_response_games_item_from_json(fields.games)
	if value_2 == nil and M.is_not_null(fields.games) then return nil end
	return { game_count = value_1, games = value_2 }
end

function M.json_from_GetOwnedGames_result(value)
	--: is(value, GetOwnedGames_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.response = M.json_from_GetOwnedGames_result_response(value.response)
	return { discriminator = "object", fields = fields }
end
function M.GetOwnedGames_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetOwnedGames_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.GetOwnedGames_result_response_from_json(fields.response)
	if value_1 == nil then return nil end
	return { response = value_1 }
end

function M.getOwnedGames(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetOwnedGames_arguments)
	--: is(callback, Function({ Optional(GetOwnedGames_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.key = M.json_from_text(arguments.key)
	argument_fields.steamid = M.json_from_text(arguments.steamid)
	local value_3 = arguments.include_appinfo
	if value_3 ~= nil then argument_fields.include_appinfo = M.json_from_boolean(value_3) end
	local value_4 = arguments.include_played_free_games
	if value_4 ~= nil then argument_fields.include_played_free_games = M.json_from_boolean(value_4) end
	return connection.call("getOwnedGames", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetOwnedGames_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
