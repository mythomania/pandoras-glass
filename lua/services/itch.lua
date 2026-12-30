-- From itch.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: GetGame_takes = { id = Number }
--: Game_sale = { rate = Optional(Number) }
--: Game_user = { display_name = Optional(String), username = Optional(String) }
--: Game = { can_be_bought = Optional(Boolean), classification = Optional(String), cover_url = Optional(String), id = Number, min_price = Optional(Number), published_at = Optional(String), sale = Optional(Game_sale), short_text = Optional(String), title = String, url = String, user = Optional(Game_user) }
--: GetGame_gives = { game = Game }
--: SearchGames_takes = { query = String, page = Optional(Number) }
--: SearchGames_gives = { games = List(Game), page = Optional(Number), per_page = Optional(Number) }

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

function M.write_Game_sale(value)
	--: is(value, Game_sale)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.rate
	if v1 ~= nil then fields.rate = M.write_number(v1) end
	return { discriminator = "object", fields = fields }
end
function M.read_Game_sale(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Game_sale))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.rate)
	if v1 == nil and M.is_something(fields.rate) then return nil end
	return { rate = v1 }
end

function M.write_Game_user(value)
	--: is(value, Game_user)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.display_name
	if v1 ~= nil then fields.display_name = M.write_text(v1) end
	local v2 = value.username
	if v2 ~= nil then fields.username = M.write_text(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_Game_user(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Game_user))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.display_name)
	if v1 == nil and M.is_something(fields.display_name) then return nil end
	local v2 = M.read_text(fields.username)
	if v2 == nil and M.is_something(fields.username) then return nil end
	return { display_name = v1, username = v2 }
end

function M.write_Game(value)
	--: is(value, Game)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.can_be_bought
	if v1 ~= nil then fields.can_be_bought = M.write_boolean(v1) end
	local v2 = value.classification
	if v2 ~= nil then fields.classification = M.write_text(v2) end
	local v3 = value.cover_url
	if v3 ~= nil then fields.cover_url = M.write_text(v3) end
	fields.id = M.write_number(value.id)
	local v5 = value.min_price
	if v5 ~= nil then fields.min_price = M.write_number(v5) end
	local v6 = value.published_at
	if v6 ~= nil then fields.published_at = M.write_text(v6) end
	local v7 = value.sale
	if v7 ~= nil then fields.sale = M.write_Game_sale(v7) end
	local v8 = value.short_text
	if v8 ~= nil then fields.short_text = M.write_text(v8) end
	fields.title = M.write_text(value.title)
	fields.url = M.write_text(value.url)
	local v11 = value.user
	if v11 ~= nil then fields.user = M.write_Game_user(v11) end
	return { discriminator = "object", fields = fields }
end
function M.read_Game(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Game))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.can_be_bought)
	if v1 == nil and M.is_something(fields.can_be_bought) then return nil end
	local v2 = M.read_text(fields.classification)
	if v2 == nil and M.is_something(fields.classification) then return nil end
	local v3 = M.read_text(fields.cover_url)
	if v3 == nil and M.is_something(fields.cover_url) then return nil end
	local v4 = M.read_number(fields.id)
	if v4 == nil then return nil end
	local v5 = M.read_number(fields.min_price)
	if v5 == nil and M.is_something(fields.min_price) then return nil end
	local v6 = M.read_text(fields.published_at)
	if v6 == nil and M.is_something(fields.published_at) then return nil end
	local v7 = M.read_Game_sale(fields.sale)
	if v7 == nil and M.is_something(fields.sale) then return nil end
	local v8 = M.read_text(fields.short_text)
	if v8 == nil and M.is_something(fields.short_text) then return nil end
	local v9 = M.read_text(fields.title)
	if v9 == nil then return nil end
	local v10 = M.read_text(fields.url)
	if v10 == nil then return nil end
	local v11 = M.read_Game_user(fields.user)
	if v11 == nil and M.is_something(fields.user) then return nil end
	return { can_be_bought = v1, classification = v2, cover_url = v3, id = v4, min_price = v5, published_at = v6, sale = v7, short_text = v8, title = v9, url = v10, user = v11 }
end

function M.write_GetGame_gives(value)
	--: is(value, GetGame_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.game = M.write_Game(value.game)
	return { discriminator = "object", fields = fields }
end
function M.read_GetGame_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetGame_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Game(fields.game)
	if v1 == nil then return nil end
	return { game = v1 }
end

function M.write_List_of_Game(value)
	--: is(value, List(Game))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Game(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Game(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Game)))
	local items, own = schema.items(value), {}
	--: is(own, List(Game))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Game(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_SearchGames_gives(value)
	--: is(value, SearchGames_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.games = M.write_List_of_Game(value.games)
	local v2 = value.page
	if v2 ~= nil then fields.page = M.write_number(v2) end
	local v3 = value.per_page
	if v3 ~= nil then fields.per_page = M.write_number(v3) end
	return { discriminator = "object", fields = fields }
end
function M.read_SearchGames_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SearchGames_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Game(fields.games)
	if v1 == nil then return nil end
	local v2 = M.read_number(fields.page)
	if v2 == nil and M.is_something(fields.page) then return nil end
	local v3 = M.read_number(fields.per_page)
	if v3 == nil and M.is_something(fields.per_page) then return nil end
	return { games = v1, page = v2, per_page = v3 }
end

function M.getGame(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetGame_takes)
	--: is(done, Function({ Optional(GetGame_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.id = M.write_number(arguments.id)
	return connection.call("getGame", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_GetGame_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.searchGames(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, SearchGames_takes)
	--: is(done, Function({ Optional(SearchGames_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.query = M.write_text(arguments.query)
	local v2 = arguments.page
	if v2 ~= nil then own.page = M.write_number(v2) end
	return connection.call("searchGames", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_SearchGames_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

return M
