-- From dav. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Propfind_propfind = { propname = Optional(Map(String, Json)), allprop = Optional(Map(String, Json)), include = Optional(Map(String, Json)), prop = Optional(List(Json)) }
--: Propfind_arguments = { href = String, depth = Optional(OneOf("0", "1", "infinity")), propfind = Propfind_propfind }
--: DAV_lockscope = { exclusive = Optional(Map(String, Json)), shared = Optional(Map(String, Json)) }
--: DAV_locktype = { write = Map(String, Json) }
--: DAV_locktoken = { href = String }
--: DAV_lockroot = { href = String }
--: DAV_activelock = { lockscope = DAV_lockscope, locktype = DAV_locktype, depth = String, owner = Optional(Map(String, Json)), timeout = Optional(String), locktoken = Optional(DAV_locktoken), lockroot = DAV_lockroot }
--: DAV_lockdiscovery = { activelock = Optional(List(DAV_activelock)) }
--: DAV_lockentry = { lockscope = DAV_lockscope, locktype = DAV_locktype }
--: DAV_supportedlock = { lockentry = Optional(List(DAV_lockentry)) }
--: Urn_ietf_params_xml_ns_caldav_prop = { name = String, novalue = Optional(String) }
--: Urn_ietf_params_xml_ns_caldav_comp = { allprop = Optional(Map(String, Json)), prop = Optional(List(Urn_ietf_params_xml_ns_caldav_prop)), allcomp = Optional(Map(String, Json)), comp = Optional(List(Urn_ietf_params_xml_ns_caldav_comp)), name = String }
--: Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set = { comp = Optional(List(Urn_ietf_params_xml_ns_caldav_comp)) }
--: Urn_ietf_params_xml_ns_caldav_calendar_data = { ["content-type"] = Optional(String), version = Optional(String), [""] = Optional(String) }
--: Urn_ietf_params_xml_ns_caldav_supported_calendar_data = { ["calendar-data"] = List(Urn_ietf_params_xml_ns_caldav_calendar_data) }
--: Urn_ietf_params_xml_ns_caldav_calendar_home_set = { href = Optional(List(String)) }
--: Urn_ietf_params_xml_ns_caldav_supported_collation_set = { ["supported-collation"] = Optional(List(String)) }
--: Urn_ietf_params_xml_ns_carddav_address_data_type = { ["content-type"] = Optional(String), version = Optional(String) }
--: Urn_ietf_params_xml_ns_carddav_supported_address_data = { ["address-data-type"] = List(Urn_ietf_params_xml_ns_carddav_address_data_type) }
--: Urn_ietf_params_xml_ns_carddav_addressbook_home_set = { href = Optional(List(String)) }
--: Urn_ietf_params_xml_ns_carddav_principal_address = { href = String }
--: DAV_resourcetype = { collection = Optional(Map(String, Json)), calendar = Optional(Map(String, Json)), addressbook = Optional(Map(String, Json)) }
--: DAV_current_user_principal = { href = Optional(String) }
--: Urn_ietf_params_xml_ns_carddav_address_data = { ["content-type"] = Optional(String), version = Optional(String), [""] = Optional(String) }
--: DAV_prop = { creationdate = Optional(String), displayname = Optional(String), getcontentlanguage = Optional(String), getcontentlength = Optional(String), getcontenttype = Optional(String), getetag = Optional(String), getlastmodified = Optional(String), lockdiscovery = Optional(DAV_lockdiscovery), supportedlock = Optional(DAV_supportedlock), ["sync-token"] = Optional(String), ["calendar-description"] = Optional(String), ["calendar-timezone"] = Optional(String), ["supported-calendar-component-set"] = Optional(Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set), ["supported-calendar-data"] = Optional(Urn_ietf_params_xml_ns_caldav_supported_calendar_data), ["max-resource-size"] = Optional(String), ["min-date-time"] = Optional(String), ["max-date-time"] = Optional(String), ["max-instances"] = Optional(String), ["max-attendees-per-instance"] = Optional(String), ["calendar-home-set"] = Optional(Urn_ietf_params_xml_ns_caldav_calendar_home_set), ["supported-collation-set"] = Optional(Urn_ietf_params_xml_ns_caldav_supported_collation_set), ["addressbook-description"] = Optional(String), ["supported-address-data"] = Optional(Urn_ietf_params_xml_ns_carddav_supported_address_data), ["addressbook-home-set"] = Optional(Urn_ietf_params_xml_ns_carddav_addressbook_home_set), ["principal-address"] = Optional(Urn_ietf_params_xml_ns_carddav_principal_address), resourcetype = Optional(DAV_resourcetype), ["current-user-principal"] = Optional(DAV_current_user_principal), ["calendar-data"] = Optional(Urn_ietf_params_xml_ns_caldav_calendar_data), ["address-data"] = Optional(Urn_ietf_params_xml_ns_carddav_address_data) }
--: DAV_propstat = { prop = DAV_prop, status = String, error = Optional(Map(String, Json)), responsedescription = Optional(String) }
--: DAV_location = { href = String }
--: DAV_response = { href = Optional(List(String)), status = Optional(String), propstat = Optional(List(DAV_propstat)), error = Optional(Map(String, Json)), responsedescription = Optional(String), location = Optional(DAV_location) }
--: DAV_multistatus = { response = Optional(List(DAV_response)), responsedescription = Optional(String), ["sync-token"] = Optional(String) }
--: Get_arguments = { href = String, range = Optional(String), ["if-none-match"] = Optional(String) }
--: Get_result = { etag = Optional(String), content = Optional(String) }
--: Put_arguments = { href = String, ["content-type"] = Optional(String), ["if-match"] = Optional(String), ["if-none-match"] = Optional(String), ["if"] = Optional(String), content = String }
--: Put_result = { etag = Optional(String), dav = Optional(String), allow = Optional(String), length = Optional(String), ["content-type"] = Optional(String) }
--: DAV_set = { prop = DAV_prop }
--: DAV_mkcol = { set = List(DAV_set) }
--: Mkcol_arguments = { href = String, ["if"] = Optional(String), mkcol = Optional(DAV_mkcol) }
--: Mkcol_result = { etag = Optional(String), dav = Optional(String), allow = Optional(String), length = Optional(String), ["content-type"] = Optional(String) }
--: Delete_arguments = { href = String, ["if-match"] = Optional(String), ["if"] = Optional(String) }
--: Move_arguments = { href = String, destination = String, overwrite = Optional(OneOf("T", "F")), ["if-match"] = Optional(String), ["if"] = Optional(String) }
--: Sync_collection_sync_collection = { ["sync-token"] = String, ["sync-level"] = String, limit = Optional(Json), prop = List(Json) }
--: Sync_collection_arguments = { href = String, ["sync-collection"] = Sync_collection_sync_collection }
--: Urn_ietf_params_xml_ns_caldav_mkcalendar = { set = DAV_set }
--: Mkcalendar_arguments = { href = String, mkcalendar = Urn_ietf_params_xml_ns_caldav_mkcalendar }
--: Mkcalendar_result = { etag = Optional(String), dav = Optional(String), allow = Optional(String), length = Optional(String), ["content-type"] = Optional(String) }
--: Urn_ietf_params_xml_ns_caldav_time_range = { start = Optional(String), ["end"] = Optional(String) }
--: Urn_ietf_params_xml_ns_caldav_text_match = { collation = Optional(String), ["negate-condition"] = Optional(String), [""] = Optional(String) }
--: Urn_ietf_params_xml_ns_caldav_param_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["text-match"] = Optional(Urn_ietf_params_xml_ns_caldav_text_match), name = String }
--: Urn_ietf_params_xml_ns_caldav_prop_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["time-range"] = Optional(Urn_ietf_params_xml_ns_caldav_time_range), ["text-match"] = Optional(Urn_ietf_params_xml_ns_caldav_text_match), ["param-filter"] = Optional(List(Urn_ietf_params_xml_ns_caldav_param_filter)), name = String }
--: Urn_ietf_params_xml_ns_caldav_comp_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["time-range"] = Optional(Urn_ietf_params_xml_ns_caldav_time_range), ["prop-filter"] = Optional(List(Urn_ietf_params_xml_ns_caldav_prop_filter)), ["comp-filter"] = Optional(List(Urn_ietf_params_xml_ns_caldav_comp_filter)), name = String }
--: Urn_ietf_params_xml_ns_caldav_filter = { ["comp-filter"] = Urn_ietf_params_xml_ns_caldav_comp_filter }
--: Calendar_query_calendar_query = { allprop = Optional(Map(String, Json)), propname = Optional(Map(String, Json)), prop = Optional(List(Json)), filter = Urn_ietf_params_xml_ns_caldav_filter, timezone = Optional(String) }
--: Calendar_query_arguments = { href = String, depth = Optional(OneOf("0", "1", "infinity")), ["calendar-query"] = Calendar_query_calendar_query }
--: Calendar_multiget_calendar_multiget = { allprop = Optional(Map(String, Json)), propname = Optional(Map(String, Json)), prop = Optional(List(Json)), href = List(String) }
--: Calendar_multiget_arguments = { href = String, ["calendar-multiget"] = Calendar_multiget_calendar_multiget }
--: Urn_ietf_params_xml_ns_carddav_text_match = { collation = Optional(String), ["negate-condition"] = Optional(String), ["match-type"] = Optional(String), [""] = Optional(String) }
--: Urn_ietf_params_xml_ns_carddav_param_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["text-match"] = Optional(Urn_ietf_params_xml_ns_carddav_text_match), name = String }
--: Urn_ietf_params_xml_ns_carddav_prop_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["text-match"] = Optional(List(Urn_ietf_params_xml_ns_carddav_text_match)), ["param-filter"] = Optional(List(Urn_ietf_params_xml_ns_carddav_param_filter)), name = String, test = Optional(String) }
--: Urn_ietf_params_xml_ns_carddav_filter = { ["prop-filter"] = Optional(List(Urn_ietf_params_xml_ns_carddav_prop_filter)), test = Optional(String) }
--: Urn_ietf_params_xml_ns_carddav_limit = { nresults = String }
--: Addressbook_query_addressbook_query = { allprop = Optional(Map(String, Json)), propname = Optional(Map(String, Json)), prop = Optional(List(Json)), filter = Urn_ietf_params_xml_ns_carddav_filter, limit = Optional(Urn_ietf_params_xml_ns_carddav_limit) }
--: Addressbook_query_arguments = { href = String, depth = Optional(OneOf("0", "1", "infinity")), ["addressbook-query"] = Addressbook_query_addressbook_query }
--: Addressbook_multiget_addressbook_multiget = { allprop = Optional(Map(String, Json)), propname = Optional(Map(String, Json)), prop = Optional(List(Json)), href = List(String) }
--: Addressbook_multiget_arguments = { href = String, ["addressbook-multiget"] = Addressbook_multiget_addressbook_multiget }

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

function M.json_from_Map_of_any(value)
	--: is(value, Map(String, Json))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_any(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Json)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Json))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.any_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_List_of_any(value)
	--: is(value, List(Json))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_any(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Json)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Json))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.any_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Propfind_propfind(value)
	--: is(value, Propfind_propfind)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.propname
	if value_1 ~= nil then fields.propname = M.json_from_Map_of_any(value_1) end
	local value_2 = value.allprop
	if value_2 ~= nil then fields.allprop = M.json_from_Map_of_any(value_2) end
	local value_3 = value.include
	if value_3 ~= nil then fields.include = M.json_from_Map_of_any(value_3) end
	local value_4 = value.prop
	if value_4 ~= nil then fields.prop = M.json_from_List_of_any(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.Propfind_propfind_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Propfind_propfind))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.propname)
	if value_1 == nil and M.is_not_null(fields.propname) then return nil end
	local value_2 = M.Map_of_any_from_json(fields.allprop)
	if value_2 == nil and M.is_not_null(fields.allprop) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.include)
	if value_3 == nil and M.is_not_null(fields.include) then return nil end
	local value_4 = M.List_of_any_from_json(fields.prop)
	if value_4 == nil and M.is_not_null(fields.prop) then return nil end
	return { propname = value_1, allprop = value_2, include = value_3, prop = value_4 }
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

function M.json_from_DAV_lockscope(value)
	--: is(value, DAV_lockscope)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.exclusive
	if value_1 ~= nil then fields.exclusive = M.json_from_Map_of_any(value_1) end
	local value_2 = value.shared
	if value_2 ~= nil then fields.shared = M.json_from_Map_of_any(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.DAV_lockscope_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_lockscope))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.exclusive)
	if value_1 == nil and M.is_not_null(fields.exclusive) then return nil end
	local value_2 = M.Map_of_any_from_json(fields.shared)
	if value_2 == nil and M.is_not_null(fields.shared) then return nil end
	return { exclusive = value_1, shared = value_2 }
end

function M.json_from_DAV_locktype(value)
	--: is(value, DAV_locktype)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.write = M.json_from_Map_of_any(value.write)
	return { discriminator = "object", fields = fields }
end
function M.DAV_locktype_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_locktype))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.write)
	if value_1 == nil then return nil end
	return { write = value_1 }
end

function M.json_from_DAV_locktoken(value)
	--: is(value, DAV_locktoken)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.href = M.json_from_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.DAV_locktoken_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_locktoken))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.href)
	if value_1 == nil then return nil end
	return { href = value_1 }
end

function M.json_from_DAV_lockroot(value)
	--: is(value, DAV_lockroot)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.href = M.json_from_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.DAV_lockroot_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_lockroot))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.href)
	if value_1 == nil then return nil end
	return { href = value_1 }
end

function M.json_from_DAV_activelock(value)
	--: is(value, DAV_activelock)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.lockscope = M.json_from_DAV_lockscope(value.lockscope)
	fields.locktype = M.json_from_DAV_locktype(value.locktype)
	fields.depth = M.json_from_text(value.depth)
	local value_4 = value.owner
	if value_4 ~= nil then fields.owner = M.json_from_Map_of_any(value_4) end
	local value_5 = value.timeout
	if value_5 ~= nil then fields.timeout = M.json_from_text(value_5) end
	local value_6 = value.locktoken
	if value_6 ~= nil then fields.locktoken = M.json_from_DAV_locktoken(value_6) end
	fields.lockroot = M.json_from_DAV_lockroot(value.lockroot)
	return { discriminator = "object", fields = fields }
end
function M.DAV_activelock_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_activelock))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.DAV_lockscope_from_json(fields.lockscope)
	if value_1 == nil then return nil end
	local value_2 = M.DAV_locktype_from_json(fields.locktype)
	if value_2 == nil then return nil end
	local value_3 = M.text_from_json(fields.depth)
	if value_3 == nil then return nil end
	local value_4 = M.Map_of_any_from_json(fields.owner)
	if value_4 == nil and M.is_not_null(fields.owner) then return nil end
	local value_5 = M.text_from_json(fields.timeout)
	if value_5 == nil and M.is_not_null(fields.timeout) then return nil end
	local value_6 = M.DAV_locktoken_from_json(fields.locktoken)
	if value_6 == nil and M.is_not_null(fields.locktoken) then return nil end
	local value_7 = M.DAV_lockroot_from_json(fields.lockroot)
	if value_7 == nil then return nil end
	return { lockscope = value_1, locktype = value_2, depth = value_3, owner = value_4, timeout = value_5, locktoken = value_6, lockroot = value_7 }
end

function M.json_from_List_of_DAV_activelock(value)
	--: is(value, List(DAV_activelock))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_DAV_activelock(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_DAV_activelock_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_activelock)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(DAV_activelock))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.DAV_activelock_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_DAV_lockdiscovery(value)
	--: is(value, DAV_lockdiscovery)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.activelock
	if value_1 ~= nil then fields.activelock = M.json_from_List_of_DAV_activelock(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.DAV_lockdiscovery_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_lockdiscovery))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_DAV_activelock_from_json(fields.activelock)
	if value_1 == nil and M.is_not_null(fields.activelock) then return nil end
	return { activelock = value_1 }
end

function M.json_from_DAV_lockentry(value)
	--: is(value, DAV_lockentry)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.lockscope = M.json_from_DAV_lockscope(value.lockscope)
	fields.locktype = M.json_from_DAV_locktype(value.locktype)
	return { discriminator = "object", fields = fields }
end
function M.DAV_lockentry_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_lockentry))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.DAV_lockscope_from_json(fields.lockscope)
	if value_1 == nil then return nil end
	local value_2 = M.DAV_locktype_from_json(fields.locktype)
	if value_2 == nil then return nil end
	return { lockscope = value_1, locktype = value_2 }
end

function M.json_from_List_of_DAV_lockentry(value)
	--: is(value, List(DAV_lockentry))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_DAV_lockentry(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_DAV_lockentry_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_lockentry)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(DAV_lockentry))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.DAV_lockentry_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_DAV_supportedlock(value)
	--: is(value, DAV_supportedlock)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.lockentry
	if value_1 ~= nil then fields.lockentry = M.json_from_List_of_DAV_lockentry(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.DAV_supportedlock_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_supportedlock))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_DAV_lockentry_from_json(fields.lockentry)
	if value_1 == nil and M.is_not_null(fields.lockentry) then return nil end
	return { lockentry = value_1 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_prop(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_prop)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.name = M.json_from_text(value.name)
	local value_2 = value.novalue
	if value_2 ~= nil then fields.novalue = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_prop_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_prop))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.name)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.novalue)
	if value_2 == nil and M.is_not_null(fields.novalue) then return nil end
	return { name = value_1, novalue = value_2 }
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_prop(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_prop))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_caldav_prop(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_caldav_prop_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_prop)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_caldav_prop))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_caldav_prop_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_comp(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_comp))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_caldav_comp(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_caldav_comp_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_comp)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_caldav_comp))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_caldav_comp_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_comp(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_comp)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.allprop
	if value_1 ~= nil then fields.allprop = M.json_from_Map_of_any(value_1) end
	local value_2 = value.prop
	if value_2 ~= nil then fields.prop = M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_prop(value_2) end
	local value_3 = value.allcomp
	if value_3 ~= nil then fields.allcomp = M.json_from_Map_of_any(value_3) end
	local value_4 = value.comp
	if value_4 ~= nil then fields.comp = M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_comp(value_4) end
	fields.name = M.json_from_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_comp_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_comp))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.allprop)
	if value_1 == nil and M.is_not_null(fields.allprop) then return nil end
	local value_2 = M.List_of_Urn_ietf_params_xml_ns_caldav_prop_from_json(fields.prop)
	if value_2 == nil and M.is_not_null(fields.prop) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.allcomp)
	if value_3 == nil and M.is_not_null(fields.allcomp) then return nil end
	local value_4 = M.List_of_Urn_ietf_params_xml_ns_caldav_comp_from_json(fields.comp)
	if value_4 == nil and M.is_not_null(fields.comp) then return nil end
	local value_5 = M.text_from_json(fields.name)
	if value_5 == nil then return nil end
	return { allprop = value_1, prop = value_2, allcomp = value_3, comp = value_4, name = value_5 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.comp
	if value_1 ~= nil then fields.comp = M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_comp(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Urn_ietf_params_xml_ns_caldav_comp_from_json(fields.comp)
	if value_1 == nil and M.is_not_null(fields.comp) then return nil end
	return { comp = value_1 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_calendar_data(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_calendar_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["content-type"]
	if value_1 ~= nil then fields["content-type"] = M.json_from_text(value_1) end
	local value_2 = value.version
	if value_2 ~= nil then fields.version = M.json_from_text(value_2) end
	local value_3 = value[""]
	if value_3 ~= nil then fields[""] = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_calendar_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_calendar_data))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields["content-type"])
	if value_1 == nil and M.is_not_null(fields["content-type"]) then return nil end
	local value_2 = M.text_from_json(fields.version)
	if value_2 == nil and M.is_not_null(fields.version) then return nil end
	local value_3 = M.text_from_json(fields[""])
	if value_3 == nil and M.is_not_null(fields[""]) then return nil end
	return { ["content-type"] = value_1, version = value_2, [""] = value_3 }
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_calendar_data(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_calendar_data))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_caldav_calendar_data(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_caldav_calendar_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_calendar_data)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_caldav_calendar_data))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_caldav_calendar_data_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_supported_calendar_data(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_supported_calendar_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields["calendar-data"] = M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_calendar_data(value["calendar-data"])
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_supported_calendar_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_supported_calendar_data))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Urn_ietf_params_xml_ns_caldav_calendar_data_from_json(fields["calendar-data"])
	if value_1 == nil then return nil end
	return { ["calendar-data"] = value_1 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_calendar_home_set(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_calendar_home_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.href
	if value_1 ~= nil then fields.href = M.json_from_List_of_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_calendar_home_set_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_calendar_home_set))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_text_from_json(fields.href)
	if value_1 == nil and M.is_not_null(fields.href) then return nil end
	return { href = value_1 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_supported_collation_set(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_supported_collation_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["supported-collation"]
	if value_1 ~= nil then fields["supported-collation"] = M.json_from_List_of_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_supported_collation_set_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_supported_collation_set))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_text_from_json(fields["supported-collation"])
	if value_1 == nil and M.is_not_null(fields["supported-collation"]) then return nil end
	return { ["supported-collation"] = value_1 }
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_address_data_type(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_address_data_type)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["content-type"]
	if value_1 ~= nil then fields["content-type"] = M.json_from_text(value_1) end
	local value_2 = value.version
	if value_2 ~= nil then fields.version = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_address_data_type_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_address_data_type))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields["content-type"])
	if value_1 == nil and M.is_not_null(fields["content-type"]) then return nil end
	local value_2 = M.text_from_json(fields.version)
	if value_2 == nil and M.is_not_null(fields.version) then return nil end
	return { ["content-type"] = value_1, version = value_2 }
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_carddav_address_data_type(value)
	--: is(value, List(Urn_ietf_params_xml_ns_carddav_address_data_type))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_carddav_address_data_type(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_carddav_address_data_type_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_carddav_address_data_type)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_carddav_address_data_type))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_carddav_address_data_type_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_supported_address_data(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_supported_address_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields["address-data-type"] = M.json_from_List_of_Urn_ietf_params_xml_ns_carddav_address_data_type(value["address-data-type"])
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_supported_address_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_supported_address_data))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Urn_ietf_params_xml_ns_carddav_address_data_type_from_json(fields["address-data-type"])
	if value_1 == nil then return nil end
	return { ["address-data-type"] = value_1 }
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_addressbook_home_set(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_addressbook_home_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.href
	if value_1 ~= nil then fields.href = M.json_from_List_of_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_addressbook_home_set_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_addressbook_home_set))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_text_from_json(fields.href)
	if value_1 == nil and M.is_not_null(fields.href) then return nil end
	return { href = value_1 }
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_principal_address(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_principal_address)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.href = M.json_from_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_principal_address_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_principal_address))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.href)
	if value_1 == nil then return nil end
	return { href = value_1 }
end

function M.json_from_DAV_resourcetype(value)
	--: is(value, DAV_resourcetype)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.collection
	if value_1 ~= nil then fields.collection = M.json_from_Map_of_any(value_1) end
	local value_2 = value.calendar
	if value_2 ~= nil then fields.calendar = M.json_from_Map_of_any(value_2) end
	local value_3 = value.addressbook
	if value_3 ~= nil then fields.addressbook = M.json_from_Map_of_any(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.DAV_resourcetype_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_resourcetype))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.collection)
	if value_1 == nil and M.is_not_null(fields.collection) then return nil end
	local value_2 = M.Map_of_any_from_json(fields.calendar)
	if value_2 == nil and M.is_not_null(fields.calendar) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.addressbook)
	if value_3 == nil and M.is_not_null(fields.addressbook) then return nil end
	return { collection = value_1, calendar = value_2, addressbook = value_3 }
end

function M.json_from_DAV_current_user_principal(value)
	--: is(value, DAV_current_user_principal)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.href
	if value_1 ~= nil then fields.href = M.json_from_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.DAV_current_user_principal_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_current_user_principal))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.href)
	if value_1 == nil and M.is_not_null(fields.href) then return nil end
	return { href = value_1 }
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_address_data(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_address_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["content-type"]
	if value_1 ~= nil then fields["content-type"] = M.json_from_text(value_1) end
	local value_2 = value.version
	if value_2 ~= nil then fields.version = M.json_from_text(value_2) end
	local value_3 = value[""]
	if value_3 ~= nil then fields[""] = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_address_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_address_data))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields["content-type"])
	if value_1 == nil and M.is_not_null(fields["content-type"]) then return nil end
	local value_2 = M.text_from_json(fields.version)
	if value_2 == nil and M.is_not_null(fields.version) then return nil end
	local value_3 = M.text_from_json(fields[""])
	if value_3 == nil and M.is_not_null(fields[""]) then return nil end
	return { ["content-type"] = value_1, version = value_2, [""] = value_3 }
end

function M.json_from_DAV_prop(value)
	--: is(value, DAV_prop)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.creationdate
	if value_1 ~= nil then fields.creationdate = M.json_from_text(value_1) end
	local value_2 = value.displayname
	if value_2 ~= nil then fields.displayname = M.json_from_text(value_2) end
	local value_3 = value.getcontentlanguage
	if value_3 ~= nil then fields.getcontentlanguage = M.json_from_text(value_3) end
	local value_4 = value.getcontentlength
	if value_4 ~= nil then fields.getcontentlength = M.json_from_text(value_4) end
	local value_5 = value.getcontenttype
	if value_5 ~= nil then fields.getcontenttype = M.json_from_text(value_5) end
	local value_6 = value.getetag
	if value_6 ~= nil then fields.getetag = M.json_from_text(value_6) end
	local value_7 = value.getlastmodified
	if value_7 ~= nil then fields.getlastmodified = M.json_from_text(value_7) end
	local value_8 = value.lockdiscovery
	if value_8 ~= nil then fields.lockdiscovery = M.json_from_DAV_lockdiscovery(value_8) end
	local value_9 = value.supportedlock
	if value_9 ~= nil then fields.supportedlock = M.json_from_DAV_supportedlock(value_9) end
	local value_10 = value["sync-token"]
	if value_10 ~= nil then fields["sync-token"] = M.json_from_text(value_10) end
	local value_11 = value["calendar-description"]
	if value_11 ~= nil then fields["calendar-description"] = M.json_from_text(value_11) end
	local value_12 = value["calendar-timezone"]
	if value_12 ~= nil then fields["calendar-timezone"] = M.json_from_text(value_12) end
	local value_13 = value["supported-calendar-component-set"]
	if value_13 ~= nil then fields["supported-calendar-component-set"] = M.json_from_Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set(value_13) end
	local value_14 = value["supported-calendar-data"]
	if value_14 ~= nil then fields["supported-calendar-data"] = M.json_from_Urn_ietf_params_xml_ns_caldav_supported_calendar_data(value_14) end
	local value_15 = value["max-resource-size"]
	if value_15 ~= nil then fields["max-resource-size"] = M.json_from_text(value_15) end
	local value_16 = value["min-date-time"]
	if value_16 ~= nil then fields["min-date-time"] = M.json_from_text(value_16) end
	local value_17 = value["max-date-time"]
	if value_17 ~= nil then fields["max-date-time"] = M.json_from_text(value_17) end
	local value_18 = value["max-instances"]
	if value_18 ~= nil then fields["max-instances"] = M.json_from_text(value_18) end
	local value_19 = value["max-attendees-per-instance"]
	if value_19 ~= nil then fields["max-attendees-per-instance"] = M.json_from_text(value_19) end
	local value_20 = value["calendar-home-set"]
	if value_20 ~= nil then fields["calendar-home-set"] = M.json_from_Urn_ietf_params_xml_ns_caldav_calendar_home_set(value_20) end
	local value_21 = value["supported-collation-set"]
	if value_21 ~= nil then fields["supported-collation-set"] = M.json_from_Urn_ietf_params_xml_ns_caldav_supported_collation_set(value_21) end
	local value_22 = value["addressbook-description"]
	if value_22 ~= nil then fields["addressbook-description"] = M.json_from_text(value_22) end
	local value_23 = value["supported-address-data"]
	if value_23 ~= nil then fields["supported-address-data"] = M.json_from_Urn_ietf_params_xml_ns_carddav_supported_address_data(value_23) end
	local value_24 = value["addressbook-home-set"]
	if value_24 ~= nil then fields["addressbook-home-set"] = M.json_from_Urn_ietf_params_xml_ns_carddav_addressbook_home_set(value_24) end
	local value_25 = value["principal-address"]
	if value_25 ~= nil then fields["principal-address"] = M.json_from_Urn_ietf_params_xml_ns_carddav_principal_address(value_25) end
	local value_26 = value.resourcetype
	if value_26 ~= nil then fields.resourcetype = M.json_from_DAV_resourcetype(value_26) end
	local value_27 = value["current-user-principal"]
	if value_27 ~= nil then fields["current-user-principal"] = M.json_from_DAV_current_user_principal(value_27) end
	local value_28 = value["calendar-data"]
	if value_28 ~= nil then fields["calendar-data"] = M.json_from_Urn_ietf_params_xml_ns_caldav_calendar_data(value_28) end
	local value_29 = value["address-data"]
	if value_29 ~= nil then fields["address-data"] = M.json_from_Urn_ietf_params_xml_ns_carddav_address_data(value_29) end
	return { discriminator = "object", fields = fields }
end
function M.DAV_prop_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_prop))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.creationdate)
	if value_1 == nil and M.is_not_null(fields.creationdate) then return nil end
	local value_2 = M.text_from_json(fields.displayname)
	if value_2 == nil and M.is_not_null(fields.displayname) then return nil end
	local value_3 = M.text_from_json(fields.getcontentlanguage)
	if value_3 == nil and M.is_not_null(fields.getcontentlanguage) then return nil end
	local value_4 = M.text_from_json(fields.getcontentlength)
	if value_4 == nil and M.is_not_null(fields.getcontentlength) then return nil end
	local value_5 = M.text_from_json(fields.getcontenttype)
	if value_5 == nil and M.is_not_null(fields.getcontenttype) then return nil end
	local value_6 = M.text_from_json(fields.getetag)
	if value_6 == nil and M.is_not_null(fields.getetag) then return nil end
	local value_7 = M.text_from_json(fields.getlastmodified)
	if value_7 == nil and M.is_not_null(fields.getlastmodified) then return nil end
	local value_8 = M.DAV_lockdiscovery_from_json(fields.lockdiscovery)
	if value_8 == nil and M.is_not_null(fields.lockdiscovery) then return nil end
	local value_9 = M.DAV_supportedlock_from_json(fields.supportedlock)
	if value_9 == nil and M.is_not_null(fields.supportedlock) then return nil end
	local value_10 = M.text_from_json(fields["sync-token"])
	if value_10 == nil and M.is_not_null(fields["sync-token"]) then return nil end
	local value_11 = M.text_from_json(fields["calendar-description"])
	if value_11 == nil and M.is_not_null(fields["calendar-description"]) then return nil end
	local value_12 = M.text_from_json(fields["calendar-timezone"])
	if value_12 == nil and M.is_not_null(fields["calendar-timezone"]) then return nil end
	local value_13 = M.Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set_from_json(fields["supported-calendar-component-set"])
	if value_13 == nil and M.is_not_null(fields["supported-calendar-component-set"]) then return nil end
	local value_14 = M.Urn_ietf_params_xml_ns_caldav_supported_calendar_data_from_json(fields["supported-calendar-data"])
	if value_14 == nil and M.is_not_null(fields["supported-calendar-data"]) then return nil end
	local value_15 = M.text_from_json(fields["max-resource-size"])
	if value_15 == nil and M.is_not_null(fields["max-resource-size"]) then return nil end
	local value_16 = M.text_from_json(fields["min-date-time"])
	if value_16 == nil and M.is_not_null(fields["min-date-time"]) then return nil end
	local value_17 = M.text_from_json(fields["max-date-time"])
	if value_17 == nil and M.is_not_null(fields["max-date-time"]) then return nil end
	local value_18 = M.text_from_json(fields["max-instances"])
	if value_18 == nil and M.is_not_null(fields["max-instances"]) then return nil end
	local value_19 = M.text_from_json(fields["max-attendees-per-instance"])
	if value_19 == nil and M.is_not_null(fields["max-attendees-per-instance"]) then return nil end
	local value_20 = M.Urn_ietf_params_xml_ns_caldav_calendar_home_set_from_json(fields["calendar-home-set"])
	if value_20 == nil and M.is_not_null(fields["calendar-home-set"]) then return nil end
	local value_21 = M.Urn_ietf_params_xml_ns_caldav_supported_collation_set_from_json(fields["supported-collation-set"])
	if value_21 == nil and M.is_not_null(fields["supported-collation-set"]) then return nil end
	local value_22 = M.text_from_json(fields["addressbook-description"])
	if value_22 == nil and M.is_not_null(fields["addressbook-description"]) then return nil end
	local value_23 = M.Urn_ietf_params_xml_ns_carddav_supported_address_data_from_json(fields["supported-address-data"])
	if value_23 == nil and M.is_not_null(fields["supported-address-data"]) then return nil end
	local value_24 = M.Urn_ietf_params_xml_ns_carddav_addressbook_home_set_from_json(fields["addressbook-home-set"])
	if value_24 == nil and M.is_not_null(fields["addressbook-home-set"]) then return nil end
	local value_25 = M.Urn_ietf_params_xml_ns_carddav_principal_address_from_json(fields["principal-address"])
	if value_25 == nil and M.is_not_null(fields["principal-address"]) then return nil end
	local value_26 = M.DAV_resourcetype_from_json(fields.resourcetype)
	if value_26 == nil and M.is_not_null(fields.resourcetype) then return nil end
	local value_27 = M.DAV_current_user_principal_from_json(fields["current-user-principal"])
	if value_27 == nil and M.is_not_null(fields["current-user-principal"]) then return nil end
	local value_28 = M.Urn_ietf_params_xml_ns_caldav_calendar_data_from_json(fields["calendar-data"])
	if value_28 == nil and M.is_not_null(fields["calendar-data"]) then return nil end
	local value_29 = M.Urn_ietf_params_xml_ns_carddav_address_data_from_json(fields["address-data"])
	if value_29 == nil and M.is_not_null(fields["address-data"]) then return nil end
	return { creationdate = value_1, displayname = value_2, getcontentlanguage = value_3, getcontentlength = value_4, getcontenttype = value_5, getetag = value_6, getlastmodified = value_7, lockdiscovery = value_8, supportedlock = value_9, ["sync-token"] = value_10, ["calendar-description"] = value_11, ["calendar-timezone"] = value_12, ["supported-calendar-component-set"] = value_13, ["supported-calendar-data"] = value_14, ["max-resource-size"] = value_15, ["min-date-time"] = value_16, ["max-date-time"] = value_17, ["max-instances"] = value_18, ["max-attendees-per-instance"] = value_19, ["calendar-home-set"] = value_20, ["supported-collation-set"] = value_21, ["addressbook-description"] = value_22, ["supported-address-data"] = value_23, ["addressbook-home-set"] = value_24, ["principal-address"] = value_25, resourcetype = value_26, ["current-user-principal"] = value_27, ["calendar-data"] = value_28, ["address-data"] = value_29 }
end

function M.json_from_DAV_propstat(value)
	--: is(value, DAV_propstat)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.prop = M.json_from_DAV_prop(value.prop)
	fields.status = M.json_from_text(value.status)
	local value_3 = value.error
	if value_3 ~= nil then fields.error = M.json_from_Map_of_any(value_3) end
	local value_4 = value.responsedescription
	if value_4 ~= nil then fields.responsedescription = M.json_from_text(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.DAV_propstat_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_propstat))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.DAV_prop_from_json(fields.prop)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.status)
	if value_2 == nil then return nil end
	local value_3 = M.Map_of_any_from_json(fields.error)
	if value_3 == nil and M.is_not_null(fields.error) then return nil end
	local value_4 = M.text_from_json(fields.responsedescription)
	if value_4 == nil and M.is_not_null(fields.responsedescription) then return nil end
	return { prop = value_1, status = value_2, error = value_3, responsedescription = value_4 }
end

function M.json_from_List_of_DAV_propstat(value)
	--: is(value, List(DAV_propstat))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_DAV_propstat(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_DAV_propstat_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_propstat)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(DAV_propstat))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.DAV_propstat_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_DAV_location(value)
	--: is(value, DAV_location)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.href = M.json_from_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.DAV_location_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_location))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.href)
	if value_1 == nil then return nil end
	return { href = value_1 }
end

function M.json_from_DAV_response(value)
	--: is(value, DAV_response)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.href
	if value_1 ~= nil then fields.href = M.json_from_List_of_text(value_1) end
	local value_2 = value.status
	if value_2 ~= nil then fields.status = M.json_from_text(value_2) end
	local value_3 = value.propstat
	if value_3 ~= nil then fields.propstat = M.json_from_List_of_DAV_propstat(value_3) end
	local value_4 = value.error
	if value_4 ~= nil then fields.error = M.json_from_Map_of_any(value_4) end
	local value_5 = value.responsedescription
	if value_5 ~= nil then fields.responsedescription = M.json_from_text(value_5) end
	local value_6 = value.location
	if value_6 ~= nil then fields.location = M.json_from_DAV_location(value_6) end
	return { discriminator = "object", fields = fields }
end
function M.DAV_response_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_response))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_text_from_json(fields.href)
	if value_1 == nil and M.is_not_null(fields.href) then return nil end
	local value_2 = M.text_from_json(fields.status)
	if value_2 == nil and M.is_not_null(fields.status) then return nil end
	local value_3 = M.List_of_DAV_propstat_from_json(fields.propstat)
	if value_3 == nil and M.is_not_null(fields.propstat) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.error)
	if value_4 == nil and M.is_not_null(fields.error) then return nil end
	local value_5 = M.text_from_json(fields.responsedescription)
	if value_5 == nil and M.is_not_null(fields.responsedescription) then return nil end
	local value_6 = M.DAV_location_from_json(fields.location)
	if value_6 == nil and M.is_not_null(fields.location) then return nil end
	return { href = value_1, status = value_2, propstat = value_3, error = value_4, responsedescription = value_5, location = value_6 }
end

function M.json_from_List_of_DAV_response(value)
	--: is(value, List(DAV_response))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_DAV_response(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_DAV_response_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_response)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(DAV_response))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.DAV_response_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_DAV_multistatus(value)
	--: is(value, DAV_multistatus)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.response
	if value_1 ~= nil then fields.response = M.json_from_List_of_DAV_response(value_1) end
	local value_2 = value.responsedescription
	if value_2 ~= nil then fields.responsedescription = M.json_from_text(value_2) end
	local value_3 = value["sync-token"]
	if value_3 ~= nil then fields["sync-token"] = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.DAV_multistatus_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_multistatus))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_DAV_response_from_json(fields.response)
	if value_1 == nil and M.is_not_null(fields.response) then return nil end
	local value_2 = M.text_from_json(fields.responsedescription)
	if value_2 == nil and M.is_not_null(fields.responsedescription) then return nil end
	local value_3 = M.text_from_json(fields["sync-token"])
	if value_3 == nil and M.is_not_null(fields["sync-token"]) then return nil end
	return { response = value_1, responsedescription = value_2, ["sync-token"] = value_3 }
end

function M.json_from_Get_result(value)
	--: is(value, Get_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.etag
	if value_1 ~= nil then fields.etag = M.json_from_text(value_1) end
	local value_2 = value.content
	if value_2 ~= nil then fields.content = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Get_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Get_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.etag)
	if value_1 == nil and M.is_not_null(fields.etag) then return nil end
	local value_2 = M.text_from_json(fields.content)
	if value_2 == nil and M.is_not_null(fields.content) then return nil end
	return { etag = value_1, content = value_2 }
end

function M.json_from_Put_result(value)
	--: is(value, Put_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.etag
	if value_1 ~= nil then fields.etag = M.json_from_text(value_1) end
	local value_2 = value.dav
	if value_2 ~= nil then fields.dav = M.json_from_text(value_2) end
	local value_3 = value.allow
	if value_3 ~= nil then fields.allow = M.json_from_text(value_3) end
	local value_4 = value.length
	if value_4 ~= nil then fields.length = M.json_from_text(value_4) end
	local value_5 = value["content-type"]
	if value_5 ~= nil then fields["content-type"] = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Put_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Put_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.etag)
	if value_1 == nil and M.is_not_null(fields.etag) then return nil end
	local value_2 = M.text_from_json(fields.dav)
	if value_2 == nil and M.is_not_null(fields.dav) then return nil end
	local value_3 = M.text_from_json(fields.allow)
	if value_3 == nil and M.is_not_null(fields.allow) then return nil end
	local value_4 = M.text_from_json(fields.length)
	if value_4 == nil and M.is_not_null(fields.length) then return nil end
	local value_5 = M.text_from_json(fields["content-type"])
	if value_5 == nil and M.is_not_null(fields["content-type"]) then return nil end
	return { etag = value_1, dav = value_2, allow = value_3, length = value_4, ["content-type"] = value_5 }
end

function M.json_from_DAV_set(value)
	--: is(value, DAV_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.prop = M.json_from_DAV_prop(value.prop)
	return { discriminator = "object", fields = fields }
end
function M.DAV_set_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_set))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.DAV_prop_from_json(fields.prop)
	if value_1 == nil then return nil end
	return { prop = value_1 }
end

function M.json_from_List_of_DAV_set(value)
	--: is(value, List(DAV_set))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_DAV_set(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_DAV_set_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_set)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(DAV_set))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.DAV_set_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_DAV_mkcol(value)
	--: is(value, DAV_mkcol)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.set = M.json_from_List_of_DAV_set(value.set)
	return { discriminator = "object", fields = fields }
end
function M.DAV_mkcol_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_mkcol))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_DAV_set_from_json(fields.set)
	if value_1 == nil then return nil end
	return { set = value_1 }
end

function M.json_from_Mkcol_result(value)
	--: is(value, Mkcol_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.etag
	if value_1 ~= nil then fields.etag = M.json_from_text(value_1) end
	local value_2 = value.dav
	if value_2 ~= nil then fields.dav = M.json_from_text(value_2) end
	local value_3 = value.allow
	if value_3 ~= nil then fields.allow = M.json_from_text(value_3) end
	local value_4 = value.length
	if value_4 ~= nil then fields.length = M.json_from_text(value_4) end
	local value_5 = value["content-type"]
	if value_5 ~= nil then fields["content-type"] = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Mkcol_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Mkcol_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.etag)
	if value_1 == nil and M.is_not_null(fields.etag) then return nil end
	local value_2 = M.text_from_json(fields.dav)
	if value_2 == nil and M.is_not_null(fields.dav) then return nil end
	local value_3 = M.text_from_json(fields.allow)
	if value_3 == nil and M.is_not_null(fields.allow) then return nil end
	local value_4 = M.text_from_json(fields.length)
	if value_4 == nil and M.is_not_null(fields.length) then return nil end
	local value_5 = M.text_from_json(fields["content-type"])
	if value_5 == nil and M.is_not_null(fields["content-type"]) then return nil end
	return { etag = value_1, dav = value_2, allow = value_3, length = value_4, ["content-type"] = value_5 }
end

function M.json_from_Sync_collection_sync_collection(value)
	--: is(value, Sync_collection_sync_collection)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields["sync-token"] = M.json_from_text(value["sync-token"])
	fields["sync-level"] = M.json_from_text(value["sync-level"])
	local value_3 = value.limit
	if value_3 ~= nil then fields.limit = M.json_from_any(value_3) end
	fields.prop = M.json_from_List_of_any(value.prop)
	return { discriminator = "object", fields = fields }
end
function M.Sync_collection_sync_collection_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_collection_sync_collection))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields["sync-token"])
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields["sync-level"])
	if value_2 == nil then return nil end
	local value_3 = M.any_from_json(fields.limit)
	if value_3 == nil and M.is_not_null(fields.limit) then return nil end
	local value_4 = M.List_of_any_from_json(fields.prop)
	if value_4 == nil then return nil end
	return { ["sync-token"] = value_1, ["sync-level"] = value_2, limit = value_3, prop = value_4 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_mkcalendar(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_mkcalendar)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.set = M.json_from_DAV_set(value.set)
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_mkcalendar_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_mkcalendar))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.DAV_set_from_json(fields.set)
	if value_1 == nil then return nil end
	return { set = value_1 }
end

function M.json_from_Mkcalendar_result(value)
	--: is(value, Mkcalendar_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.etag
	if value_1 ~= nil then fields.etag = M.json_from_text(value_1) end
	local value_2 = value.dav
	if value_2 ~= nil then fields.dav = M.json_from_text(value_2) end
	local value_3 = value.allow
	if value_3 ~= nil then fields.allow = M.json_from_text(value_3) end
	local value_4 = value.length
	if value_4 ~= nil then fields.length = M.json_from_text(value_4) end
	local value_5 = value["content-type"]
	if value_5 ~= nil then fields["content-type"] = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Mkcalendar_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Mkcalendar_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.etag)
	if value_1 == nil and M.is_not_null(fields.etag) then return nil end
	local value_2 = M.text_from_json(fields.dav)
	if value_2 == nil and M.is_not_null(fields.dav) then return nil end
	local value_3 = M.text_from_json(fields.allow)
	if value_3 == nil and M.is_not_null(fields.allow) then return nil end
	local value_4 = M.text_from_json(fields.length)
	if value_4 == nil and M.is_not_null(fields.length) then return nil end
	local value_5 = M.text_from_json(fields["content-type"])
	if value_5 == nil and M.is_not_null(fields["content-type"]) then return nil end
	return { etag = value_1, dav = value_2, allow = value_3, length = value_4, ["content-type"] = value_5 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_time_range(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_time_range)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.start
	if value_1 ~= nil then fields.start = M.json_from_text(value_1) end
	local value_2 = value["end"]
	if value_2 ~= nil then fields["end"] = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_time_range_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_time_range))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.start)
	if value_1 == nil and M.is_not_null(fields.start) then return nil end
	local value_2 = M.text_from_json(fields["end"])
	if value_2 == nil and M.is_not_null(fields["end"]) then return nil end
	return { start = value_1, ["end"] = value_2 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_text_match(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_text_match)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.collation
	if value_1 ~= nil then fields.collation = M.json_from_text(value_1) end
	local value_2 = value["negate-condition"]
	if value_2 ~= nil then fields["negate-condition"] = M.json_from_text(value_2) end
	local value_3 = value[""]
	if value_3 ~= nil then fields[""] = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_text_match_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_text_match))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.collation)
	if value_1 == nil and M.is_not_null(fields.collation) then return nil end
	local value_2 = M.text_from_json(fields["negate-condition"])
	if value_2 == nil and M.is_not_null(fields["negate-condition"]) then return nil end
	local value_3 = M.text_from_json(fields[""])
	if value_3 == nil and M.is_not_null(fields[""]) then return nil end
	return { collation = value_1, ["negate-condition"] = value_2, [""] = value_3 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_param_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_param_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["is-not-defined"]
	if value_1 ~= nil then fields["is-not-defined"] = M.json_from_Map_of_any(value_1) end
	local value_2 = value["text-match"]
	if value_2 ~= nil then fields["text-match"] = M.json_from_Urn_ietf_params_xml_ns_caldav_text_match(value_2) end
	fields.name = M.json_from_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_param_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_param_filter))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields["is-not-defined"])
	if value_1 == nil and M.is_not_null(fields["is-not-defined"]) then return nil end
	local value_2 = M.Urn_ietf_params_xml_ns_caldav_text_match_from_json(fields["text-match"])
	if value_2 == nil and M.is_not_null(fields["text-match"]) then return nil end
	local value_3 = M.text_from_json(fields.name)
	if value_3 == nil then return nil end
	return { ["is-not-defined"] = value_1, ["text-match"] = value_2, name = value_3 }
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_param_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_param_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_caldav_param_filter(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_caldav_param_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_param_filter)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_caldav_param_filter))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_caldav_param_filter_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_prop_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_prop_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["is-not-defined"]
	if value_1 ~= nil then fields["is-not-defined"] = M.json_from_Map_of_any(value_1) end
	local value_2 = value["time-range"]
	if value_2 ~= nil then fields["time-range"] = M.json_from_Urn_ietf_params_xml_ns_caldav_time_range(value_2) end
	local value_3 = value["text-match"]
	if value_3 ~= nil then fields["text-match"] = M.json_from_Urn_ietf_params_xml_ns_caldav_text_match(value_3) end
	local value_4 = value["param-filter"]
	if value_4 ~= nil then fields["param-filter"] = M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_param_filter(value_4) end
	fields.name = M.json_from_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_prop_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_prop_filter))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields["is-not-defined"])
	if value_1 == nil and M.is_not_null(fields["is-not-defined"]) then return nil end
	local value_2 = M.Urn_ietf_params_xml_ns_caldav_time_range_from_json(fields["time-range"])
	if value_2 == nil and M.is_not_null(fields["time-range"]) then return nil end
	local value_3 = M.Urn_ietf_params_xml_ns_caldav_text_match_from_json(fields["text-match"])
	if value_3 == nil and M.is_not_null(fields["text-match"]) then return nil end
	local value_4 = M.List_of_Urn_ietf_params_xml_ns_caldav_param_filter_from_json(fields["param-filter"])
	if value_4 == nil and M.is_not_null(fields["param-filter"]) then return nil end
	local value_5 = M.text_from_json(fields.name)
	if value_5 == nil then return nil end
	return { ["is-not-defined"] = value_1, ["time-range"] = value_2, ["text-match"] = value_3, ["param-filter"] = value_4, name = value_5 }
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_prop_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_prop_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_caldav_prop_filter(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_caldav_prop_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_prop_filter)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_caldav_prop_filter))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_caldav_prop_filter_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_comp_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_comp_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_caldav_comp_filter(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_caldav_comp_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_comp_filter)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_caldav_comp_filter))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_caldav_comp_filter_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_comp_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_comp_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["is-not-defined"]
	if value_1 ~= nil then fields["is-not-defined"] = M.json_from_Map_of_any(value_1) end
	local value_2 = value["time-range"]
	if value_2 ~= nil then fields["time-range"] = M.json_from_Urn_ietf_params_xml_ns_caldav_time_range(value_2) end
	local value_3 = value["prop-filter"]
	if value_3 ~= nil then fields["prop-filter"] = M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_prop_filter(value_3) end
	local value_4 = value["comp-filter"]
	if value_4 ~= nil then fields["comp-filter"] = M.json_from_List_of_Urn_ietf_params_xml_ns_caldav_comp_filter(value_4) end
	fields.name = M.json_from_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_comp_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_comp_filter))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields["is-not-defined"])
	if value_1 == nil and M.is_not_null(fields["is-not-defined"]) then return nil end
	local value_2 = M.Urn_ietf_params_xml_ns_caldav_time_range_from_json(fields["time-range"])
	if value_2 == nil and M.is_not_null(fields["time-range"]) then return nil end
	local value_3 = M.List_of_Urn_ietf_params_xml_ns_caldav_prop_filter_from_json(fields["prop-filter"])
	if value_3 == nil and M.is_not_null(fields["prop-filter"]) then return nil end
	local value_4 = M.List_of_Urn_ietf_params_xml_ns_caldav_comp_filter_from_json(fields["comp-filter"])
	if value_4 == nil and M.is_not_null(fields["comp-filter"]) then return nil end
	local value_5 = M.text_from_json(fields.name)
	if value_5 == nil then return nil end
	return { ["is-not-defined"] = value_1, ["time-range"] = value_2, ["prop-filter"] = value_3, ["comp-filter"] = value_4, name = value_5 }
end

function M.json_from_Urn_ietf_params_xml_ns_caldav_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields["comp-filter"] = M.json_from_Urn_ietf_params_xml_ns_caldav_comp_filter(value["comp-filter"])
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_caldav_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_filter))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Urn_ietf_params_xml_ns_caldav_comp_filter_from_json(fields["comp-filter"])
	if value_1 == nil then return nil end
	return { ["comp-filter"] = value_1 }
end

function M.json_from_Calendar_query_calendar_query(value)
	--: is(value, Calendar_query_calendar_query)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.allprop
	if value_1 ~= nil then fields.allprop = M.json_from_Map_of_any(value_1) end
	local value_2 = value.propname
	if value_2 ~= nil then fields.propname = M.json_from_Map_of_any(value_2) end
	local value_3 = value.prop
	if value_3 ~= nil then fields.prop = M.json_from_List_of_any(value_3) end
	fields.filter = M.json_from_Urn_ietf_params_xml_ns_caldav_filter(value.filter)
	local value_5 = value.timezone
	if value_5 ~= nil then fields.timezone = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Calendar_query_calendar_query_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Calendar_query_calendar_query))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.allprop)
	if value_1 == nil and M.is_not_null(fields.allprop) then return nil end
	local value_2 = M.Map_of_any_from_json(fields.propname)
	if value_2 == nil and M.is_not_null(fields.propname) then return nil end
	local value_3 = M.List_of_any_from_json(fields.prop)
	if value_3 == nil and M.is_not_null(fields.prop) then return nil end
	local value_4 = M.Urn_ietf_params_xml_ns_caldav_filter_from_json(fields.filter)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.timezone)
	if value_5 == nil and M.is_not_null(fields.timezone) then return nil end
	return { allprop = value_1, propname = value_2, prop = value_3, filter = value_4, timezone = value_5 }
end

function M.json_from_Calendar_multiget_calendar_multiget(value)
	--: is(value, Calendar_multiget_calendar_multiget)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.allprop
	if value_1 ~= nil then fields.allprop = M.json_from_Map_of_any(value_1) end
	local value_2 = value.propname
	if value_2 ~= nil then fields.propname = M.json_from_Map_of_any(value_2) end
	local value_3 = value.prop
	if value_3 ~= nil then fields.prop = M.json_from_List_of_any(value_3) end
	fields.href = M.json_from_List_of_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.Calendar_multiget_calendar_multiget_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Calendar_multiget_calendar_multiget))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.allprop)
	if value_1 == nil and M.is_not_null(fields.allprop) then return nil end
	local value_2 = M.Map_of_any_from_json(fields.propname)
	if value_2 == nil and M.is_not_null(fields.propname) then return nil end
	local value_3 = M.List_of_any_from_json(fields.prop)
	if value_3 == nil and M.is_not_null(fields.prop) then return nil end
	local value_4 = M.List_of_text_from_json(fields.href)
	if value_4 == nil then return nil end
	return { allprop = value_1, propname = value_2, prop = value_3, href = value_4 }
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_text_match(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_text_match)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.collation
	if value_1 ~= nil then fields.collation = M.json_from_text(value_1) end
	local value_2 = value["negate-condition"]
	if value_2 ~= nil then fields["negate-condition"] = M.json_from_text(value_2) end
	local value_3 = value["match-type"]
	if value_3 ~= nil then fields["match-type"] = M.json_from_text(value_3) end
	local value_4 = value[""]
	if value_4 ~= nil then fields[""] = M.json_from_text(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_text_match_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_text_match))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.collation)
	if value_1 == nil and M.is_not_null(fields.collation) then return nil end
	local value_2 = M.text_from_json(fields["negate-condition"])
	if value_2 == nil and M.is_not_null(fields["negate-condition"]) then return nil end
	local value_3 = M.text_from_json(fields["match-type"])
	if value_3 == nil and M.is_not_null(fields["match-type"]) then return nil end
	local value_4 = M.text_from_json(fields[""])
	if value_4 == nil and M.is_not_null(fields[""]) then return nil end
	return { collation = value_1, ["negate-condition"] = value_2, ["match-type"] = value_3, [""] = value_4 }
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_carddav_text_match(value)
	--: is(value, List(Urn_ietf_params_xml_ns_carddav_text_match))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_carddav_text_match(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_carddav_text_match_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_carddav_text_match)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_carddav_text_match))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_carddav_text_match_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_param_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_param_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["is-not-defined"]
	if value_1 ~= nil then fields["is-not-defined"] = M.json_from_Map_of_any(value_1) end
	local value_2 = value["text-match"]
	if value_2 ~= nil then fields["text-match"] = M.json_from_Urn_ietf_params_xml_ns_carddav_text_match(value_2) end
	fields.name = M.json_from_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_param_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_param_filter))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields["is-not-defined"])
	if value_1 == nil and M.is_not_null(fields["is-not-defined"]) then return nil end
	local value_2 = M.Urn_ietf_params_xml_ns_carddav_text_match_from_json(fields["text-match"])
	if value_2 == nil and M.is_not_null(fields["text-match"]) then return nil end
	local value_3 = M.text_from_json(fields.name)
	if value_3 == nil then return nil end
	return { ["is-not-defined"] = value_1, ["text-match"] = value_2, name = value_3 }
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_carddav_param_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_carddav_param_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_carddav_param_filter(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_carddav_param_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_carddav_param_filter)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_carddav_param_filter))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_carddav_param_filter_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_prop_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_prop_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["is-not-defined"]
	if value_1 ~= nil then fields["is-not-defined"] = M.json_from_Map_of_any(value_1) end
	local value_2 = value["text-match"]
	if value_2 ~= nil then fields["text-match"] = M.json_from_List_of_Urn_ietf_params_xml_ns_carddav_text_match(value_2) end
	local value_3 = value["param-filter"]
	if value_3 ~= nil then fields["param-filter"] = M.json_from_List_of_Urn_ietf_params_xml_ns_carddav_param_filter(value_3) end
	fields.name = M.json_from_text(value.name)
	local value_5 = value.test
	if value_5 ~= nil then fields.test = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_prop_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_prop_filter))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields["is-not-defined"])
	if value_1 == nil and M.is_not_null(fields["is-not-defined"]) then return nil end
	local value_2 = M.List_of_Urn_ietf_params_xml_ns_carddav_text_match_from_json(fields["text-match"])
	if value_2 == nil and M.is_not_null(fields["text-match"]) then return nil end
	local value_3 = M.List_of_Urn_ietf_params_xml_ns_carddav_param_filter_from_json(fields["param-filter"])
	if value_3 == nil and M.is_not_null(fields["param-filter"]) then return nil end
	local value_4 = M.text_from_json(fields.name)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.test)
	if value_5 == nil and M.is_not_null(fields.test) then return nil end
	return { ["is-not-defined"] = value_1, ["text-match"] = value_2, ["param-filter"] = value_3, name = value_4, test = value_5 }
end

function M.json_from_List_of_Urn_ietf_params_xml_ns_carddav_prop_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_carddav_prop_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Urn_ietf_params_xml_ns_carddav_prop_filter(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Urn_ietf_params_xml_ns_carddav_prop_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_carddav_prop_filter)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Urn_ietf_params_xml_ns_carddav_prop_filter))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Urn_ietf_params_xml_ns_carddav_prop_filter_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["prop-filter"]
	if value_1 ~= nil then fields["prop-filter"] = M.json_from_List_of_Urn_ietf_params_xml_ns_carddav_prop_filter(value_1) end
	local value_2 = value.test
	if value_2 ~= nil then fields.test = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_filter_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_filter))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Urn_ietf_params_xml_ns_carddav_prop_filter_from_json(fields["prop-filter"])
	if value_1 == nil and M.is_not_null(fields["prop-filter"]) then return nil end
	local value_2 = M.text_from_json(fields.test)
	if value_2 == nil and M.is_not_null(fields.test) then return nil end
	return { ["prop-filter"] = value_1, test = value_2 }
end

function M.json_from_Urn_ietf_params_xml_ns_carddav_limit(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_limit)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.nresults = M.json_from_text(value.nresults)
	return { discriminator = "object", fields = fields }
end
function M.Urn_ietf_params_xml_ns_carddav_limit_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_limit))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.nresults)
	if value_1 == nil then return nil end
	return { nresults = value_1 }
end

function M.json_from_Addressbook_query_addressbook_query(value)
	--: is(value, Addressbook_query_addressbook_query)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.allprop
	if value_1 ~= nil then fields.allprop = M.json_from_Map_of_any(value_1) end
	local value_2 = value.propname
	if value_2 ~= nil then fields.propname = M.json_from_Map_of_any(value_2) end
	local value_3 = value.prop
	if value_3 ~= nil then fields.prop = M.json_from_List_of_any(value_3) end
	fields.filter = M.json_from_Urn_ietf_params_xml_ns_carddav_filter(value.filter)
	local value_5 = value.limit
	if value_5 ~= nil then fields.limit = M.json_from_Urn_ietf_params_xml_ns_carddav_limit(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Addressbook_query_addressbook_query_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Addressbook_query_addressbook_query))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.allprop)
	if value_1 == nil and M.is_not_null(fields.allprop) then return nil end
	local value_2 = M.Map_of_any_from_json(fields.propname)
	if value_2 == nil and M.is_not_null(fields.propname) then return nil end
	local value_3 = M.List_of_any_from_json(fields.prop)
	if value_3 == nil and M.is_not_null(fields.prop) then return nil end
	local value_4 = M.Urn_ietf_params_xml_ns_carddav_filter_from_json(fields.filter)
	if value_4 == nil then return nil end
	local value_5 = M.Urn_ietf_params_xml_ns_carddav_limit_from_json(fields.limit)
	if value_5 == nil and M.is_not_null(fields.limit) then return nil end
	return { allprop = value_1, propname = value_2, prop = value_3, filter = value_4, limit = value_5 }
end

function M.json_from_Addressbook_multiget_addressbook_multiget(value)
	--: is(value, Addressbook_multiget_addressbook_multiget)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.allprop
	if value_1 ~= nil then fields.allprop = M.json_from_Map_of_any(value_1) end
	local value_2 = value.propname
	if value_2 ~= nil then fields.propname = M.json_from_Map_of_any(value_2) end
	local value_3 = value.prop
	if value_3 ~= nil then fields.prop = M.json_from_List_of_any(value_3) end
	fields.href = M.json_from_List_of_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.Addressbook_multiget_addressbook_multiget_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Addressbook_multiget_addressbook_multiget))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.allprop)
	if value_1 == nil and M.is_not_null(fields.allprop) then return nil end
	local value_2 = M.Map_of_any_from_json(fields.propname)
	if value_2 == nil and M.is_not_null(fields.propname) then return nil end
	local value_3 = M.List_of_any_from_json(fields.prop)
	if value_3 == nil and M.is_not_null(fields.prop) then return nil end
	local value_4 = M.List_of_text_from_json(fields.href)
	if value_4 == nil then return nil end
	return { allprop = value_1, propname = value_2, prop = value_3, href = value_4 }
end

-- What is there, and its properties.
function M.propfind(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Propfind_arguments)
	--: is(callback, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	local value_2 = arguments.depth
	if value_2 ~= nil then argument_fields.depth = M.json_from_text(value_2) end
	argument_fields.propfind = M.json_from_Propfind_propfind(arguments.propfind)
	return connection.call("propfind", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.DAV_multistatus_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- The content.
function M.get(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Get_arguments)
	--: is(callback, Function({ Optional(Get_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	local value_2 = arguments.range
	if value_2 ~= nil then argument_fields.range = M.json_from_text(value_2) end
	local value_3 = arguments["if-none-match"]
	if value_3 ~= nil then argument_fields["if-none-match"] = M.json_from_text(value_3) end
	return connection.call("get", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Get_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Replaces the content, or makes it.
function M.put(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Put_arguments)
	--: is(callback, Function({ Optional(Put_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	local value_2 = arguments["content-type"]
	if value_2 ~= nil then argument_fields["content-type"] = M.json_from_text(value_2) end
	local value_3 = arguments["if-match"]
	if value_3 ~= nil then argument_fields["if-match"] = M.json_from_text(value_3) end
	local value_4 = arguments["if-none-match"]
	if value_4 ~= nil then argument_fields["if-none-match"] = M.json_from_text(value_4) end
	local value_5 = arguments["if"]
	if value_5 ~= nil then argument_fields["if"] = M.json_from_text(value_5) end
	argument_fields.content = M.json_from_text(arguments.content)
	return connection.call("put", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Put_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Makes a collection; with "mkcol", one of a kind, such as an address book.
function M.mkcol(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Mkcol_arguments)
	--: is(callback, Function({ Optional(Mkcol_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	local value_2 = arguments["if"]
	if value_2 ~= nil then argument_fields["if"] = M.json_from_text(value_2) end
	local value_3 = arguments.mkcol
	if value_3 ~= nil then argument_fields.mkcol = M.json_from_DAV_mkcol(value_3) end
	return connection.call("mkcol", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Mkcol_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- With all that is in it.
function M.delete(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Delete_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	local value_2 = arguments["if-match"]
	if value_2 ~= nil then argument_fields["if-match"] = M.json_from_text(value_2) end
	local value_3 = arguments["if"]
	if value_3 ~= nil then argument_fields["if"] = M.json_from_text(value_3) end
	return connection.call("delete", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.move(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Move_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	argument_fields.destination = M.json_from_text(arguments.destination)
	local value_3 = arguments.overwrite
	if value_3 ~= nil then argument_fields.overwrite = M.json_from_text(value_3) end
	local value_4 = arguments["if-match"]
	if value_4 ~= nil then argument_fields["if-match"] = M.json_from_text(value_4) end
	local value_5 = arguments["if"]
	if value_5 ~= nil then argument_fields["if"] = M.json_from_text(value_5) end
	return connection.call("move", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- What has changed since the sync-token that it gave the last time; all of it for an empty one.
function M.sync_collection(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Sync_collection_arguments)
	--: is(callback, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	argument_fields["sync-collection"] = M.json_from_Sync_collection_sync_collection(arguments["sync-collection"])
	return connection.call("sync-collection", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.DAV_multistatus_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Makes a calendar.
function M.mkcalendar(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Mkcalendar_arguments)
	--: is(callback, Function({ Optional(Mkcalendar_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	argument_fields.mkcalendar = M.json_from_Urn_ietf_params_xml_ns_caldav_mkcalendar(arguments.mkcalendar)
	return connection.call("mkcalendar", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Mkcalendar_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Entries that a filter lets through.
function M.calendar_query(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Calendar_query_arguments)
	--: is(callback, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	local value_2 = arguments.depth
	if value_2 ~= nil then argument_fields.depth = M.json_from_text(value_2) end
	argument_fields["calendar-query"] = M.json_from_Calendar_query_calendar_query(arguments["calendar-query"])
	return connection.call("calendar-query", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.DAV_multistatus_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Several entries by their places.
function M.calendar_multiget(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Calendar_multiget_arguments)
	--: is(callback, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	argument_fields["calendar-multiget"] = M.json_from_Calendar_multiget_calendar_multiget(arguments["calendar-multiget"])
	return connection.call("calendar-multiget", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.DAV_multistatus_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Contacts that a filter lets through.
function M.addressbook_query(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Addressbook_query_arguments)
	--: is(callback, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	local value_2 = arguments.depth
	if value_2 ~= nil then argument_fields.depth = M.json_from_text(value_2) end
	argument_fields["addressbook-query"] = M.json_from_Addressbook_query_addressbook_query(arguments["addressbook-query"])
	return connection.call("addressbook-query", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.DAV_multistatus_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Several contacts by their places.
function M.addressbook_multiget(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Addressbook_multiget_arguments)
	--: is(callback, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.href = M.json_from_text(arguments.href)
	argument_fields["addressbook-multiget"] = M.json_from_Addressbook_multiget_addressbook_multiget(arguments["addressbook-multiget"])
	return connection.call("addressbook-multiget", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.DAV_multistatus_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
