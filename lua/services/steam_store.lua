-- From steam-store.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: GetAppDetails_takes = { appids = String, l = Optional(String), cc = Optional(String) }
--: GetAppDetails_gives_value_data_genres_item = { description = Optional(String) }
--: GetAppDetails_gives_value_data_price_overview = { currency = String, final = Number, initial = Number }
--: GetAppDetails_gives_value_data_release_date = { coming_soon = Optional(Boolean), date = Optional(String) }
--: GetAppDetails_gives_value_data = { about_the_game = Optional(String), developers = Optional(List(String)), genres = Optional(List(GetAppDetails_gives_value_data_genres_item)), header_image = Optional(String), is_free = Optional(Boolean), name = Optional(String), price_overview = Optional(GetAppDetails_gives_value_data_price_overview), publishers = Optional(List(String)), release_date = Optional(GetAppDetails_gives_value_data_release_date), short_description = Optional(String) }
--: GetAppDetails_gives_value = { data = Optional(GetAppDetails_gives_value_data), success = Boolean }
--: SearchStore_takes = { term = String, l = Optional(String), cc = Optional(String) }
--: SearchStore_gives_items_item_price = { currency = String, final = Number, initial = Number }
--: SearchStore_gives_items_item = { id = Number, name = String, price = Optional(SearchStore_gives_items_item_price), tiny_image = Optional(String), type = Optional(String) }
--: SearchStore_gives = { items = List(SearchStore_gives_items_item), total = Number }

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

function M.write_List_of_text(value)
	--: is(value, List(String))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_text(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_text, { List(String) }, { Json })
function M.read_List_of_text(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(String))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_text(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_text, { Optional(Json) }, { Optional(List(String)) })

function M.write_GetAppDetails_gives_value_data_genres_item(value)
	--: is(value, GetAppDetails_gives_value_data_genres_item)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.description
	if v1 ~= nil then fields.description = M.write_text(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetAppDetails_gives_value_data_genres_item, { GetAppDetails_gives_value_data_genres_item }, { Json })
function M.read_GetAppDetails_gives_value_data_genres_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.description)
	if v1 == nil and M.is_something(fields.description) then return nil end
	return { description = v1 }
end
--: is_function(M.read_GetAppDetails_gives_value_data_genres_item, { Optional(Json) }, { Optional(GetAppDetails_gives_value_data_genres_item) })

function M.write_List_of_GetAppDetails_gives_value_data_genres_item(value)
	--: is(value, List(GetAppDetails_gives_value_data_genres_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_GetAppDetails_gives_value_data_genres_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_GetAppDetails_gives_value_data_genres_item, { List(GetAppDetails_gives_value_data_genres_item) }, { Json })
function M.read_List_of_GetAppDetails_gives_value_data_genres_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(GetAppDetails_gives_value_data_genres_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_GetAppDetails_gives_value_data_genres_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_GetAppDetails_gives_value_data_genres_item, { Optional(Json) }, { Optional(List(GetAppDetails_gives_value_data_genres_item)) })

function M.write_GetAppDetails_gives_value_data_price_overview(value)
	--: is(value, GetAppDetails_gives_value_data_price_overview)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.currency = M.write_text(value.currency)
	fields.final = M.write_number(value.final)
	fields.initial = M.write_number(value.initial)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetAppDetails_gives_value_data_price_overview, { GetAppDetails_gives_value_data_price_overview }, { Json })
function M.read_GetAppDetails_gives_value_data_price_overview(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.currency)
	if v1 == nil then return nil end
	local v2 = M.read_number(fields.final)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.initial)
	if v3 == nil then return nil end
	return { currency = v1, final = v2, initial = v3 }
end
--: is_function(M.read_GetAppDetails_gives_value_data_price_overview, { Optional(Json) }, { Optional(GetAppDetails_gives_value_data_price_overview) })

function M.write_GetAppDetails_gives_value_data_release_date(value)
	--: is(value, GetAppDetails_gives_value_data_release_date)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.coming_soon
	if v1 ~= nil then fields.coming_soon = M.write_boolean(v1) end
	local v2 = value.date
	if v2 ~= nil then fields.date = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetAppDetails_gives_value_data_release_date, { GetAppDetails_gives_value_data_release_date }, { Json })
function M.read_GetAppDetails_gives_value_data_release_date(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.coming_soon)
	if v1 == nil and M.is_something(fields.coming_soon) then return nil end
	local v2 = M.read_text(fields.date)
	if v2 == nil and M.is_something(fields.date) then return nil end
	return { coming_soon = v1, date = v2 }
end
--: is_function(M.read_GetAppDetails_gives_value_data_release_date, { Optional(Json) }, { Optional(GetAppDetails_gives_value_data_release_date) })

function M.write_GetAppDetails_gives_value_data(value)
	--: is(value, GetAppDetails_gives_value_data)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.about_the_game
	if v1 ~= nil then fields.about_the_game = M.write_text(v1) end
	local v2 = value.developers
	if v2 ~= nil then fields.developers = M.write_List_of_text(v2) end
	local v3 = value.genres
	if v3 ~= nil then fields.genres = M.write_List_of_GetAppDetails_gives_value_data_genres_item(v3) end
	local v4 = value.header_image
	if v4 ~= nil then fields.header_image = M.write_text(v4) end
	local v5 = value.is_free
	if v5 ~= nil then fields.is_free = M.write_boolean(v5) end
	local v6 = value.name
	if v6 ~= nil then fields.name = M.write_text(v6) end
	local v7 = value.price_overview
	if v7 ~= nil then fields.price_overview = M.write_GetAppDetails_gives_value_data_price_overview(v7) end
	local v8 = value.publishers
	if v8 ~= nil then fields.publishers = M.write_List_of_text(v8) end
	local v9 = value.release_date
	if v9 ~= nil then fields.release_date = M.write_GetAppDetails_gives_value_data_release_date(v9) end
	local v10 = value.short_description
	if v10 ~= nil then fields.short_description = M.write_text(v10) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetAppDetails_gives_value_data, { GetAppDetails_gives_value_data }, { Json })
function M.read_GetAppDetails_gives_value_data(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.about_the_game)
	if v1 == nil and M.is_something(fields.about_the_game) then return nil end
	local v2 = M.read_List_of_text(fields.developers)
	if v2 == nil and M.is_something(fields.developers) then return nil end
	local v3 = M.read_List_of_GetAppDetails_gives_value_data_genres_item(fields.genres)
	if v3 == nil and M.is_something(fields.genres) then return nil end
	local v4 = M.read_text(fields.header_image)
	if v4 == nil and M.is_something(fields.header_image) then return nil end
	local v5 = M.read_boolean(fields.is_free)
	if v5 == nil and M.is_something(fields.is_free) then return nil end
	local v6 = M.read_text(fields.name)
	if v6 == nil and M.is_something(fields.name) then return nil end
	local v7 = M.read_GetAppDetails_gives_value_data_price_overview(fields.price_overview)
	if v7 == nil and M.is_something(fields.price_overview) then return nil end
	local v8 = M.read_List_of_text(fields.publishers)
	if v8 == nil and M.is_something(fields.publishers) then return nil end
	local v9 = M.read_GetAppDetails_gives_value_data_release_date(fields.release_date)
	if v9 == nil and M.is_something(fields.release_date) then return nil end
	local v10 = M.read_text(fields.short_description)
	if v10 == nil and M.is_something(fields.short_description) then return nil end
	return { about_the_game = v1, developers = v2, genres = v3, header_image = v4, is_free = v5, name = v6, price_overview = v7, publishers = v8, release_date = v9, short_description = v10 }
end
--: is_function(M.read_GetAppDetails_gives_value_data, { Optional(Json) }, { Optional(GetAppDetails_gives_value_data) })

function M.write_GetAppDetails_gives_value(value)
	--: is(value, GetAppDetails_gives_value)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.data
	if v1 ~= nil then fields.data = M.write_GetAppDetails_gives_value_data(v1) end
	fields.success = M.write_boolean(value.success)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetAppDetails_gives_value, { GetAppDetails_gives_value }, { Json })
function M.read_GetAppDetails_gives_value(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_GetAppDetails_gives_value_data(fields.data)
	if v1 == nil and M.is_something(fields.data) then return nil end
	local v2 = M.read_boolean(fields.success)
	if v2 == nil then return nil end
	return { data = v1, success = v2 }
end
--: is_function(M.read_GetAppDetails_gives_value, { Optional(Json) }, { Optional(GetAppDetails_gives_value) })

function M.write_Map_of_GetAppDetails_gives_value(value)
	--: is(value, Map(String, GetAppDetails_gives_value))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_GetAppDetails_gives_value(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_GetAppDetails_gives_value, { Map(String, GetAppDetails_gives_value) }, { Json })
function M.read_Map_of_GetAppDetails_gives_value(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, GetAppDetails_gives_value))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_GetAppDetails_gives_value(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_GetAppDetails_gives_value, { Optional(Json) }, { Optional(Map(String, GetAppDetails_gives_value)) })

function M.write_SearchStore_gives_items_item_price(value)
	--: is(value, SearchStore_gives_items_item_price)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.currency = M.write_text(value.currency)
	fields.final = M.write_number(value.final)
	fields.initial = M.write_number(value.initial)
	return { is = "object", fields = fields }
end
--: is_function(M.write_SearchStore_gives_items_item_price, { SearchStore_gives_items_item_price }, { Json })
function M.read_SearchStore_gives_items_item_price(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.currency)
	if v1 == nil then return nil end
	local v2 = M.read_number(fields.final)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.initial)
	if v3 == nil then return nil end
	return { currency = v1, final = v2, initial = v3 }
end
--: is_function(M.read_SearchStore_gives_items_item_price, { Optional(Json) }, { Optional(SearchStore_gives_items_item_price) })

function M.write_SearchStore_gives_items_item(value)
	--: is(value, SearchStore_gives_items_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.id = M.write_number(value.id)
	fields.name = M.write_text(value.name)
	local v3 = value.price
	if v3 ~= nil then fields.price = M.write_SearchStore_gives_items_item_price(v3) end
	local v4 = value.tiny_image
	if v4 ~= nil then fields.tiny_image = M.write_text(v4) end
	local v5 = value.type
	if v5 ~= nil then fields.type = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_SearchStore_gives_items_item, { SearchStore_gives_items_item }, { Json })
function M.read_SearchStore_gives_items_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.id)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.name)
	if v2 == nil then return nil end
	local v3 = M.read_SearchStore_gives_items_item_price(fields.price)
	if v3 == nil and M.is_something(fields.price) then return nil end
	local v4 = M.read_text(fields.tiny_image)
	if v4 == nil and M.is_something(fields.tiny_image) then return nil end
	local v5 = M.read_text(fields.type)
	if v5 == nil and M.is_something(fields.type) then return nil end
	return { id = v1, name = v2, price = v3, tiny_image = v4, type = v5 }
end
--: is_function(M.read_SearchStore_gives_items_item, { Optional(Json) }, { Optional(SearchStore_gives_items_item) })

function M.write_List_of_SearchStore_gives_items_item(value)
	--: is(value, List(SearchStore_gives_items_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_SearchStore_gives_items_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_SearchStore_gives_items_item, { List(SearchStore_gives_items_item) }, { Json })
function M.read_List_of_SearchStore_gives_items_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(SearchStore_gives_items_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_SearchStore_gives_items_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_SearchStore_gives_items_item, { Optional(Json) }, { Optional(List(SearchStore_gives_items_item)) })

function M.write_SearchStore_gives(value)
	--: is(value, SearchStore_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.items = M.write_List_of_SearchStore_gives_items_item(value.items)
	fields.total = M.write_number(value.total)
	return { is = "object", fields = fields }
end
--: is_function(M.write_SearchStore_gives, { SearchStore_gives }, { Json })
function M.read_SearchStore_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_SearchStore_gives_items_item(fields.items)
	if v1 == nil then return nil end
	local v2 = M.read_number(fields.total)
	if v2 == nil then return nil end
	return { items = v1, total = v2 }
end
--: is_function(M.read_SearchStore_gives, { Optional(Json) }, { Optional(SearchStore_gives) })

function M.getAppDetails(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetAppDetails_takes)
	--: is(done, Function({ Optional(Map(String, GetAppDetails_gives_value)), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.appids = M.write_text(arguments.appids)
	local v2 = arguments.l
	if v2 ~= nil then own.l = M.write_text(v2) end
	local v3 = arguments.cc
	if v3 ~= nil then own.cc = M.write_text(v3) end
	return connection.call("getAppDetails", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Map_of_GetAppDetails_gives_value(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.getAppDetails, { services.Connection, GetAppDetails_takes, Function({ Optional(Map(String, GetAppDetails_gives_value)), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.searchStore(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, SearchStore_takes)
	--: is(done, Function({ Optional(SearchStore_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.term = M.write_text(arguments.term)
	local v2 = arguments.l
	if v2 ~= nil then own.l = M.write_text(v2) end
	local v3 = arguments.cc
	if v3 ~= nil then own.cc = M.write_text(v3) end
	return connection.call("searchStore", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_SearchStore_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.searchStore, { services.Connection, SearchStore_takes, Function({ Optional(SearchStore_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
