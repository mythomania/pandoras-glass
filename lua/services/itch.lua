-- From itch.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: GetGame_arguments = { id = Number }
--: Game_sale = { rate = Optional(Number) }
--: Game_user = { display_name = Optional(String), username = Optional(String) }
--: Game = { can_be_bought = Optional(Boolean), classification = Optional(String), cover_url = Optional(String), id = Number, min_price = Optional(Number), published_at = Optional(String), sale = Optional(Game_sale), short_text = Optional(String), title = String, url = String, user = Optional(Game_user) }
--: GetGame_result = { game = Game }
--: SearchGames_arguments = { query = String, page = Optional(Number) }
--: SearchGames_result = { games = List(Game), page = Optional(Number), per_page = Optional(Number) }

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

function M.json_from_Game_sale(value)
	--: is(value, Game_sale)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.rate
	if value_1 ~= nil then fields.rate = M.json_from_number(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Game_sale_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Game_sale))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.rate)
	if value_1 == nil and M.is_not_null(fields.rate) then return nil end
	return { rate = value_1 }
end

function M.json_from_Game_user(value)
	--: is(value, Game_user)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.display_name
	if value_1 ~= nil then fields.display_name = M.json_from_text(value_1) end
	local value_2 = value.username
	if value_2 ~= nil then fields.username = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Game_user_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Game_user))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.display_name)
	if value_1 == nil and M.is_not_null(fields.display_name) then return nil end
	local value_2 = M.text_from_json(fields.username)
	if value_2 == nil and M.is_not_null(fields.username) then return nil end
	return { display_name = value_1, username = value_2 }
end

function M.json_from_Game(value)
	--: is(value, Game)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.can_be_bought
	if value_1 ~= nil then fields.can_be_bought = M.json_from_boolean(value_1) end
	local value_2 = value.classification
	if value_2 ~= nil then fields.classification = M.json_from_text(value_2) end
	local value_3 = value.cover_url
	if value_3 ~= nil then fields.cover_url = M.json_from_text(value_3) end
	fields.id = M.json_from_number(value.id)
	local value_5 = value.min_price
	if value_5 ~= nil then fields.min_price = M.json_from_number(value_5) end
	local value_6 = value.published_at
	if value_6 ~= nil then fields.published_at = M.json_from_text(value_6) end
	local value_7 = value.sale
	if value_7 ~= nil then fields.sale = M.json_from_Game_sale(value_7) end
	local value_8 = value.short_text
	if value_8 ~= nil then fields.short_text = M.json_from_text(value_8) end
	fields.title = M.json_from_text(value.title)
	fields.url = M.json_from_text(value.url)
	local value_11 = value.user
	if value_11 ~= nil then fields.user = M.json_from_Game_user(value_11) end
	return { discriminator = "object", fields = fields }
end
function M.Game_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Game))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.can_be_bought)
	if value_1 == nil and M.is_not_null(fields.can_be_bought) then return nil end
	local value_2 = M.text_from_json(fields.classification)
	if value_2 == nil and M.is_not_null(fields.classification) then return nil end
	local value_3 = M.text_from_json(fields.cover_url)
	if value_3 == nil and M.is_not_null(fields.cover_url) then return nil end
	local value_4 = M.number_from_json(fields.id)
	if value_4 == nil then return nil end
	local value_5 = M.number_from_json(fields.min_price)
	if value_5 == nil and M.is_not_null(fields.min_price) then return nil end
	local value_6 = M.text_from_json(fields.published_at)
	if value_6 == nil and M.is_not_null(fields.published_at) then return nil end
	local value_7 = M.Game_sale_from_json(fields.sale)
	if value_7 == nil and M.is_not_null(fields.sale) then return nil end
	local value_8 = M.text_from_json(fields.short_text)
	if value_8 == nil and M.is_not_null(fields.short_text) then return nil end
	local value_9 = M.text_from_json(fields.title)
	if value_9 == nil then return nil end
	local value_10 = M.text_from_json(fields.url)
	if value_10 == nil then return nil end
	local value_11 = M.Game_user_from_json(fields.user)
	if value_11 == nil and M.is_not_null(fields.user) then return nil end
	return { can_be_bought = value_1, classification = value_2, cover_url = value_3, id = value_4, min_price = value_5, published_at = value_6, sale = value_7, short_text = value_8, title = value_9, url = value_10, user = value_11 }
end

function M.json_from_GetGame_result(value)
	--: is(value, GetGame_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.game = M.json_from_Game(value.game)
	return { discriminator = "object", fields = fields }
end
function M.GetGame_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetGame_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Game_from_json(fields.game)
	if value_1 == nil then return nil end
	return { game = value_1 }
end

function M.json_from_List_of_Game(value)
	--: is(value, List(Game))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Game(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Game_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Game)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Game))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Game_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_SearchGames_result(value)
	--: is(value, SearchGames_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.games = M.json_from_List_of_Game(value.games)
	local value_2 = value.page
	if value_2 ~= nil then fields.page = M.json_from_number(value_2) end
	local value_3 = value.per_page
	if value_3 ~= nil then fields.per_page = M.json_from_number(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.SearchGames_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SearchGames_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Game_from_json(fields.games)
	if value_1 == nil then return nil end
	local value_2 = M.number_from_json(fields.page)
	if value_2 == nil and M.is_not_null(fields.page) then return nil end
	local value_3 = M.number_from_json(fields.per_page)
	if value_3 == nil and M.is_not_null(fields.per_page) then return nil end
	return { games = value_1, page = value_2, per_page = value_3 }
end

function M.getGame(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetGame_arguments)
	--: is(callback, Function({ Optional(GetGame_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.id = M.json_from_number(arguments.id)
	return connection.call("getGame", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetGame_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.searchGames(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, SearchGames_arguments)
	--: is(callback, Function({ Optional(SearchGames_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.query = M.json_from_text(arguments.query)
	local value_2 = arguments.page
	if value_2 ~= nil then argument_fields.page = M.json_from_number(value_2) end
	return connection.call("searchGames", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.SearchGames_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
