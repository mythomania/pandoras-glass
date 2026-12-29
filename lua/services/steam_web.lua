-- From steam-web.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: GetOwnedGames_takes = { key = String, steamid = String, include_appinfo = Optional(Boolean), include_played_free_games = Optional(Boolean) }
--: GetOwnedGames_gives_response_games_item = { appid = Number, name = Optional(String), playtime_forever = Optional(Number), rtime_last_played = Optional(Number) }
--: GetOwnedGames_gives_response = { game_count = Optional(Number), games = Optional(List(GetOwnedGames_gives_response_games_item)) }
--: GetOwnedGames_gives = { response = GetOwnedGames_gives_response }

function M.is_something(value)
	--: is(value, Optional(Json))
	return value ~= nil and not (type(value) == "table" and value.is == "null")
end
function M.write_any(value)
	--: is(value, Json)
	return value
end
--: is_function(M.write_any, { Json }, { Json })
function M.read_any(value)
	--: is(value, Optional(Json))
	return value
end
--: is_function(M.read_any, { Optional(Json) }, { Optional(Json) })
function M.write_text(value)
	--: is(value, String)
	return value
end
--: is_function(M.write_text, { String }, { Json })
M.read_text = schema.text
function M.write_number(value)
	--: is(value, Number)
	return value
end
--: is_function(M.write_number, { Number }, { Json })
M.read_number = schema.number
function M.write_boolean(value)
	--: is(value, Boolean)
	return value
end
--: is_function(M.write_boolean, { Boolean }, { Json })
function M.read_boolean(value)
	--: is(value, Optional(Json))
	if type(value) == "boolean" then return value end
	return nil
end
--: is_function(M.read_boolean, { Optional(Json) }, { Optional(Boolean) })

function M.write_GetOwnedGames_gives_response_games_item(value)
	--: is(value, GetOwnedGames_gives_response_games_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.appid = M.write_number(value.appid)
	local v2 = value.name
	if v2 ~= nil then fields.name = M.write_text(v2) end
	local v3 = value.playtime_forever
	if v3 ~= nil then fields.playtime_forever = M.write_number(v3) end
	local v4 = value.rtime_last_played
	if v4 ~= nil then fields.rtime_last_played = M.write_number(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetOwnedGames_gives_response_games_item, { GetOwnedGames_gives_response_games_item }, { Json })
function M.read_GetOwnedGames_gives_response_games_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.appid)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.name)
	if v2 == nil and M.is_something(fields.name) then return nil end
	local v3 = M.read_number(fields.playtime_forever)
	if v3 == nil and M.is_something(fields.playtime_forever) then return nil end
	local v4 = M.read_number(fields.rtime_last_played)
	if v4 == nil and M.is_something(fields.rtime_last_played) then return nil end
	return { appid = v1, name = v2, playtime_forever = v3, rtime_last_played = v4 }
end
--: is_function(M.read_GetOwnedGames_gives_response_games_item, { Optional(Json) }, { Optional(GetOwnedGames_gives_response_games_item) })

function M.write_List_of_GetOwnedGames_gives_response_games_item(value)
	--: is(value, List(GetOwnedGames_gives_response_games_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_GetOwnedGames_gives_response_games_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_GetOwnedGames_gives_response_games_item, { List(GetOwnedGames_gives_response_games_item) }, { Json })
function M.read_List_of_GetOwnedGames_gives_response_games_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(GetOwnedGames_gives_response_games_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_GetOwnedGames_gives_response_games_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_GetOwnedGames_gives_response_games_item, { Optional(Json) }, { Optional(List(GetOwnedGames_gives_response_games_item)) })

function M.write_GetOwnedGames_gives_response(value)
	--: is(value, GetOwnedGames_gives_response)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.game_count
	if v1 ~= nil then fields.game_count = M.write_number(v1) end
	local v2 = value.games
	if v2 ~= nil then fields.games = M.write_List_of_GetOwnedGames_gives_response_games_item(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetOwnedGames_gives_response, { GetOwnedGames_gives_response }, { Json })
function M.read_GetOwnedGames_gives_response(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.game_count)
	if v1 == nil and M.is_something(fields.game_count) then return nil end
	local v2 = M.read_List_of_GetOwnedGames_gives_response_games_item(fields.games)
	if v2 == nil and M.is_something(fields.games) then return nil end
	return { game_count = v1, games = v2 }
end
--: is_function(M.read_GetOwnedGames_gives_response, { Optional(Json) }, { Optional(GetOwnedGames_gives_response) })

function M.write_GetOwnedGames_gives(value)
	--: is(value, GetOwnedGames_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.response = M.write_GetOwnedGames_gives_response(value.response)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetOwnedGames_gives, { GetOwnedGames_gives }, { Json })
function M.read_GetOwnedGames_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_GetOwnedGames_gives_response(fields.response)
	if v1 == nil then return nil end
	return { response = v1 }
end
--: is_function(M.read_GetOwnedGames_gives, { Optional(Json) }, { Optional(GetOwnedGames_gives) })

function M.getOwnedGames(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetOwnedGames_takes)
	--: is(done, Function({ Optional(GetOwnedGames_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.key = M.write_text(arguments.key)
	own.steamid = M.write_text(arguments.steamid)
	local v3 = arguments.include_appinfo
	if v3 ~= nil then own.include_appinfo = M.write_boolean(v3) end
	local v4 = arguments.include_played_free_games
	if v4 ~= nil then own.include_played_free_games = M.write_boolean(v4) end
	return connection.call("getOwnedGames", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_GetOwnedGames_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.getOwnedGames, { services.Connection, GetOwnedGames_takes, Function({ Optional(GetOwnedGames_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
