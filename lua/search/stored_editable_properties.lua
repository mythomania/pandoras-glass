-- Editable properties (search.editable_properties) in an object store (object_store.store), for items that can't store them themselves.
-- Each item is identified by a key, such as its address.
-- The store keeps the previous values of a field, so every earlier state of an item's properties is still available (docs/store.md).
local json_lines = require("resource_annotations.json_lines")
local property = require("search.property")
local results = require("results")
local editable_properties = require("search.editable_properties")
local object_store = require("object_store.store")

--: local Operation = results.Operation
--: local NoValue = results.NoValue
--: EditablePropertyStoreOptions = {
--:   store = object_store.Store,
--:   event_loop = results.EventLoop,
--: }
--: ItemProperties = {
--:   key = String,
--:   properties = List(property.Property),
--: }
--: PropertyMove = {
--:   source_key = String,
--:   destination_key = String,
--: }
-- get_editable_properties(key): Returns the EditableProperties of the item with this key.
-- list_items_with_properties(callback): Calls back with all items that have properties here.
-- get_properties(key): Returns the current properties of the item.
-- replace_all_properties(items, change_label, apply_related_change, callback): Gives each item exactly these properties, as one change in
--   the store. apply_related_change() is called within that change and can make other changes that belong to it.
-- move_properties(moves, change_label, callback): Adds the properties of each source_key to those of its destination_key and removes them
--   from source_key, as one change. For items whose key has changed, for example because they were moved or renamed.
-- subscribe(callback): Calls callback(keys) after every change of the properties of these items through this object. Returns a function
--   that ends the subscription.
-- record_recent_property(property): Records that the user has just set this property, here or in other storage.
-- list_recent_properties(): Returns the last MAX_RECENT_PROPERTIES recorded properties without duplicates, newest first.
local EditablePropertyStore = {} --: is_interface(EditablePropertyStore)
function EditablePropertyStore.get_editable_properties(item_key)
	--: is(item_key, String)
	--: returns(editable_properties.EditableProperties)
end
function EditablePropertyStore.list_items_with_properties(on_listed)
	--: is(on_listed, Function({ List(ItemProperties) }, {}))
	--: returns()
end
function EditablePropertyStore.get_properties(item_key)
	--: is(item_key, String)
	--: returns(List(property.Property))
end
function EditablePropertyStore.replace_all_properties(item_properties, change_label, apply_related_change, on_replaced)
	--: is(item_properties, List(ItemProperties)); is(change_label, String); is(apply_related_change, Optional(Function({}, {}))); is(on_replaced, results.ResultCallback(NoValue))
	--: returns(Operation)
end
function EditablePropertyStore.move_properties(property_moves, change_label, on_moved)
	--: is(property_moves, List(PropertyMove)); is(change_label, String); is(on_moved, results.ResultCallback(NoValue))
	--: returns(Operation)
end
function EditablePropertyStore.subscribe_to_changed_items(on_items_changed)
	--: is(on_items_changed, Function({ List(String) }, {}))
	--: returns(Function({}, {}))
end
function EditablePropertyStore.record_recent_property(recent_property)
	--: is(recent_property, property.Property)
	--: returns()
end
function EditablePropertyStore.list_recent_properties()
	--: returns(List(property.Property))
end

local OBJECT_TYPE, RECENT_OBJECT_NAME = "settable properties", "recently set properties"
local MAX_RECENT_PROPERTIES = 40
-- The interval at which list_items_with_properties checks whether the store's search is complete.
local RETRY_MS = 8

local function parse_properties(text)
	--: is(text, Optional(String))
	--: returns(List(property.Property))
	local entries = json_lines.read(text or "")
	local first = entries[1]
	return first and first.properties or {}
end

return function(options)
	--: is(options, EditablePropertyStoreOptions)
	--: returns(EditablePropertyStore)
	local store, event_loop = options.store, options.event_loop

	local listeners = {} --: is(listeners, Map(Function({ List(String) }, {}), Boolean))
	-- All changes go through this function, so that subscribers are always notified. keys: The items whose properties change.
	--   apply_change(): Makes the changes, within a change of the store.
	local function change_objects(keys, change_label, apply_change, callback)
		--: is(keys, List(String)); is(change_label, String); is(apply_change, Function({}, {})); is(callback, results.ResultCallback(NoValue))
		--: returns(Operation)
		local function notify_listeners()
			--: returns()
			local current_listeners = {} --: is(current_listeners, List(Function({ List(String) }, {})))
			for listener in pairs(listeners) do current_listeners[#current_listeners + 1] = listener end
			for _, listener in ipairs(current_listeners) do listener(keys) end
		end
		local function handle_completion(error_message)
			--: is(error_message, Optional(String))
			if not error_message then notify_listeners() end
			callback(error_message and results.failed(error_message) or results.success_without_value)
		end
		--: is(handle_completion, object_store.CompletionCallback)
		if store.change({ change_label }, apply_change, handle_completion) then
			notify_listeners()
			return results.deliver_later(event_loop, callback, results.success_without_value)
		end
		return { cancel = function() end }
	end
	local function store_properties(key, properties)
		--: is(key, String); is(properties, List(property.Property))
		--: returns()
		local stored_object = store.get_named_object("properties\0" .. key)
		stored_object.set("kind", OBJECT_TYPE)
		stored_object.set("about", key)
		stored_object.set("properties", #properties > 0 and json_lines.write(key, properties) or nil)
	end
	local function get_properties(key)
		--: is(key, String)
		--: returns(List(property.Property))
		return parse_properties(store.get_named_object("properties\0" .. key).text("properties"))
	end
	local function save_properties(key, properties, change_label, callback)
		--: is(key, String); is(properties, List(property.Property)); is(change_label, String); is(callback, results.ResultCallback(NoValue))
		--: returns(Operation)
		return change_objects({ key }, change_label, function() store_properties(key, properties) end, callback)
	end

	local function get_editable_properties(key)
		--: is(key, String)
		--: returns(editable_properties.EditableProperties)
		local function list_current_properties()
			--: returns(List(property.Property))
			return get_properties(key)
		end
		local editable = { list_properties = function(callback) return results.deliver_later(event_loop, callback, results.success(list_current_properties())) end, set_property = function(this_property, callback)
			local properties = {} --: is(properties, List(property.Property))
			for _, current_property in ipairs(list_current_properties()) do if current_property.name ~= this_property.name then properties[#properties + 1] = current_property end end
			properties[#properties + 1] = this_property
			return save_properties(key, properties, "Set a property", callback)
		end, add_another_property = function(this_property, callback)
			local properties = list_current_properties()
			for _, current_property in ipairs(properties) do if editable_properties.is_same_property(current_property, this_property) then return results.deliver_later(event_loop, callback, results.success_without_value) end end
			properties[#properties + 1] = this_property
			return save_properties(key, properties, "Set a property", callback)
		end, remove_property = function(this_property, callback)
			local properties, is_present = {}, false --: is(properties, List(property.Property))
			for _, current_property in ipairs(list_current_properties()) do if editable_properties.is_same_property(current_property, this_property) then is_present = true else properties[#properties + 1] = current_property end end
			if not is_present then return results.deliver_later(event_loop, callback, results.success_without_value) end
			return save_properties(key, properties, "Remove a property", callback)
		end } --: is(editable, editable_properties.EditableProperties)
		return editable
	end

	local recent_object = store.get_named_object(RECENT_OBJECT_NAME)
	local function list_recent_properties()
		--: returns(List(property.Property))
		return parse_properties(recent_object.text("properties"))
	end

	local property_store = { get_editable_properties = get_editable_properties, list_items_with_properties = function(callback)
		local result = store.find_objects({ object_type = OBJECT_TYPE })
		local function collect_items()
			if not result.is_complete() then return event_loop.schedule(collect_items, event_loop.now_ms() + RETRY_MS) end
			local items = {} --: is(items, List(ItemProperties))
			for _, id in ipairs(result.ids()) do
				local stored_object = store.find_object(id)
				local key, properties = stored_object and stored_object.text("about"), stored_object and parse_properties(stored_object.text("properties")) or {}
				if key and #properties > 0 then items[#items + 1] = { key = key, properties = properties } end
			end
			callback(items)
		end
		collect_items()
	end, get_properties = get_properties, replace_all_properties = function(items, change_label, apply_related_change, callback)
		local keys = {} --: is(keys, List(String))
		for i, item in ipairs(items) do keys[i] = item.key end
		return change_objects(keys, change_label, function()
			for _, item in ipairs(items) do store_properties(item.key, item.properties) end
			if apply_related_change then apply_related_change() end
		end, callback)
	end, move_properties = function(moves, change_label, callback)
		local keys = {} --: is(keys, List(String))
		for _, move in ipairs(moves) do keys[#keys + 1], keys[#keys + 2] = move.source_key, move.destination_key end
		return change_objects(keys, change_label, function()
			for _, move in ipairs(moves) do
				local properties = get_properties(move.destination_key)
				for _, moved_property in ipairs(get_properties(move.source_key)) do
					local is_present = false
					for _, present_property in ipairs(properties) do is_present = is_present or editable_properties.is_same_property(moved_property, present_property) end
					if not is_present then properties[#properties + 1] = moved_property end
				end
				store_properties(move.destination_key, properties)
				store_properties(move.source_key, {})
			end
		end, callback)
	end, subscribe_to_changed_items = function(callback)
		listeners[callback] = true
		return function() listeners[callback] = nil end
	end, record_recent_property = function(this_property)
		local recent_properties = { this_property } --: is(recent_properties, List(property.Property))
		for _, recent_property in ipairs(list_recent_properties()) do if #recent_properties < MAX_RECENT_PROPERTIES and not editable_properties.is_same_property(recent_property, this_property) then recent_properties[#recent_properties + 1] = recent_property end end
		store.change({ "Note a property that was set" }, function() recent_object.set("properties", json_lines.write(RECENT_OBJECT_NAME, recent_properties)) end, nil)
	end, list_recent_properties = list_recent_properties } --: is(property_store, EditablePropertyStore)
	return property_store
end
