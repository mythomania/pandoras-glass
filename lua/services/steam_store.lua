-- From steam-store.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: GetAppDetails_arguments = { appids = String, l = Optional(String), cc = Optional(String) }
--: GetAppDetails_result_value_data_genres_item = { description = Optional(String) }
--: GetAppDetails_result_value_data_price_overview = { currency = String, final = Number, initial = Number }
--: GetAppDetails_result_value_data_release_date = { coming_soon = Optional(Boolean), date = Optional(String) }
--: GetAppDetails_result_value_data = { about_the_game = Optional(String), developers = Optional(List(String)), genres = Optional(List(GetAppDetails_result_value_data_genres_item)), header_image = Optional(String), is_free = Optional(Boolean), name = Optional(String), price_overview = Optional(GetAppDetails_result_value_data_price_overview), publishers = Optional(List(String)), release_date = Optional(GetAppDetails_result_value_data_release_date), short_description = Optional(String) }
--: GetAppDetails_result_value = { data = Optional(GetAppDetails_result_value_data), success = Boolean }
--: SearchStore_arguments = { term = String, l = Optional(String), cc = Optional(String) }
--: SearchStore_result_items_item_price = { currency = String, final = Number, initial = Number }
--: SearchStore_result_items_item = { id = Number, name = String, price = Optional(SearchStore_result_items_item_price), tiny_image = Optional(String), type = Optional(String) }
--: SearchStore_result = { items = List(SearchStore_result_items_item), total = Number }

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

function M.json_from_List_of_text(value)
	--: is(value, List(String))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_text(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_text_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(String)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(String))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.text_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_GetAppDetails_result_value_data_genres_item(value)
	--: is(value, GetAppDetails_result_value_data_genres_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.description
	if value_1 ~= nil then fields.description = M.json_from_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.GetAppDetails_result_value_data_genres_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetAppDetails_result_value_data_genres_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.description)
	if value_1 == nil and M.is_not_null(fields.description) then return nil end
	return { description = value_1 }
end

function M.json_from_List_of_GetAppDetails_result_value_data_genres_item(value)
	--: is(value, List(GetAppDetails_result_value_data_genres_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_GetAppDetails_result_value_data_genres_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_GetAppDetails_result_value_data_genres_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(GetAppDetails_result_value_data_genres_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(GetAppDetails_result_value_data_genres_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.GetAppDetails_result_value_data_genres_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_GetAppDetails_result_value_data_price_overview(value)
	--: is(value, GetAppDetails_result_value_data_price_overview)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.currency = M.json_from_text(value.currency)
	fields.final = M.json_from_number(value.final)
	fields.initial = M.json_from_number(value.initial)
	return { discriminator = "object", fields = fields }
end
function M.GetAppDetails_result_value_data_price_overview_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetAppDetails_result_value_data_price_overview))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.currency)
	if value_1 == nil then return nil end
	local value_2 = M.number_from_json(fields.final)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.initial)
	if value_3 == nil then return nil end
	return { currency = value_1, final = value_2, initial = value_3 }
end

function M.json_from_GetAppDetails_result_value_data_release_date(value)
	--: is(value, GetAppDetails_result_value_data_release_date)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.coming_soon
	if value_1 ~= nil then fields.coming_soon = M.json_from_boolean(value_1) end
	local value_2 = value.date
	if value_2 ~= nil then fields.date = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.GetAppDetails_result_value_data_release_date_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetAppDetails_result_value_data_release_date))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.coming_soon)
	if value_1 == nil and M.is_not_null(fields.coming_soon) then return nil end
	local value_2 = M.text_from_json(fields.date)
	if value_2 == nil and M.is_not_null(fields.date) then return nil end
	return { coming_soon = value_1, date = value_2 }
end

function M.json_from_GetAppDetails_result_value_data(value)
	--: is(value, GetAppDetails_result_value_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.about_the_game
	if value_1 ~= nil then fields.about_the_game = M.json_from_text(value_1) end
	local value_2 = value.developers
	if value_2 ~= nil then fields.developers = M.json_from_List_of_text(value_2) end
	local value_3 = value.genres
	if value_3 ~= nil then fields.genres = M.json_from_List_of_GetAppDetails_result_value_data_genres_item(value_3) end
	local value_4 = value.header_image
	if value_4 ~= nil then fields.header_image = M.json_from_text(value_4) end
	local value_5 = value.is_free
	if value_5 ~= nil then fields.is_free = M.json_from_boolean(value_5) end
	local value_6 = value.name
	if value_6 ~= nil then fields.name = M.json_from_text(value_6) end
	local value_7 = value.price_overview
	if value_7 ~= nil then fields.price_overview = M.json_from_GetAppDetails_result_value_data_price_overview(value_7) end
	local value_8 = value.publishers
	if value_8 ~= nil then fields.publishers = M.json_from_List_of_text(value_8) end
	local value_9 = value.release_date
	if value_9 ~= nil then fields.release_date = M.json_from_GetAppDetails_result_value_data_release_date(value_9) end
	local value_10 = value.short_description
	if value_10 ~= nil then fields.short_description = M.json_from_text(value_10) end
	return { discriminator = "object", fields = fields }
end
function M.GetAppDetails_result_value_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetAppDetails_result_value_data))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.about_the_game)
	if value_1 == nil and M.is_not_null(fields.about_the_game) then return nil end
	local value_2 = M.List_of_text_from_json(fields.developers)
	if value_2 == nil and M.is_not_null(fields.developers) then return nil end
	local value_3 = M.List_of_GetAppDetails_result_value_data_genres_item_from_json(fields.genres)
	if value_3 == nil and M.is_not_null(fields.genres) then return nil end
	local value_4 = M.text_from_json(fields.header_image)
	if value_4 == nil and M.is_not_null(fields.header_image) then return nil end
	local value_5 = M.boolean_from_json(fields.is_free)
	if value_5 == nil and M.is_not_null(fields.is_free) then return nil end
	local value_6 = M.text_from_json(fields.name)
	if value_6 == nil and M.is_not_null(fields.name) then return nil end
	local value_7 = M.GetAppDetails_result_value_data_price_overview_from_json(fields.price_overview)
	if value_7 == nil and M.is_not_null(fields.price_overview) then return nil end
	local value_8 = M.List_of_text_from_json(fields.publishers)
	if value_8 == nil and M.is_not_null(fields.publishers) then return nil end
	local value_9 = M.GetAppDetails_result_value_data_release_date_from_json(fields.release_date)
	if value_9 == nil and M.is_not_null(fields.release_date) then return nil end
	local value_10 = M.text_from_json(fields.short_description)
	if value_10 == nil and M.is_not_null(fields.short_description) then return nil end
	return { about_the_game = value_1, developers = value_2, genres = value_3, header_image = value_4, is_free = value_5, name = value_6, price_overview = value_7, publishers = value_8, release_date = value_9, short_description = value_10 }
end

function M.json_from_GetAppDetails_result_value(value)
	--: is(value, GetAppDetails_result_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.data
	if value_1 ~= nil then fields.data = M.json_from_GetAppDetails_result_value_data(value_1) end
	fields.success = M.json_from_boolean(value.success)
	return { discriminator = "object", fields = fields }
end
function M.GetAppDetails_result_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetAppDetails_result_value))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.GetAppDetails_result_value_data_from_json(fields.data)
	if value_1 == nil and M.is_not_null(fields.data) then return nil end
	local value_2 = M.boolean_from_json(fields.success)
	if value_2 == nil then return nil end
	return { data = value_1, success = value_2 }
end

function M.json_from_Map_of_GetAppDetails_result_value(value)
	--: is(value, Map(String, GetAppDetails_result_value))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_GetAppDetails_result_value(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_GetAppDetails_result_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, GetAppDetails_result_value)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, GetAppDetails_result_value))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.GetAppDetails_result_value_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_SearchStore_result_items_item_price(value)
	--: is(value, SearchStore_result_items_item_price)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.currency = M.json_from_text(value.currency)
	fields.final = M.json_from_number(value.final)
	fields.initial = M.json_from_number(value.initial)
	return { discriminator = "object", fields = fields }
end
function M.SearchStore_result_items_item_price_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SearchStore_result_items_item_price))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.currency)
	if value_1 == nil then return nil end
	local value_2 = M.number_from_json(fields.final)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.initial)
	if value_3 == nil then return nil end
	return { currency = value_1, final = value_2, initial = value_3 }
end

function M.json_from_SearchStore_result_items_item(value)
	--: is(value, SearchStore_result_items_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.id = M.json_from_number(value.id)
	fields.name = M.json_from_text(value.name)
	local value_3 = value.price
	if value_3 ~= nil then fields.price = M.json_from_SearchStore_result_items_item_price(value_3) end
	local value_4 = value.tiny_image
	if value_4 ~= nil then fields.tiny_image = M.json_from_text(value_4) end
	local value_5 = value.type
	if value_5 ~= nil then fields.type = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.SearchStore_result_items_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SearchStore_result_items_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.id)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.name)
	if value_2 == nil then return nil end
	local value_3 = M.SearchStore_result_items_item_price_from_json(fields.price)
	if value_3 == nil and M.is_not_null(fields.price) then return nil end
	local value_4 = M.text_from_json(fields.tiny_image)
	if value_4 == nil and M.is_not_null(fields.tiny_image) then return nil end
	local value_5 = M.text_from_json(fields.type)
	if value_5 == nil and M.is_not_null(fields.type) then return nil end
	return { id = value_1, name = value_2, price = value_3, tiny_image = value_4, type = value_5 }
end

function M.json_from_List_of_SearchStore_result_items_item(value)
	--: is(value, List(SearchStore_result_items_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_SearchStore_result_items_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_SearchStore_result_items_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(SearchStore_result_items_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(SearchStore_result_items_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.SearchStore_result_items_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_SearchStore_result(value)
	--: is(value, SearchStore_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.items = M.json_from_List_of_SearchStore_result_items_item(value.items)
	fields.total = M.json_from_number(value.total)
	return { discriminator = "object", fields = fields }
end
function M.SearchStore_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SearchStore_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_SearchStore_result_items_item_from_json(fields.items)
	if value_1 == nil then return nil end
	local value_2 = M.number_from_json(fields.total)
	if value_2 == nil then return nil end
	return { items = value_1, total = value_2 }
end

function M.getAppDetails(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetAppDetails_arguments)
	--: is(callback, Function({ Optional(Map(String, GetAppDetails_result_value)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.appids = M.json_from_text(arguments.appids)
	local value_2 = arguments.l
	if value_2 ~= nil then argument_fields.l = M.json_from_text(value_2) end
	local value_3 = arguments.cc
	if value_3 ~= nil then argument_fields.cc = M.json_from_text(value_3) end
	return connection.call("getAppDetails", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Map_of_GetAppDetails_result_value_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.searchStore(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, SearchStore_arguments)
	--: is(callback, Function({ Optional(SearchStore_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.term = M.json_from_text(arguments.term)
	local value_2 = arguments.l
	if value_2 ~= nil then argument_fields.l = M.json_from_text(value_2) end
	local value_3 = arguments.cc
	if value_3 ~= nil then argument_fields.cc = M.json_from_text(value_3) end
	return connection.call("searchStore", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.SearchStore_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
