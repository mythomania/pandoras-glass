-- From steam-web.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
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
	--: returns(Boolean)
	return value ~= nil and not (type(value) == "table" and value.discriminator == "null")
end
function M.write_any(value)
	--: is(value, Json)
	--: returns(Json)
	return value
end
function M.read_any(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Json))
	return value
end
function M.write_text(value)
	--: is(value, String)
	--: returns(Json)
	return value
end
M.read_text = schema.text
function M.write_number(value)
	--: is(value, Number)
	--: returns(Json)
	return value
end
M.read_number = schema.number
function M.write_boolean(value)
	--: is(value, Boolean)
	--: returns(Json)
	return value
end
function M.read_boolean(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Boolean))
	if type(value) == "boolean" then return value end
	return nil
end

function M.write_GetOwnedGames_gives_response_games_item(value)
	--: is(value, GetOwnedGames_gives_response_games_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.appid = M.write_number(value.appid)
	local v2 = value.name
	if v2 ~= nil then fields.name = M.write_text(v2) end
	local v3 = value.playtime_forever
	if v3 ~= nil then fields.playtime_forever = M.write_number(v3) end
	local v4 = value.rtime_last_played
	if v4 ~= nil then fields.rtime_last_played = M.write_number(v4) end
	return { discriminator = "object", fields = fields }
end
function M.read_GetOwnedGames_gives_response_games_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetOwnedGames_gives_response_games_item))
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

function M.write_List_of_GetOwnedGames_gives_response_games_item(value)
	--: is(value, List(GetOwnedGames_gives_response_games_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_GetOwnedGames_gives_response_games_item(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_GetOwnedGames_gives_response_games_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(GetOwnedGames_gives_response_games_item)))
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

function M.write_GetOwnedGames_gives_response(value)
	--: is(value, GetOwnedGames_gives_response)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.game_count
	if v1 ~= nil then fields.game_count = M.write_number(v1) end
	local v2 = value.games
	if v2 ~= nil then fields.games = M.write_List_of_GetOwnedGames_gives_response_games_item(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_GetOwnedGames_gives_response(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetOwnedGames_gives_response))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.game_count)
	if v1 == nil and M.is_something(fields.game_count) then return nil end
	local v2 = M.read_List_of_GetOwnedGames_gives_response_games_item(fields.games)
	if v2 == nil and M.is_something(fields.games) then return nil end
	return { game_count = v1, games = v2 }
end

function M.write_GetOwnedGames_gives(value)
	--: is(value, GetOwnedGames_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.response = M.write_GetOwnedGames_gives_response(value.response)
	return { discriminator = "object", fields = fields }
end
function M.read_GetOwnedGames_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetOwnedGames_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_GetOwnedGames_gives_response(fields.response)
	if v1 == nil then return nil end
	return { response = v1 }
end

function M.getOwnedGames(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetOwnedGames_takes)
	--: is(done, Function({ Optional(GetOwnedGames_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.key = M.write_text(arguments.key)
	own.steamid = M.write_text(arguments.steamid)
	local v3 = arguments.include_appinfo
	if v3 ~= nil then own.include_appinfo = M.write_boolean(v3) end
	local v4 = arguments.include_played_free_games
	if v4 ~= nil then own.include_played_free_games = M.write_boolean(v4) end
	return connection.call("getOwnedGames", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_GetOwnedGames_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

return M
