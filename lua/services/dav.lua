-- From dav. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Propfind_propfind = { propname = Optional(Map(String, Json)), allprop = Optional(Map(String, Json)), include = Optional(Map(String, Json)), prop = Optional(List(Json)) }
--: Propfind_takes = { href = String, depth = Optional(OneOf("0", "1", "infinity")), propfind = Propfind_propfind }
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
--: Get_takes = { href = String, range = Optional(String), ["if-none-match"] = Optional(String) }
--: Get_gives = { etag = Optional(String), content = Optional(String) }
--: Put_takes = { href = String, ["content-type"] = Optional(String), ["if-match"] = Optional(String), ["if-none-match"] = Optional(String), ["if"] = Optional(String), content = String }
--: Put_gives = { etag = Optional(String), dav = Optional(String), allow = Optional(String), length = Optional(String), ["content-type"] = Optional(String) }
--: DAV_set = { prop = DAV_prop }
--: DAV_mkcol = { set = List(DAV_set) }
--: Mkcol_takes = { href = String, ["if"] = Optional(String), mkcol = Optional(DAV_mkcol) }
--: Mkcol_gives = { etag = Optional(String), dav = Optional(String), allow = Optional(String), length = Optional(String), ["content-type"] = Optional(String) }
--: Delete_takes = { href = String, ["if-match"] = Optional(String), ["if"] = Optional(String) }
--: Move_takes = { href = String, destination = String, overwrite = Optional(OneOf("T", "F")), ["if-match"] = Optional(String), ["if"] = Optional(String) }
--: Sync_collection_sync_collection = { ["sync-token"] = String, ["sync-level"] = String, limit = Optional(Json), prop = List(Json) }
--: Sync_collection_takes = { href = String, ["sync-collection"] = Sync_collection_sync_collection }
--: Urn_ietf_params_xml_ns_caldav_mkcalendar = { set = DAV_set }
--: Mkcalendar_takes = { href = String, mkcalendar = Urn_ietf_params_xml_ns_caldav_mkcalendar }
--: Mkcalendar_gives = { etag = Optional(String), dav = Optional(String), allow = Optional(String), length = Optional(String), ["content-type"] = Optional(String) }
--: Urn_ietf_params_xml_ns_caldav_time_range = { start = Optional(String), ["end"] = Optional(String) }
--: Urn_ietf_params_xml_ns_caldav_text_match = { collation = Optional(String), ["negate-condition"] = Optional(String), [""] = Optional(String) }
--: Urn_ietf_params_xml_ns_caldav_param_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["text-match"] = Optional(Urn_ietf_params_xml_ns_caldav_text_match), name = String }
--: Urn_ietf_params_xml_ns_caldav_prop_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["time-range"] = Optional(Urn_ietf_params_xml_ns_caldav_time_range), ["text-match"] = Optional(Urn_ietf_params_xml_ns_caldav_text_match), ["param-filter"] = Optional(List(Urn_ietf_params_xml_ns_caldav_param_filter)), name = String }
--: Urn_ietf_params_xml_ns_caldav_comp_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["time-range"] = Optional(Urn_ietf_params_xml_ns_caldav_time_range), ["prop-filter"] = Optional(List(Urn_ietf_params_xml_ns_caldav_prop_filter)), ["comp-filter"] = Optional(List(Urn_ietf_params_xml_ns_caldav_comp_filter)), name = String }
--: Urn_ietf_params_xml_ns_caldav_filter = { ["comp-filter"] = Urn_ietf_params_xml_ns_caldav_comp_filter }
--: Calendar_query_calendar_query = { allprop = Optional(Map(String, Json)), propname = Optional(Map(String, Json)), prop = Optional(List(Json)), filter = Urn_ietf_params_xml_ns_caldav_filter, timezone = Optional(String) }
--: Calendar_query_takes = { href = String, depth = Optional(OneOf("0", "1", "infinity")), ["calendar-query"] = Calendar_query_calendar_query }
--: Calendar_multiget_calendar_multiget = { allprop = Optional(Map(String, Json)), propname = Optional(Map(String, Json)), prop = Optional(List(Json)), href = List(String) }
--: Calendar_multiget_takes = { href = String, ["calendar-multiget"] = Calendar_multiget_calendar_multiget }
--: Urn_ietf_params_xml_ns_carddav_text_match = { collation = Optional(String), ["negate-condition"] = Optional(String), ["match-type"] = Optional(String), [""] = Optional(String) }
--: Urn_ietf_params_xml_ns_carddav_param_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["text-match"] = Optional(Urn_ietf_params_xml_ns_carddav_text_match), name = String }
--: Urn_ietf_params_xml_ns_carddav_prop_filter = { ["is-not-defined"] = Optional(Map(String, Json)), ["text-match"] = Optional(List(Urn_ietf_params_xml_ns_carddav_text_match)), ["param-filter"] = Optional(List(Urn_ietf_params_xml_ns_carddav_param_filter)), name = String, test = Optional(String) }
--: Urn_ietf_params_xml_ns_carddav_filter = { ["prop-filter"] = Optional(List(Urn_ietf_params_xml_ns_carddav_prop_filter)), test = Optional(String) }
--: Urn_ietf_params_xml_ns_carddav_limit = { nresults = String }
--: Addressbook_query_addressbook_query = { allprop = Optional(Map(String, Json)), propname = Optional(Map(String, Json)), prop = Optional(List(Json)), filter = Urn_ietf_params_xml_ns_carddav_filter, limit = Optional(Urn_ietf_params_xml_ns_carddav_limit) }
--: Addressbook_query_takes = { href = String, depth = Optional(OneOf("0", "1", "infinity")), ["addressbook-query"] = Addressbook_query_addressbook_query }
--: Addressbook_multiget_addressbook_multiget = { allprop = Optional(Map(String, Json)), propname = Optional(Map(String, Json)), prop = Optional(List(Json)), href = List(String) }
--: Addressbook_multiget_takes = { href = String, ["addressbook-multiget"] = Addressbook_multiget_addressbook_multiget }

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

function M.write_Map_of_any(value)
	--: is(value, Map(String, Json))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_any(one) end
	return { discriminator = "object", fields = fields }
end
function M.read_Map_of_any(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Json)))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Json))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_any(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end

function M.write_List_of_any(value)
	--: is(value, List(Json))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_any(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_any(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Json)))
	local items, own = schema.items(value), {}
	--: is(own, List(Json))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_any(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Propfind_propfind(value)
	--: is(value, Propfind_propfind)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.propname
	if v1 ~= nil then fields.propname = M.write_Map_of_any(v1) end
	local v2 = value.allprop
	if v2 ~= nil then fields.allprop = M.write_Map_of_any(v2) end
	local v3 = value.include
	if v3 ~= nil then fields.include = M.write_Map_of_any(v3) end
	local v4 = value.prop
	if v4 ~= nil then fields.prop = M.write_List_of_any(v4) end
	return { discriminator = "object", fields = fields }
end
function M.read_Propfind_propfind(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Propfind_propfind))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.propname)
	if v1 == nil and M.is_something(fields.propname) then return nil end
	local v2 = M.read_Map_of_any(fields.allprop)
	if v2 == nil and M.is_something(fields.allprop) then return nil end
	local v3 = M.read_Map_of_any(fields.include)
	if v3 == nil and M.is_something(fields.include) then return nil end
	local v4 = M.read_List_of_any(fields.prop)
	if v4 == nil and M.is_something(fields.prop) then return nil end
	return { propname = v1, allprop = v2, include = v3, prop = v4 }
end

function M.write_List_of_text(value)
	--: is(value, List(String))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_text(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_text(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(String)))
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

function M.write_DAV_lockscope(value)
	--: is(value, DAV_lockscope)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.exclusive
	if v1 ~= nil then fields.exclusive = M.write_Map_of_any(v1) end
	local v2 = value.shared
	if v2 ~= nil then fields.shared = M.write_Map_of_any(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_lockscope(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_lockscope))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.exclusive)
	if v1 == nil and M.is_something(fields.exclusive) then return nil end
	local v2 = M.read_Map_of_any(fields.shared)
	if v2 == nil and M.is_something(fields.shared) then return nil end
	return { exclusive = v1, shared = v2 }
end

function M.write_DAV_locktype(value)
	--: is(value, DAV_locktype)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.write = M.write_Map_of_any(value.write)
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_locktype(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_locktype))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.write)
	if v1 == nil then return nil end
	return { write = v1 }
end

function M.write_DAV_locktoken(value)
	--: is(value, DAV_locktoken)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.href = M.write_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_locktoken(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_locktoken))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.href)
	if v1 == nil then return nil end
	return { href = v1 }
end

function M.write_DAV_lockroot(value)
	--: is(value, DAV_lockroot)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.href = M.write_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_lockroot(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_lockroot))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.href)
	if v1 == nil then return nil end
	return { href = v1 }
end

function M.write_DAV_activelock(value)
	--: is(value, DAV_activelock)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.lockscope = M.write_DAV_lockscope(value.lockscope)
	fields.locktype = M.write_DAV_locktype(value.locktype)
	fields.depth = M.write_text(value.depth)
	local v4 = value.owner
	if v4 ~= nil then fields.owner = M.write_Map_of_any(v4) end
	local v5 = value.timeout
	if v5 ~= nil then fields.timeout = M.write_text(v5) end
	local v6 = value.locktoken
	if v6 ~= nil then fields.locktoken = M.write_DAV_locktoken(v6) end
	fields.lockroot = M.write_DAV_lockroot(value.lockroot)
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_activelock(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_activelock))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_DAV_lockscope(fields.lockscope)
	if v1 == nil then return nil end
	local v2 = M.read_DAV_locktype(fields.locktype)
	if v2 == nil then return nil end
	local v3 = M.read_text(fields.depth)
	if v3 == nil then return nil end
	local v4 = M.read_Map_of_any(fields.owner)
	if v4 == nil and M.is_something(fields.owner) then return nil end
	local v5 = M.read_text(fields.timeout)
	if v5 == nil and M.is_something(fields.timeout) then return nil end
	local v6 = M.read_DAV_locktoken(fields.locktoken)
	if v6 == nil and M.is_something(fields.locktoken) then return nil end
	local v7 = M.read_DAV_lockroot(fields.lockroot)
	if v7 == nil then return nil end
	return { lockscope = v1, locktype = v2, depth = v3, owner = v4, timeout = v5, locktoken = v6, lockroot = v7 }
end

function M.write_List_of_DAV_activelock(value)
	--: is(value, List(DAV_activelock))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_DAV_activelock(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_DAV_activelock(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_activelock)))
	local items, own = schema.items(value), {}
	--: is(own, List(DAV_activelock))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_DAV_activelock(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_DAV_lockdiscovery(value)
	--: is(value, DAV_lockdiscovery)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.activelock
	if v1 ~= nil then fields.activelock = M.write_List_of_DAV_activelock(v1) end
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_lockdiscovery(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_lockdiscovery))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_DAV_activelock(fields.activelock)
	if v1 == nil and M.is_something(fields.activelock) then return nil end
	return { activelock = v1 }
end

function M.write_DAV_lockentry(value)
	--: is(value, DAV_lockentry)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.lockscope = M.write_DAV_lockscope(value.lockscope)
	fields.locktype = M.write_DAV_locktype(value.locktype)
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_lockentry(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_lockentry))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_DAV_lockscope(fields.lockscope)
	if v1 == nil then return nil end
	local v2 = M.read_DAV_locktype(fields.locktype)
	if v2 == nil then return nil end
	return { lockscope = v1, locktype = v2 }
end

function M.write_List_of_DAV_lockentry(value)
	--: is(value, List(DAV_lockentry))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_DAV_lockentry(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_DAV_lockentry(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_lockentry)))
	local items, own = schema.items(value), {}
	--: is(own, List(DAV_lockentry))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_DAV_lockentry(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_DAV_supportedlock(value)
	--: is(value, DAV_supportedlock)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.lockentry
	if v1 ~= nil then fields.lockentry = M.write_List_of_DAV_lockentry(v1) end
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_supportedlock(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_supportedlock))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_DAV_lockentry(fields.lockentry)
	if v1 == nil and M.is_something(fields.lockentry) then return nil end
	return { lockentry = v1 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_prop(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_prop)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.name = M.write_text(value.name)
	local v2 = value.novalue
	if v2 ~= nil then fields.novalue = M.write_text(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_prop(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_prop))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.name)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.novalue)
	if v2 == nil and M.is_something(fields.novalue) then return nil end
	return { name = v1, novalue = v2 }
end

function M.write_List_of_Urn_ietf_params_xml_ns_caldav_prop(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_prop))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_caldav_prop(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_caldav_prop(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_prop)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_caldav_prop))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_caldav_prop(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_List_of_Urn_ietf_params_xml_ns_caldav_comp(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_comp))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_caldav_comp(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_caldav_comp(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_comp)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_caldav_comp))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_caldav_comp(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Urn_ietf_params_xml_ns_caldav_comp(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_comp)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.allprop
	if v1 ~= nil then fields.allprop = M.write_Map_of_any(v1) end
	local v2 = value.prop
	if v2 ~= nil then fields.prop = M.write_List_of_Urn_ietf_params_xml_ns_caldav_prop(v2) end
	local v3 = value.allcomp
	if v3 ~= nil then fields.allcomp = M.write_Map_of_any(v3) end
	local v4 = value.comp
	if v4 ~= nil then fields.comp = M.write_List_of_Urn_ietf_params_xml_ns_caldav_comp(v4) end
	fields.name = M.write_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_comp(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_comp))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.allprop)
	if v1 == nil and M.is_something(fields.allprop) then return nil end
	local v2 = M.read_List_of_Urn_ietf_params_xml_ns_caldav_prop(fields.prop)
	if v2 == nil and M.is_something(fields.prop) then return nil end
	local v3 = M.read_Map_of_any(fields.allcomp)
	if v3 == nil and M.is_something(fields.allcomp) then return nil end
	local v4 = M.read_List_of_Urn_ietf_params_xml_ns_caldav_comp(fields.comp)
	if v4 == nil and M.is_something(fields.comp) then return nil end
	local v5 = M.read_text(fields.name)
	if v5 == nil then return nil end
	return { allprop = v1, prop = v2, allcomp = v3, comp = v4, name = v5 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.comp
	if v1 ~= nil then fields.comp = M.write_List_of_Urn_ietf_params_xml_ns_caldav_comp(v1) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Urn_ietf_params_xml_ns_caldav_comp(fields.comp)
	if v1 == nil and M.is_something(fields.comp) then return nil end
	return { comp = v1 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_calendar_data(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_calendar_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["content-type"]
	if v1 ~= nil then fields["content-type"] = M.write_text(v1) end
	local v2 = value.version
	if v2 ~= nil then fields.version = M.write_text(v2) end
	local v3 = value[""]
	if v3 ~= nil then fields[""] = M.write_text(v3) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_calendar_data(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_calendar_data))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields["content-type"])
	if v1 == nil and M.is_something(fields["content-type"]) then return nil end
	local v2 = M.read_text(fields.version)
	if v2 == nil and M.is_something(fields.version) then return nil end
	local v3 = M.read_text(fields[""])
	if v3 == nil and M.is_something(fields[""]) then return nil end
	return { ["content-type"] = v1, version = v2, [""] = v3 }
end

function M.write_List_of_Urn_ietf_params_xml_ns_caldav_calendar_data(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_calendar_data))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_caldav_calendar_data(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_caldav_calendar_data(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_calendar_data)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_caldav_calendar_data))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_caldav_calendar_data(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Urn_ietf_params_xml_ns_caldav_supported_calendar_data(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_supported_calendar_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields["calendar-data"] = M.write_List_of_Urn_ietf_params_xml_ns_caldav_calendar_data(value["calendar-data"])
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_supported_calendar_data(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_supported_calendar_data))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Urn_ietf_params_xml_ns_caldav_calendar_data(fields["calendar-data"])
	if v1 == nil then return nil end
	return { ["calendar-data"] = v1 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_calendar_home_set(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_calendar_home_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.href
	if v1 ~= nil then fields.href = M.write_List_of_text(v1) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_calendar_home_set(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_calendar_home_set))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_text(fields.href)
	if v1 == nil and M.is_something(fields.href) then return nil end
	return { href = v1 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_supported_collation_set(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_supported_collation_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["supported-collation"]
	if v1 ~= nil then fields["supported-collation"] = M.write_List_of_text(v1) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_supported_collation_set(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_supported_collation_set))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_text(fields["supported-collation"])
	if v1 == nil and M.is_something(fields["supported-collation"]) then return nil end
	return { ["supported-collation"] = v1 }
end

function M.write_Urn_ietf_params_xml_ns_carddav_address_data_type(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_address_data_type)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["content-type"]
	if v1 ~= nil then fields["content-type"] = M.write_text(v1) end
	local v2 = value.version
	if v2 ~= nil then fields.version = M.write_text(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_address_data_type(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_address_data_type))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields["content-type"])
	if v1 == nil and M.is_something(fields["content-type"]) then return nil end
	local v2 = M.read_text(fields.version)
	if v2 == nil and M.is_something(fields.version) then return nil end
	return { ["content-type"] = v1, version = v2 }
end

function M.write_List_of_Urn_ietf_params_xml_ns_carddav_address_data_type(value)
	--: is(value, List(Urn_ietf_params_xml_ns_carddav_address_data_type))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_carddav_address_data_type(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_carddav_address_data_type(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_carddav_address_data_type)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_carddav_address_data_type))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_carddav_address_data_type(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Urn_ietf_params_xml_ns_carddav_supported_address_data(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_supported_address_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields["address-data-type"] = M.write_List_of_Urn_ietf_params_xml_ns_carddav_address_data_type(value["address-data-type"])
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_supported_address_data(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_supported_address_data))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Urn_ietf_params_xml_ns_carddav_address_data_type(fields["address-data-type"])
	if v1 == nil then return nil end
	return { ["address-data-type"] = v1 }
end

function M.write_Urn_ietf_params_xml_ns_carddav_addressbook_home_set(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_addressbook_home_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.href
	if v1 ~= nil then fields.href = M.write_List_of_text(v1) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_addressbook_home_set(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_addressbook_home_set))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_text(fields.href)
	if v1 == nil and M.is_something(fields.href) then return nil end
	return { href = v1 }
end

function M.write_Urn_ietf_params_xml_ns_carddav_principal_address(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_principal_address)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.href = M.write_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_principal_address(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_principal_address))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.href)
	if v1 == nil then return nil end
	return { href = v1 }
end

function M.write_DAV_resourcetype(value)
	--: is(value, DAV_resourcetype)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.collection
	if v1 ~= nil then fields.collection = M.write_Map_of_any(v1) end
	local v2 = value.calendar
	if v2 ~= nil then fields.calendar = M.write_Map_of_any(v2) end
	local v3 = value.addressbook
	if v3 ~= nil then fields.addressbook = M.write_Map_of_any(v3) end
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_resourcetype(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_resourcetype))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.collection)
	if v1 == nil and M.is_something(fields.collection) then return nil end
	local v2 = M.read_Map_of_any(fields.calendar)
	if v2 == nil and M.is_something(fields.calendar) then return nil end
	local v3 = M.read_Map_of_any(fields.addressbook)
	if v3 == nil and M.is_something(fields.addressbook) then return nil end
	return { collection = v1, calendar = v2, addressbook = v3 }
end

function M.write_DAV_current_user_principal(value)
	--: is(value, DAV_current_user_principal)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.href
	if v1 ~= nil then fields.href = M.write_text(v1) end
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_current_user_principal(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_current_user_principal))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.href)
	if v1 == nil and M.is_something(fields.href) then return nil end
	return { href = v1 }
end

function M.write_Urn_ietf_params_xml_ns_carddav_address_data(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_address_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["content-type"]
	if v1 ~= nil then fields["content-type"] = M.write_text(v1) end
	local v2 = value.version
	if v2 ~= nil then fields.version = M.write_text(v2) end
	local v3 = value[""]
	if v3 ~= nil then fields[""] = M.write_text(v3) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_address_data(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_address_data))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields["content-type"])
	if v1 == nil and M.is_something(fields["content-type"]) then return nil end
	local v2 = M.read_text(fields.version)
	if v2 == nil and M.is_something(fields.version) then return nil end
	local v3 = M.read_text(fields[""])
	if v3 == nil and M.is_something(fields[""]) then return nil end
	return { ["content-type"] = v1, version = v2, [""] = v3 }
end

function M.write_DAV_prop(value)
	--: is(value, DAV_prop)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.creationdate
	if v1 ~= nil then fields.creationdate = M.write_text(v1) end
	local v2 = value.displayname
	if v2 ~= nil then fields.displayname = M.write_text(v2) end
	local v3 = value.getcontentlanguage
	if v3 ~= nil then fields.getcontentlanguage = M.write_text(v3) end
	local v4 = value.getcontentlength
	if v4 ~= nil then fields.getcontentlength = M.write_text(v4) end
	local v5 = value.getcontenttype
	if v5 ~= nil then fields.getcontenttype = M.write_text(v5) end
	local v6 = value.getetag
	if v6 ~= nil then fields.getetag = M.write_text(v6) end
	local v7 = value.getlastmodified
	if v7 ~= nil then fields.getlastmodified = M.write_text(v7) end
	local v8 = value.lockdiscovery
	if v8 ~= nil then fields.lockdiscovery = M.write_DAV_lockdiscovery(v8) end
	local v9 = value.supportedlock
	if v9 ~= nil then fields.supportedlock = M.write_DAV_supportedlock(v9) end
	local v10 = value["sync-token"]
	if v10 ~= nil then fields["sync-token"] = M.write_text(v10) end
	local v11 = value["calendar-description"]
	if v11 ~= nil then fields["calendar-description"] = M.write_text(v11) end
	local v12 = value["calendar-timezone"]
	if v12 ~= nil then fields["calendar-timezone"] = M.write_text(v12) end
	local v13 = value["supported-calendar-component-set"]
	if v13 ~= nil then fields["supported-calendar-component-set"] = M.write_Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set(v13) end
	local v14 = value["supported-calendar-data"]
	if v14 ~= nil then fields["supported-calendar-data"] = M.write_Urn_ietf_params_xml_ns_caldav_supported_calendar_data(v14) end
	local v15 = value["max-resource-size"]
	if v15 ~= nil then fields["max-resource-size"] = M.write_text(v15) end
	local v16 = value["min-date-time"]
	if v16 ~= nil then fields["min-date-time"] = M.write_text(v16) end
	local v17 = value["max-date-time"]
	if v17 ~= nil then fields["max-date-time"] = M.write_text(v17) end
	local v18 = value["max-instances"]
	if v18 ~= nil then fields["max-instances"] = M.write_text(v18) end
	local v19 = value["max-attendees-per-instance"]
	if v19 ~= nil then fields["max-attendees-per-instance"] = M.write_text(v19) end
	local v20 = value["calendar-home-set"]
	if v20 ~= nil then fields["calendar-home-set"] = M.write_Urn_ietf_params_xml_ns_caldav_calendar_home_set(v20) end
	local v21 = value["supported-collation-set"]
	if v21 ~= nil then fields["supported-collation-set"] = M.write_Urn_ietf_params_xml_ns_caldav_supported_collation_set(v21) end
	local v22 = value["addressbook-description"]
	if v22 ~= nil then fields["addressbook-description"] = M.write_text(v22) end
	local v23 = value["supported-address-data"]
	if v23 ~= nil then fields["supported-address-data"] = M.write_Urn_ietf_params_xml_ns_carddav_supported_address_data(v23) end
	local v24 = value["addressbook-home-set"]
	if v24 ~= nil then fields["addressbook-home-set"] = M.write_Urn_ietf_params_xml_ns_carddav_addressbook_home_set(v24) end
	local v25 = value["principal-address"]
	if v25 ~= nil then fields["principal-address"] = M.write_Urn_ietf_params_xml_ns_carddav_principal_address(v25) end
	local v26 = value.resourcetype
	if v26 ~= nil then fields.resourcetype = M.write_DAV_resourcetype(v26) end
	local v27 = value["current-user-principal"]
	if v27 ~= nil then fields["current-user-principal"] = M.write_DAV_current_user_principal(v27) end
	local v28 = value["calendar-data"]
	if v28 ~= nil then fields["calendar-data"] = M.write_Urn_ietf_params_xml_ns_caldav_calendar_data(v28) end
	local v29 = value["address-data"]
	if v29 ~= nil then fields["address-data"] = M.write_Urn_ietf_params_xml_ns_carddav_address_data(v29) end
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_prop(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_prop))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.creationdate)
	if v1 == nil and M.is_something(fields.creationdate) then return nil end
	local v2 = M.read_text(fields.displayname)
	if v2 == nil and M.is_something(fields.displayname) then return nil end
	local v3 = M.read_text(fields.getcontentlanguage)
	if v3 == nil and M.is_something(fields.getcontentlanguage) then return nil end
	local v4 = M.read_text(fields.getcontentlength)
	if v4 == nil and M.is_something(fields.getcontentlength) then return nil end
	local v5 = M.read_text(fields.getcontenttype)
	if v5 == nil and M.is_something(fields.getcontenttype) then return nil end
	local v6 = M.read_text(fields.getetag)
	if v6 == nil and M.is_something(fields.getetag) then return nil end
	local v7 = M.read_text(fields.getlastmodified)
	if v7 == nil and M.is_something(fields.getlastmodified) then return nil end
	local v8 = M.read_DAV_lockdiscovery(fields.lockdiscovery)
	if v8 == nil and M.is_something(fields.lockdiscovery) then return nil end
	local v9 = M.read_DAV_supportedlock(fields.supportedlock)
	if v9 == nil and M.is_something(fields.supportedlock) then return nil end
	local v10 = M.read_text(fields["sync-token"])
	if v10 == nil and M.is_something(fields["sync-token"]) then return nil end
	local v11 = M.read_text(fields["calendar-description"])
	if v11 == nil and M.is_something(fields["calendar-description"]) then return nil end
	local v12 = M.read_text(fields["calendar-timezone"])
	if v12 == nil and M.is_something(fields["calendar-timezone"]) then return nil end
	local v13 = M.read_Urn_ietf_params_xml_ns_caldav_supported_calendar_component_set(fields["supported-calendar-component-set"])
	if v13 == nil and M.is_something(fields["supported-calendar-component-set"]) then return nil end
	local v14 = M.read_Urn_ietf_params_xml_ns_caldav_supported_calendar_data(fields["supported-calendar-data"])
	if v14 == nil and M.is_something(fields["supported-calendar-data"]) then return nil end
	local v15 = M.read_text(fields["max-resource-size"])
	if v15 == nil and M.is_something(fields["max-resource-size"]) then return nil end
	local v16 = M.read_text(fields["min-date-time"])
	if v16 == nil and M.is_something(fields["min-date-time"]) then return nil end
	local v17 = M.read_text(fields["max-date-time"])
	if v17 == nil and M.is_something(fields["max-date-time"]) then return nil end
	local v18 = M.read_text(fields["max-instances"])
	if v18 == nil and M.is_something(fields["max-instances"]) then return nil end
	local v19 = M.read_text(fields["max-attendees-per-instance"])
	if v19 == nil and M.is_something(fields["max-attendees-per-instance"]) then return nil end
	local v20 = M.read_Urn_ietf_params_xml_ns_caldav_calendar_home_set(fields["calendar-home-set"])
	if v20 == nil and M.is_something(fields["calendar-home-set"]) then return nil end
	local v21 = M.read_Urn_ietf_params_xml_ns_caldav_supported_collation_set(fields["supported-collation-set"])
	if v21 == nil and M.is_something(fields["supported-collation-set"]) then return nil end
	local v22 = M.read_text(fields["addressbook-description"])
	if v22 == nil and M.is_something(fields["addressbook-description"]) then return nil end
	local v23 = M.read_Urn_ietf_params_xml_ns_carddav_supported_address_data(fields["supported-address-data"])
	if v23 == nil and M.is_something(fields["supported-address-data"]) then return nil end
	local v24 = M.read_Urn_ietf_params_xml_ns_carddav_addressbook_home_set(fields["addressbook-home-set"])
	if v24 == nil and M.is_something(fields["addressbook-home-set"]) then return nil end
	local v25 = M.read_Urn_ietf_params_xml_ns_carddav_principal_address(fields["principal-address"])
	if v25 == nil and M.is_something(fields["principal-address"]) then return nil end
	local v26 = M.read_DAV_resourcetype(fields.resourcetype)
	if v26 == nil and M.is_something(fields.resourcetype) then return nil end
	local v27 = M.read_DAV_current_user_principal(fields["current-user-principal"])
	if v27 == nil and M.is_something(fields["current-user-principal"]) then return nil end
	local v28 = M.read_Urn_ietf_params_xml_ns_caldav_calendar_data(fields["calendar-data"])
	if v28 == nil and M.is_something(fields["calendar-data"]) then return nil end
	local v29 = M.read_Urn_ietf_params_xml_ns_carddav_address_data(fields["address-data"])
	if v29 == nil and M.is_something(fields["address-data"]) then return nil end
	return { creationdate = v1, displayname = v2, getcontentlanguage = v3, getcontentlength = v4, getcontenttype = v5, getetag = v6, getlastmodified = v7, lockdiscovery = v8, supportedlock = v9, ["sync-token"] = v10, ["calendar-description"] = v11, ["calendar-timezone"] = v12, ["supported-calendar-component-set"] = v13, ["supported-calendar-data"] = v14, ["max-resource-size"] = v15, ["min-date-time"] = v16, ["max-date-time"] = v17, ["max-instances"] = v18, ["max-attendees-per-instance"] = v19, ["calendar-home-set"] = v20, ["supported-collation-set"] = v21, ["addressbook-description"] = v22, ["supported-address-data"] = v23, ["addressbook-home-set"] = v24, ["principal-address"] = v25, resourcetype = v26, ["current-user-principal"] = v27, ["calendar-data"] = v28, ["address-data"] = v29 }
end

function M.write_DAV_propstat(value)
	--: is(value, DAV_propstat)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.prop = M.write_DAV_prop(value.prop)
	fields.status = M.write_text(value.status)
	local v3 = value.error
	if v3 ~= nil then fields.error = M.write_Map_of_any(v3) end
	local v4 = value.responsedescription
	if v4 ~= nil then fields.responsedescription = M.write_text(v4) end
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_propstat(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_propstat))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_DAV_prop(fields.prop)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.status)
	if v2 == nil then return nil end
	local v3 = M.read_Map_of_any(fields.error)
	if v3 == nil and M.is_something(fields.error) then return nil end
	local v4 = M.read_text(fields.responsedescription)
	if v4 == nil and M.is_something(fields.responsedescription) then return nil end
	return { prop = v1, status = v2, error = v3, responsedescription = v4 }
end

function M.write_List_of_DAV_propstat(value)
	--: is(value, List(DAV_propstat))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_DAV_propstat(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_DAV_propstat(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_propstat)))
	local items, own = schema.items(value), {}
	--: is(own, List(DAV_propstat))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_DAV_propstat(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_DAV_location(value)
	--: is(value, DAV_location)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.href = M.write_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_location(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_location))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.href)
	if v1 == nil then return nil end
	return { href = v1 }
end

function M.write_DAV_response(value)
	--: is(value, DAV_response)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.href
	if v1 ~= nil then fields.href = M.write_List_of_text(v1) end
	local v2 = value.status
	if v2 ~= nil then fields.status = M.write_text(v2) end
	local v3 = value.propstat
	if v3 ~= nil then fields.propstat = M.write_List_of_DAV_propstat(v3) end
	local v4 = value.error
	if v4 ~= nil then fields.error = M.write_Map_of_any(v4) end
	local v5 = value.responsedescription
	if v5 ~= nil then fields.responsedescription = M.write_text(v5) end
	local v6 = value.location
	if v6 ~= nil then fields.location = M.write_DAV_location(v6) end
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_response(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_response))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_text(fields.href)
	if v1 == nil and M.is_something(fields.href) then return nil end
	local v2 = M.read_text(fields.status)
	if v2 == nil and M.is_something(fields.status) then return nil end
	local v3 = M.read_List_of_DAV_propstat(fields.propstat)
	if v3 == nil and M.is_something(fields.propstat) then return nil end
	local v4 = M.read_Map_of_any(fields.error)
	if v4 == nil and M.is_something(fields.error) then return nil end
	local v5 = M.read_text(fields.responsedescription)
	if v5 == nil and M.is_something(fields.responsedescription) then return nil end
	local v6 = M.read_DAV_location(fields.location)
	if v6 == nil and M.is_something(fields.location) then return nil end
	return { href = v1, status = v2, propstat = v3, error = v4, responsedescription = v5, location = v6 }
end

function M.write_List_of_DAV_response(value)
	--: is(value, List(DAV_response))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_DAV_response(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_DAV_response(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_response)))
	local items, own = schema.items(value), {}
	--: is(own, List(DAV_response))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_DAV_response(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_DAV_multistatus(value)
	--: is(value, DAV_multistatus)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.response
	if v1 ~= nil then fields.response = M.write_List_of_DAV_response(v1) end
	local v2 = value.responsedescription
	if v2 ~= nil then fields.responsedescription = M.write_text(v2) end
	local v3 = value["sync-token"]
	if v3 ~= nil then fields["sync-token"] = M.write_text(v3) end
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_multistatus(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_multistatus))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_DAV_response(fields.response)
	if v1 == nil and M.is_something(fields.response) then return nil end
	local v2 = M.read_text(fields.responsedescription)
	if v2 == nil and M.is_something(fields.responsedescription) then return nil end
	local v3 = M.read_text(fields["sync-token"])
	if v3 == nil and M.is_something(fields["sync-token"]) then return nil end
	return { response = v1, responsedescription = v2, ["sync-token"] = v3 }
end

function M.write_Get_gives(value)
	--: is(value, Get_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.etag
	if v1 ~= nil then fields.etag = M.write_text(v1) end
	local v2 = value.content
	if v2 ~= nil then fields.content = M.write_text(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_Get_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Get_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.etag)
	if v1 == nil and M.is_something(fields.etag) then return nil end
	local v2 = M.read_text(fields.content)
	if v2 == nil and M.is_something(fields.content) then return nil end
	return { etag = v1, content = v2 }
end

function M.write_Put_gives(value)
	--: is(value, Put_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.etag
	if v1 ~= nil then fields.etag = M.write_text(v1) end
	local v2 = value.dav
	if v2 ~= nil then fields.dav = M.write_text(v2) end
	local v3 = value.allow
	if v3 ~= nil then fields.allow = M.write_text(v3) end
	local v4 = value.length
	if v4 ~= nil then fields.length = M.write_text(v4) end
	local v5 = value["content-type"]
	if v5 ~= nil then fields["content-type"] = M.write_text(v5) end
	return { discriminator = "object", fields = fields }
end
function M.read_Put_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Put_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.etag)
	if v1 == nil and M.is_something(fields.etag) then return nil end
	local v2 = M.read_text(fields.dav)
	if v2 == nil and M.is_something(fields.dav) then return nil end
	local v3 = M.read_text(fields.allow)
	if v3 == nil and M.is_something(fields.allow) then return nil end
	local v4 = M.read_text(fields.length)
	if v4 == nil and M.is_something(fields.length) then return nil end
	local v5 = M.read_text(fields["content-type"])
	if v5 == nil and M.is_something(fields["content-type"]) then return nil end
	return { etag = v1, dav = v2, allow = v3, length = v4, ["content-type"] = v5 }
end

function M.write_DAV_set(value)
	--: is(value, DAV_set)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.prop = M.write_DAV_prop(value.prop)
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_set(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_set))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_DAV_prop(fields.prop)
	if v1 == nil then return nil end
	return { prop = v1 }
end

function M.write_List_of_DAV_set(value)
	--: is(value, List(DAV_set))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_DAV_set(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_DAV_set(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(DAV_set)))
	local items, own = schema.items(value), {}
	--: is(own, List(DAV_set))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_DAV_set(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_DAV_mkcol(value)
	--: is(value, DAV_mkcol)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.set = M.write_List_of_DAV_set(value.set)
	return { discriminator = "object", fields = fields }
end
function M.read_DAV_mkcol(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DAV_mkcol))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_DAV_set(fields.set)
	if v1 == nil then return nil end
	return { set = v1 }
end

function M.write_Mkcol_gives(value)
	--: is(value, Mkcol_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.etag
	if v1 ~= nil then fields.etag = M.write_text(v1) end
	local v2 = value.dav
	if v2 ~= nil then fields.dav = M.write_text(v2) end
	local v3 = value.allow
	if v3 ~= nil then fields.allow = M.write_text(v3) end
	local v4 = value.length
	if v4 ~= nil then fields.length = M.write_text(v4) end
	local v5 = value["content-type"]
	if v5 ~= nil then fields["content-type"] = M.write_text(v5) end
	return { discriminator = "object", fields = fields }
end
function M.read_Mkcol_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Mkcol_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.etag)
	if v1 == nil and M.is_something(fields.etag) then return nil end
	local v2 = M.read_text(fields.dav)
	if v2 == nil and M.is_something(fields.dav) then return nil end
	local v3 = M.read_text(fields.allow)
	if v3 == nil and M.is_something(fields.allow) then return nil end
	local v4 = M.read_text(fields.length)
	if v4 == nil and M.is_something(fields.length) then return nil end
	local v5 = M.read_text(fields["content-type"])
	if v5 == nil and M.is_something(fields["content-type"]) then return nil end
	return { etag = v1, dav = v2, allow = v3, length = v4, ["content-type"] = v5 }
end

function M.write_Sync_collection_sync_collection(value)
	--: is(value, Sync_collection_sync_collection)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields["sync-token"] = M.write_text(value["sync-token"])
	fields["sync-level"] = M.write_text(value["sync-level"])
	local v3 = value.limit
	if v3 ~= nil then fields.limit = M.write_any(v3) end
	fields.prop = M.write_List_of_any(value.prop)
	return { discriminator = "object", fields = fields }
end
function M.read_Sync_collection_sync_collection(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_collection_sync_collection))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields["sync-token"])
	if v1 == nil then return nil end
	local v2 = M.read_text(fields["sync-level"])
	if v2 == nil then return nil end
	local v3 = M.read_any(fields.limit)
	if v3 == nil and M.is_something(fields.limit) then return nil end
	local v4 = M.read_List_of_any(fields.prop)
	if v4 == nil then return nil end
	return { ["sync-token"] = v1, ["sync-level"] = v2, limit = v3, prop = v4 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_mkcalendar(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_mkcalendar)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.set = M.write_DAV_set(value.set)
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_mkcalendar(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_mkcalendar))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_DAV_set(fields.set)
	if v1 == nil then return nil end
	return { set = v1 }
end

function M.write_Mkcalendar_gives(value)
	--: is(value, Mkcalendar_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.etag
	if v1 ~= nil then fields.etag = M.write_text(v1) end
	local v2 = value.dav
	if v2 ~= nil then fields.dav = M.write_text(v2) end
	local v3 = value.allow
	if v3 ~= nil then fields.allow = M.write_text(v3) end
	local v4 = value.length
	if v4 ~= nil then fields.length = M.write_text(v4) end
	local v5 = value["content-type"]
	if v5 ~= nil then fields["content-type"] = M.write_text(v5) end
	return { discriminator = "object", fields = fields }
end
function M.read_Mkcalendar_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Mkcalendar_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.etag)
	if v1 == nil and M.is_something(fields.etag) then return nil end
	local v2 = M.read_text(fields.dav)
	if v2 == nil and M.is_something(fields.dav) then return nil end
	local v3 = M.read_text(fields.allow)
	if v3 == nil and M.is_something(fields.allow) then return nil end
	local v4 = M.read_text(fields.length)
	if v4 == nil and M.is_something(fields.length) then return nil end
	local v5 = M.read_text(fields["content-type"])
	if v5 == nil and M.is_something(fields["content-type"]) then return nil end
	return { etag = v1, dav = v2, allow = v3, length = v4, ["content-type"] = v5 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_time_range(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_time_range)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.start
	if v1 ~= nil then fields.start = M.write_text(v1) end
	local v2 = value["end"]
	if v2 ~= nil then fields["end"] = M.write_text(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_time_range(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_time_range))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.start)
	if v1 == nil and M.is_something(fields.start) then return nil end
	local v2 = M.read_text(fields["end"])
	if v2 == nil and M.is_something(fields["end"]) then return nil end
	return { start = v1, ["end"] = v2 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_text_match(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_text_match)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.collation
	if v1 ~= nil then fields.collation = M.write_text(v1) end
	local v2 = value["negate-condition"]
	if v2 ~= nil then fields["negate-condition"] = M.write_text(v2) end
	local v3 = value[""]
	if v3 ~= nil then fields[""] = M.write_text(v3) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_text_match(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_text_match))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.collation)
	if v1 == nil and M.is_something(fields.collation) then return nil end
	local v2 = M.read_text(fields["negate-condition"])
	if v2 == nil and M.is_something(fields["negate-condition"]) then return nil end
	local v3 = M.read_text(fields[""])
	if v3 == nil and M.is_something(fields[""]) then return nil end
	return { collation = v1, ["negate-condition"] = v2, [""] = v3 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_param_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_param_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["is-not-defined"]
	if v1 ~= nil then fields["is-not-defined"] = M.write_Map_of_any(v1) end
	local v2 = value["text-match"]
	if v2 ~= nil then fields["text-match"] = M.write_Urn_ietf_params_xml_ns_caldav_text_match(v2) end
	fields.name = M.write_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_param_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_param_filter))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields["is-not-defined"])
	if v1 == nil and M.is_something(fields["is-not-defined"]) then return nil end
	local v2 = M.read_Urn_ietf_params_xml_ns_caldav_text_match(fields["text-match"])
	if v2 == nil and M.is_something(fields["text-match"]) then return nil end
	local v3 = M.read_text(fields.name)
	if v3 == nil then return nil end
	return { ["is-not-defined"] = v1, ["text-match"] = v2, name = v3 }
end

function M.write_List_of_Urn_ietf_params_xml_ns_caldav_param_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_param_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_caldav_param_filter(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_caldav_param_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_param_filter)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_caldav_param_filter))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_caldav_param_filter(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Urn_ietf_params_xml_ns_caldav_prop_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_prop_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["is-not-defined"]
	if v1 ~= nil then fields["is-not-defined"] = M.write_Map_of_any(v1) end
	local v2 = value["time-range"]
	if v2 ~= nil then fields["time-range"] = M.write_Urn_ietf_params_xml_ns_caldav_time_range(v2) end
	local v3 = value["text-match"]
	if v3 ~= nil then fields["text-match"] = M.write_Urn_ietf_params_xml_ns_caldav_text_match(v3) end
	local v4 = value["param-filter"]
	if v4 ~= nil then fields["param-filter"] = M.write_List_of_Urn_ietf_params_xml_ns_caldav_param_filter(v4) end
	fields.name = M.write_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_prop_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_prop_filter))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields["is-not-defined"])
	if v1 == nil and M.is_something(fields["is-not-defined"]) then return nil end
	local v2 = M.read_Urn_ietf_params_xml_ns_caldav_time_range(fields["time-range"])
	if v2 == nil and M.is_something(fields["time-range"]) then return nil end
	local v3 = M.read_Urn_ietf_params_xml_ns_caldav_text_match(fields["text-match"])
	if v3 == nil and M.is_something(fields["text-match"]) then return nil end
	local v4 = M.read_List_of_Urn_ietf_params_xml_ns_caldav_param_filter(fields["param-filter"])
	if v4 == nil and M.is_something(fields["param-filter"]) then return nil end
	local v5 = M.read_text(fields.name)
	if v5 == nil then return nil end
	return { ["is-not-defined"] = v1, ["time-range"] = v2, ["text-match"] = v3, ["param-filter"] = v4, name = v5 }
end

function M.write_List_of_Urn_ietf_params_xml_ns_caldav_prop_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_prop_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_caldav_prop_filter(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_caldav_prop_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_prop_filter)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_caldav_prop_filter))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_caldav_prop_filter(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_List_of_Urn_ietf_params_xml_ns_caldav_comp_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_caldav_comp_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_caldav_comp_filter(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_caldav_comp_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_caldav_comp_filter)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_caldav_comp_filter))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_caldav_comp_filter(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Urn_ietf_params_xml_ns_caldav_comp_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_comp_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["is-not-defined"]
	if v1 ~= nil then fields["is-not-defined"] = M.write_Map_of_any(v1) end
	local v2 = value["time-range"]
	if v2 ~= nil then fields["time-range"] = M.write_Urn_ietf_params_xml_ns_caldav_time_range(v2) end
	local v3 = value["prop-filter"]
	if v3 ~= nil then fields["prop-filter"] = M.write_List_of_Urn_ietf_params_xml_ns_caldav_prop_filter(v3) end
	local v4 = value["comp-filter"]
	if v4 ~= nil then fields["comp-filter"] = M.write_List_of_Urn_ietf_params_xml_ns_caldav_comp_filter(v4) end
	fields.name = M.write_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_comp_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_comp_filter))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields["is-not-defined"])
	if v1 == nil and M.is_something(fields["is-not-defined"]) then return nil end
	local v2 = M.read_Urn_ietf_params_xml_ns_caldav_time_range(fields["time-range"])
	if v2 == nil and M.is_something(fields["time-range"]) then return nil end
	local v3 = M.read_List_of_Urn_ietf_params_xml_ns_caldav_prop_filter(fields["prop-filter"])
	if v3 == nil and M.is_something(fields["prop-filter"]) then return nil end
	local v4 = M.read_List_of_Urn_ietf_params_xml_ns_caldav_comp_filter(fields["comp-filter"])
	if v4 == nil and M.is_something(fields["comp-filter"]) then return nil end
	local v5 = M.read_text(fields.name)
	if v5 == nil then return nil end
	return { ["is-not-defined"] = v1, ["time-range"] = v2, ["prop-filter"] = v3, ["comp-filter"] = v4, name = v5 }
end

function M.write_Urn_ietf_params_xml_ns_caldav_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_caldav_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields["comp-filter"] = M.write_Urn_ietf_params_xml_ns_caldav_comp_filter(value["comp-filter"])
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_caldav_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_caldav_filter))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Urn_ietf_params_xml_ns_caldav_comp_filter(fields["comp-filter"])
	if v1 == nil then return nil end
	return { ["comp-filter"] = v1 }
end

function M.write_Calendar_query_calendar_query(value)
	--: is(value, Calendar_query_calendar_query)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.allprop
	if v1 ~= nil then fields.allprop = M.write_Map_of_any(v1) end
	local v2 = value.propname
	if v2 ~= nil then fields.propname = M.write_Map_of_any(v2) end
	local v3 = value.prop
	if v3 ~= nil then fields.prop = M.write_List_of_any(v3) end
	fields.filter = M.write_Urn_ietf_params_xml_ns_caldav_filter(value.filter)
	local v5 = value.timezone
	if v5 ~= nil then fields.timezone = M.write_text(v5) end
	return { discriminator = "object", fields = fields }
end
function M.read_Calendar_query_calendar_query(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Calendar_query_calendar_query))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.allprop)
	if v1 == nil and M.is_something(fields.allprop) then return nil end
	local v2 = M.read_Map_of_any(fields.propname)
	if v2 == nil and M.is_something(fields.propname) then return nil end
	local v3 = M.read_List_of_any(fields.prop)
	if v3 == nil and M.is_something(fields.prop) then return nil end
	local v4 = M.read_Urn_ietf_params_xml_ns_caldav_filter(fields.filter)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.timezone)
	if v5 == nil and M.is_something(fields.timezone) then return nil end
	return { allprop = v1, propname = v2, prop = v3, filter = v4, timezone = v5 }
end

function M.write_Calendar_multiget_calendar_multiget(value)
	--: is(value, Calendar_multiget_calendar_multiget)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.allprop
	if v1 ~= nil then fields.allprop = M.write_Map_of_any(v1) end
	local v2 = value.propname
	if v2 ~= nil then fields.propname = M.write_Map_of_any(v2) end
	local v3 = value.prop
	if v3 ~= nil then fields.prop = M.write_List_of_any(v3) end
	fields.href = M.write_List_of_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.read_Calendar_multiget_calendar_multiget(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Calendar_multiget_calendar_multiget))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.allprop)
	if v1 == nil and M.is_something(fields.allprop) then return nil end
	local v2 = M.read_Map_of_any(fields.propname)
	if v2 == nil and M.is_something(fields.propname) then return nil end
	local v3 = M.read_List_of_any(fields.prop)
	if v3 == nil and M.is_something(fields.prop) then return nil end
	local v4 = M.read_List_of_text(fields.href)
	if v4 == nil then return nil end
	return { allprop = v1, propname = v2, prop = v3, href = v4 }
end

function M.write_Urn_ietf_params_xml_ns_carddav_text_match(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_text_match)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.collation
	if v1 ~= nil then fields.collation = M.write_text(v1) end
	local v2 = value["negate-condition"]
	if v2 ~= nil then fields["negate-condition"] = M.write_text(v2) end
	local v3 = value["match-type"]
	if v3 ~= nil then fields["match-type"] = M.write_text(v3) end
	local v4 = value[""]
	if v4 ~= nil then fields[""] = M.write_text(v4) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_text_match(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_text_match))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.collation)
	if v1 == nil and M.is_something(fields.collation) then return nil end
	local v2 = M.read_text(fields["negate-condition"])
	if v2 == nil and M.is_something(fields["negate-condition"]) then return nil end
	local v3 = M.read_text(fields["match-type"])
	if v3 == nil and M.is_something(fields["match-type"]) then return nil end
	local v4 = M.read_text(fields[""])
	if v4 == nil and M.is_something(fields[""]) then return nil end
	return { collation = v1, ["negate-condition"] = v2, ["match-type"] = v3, [""] = v4 }
end

function M.write_List_of_Urn_ietf_params_xml_ns_carddav_text_match(value)
	--: is(value, List(Urn_ietf_params_xml_ns_carddav_text_match))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_carddav_text_match(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_carddav_text_match(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_carddav_text_match)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_carddav_text_match))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_carddav_text_match(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Urn_ietf_params_xml_ns_carddav_param_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_param_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["is-not-defined"]
	if v1 ~= nil then fields["is-not-defined"] = M.write_Map_of_any(v1) end
	local v2 = value["text-match"]
	if v2 ~= nil then fields["text-match"] = M.write_Urn_ietf_params_xml_ns_carddav_text_match(v2) end
	fields.name = M.write_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_param_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_param_filter))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields["is-not-defined"])
	if v1 == nil and M.is_something(fields["is-not-defined"]) then return nil end
	local v2 = M.read_Urn_ietf_params_xml_ns_carddav_text_match(fields["text-match"])
	if v2 == nil and M.is_something(fields["text-match"]) then return nil end
	local v3 = M.read_text(fields.name)
	if v3 == nil then return nil end
	return { ["is-not-defined"] = v1, ["text-match"] = v2, name = v3 }
end

function M.write_List_of_Urn_ietf_params_xml_ns_carddav_param_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_carddav_param_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_carddav_param_filter(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_carddav_param_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_carddav_param_filter)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_carddav_param_filter))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_carddav_param_filter(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Urn_ietf_params_xml_ns_carddav_prop_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_prop_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["is-not-defined"]
	if v1 ~= nil then fields["is-not-defined"] = M.write_Map_of_any(v1) end
	local v2 = value["text-match"]
	if v2 ~= nil then fields["text-match"] = M.write_List_of_Urn_ietf_params_xml_ns_carddav_text_match(v2) end
	local v3 = value["param-filter"]
	if v3 ~= nil then fields["param-filter"] = M.write_List_of_Urn_ietf_params_xml_ns_carddav_param_filter(v3) end
	fields.name = M.write_text(value.name)
	local v5 = value.test
	if v5 ~= nil then fields.test = M.write_text(v5) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_prop_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_prop_filter))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields["is-not-defined"])
	if v1 == nil and M.is_something(fields["is-not-defined"]) then return nil end
	local v2 = M.read_List_of_Urn_ietf_params_xml_ns_carddav_text_match(fields["text-match"])
	if v2 == nil and M.is_something(fields["text-match"]) then return nil end
	local v3 = M.read_List_of_Urn_ietf_params_xml_ns_carddav_param_filter(fields["param-filter"])
	if v3 == nil and M.is_something(fields["param-filter"]) then return nil end
	local v4 = M.read_text(fields.name)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.test)
	if v5 == nil and M.is_something(fields.test) then return nil end
	return { ["is-not-defined"] = v1, ["text-match"] = v2, ["param-filter"] = v3, name = v4, test = v5 }
end

function M.write_List_of_Urn_ietf_params_xml_ns_carddav_prop_filter(value)
	--: is(value, List(Urn_ietf_params_xml_ns_carddav_prop_filter))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Urn_ietf_params_xml_ns_carddav_prop_filter(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Urn_ietf_params_xml_ns_carddav_prop_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Urn_ietf_params_xml_ns_carddav_prop_filter)))
	local items, own = schema.items(value), {}
	--: is(own, List(Urn_ietf_params_xml_ns_carddav_prop_filter))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Urn_ietf_params_xml_ns_carddav_prop_filter(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Urn_ietf_params_xml_ns_carddav_filter(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_filter)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["prop-filter"]
	if v1 ~= nil then fields["prop-filter"] = M.write_List_of_Urn_ietf_params_xml_ns_carddav_prop_filter(v1) end
	local v2 = value.test
	if v2 ~= nil then fields.test = M.write_text(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_filter(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_filter))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Urn_ietf_params_xml_ns_carddav_prop_filter(fields["prop-filter"])
	if v1 == nil and M.is_something(fields["prop-filter"]) then return nil end
	local v2 = M.read_text(fields.test)
	if v2 == nil and M.is_something(fields.test) then return nil end
	return { ["prop-filter"] = v1, test = v2 }
end

function M.write_Urn_ietf_params_xml_ns_carddav_limit(value)
	--: is(value, Urn_ietf_params_xml_ns_carddav_limit)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.nresults = M.write_text(value.nresults)
	return { discriminator = "object", fields = fields }
end
function M.read_Urn_ietf_params_xml_ns_carddav_limit(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Urn_ietf_params_xml_ns_carddav_limit))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.nresults)
	if v1 == nil then return nil end
	return { nresults = v1 }
end

function M.write_Addressbook_query_addressbook_query(value)
	--: is(value, Addressbook_query_addressbook_query)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.allprop
	if v1 ~= nil then fields.allprop = M.write_Map_of_any(v1) end
	local v2 = value.propname
	if v2 ~= nil then fields.propname = M.write_Map_of_any(v2) end
	local v3 = value.prop
	if v3 ~= nil then fields.prop = M.write_List_of_any(v3) end
	fields.filter = M.write_Urn_ietf_params_xml_ns_carddav_filter(value.filter)
	local v5 = value.limit
	if v5 ~= nil then fields.limit = M.write_Urn_ietf_params_xml_ns_carddav_limit(v5) end
	return { discriminator = "object", fields = fields }
end
function M.read_Addressbook_query_addressbook_query(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Addressbook_query_addressbook_query))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.allprop)
	if v1 == nil and M.is_something(fields.allprop) then return nil end
	local v2 = M.read_Map_of_any(fields.propname)
	if v2 == nil and M.is_something(fields.propname) then return nil end
	local v3 = M.read_List_of_any(fields.prop)
	if v3 == nil and M.is_something(fields.prop) then return nil end
	local v4 = M.read_Urn_ietf_params_xml_ns_carddav_filter(fields.filter)
	if v4 == nil then return nil end
	local v5 = M.read_Urn_ietf_params_xml_ns_carddav_limit(fields.limit)
	if v5 == nil and M.is_something(fields.limit) then return nil end
	return { allprop = v1, propname = v2, prop = v3, filter = v4, limit = v5 }
end

function M.write_Addressbook_multiget_addressbook_multiget(value)
	--: is(value, Addressbook_multiget_addressbook_multiget)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.allprop
	if v1 ~= nil then fields.allprop = M.write_Map_of_any(v1) end
	local v2 = value.propname
	if v2 ~= nil then fields.propname = M.write_Map_of_any(v2) end
	local v3 = value.prop
	if v3 ~= nil then fields.prop = M.write_List_of_any(v3) end
	fields.href = M.write_List_of_text(value.href)
	return { discriminator = "object", fields = fields }
end
function M.read_Addressbook_multiget_addressbook_multiget(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Addressbook_multiget_addressbook_multiget))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.allprop)
	if v1 == nil and M.is_something(fields.allprop) then return nil end
	local v2 = M.read_Map_of_any(fields.propname)
	if v2 == nil and M.is_something(fields.propname) then return nil end
	local v3 = M.read_List_of_any(fields.prop)
	if v3 == nil and M.is_something(fields.prop) then return nil end
	local v4 = M.read_List_of_text(fields.href)
	if v4 == nil then return nil end
	return { allprop = v1, propname = v2, prop = v3, href = v4 }
end

-- What is there, and its properties.
function M.propfind(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Propfind_takes)
	--: is(done, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	local v2 = arguments.depth
	if v2 ~= nil then own.depth = M.write_text(v2) end
	own.propfind = M.write_Propfind_propfind(arguments.propfind)
	return connection.call("propfind", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_DAV_multistatus(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- The content.
function M.get(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Get_takes)
	--: is(done, Function({ Optional(Get_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	local v2 = arguments.range
	if v2 ~= nil then own.range = M.write_text(v2) end
	local v3 = arguments["if-none-match"]
	if v3 ~= nil then own["if-none-match"] = M.write_text(v3) end
	return connection.call("get", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Get_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- Replaces the content, or makes it.
function M.put(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Put_takes)
	--: is(done, Function({ Optional(Put_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	local v2 = arguments["content-type"]
	if v2 ~= nil then own["content-type"] = M.write_text(v2) end
	local v3 = arguments["if-match"]
	if v3 ~= nil then own["if-match"] = M.write_text(v3) end
	local v4 = arguments["if-none-match"]
	if v4 ~= nil then own["if-none-match"] = M.write_text(v4) end
	local v5 = arguments["if"]
	if v5 ~= nil then own["if"] = M.write_text(v5) end
	own.content = M.write_text(arguments.content)
	return connection.call("put", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Put_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- Makes a collection; with "mkcol", one of a kind, such as an address book.
function M.mkcol(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Mkcol_takes)
	--: is(done, Function({ Optional(Mkcol_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	local v2 = arguments["if"]
	if v2 ~= nil then own["if"] = M.write_text(v2) end
	local v3 = arguments.mkcol
	if v3 ~= nil then own.mkcol = M.write_DAV_mkcol(v3) end
	return connection.call("mkcol", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Mkcol_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- With all that is in it.
function M.delete(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Delete_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	local v2 = arguments["if-match"]
	if v2 ~= nil then own["if-match"] = M.write_text(v2) end
	local v3 = arguments["if"]
	if v3 ~= nil then own["if"] = M.write_text(v3) end
	return connection.call("delete", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.move(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Move_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	own.destination = M.write_text(arguments.destination)
	local v3 = arguments.overwrite
	if v3 ~= nil then own.overwrite = M.write_text(v3) end
	local v4 = arguments["if-match"]
	if v4 ~= nil then own["if-match"] = M.write_text(v4) end
	local v5 = arguments["if"]
	if v5 ~= nil then own["if"] = M.write_text(v5) end
	return connection.call("move", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- What has changed since the sync-token that it gave the last time; all of it for an empty one.
function M.sync_collection(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Sync_collection_takes)
	--: is(done, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	own["sync-collection"] = M.write_Sync_collection_sync_collection(arguments["sync-collection"])
	return connection.call("sync-collection", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_DAV_multistatus(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- Makes a calendar.
function M.mkcalendar(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Mkcalendar_takes)
	--: is(done, Function({ Optional(Mkcalendar_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	own.mkcalendar = M.write_Urn_ietf_params_xml_ns_caldav_mkcalendar(arguments.mkcalendar)
	return connection.call("mkcalendar", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Mkcalendar_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- Entries that a filter lets through.
function M.calendar_query(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Calendar_query_takes)
	--: is(done, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	local v2 = arguments.depth
	if v2 ~= nil then own.depth = M.write_text(v2) end
	own["calendar-query"] = M.write_Calendar_query_calendar_query(arguments["calendar-query"])
	return connection.call("calendar-query", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_DAV_multistatus(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- Several entries by their places.
function M.calendar_multiget(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Calendar_multiget_takes)
	--: is(done, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	own["calendar-multiget"] = M.write_Calendar_multiget_calendar_multiget(arguments["calendar-multiget"])
	return connection.call("calendar-multiget", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_DAV_multistatus(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- Contacts that a filter lets through.
function M.addressbook_query(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Addressbook_query_takes)
	--: is(done, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	local v2 = arguments.depth
	if v2 ~= nil then own.depth = M.write_text(v2) end
	own["addressbook-query"] = M.write_Addressbook_query_addressbook_query(arguments["addressbook-query"])
	return connection.call("addressbook-query", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_DAV_multistatus(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- Several contacts by their places.
function M.addressbook_multiget(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Addressbook_multiget_takes)
	--: is(done, Function({ Optional(DAV_multistatus), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.href = M.write_text(arguments.href)
	own["addressbook-multiget"] = M.write_Addressbook_multiget_addressbook_multiget(arguments["addressbook-multiget"])
	return connection.call("addressbook-multiget", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_DAV_multistatus(outcome.value), outcome) else done(nil, outcome) end
	end })
end

return M
