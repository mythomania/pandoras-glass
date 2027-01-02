-- Gives one device access to objects by address. A path describes how an object is reached: "home/list/Pictures/list/sea.jpg/file" is the
-- `file` of the item with the key "sea.jpg" in the `list` of the item "Pictures" in the `list` of `home`. docs/interfaces.md, "From
-- elsewhere", has the reasons for this design.
--
-- Registered objects are cached for a while. An object that is no longer cached is found again by calling the reading methods in its path.
-- An address ends with "#" and a hash of the object's values, so that a call for one object can't reach another that has taken its place.
-- The results of changes have paths that begin with "calls/". They can't be found again, as that would repeat the change.
local resource_addresses = require("web.resource_addresses")
local codec = require("web.codec")
local hash = require("web.hash")
local percent_encoding = require("web.percent_encoding")
local json = require("web.json")
local results = require("results")

local M = {}

-- When this many objects have been added to a cache, those that weren't used since the last time are forgotten. Results of changes, and
-- objects without a key ("/~" and a number in the path), can't be found again. So they have their own, larger cache, from which long lists
-- can't displace them. A file takes about 5 KB.
local MAX_LIST_CACHE_INSERTS, MAX_RESULT_CACHE_INSERTS = 1500, 20000
-- The methods of results.ContentWriter. Such an object holds resources until one of the last two is called.
local CONTENT_WRITER_METHODS = { "write", "finish", "cancel" }
local HASH_DIGITS = 12

--: local Json = json.Json
--: local json_codec_types = require("web.json_codec_types")
-- By name, the functions that write the first objects of all paths, such as
-- function(endpoint) return folder_codec.Folder(endpoint).write(home, "home") end.
--: RootWriters = Map(String, Function({ codec.Endpoint }, { Json }))
-- is_response_immutable: The address always has the same response: the method is marked results.ImmutableResult, and the hashes in the
-- address
--   include when the objects were last changed.
-- retry_after_seconds: Only for a 503.
--: HttpResponse = { status = Number, response_content_type = String, body = String, response_sensitivity = codec.Sensitivity, is_response_immutable = Boolean, retry_after_seconds = Optional(Number) }
-- size_bytes: nil if unknown.
-- content_tag: Identifies this version of the content, or nil.
-- read_byte_range(start_offset, byte_count, callback): Returns fewer bytes only at the end of the content.
--: ContentReader = { size_bytes = Optional(Number), content_tag = Optional(String), read_byte_range = Function({ Number, Number, results.ResultCallback(String) }, { results.Operation }) }
-- create_change_key: Returns a new key each time, also after a restart of the program. If nil, the device can only read, and objects only
--   list the methods that read.
--: ResourceServerOptions = { file_byte_range_codec = json_codec_types.FileByteRangeCodec, file_json_codec = json_codec_types.FileJsonCodec, root_writers = RootWriters, log = Function({ String }, {}), create_change_key = Optional(Function({}, { String })) }
--: is_data_type(ResourceServerOptions)
--: extends(ResourceServerOptions, json_codec_types.FileByteRangeCodecNeed)
--: extends(ResourceServerOptions, json_codec_types.FileJsonCodecNeed)
-- includes_change_time: values_hash depends on the time of the last change.
--: CachedObject = { registered_object = codec.RegisteredObject, values_hash = String, includes_change_time = Boolean }
--: GenerationCache = { current_generation = Map(String, CachedObject), previous_generation = Map(String, CachedObject), insert_count = Number, max_insert_count = Number }

local ResourceServer = {}
ResourceServer.__index = ResourceServer

local function get_cache(self, path)
	--: is(self, ResourceServer); is(path, String)
	--: returns(GenerationCache)
	return (path:sub(1, 6) == "calls/" or path:find("/~", 1, true)) and self.result_cache or self.list_cache
end

local function find_cached_object(self, path)
	--: is(self, ResourceServer)
	--: is(path, String)
	--: returns(Optional(CachedObject))
	local cache = get_cache(self, path)
	local cached_object = cache.current_generation[path]
	if cached_object then return cached_object end
	cached_object = cache.previous_generation[path] or self.content_writers[path]
	if cached_object then cache.current_generation[path] = cached_object end
	return cached_object
end

-- Removes an object from the cache, so that it is requested again. Returns false if it couldn't be found again: objects without a key,
-- the first objects of paths, and writers that are still open.
local function forget_object(self, path)
	--: is(self, ResourceServer)
	--: is(path, String)
	--: returns(Boolean)
	if path:find("/~", 1, true) or self.root_writers[path] or self.content_writers[path] then return false end
	local cache = get_cache(self, path)
	cache.current_generation[path], cache.previous_generation[path] = nil, nil
	return true
end
--: extends(ResourceServer, json_codec_types.FileByteRangeCodecNeed)
--: extends(ResourceServer, json_codec_types.FileJsonCodecNeed)

function M.new(options)
	--: is(options, ResourceServerOptions)
	--: returns(ResourceServer)
	local function create_cache(max_insert_count)
		--: is(max_insert_count, Number)
		--: returns(GenerationCache)
		return { current_generation = {}, previous_generation = {}, insert_count = 0, max_insert_count = max_insert_count }
	end
	local server = setmetatable({ file_byte_range_codec = options.file_byte_range_codec, file_json_codec = options.file_json_codec, root_writers = options.root_writers, log = options.log, list_cache = create_cache(MAX_LIST_CACHE_INSERTS), result_cache = create_cache(MAX_RESULT_CACHE_INSERTS), unkeyed_object_count = 0, endpoint = nil, content_writers = {}, create_change_key = options.create_change_key }, ResourceServer)
	--: is(server.endpoint, Optional(codec.Endpoint))
	server.content_writers = {}
	--: is(server.content_writers, Map(String, CachedObject))
	server.endpoint = {
		register_object = function(path, type_name, object_fields, remote_methods)
			local values_hash, method_names = "", {}
			--: is(method_names, List(String))
			-- The hash is that of the fields without the braces, so that addresses that earlier versions saved stay valid.
			local serialized_fields_text = json.serialize_surrogateescape(object_fields):sub(2, -2)
			if serialized_fields_text ~= "" then values_hash = hash.hex_from_bytes(hash.sha256(serialized_fields_text)):sub(1, HASH_DIGITS)
			elseif path:find("/~%d+$") then
				-- Nothing distinguishes the object from another one that gets the same path later.
				server.unkeyed_object_count = server.unkeyed_object_count + 1
				values_hash = ("n%d"):format(server.unkeyed_object_count)
			end
			for name, remote_method in pairs(remote_methods) do if remote_method.side_effects == "reads" or server.create_change_key then method_names[#method_names + 1] = name end end
			table.sort(method_names)
			local address = values_hash == "" and path or path .. "#" .. values_hash
			local can = {} --: is(can, List(Json))
			for index, name in ipairs(method_names) do can[index] = name end
			local fields, field_order = { at = address, can = { discriminator = "list", items = can } }, { "at", "can" }
			--: is(fields, Map(String, Json)); is(field_order, List(String))
			for _, name in ipairs(object_fields.field_order or {}) do fields[name], field_order[#field_order + 1] = object_fields.fields[name], name end
			-- The fields were serialized for the hash, and the object's text is made from that.
			local object_json_text = '{"at":' .. json.serialize_surrogateescape_text(address) .. ',"can":' .. json.serialize_surrogateescape({ discriminator = "list", items = can }) .. (serialized_fields_text == "" and "" or "," .. serialized_fields_text) .. "}"
			local object_json_value = { discriminator = "object", fields = fields, field_order = field_order, cached_surrogateescape_json_text = object_json_text } --: is(object_json_value, json.JsonObject)
			local registered_object = { address = address, type_name = type_name, object_json_value = object_json_value, remote_methods = remote_methods, sensitivity = codec.get_sensitivity() } --: is(registered_object, codec.RegisteredObject)
			local cached_object = { registered_object = registered_object, values_hash = values_hash, includes_change_time = serialized_fields_text:find('"changed_at_unix_seconds":', 1, true) ~= nil } --: is(cached_object, CachedObject)
			local cache = get_cache(server, path)
			cache.current_generation[path] = cached_object
			local is_content_writer = path:find("^calls/") ~= nil
			for _, name in ipairs(CONTENT_WRITER_METHODS) do is_content_writer = is_content_writer and remote_methods[name] ~= nil end
			if is_content_writer then server.content_writers[path] = cached_object end
			cache.insert_count = cache.insert_count + 1
			if cache.insert_count >= cache.max_insert_count then cache.previous_generation, cache.current_generation, cache.insert_count = cache.current_generation, {}, 0 end
			return registered_object
		end,
		find_object = function(address)
			local path, values_hash = address:match("^([^#]*)#?(.*)$")
			local cached_object = path and find_cached_object(server, path)
			-- As in resolve_address, an address without a hash means the current object.
			return cached_object and (values_hash == "" or cached_object.values_hash == values_hash) and cached_object.registered_object or nil
		end,
		create_item_path = function(path, key, item_number)
			if key then return (path:gsub("%++$", "")) .. "/" .. percent_encoding.encode_resource_address_part(key) end
			return path .. ("/~%d"):format(item_number)
		end,
		send_request = function() error("only a page asks", 0) end,
	}
	return server
end

local NOT_FOUND_MESSAGE = "It no longer exists."

-- Finds the object at an address, and calls the methods in its path if it isn't cached.
local function resolve_address(self, address, operation_sequence, callback)
	--: is(self, ResourceServer)
	--: is(address, String)
	--: is(operation_sequence, results.OperationSequence)
	--: is(callback, results.ResultCallback(codec.RegisteredObject))
	--: returns()
	local path, values_hash = address:match("^([^#]*)#?(.*)$")
	if not path then return callback(results.failed(NOT_FOUND_MESSAGE)) end
	-- requested_page_counts: By the path of a list, how many of its pages have been requested.
	local requested_page_counts, requested_item_paths = {}, {}
	--: is(requested_page_counts, Map(String, Number)); is(requested_item_paths, Set(String))
	local function run_next_step()
		if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
		local cached_object = find_cached_object(self, path)
		if cached_object then
			if values_hash ~= "" and cached_object.values_hash ~= values_hash then return callback(results.failed("It was changed in the meantime.")) end
			return callback(results.success(cached_object.registered_object))
		end
		if path:find("/~", 1, true) then return callback(results.failed("The computer no longer has this result. Reload to get it again.")) end
		-- Find the nearest ancestor that is cached, and continue with the method after it.
		local ancestor_path, ancestor = path, nil
		--: is(ancestor, Optional(CachedObject))
		while not ancestor do
			local parent_path = ancestor_path:match("^(.*)/[^/]*$")
			if not parent_path then break end
			ancestor_path = parent_path
			ancestor = find_cached_object(self, ancestor_path)
		end
		if not ancestor then
			local write_root = self.root_writers[ancestor_path]
			local endpoint = self.endpoint
			if not write_root or not endpoint then return callback(results.failed(NOT_FOUND_MESSAGE)) end
			codec.reset_sensitivity()
			write_root(endpoint)
			if not find_cached_object(self, ancestor_path) then return callback(results.failed(NOT_FOUND_MESSAGE)) end
			return run_next_step()
		end
		local path_segment = path:sub(#ancestor_path + 2):match("^[^/+]*") or ""
		local method_path = ancestor_path .. "/" .. path_segment
		local page_count = requested_page_counts[method_path] or 0
		local remote_method, argument_text = ancestor.registered_object.remote_methods[path_segment:match("^[%w_]*") or ""], percent_encoding.decode(path_segment:match("=(.*)$") or "")
		if page_count > 0 then
			local last_page = find_cached_object(self, method_path .. ("+"):rep(page_count))
			remote_method, argument_text = last_page and last_page.registered_object.remote_methods.list_more or nil, ""
		end
		if not remote_method or remote_method.side_effects ~= "reads" then return callback(results.failed(NOT_FOUND_MESSAGE)) end
		-- Request a list item directly by its key if the list supports it.
		local item_key = remote_method.item_method_name and path:sub(#method_path + 2):match("^[^/]+")
		local item_method = item_key and ancestor.registered_object.remote_methods[remote_method.item_method_name or ""]
		if item_key and item_method then
			local item_path = method_path .. "/" .. item_key
			if requested_item_paths[item_path] then return callback(results.failed(NOT_FOUND_MESSAGE)) end
			requested_item_paths[item_path] = true
			return operation_sequence.set_current_operation(item_method.call(percent_encoding.decode(item_key), item_path, function(result)
				if result.discriminator == "done" or result.discriminator == "bytes" then return run_next_step() end
				callback(result)
			end))
		end
		requested_page_counts[method_path] = page_count + 1
		local argument = nil
		--: is(argument, Optional(Json))
		if argument_text ~= "" then argument = json.parse_surrogateescape(argument_text) end
		operation_sequence.set_current_operation(remote_method.call(argument, method_path .. ("+"):rep(page_count), function(result)
			if result.discriminator == "done" or result.discriminator == "bytes" then return run_next_step() end
			callback(result)
		end))
	end
	run_next_step()
end

-- Collects the addresses of all objects in an argument.
local function collect_addresses(value, found_addresses)
	--: is(value, Json)
	--: is(found_addresses, List(String))
	--: returns()
	if type(value) ~= "table" then return end
	if value.discriminator == "list" then for _, json_value in ipairs(value.items) do collect_addresses(json_value, found_addresses) end
	elseif value.discriminator == "object" then
		local address = value.fields.at
		if type(address) == "string" then found_addresses[#found_addresses + 1] = address end
		for _, json_value in pairs(value.fields) do collect_addresses(json_value, found_addresses) end
	else return end
end

local STATUS_BY_DISCRIMINATOR = { failed = 422, ["not now"] = 503, unclear = 502, stopped = 409 }
--: is(STATUS_BY_DISCRIMINATOR, Map(String, Number))

local function http_response_from_result(result, is_immutable)
	--: is(result, codec.EncodedResult)
	--: is(is_immutable, Boolean)
	--: returns(HttpResponse)
	if result.discriminator == "bytes" then return { status = 200, response_content_type = "application/octet-stream", body = result.bytes, response_sensitivity = result.sensitivity, is_response_immutable = is_immutable } end
	if result.discriminator == "done" then return { status = 200, response_content_type = "application/json", body = '{"discriminator":"done","value":' .. result.value .. "}", response_sensitivity = result.sensitivity, is_response_immutable = is_immutable } end
	local error_json, retry_json = "", ""
	local retry_after_seconds, retry_after_ms = nil, nil
	--: is(retry_after_seconds, Optional(Number))
	--: is(retry_after_ms, Optional(Number))
	if result.discriminator == "stopped" then error_json = ""
	elseif result.discriminator == "not now" then error_json, retry_after_ms = ',"why":' .. json.serialize_surrogateescape_text(result.error_message), result.retry_after_ms
	else error_json = ',"why":' .. json.serialize_surrogateescape_text(result.error_message) end
	if retry_after_ms then
		retry_json = ',"again_in_ms":' .. json.serialize_number(retry_after_ms)
		retry_after_seconds = math.ceil(retry_after_ms / 1000)
	end
	return { status = STATUS_BY_DISCRIMINATOR[result.discriminator] or 500, response_content_type = "application/json", body = '{"discriminator":' .. json.serialize_text(result.discriminator) .. error_json .. retry_json .. "}", response_sensitivity = "content", is_response_immutable = false, retry_after_seconds = retry_after_seconds }
end

-- Finds the object at an address and all objects in the argument. The Boolean passed to on_resolved is whether the hashes of all these
-- addresses include the time of the last change. The first object of a path has no hash, but it can't be replaced, so it counts as well if
-- the argument contains objects.
local function resolve_with_argument(self, address, argument, operation_sequence, on_error, on_resolved)
	--: is(self, ResourceServer)
	--: is(address, String)
	--: is(argument, Optional(Json))
	--: is(operation_sequence, results.OperationSequence)
	--: is(on_error, Function({ results.ErrorResult }, {}))
	--: is(on_resolved, Function({ codec.RegisteredObject, Boolean }, {}))
	--: returns()
	local argument_addresses, includes_change_time = {}, true
	--: is(argument_addresses, List(String))
	if argument ~= nil then collect_addresses(argument, argument_addresses) end
	local function resolve_next(index)
		--: is(index, Number)
		--: returns()
		resolve_address(self, argument_addresses[index] or address, operation_sequence, function(result)
			if result.discriminator ~= "done" then return on_error(result) end
			local path, values_hash = (argument_addresses[index] or address):match("^([^#]*)#?(.*)$")
			local cached_object = path and find_cached_object(self, path)
			includes_change_time = includes_change_time and (cached_object ~= nil and cached_object.includes_change_time and values_hash ~= "" or not argument_addresses[index] and path ~= nil and self.root_writers[path] ~= nil and #argument_addresses > 0)
			if argument_addresses[index] then return resolve_next(index + 1) end
			on_resolved(result.value, includes_change_time)
		end)
	end
	resolve_next(1)
end

-- change_path: The path for the result of a change. If nil, only reading is allowed.
local function call_method(self, address, method_name, argument, change_path, callback)
	--: is(self, ResourceServer)
	--: is(address, String)
	--: is(method_name, String)
	--: is(argument, Optional(Json))
	--: is(change_path, Optional(String))
	--: is(callback, Function({ codec.EncodedResult, Boolean }, {}))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence_with_progress()
	local function fail(error_result)
		--: is(error_result, results.ErrorResult)
		--: returns()
		callback(error_result, false)
	end
	local is_retry = false
	local resolve = function() end --: is(resolve, Function({}, {}))
	local function call_resolved(registered_object, includes_change_time)
		--: is(registered_object, codec.RegisteredObject)
		--: is(includes_change_time, Boolean)
		--: returns()
		if method_name == "" then return callback({ discriminator = "done", value = json.serialize_surrogateescape(registered_object.object_json_value), sensitivity = registered_object.sensitivity }, false) end
		local remote_method = registered_object.remote_methods[method_name]
		if not remote_method then
			-- An address without a hash means the current object, and the cached one can be outdated: a paused program can continue by now.
			if is_retry or address:find("#", 1, true) or not forget_object(self, address) then return fail(results.failed("This isn't supported.")) end
			is_retry = true
			return resolve()
		end
		local result_path = change_path
		-- The address of a change's result doesn't contain the argument, which can be a whole file.
		if remote_method.side_effects == "reads" then result_path = resource_addresses.create_read_result_address(registered_object.address, method_name, argument) end
		local known_result_path = result_path
		if not known_result_path then return fail(results.failed("This device can only read.")) end
		local is_started, error_message = pcall(function()
			local object_path = registered_object.address:match("^[^#]*") or ""
			local operation = remote_method.call(argument, known_result_path, function(result)
				local is_writer_closed = result.discriminator == "done" and (method_name == "finish" or method_name == "cancel")
				if is_writer_closed then self.content_writers[object_path] = nil end
				callback(result, remote_method.is_immutable == true and includes_change_time)
			end)
			local follow_progress = operation.subscribe_to_progress
			if follow_progress then follow_progress(operation_sequence.report_progress) end
			operation_sequence.set_current_operation(operation)
		end)
		if not is_started then
			self.log("something that was asked for failed: " .. error_message)
			fail(results.failed("Invalid request."))
		end
	end
	resolve = function() resolve_with_argument(self, address, argument, operation_sequence, fail, call_resolved) end
	resolve()
	return operation_sequence.operation
end

-- Handles a request that reads. An empty method_name requests the object itself, and the response includes its type.
-- query: The argument as JSON in "with=", if any. Everything else is ignored, so a page can add to it to get a different URL.
function ResourceServer:handle_get(address, method_name, query, callback)
	--: is(address, String)
	--: is(method_name, String)
	--: is(query, String)
	--: is(callback, Function({ HttpResponse }, {}))
	--: returns(results.Operation)
	local function send_result(result, is_immutable)
		--: is(result, codec.EncodedResult)
		--: is(is_immutable, Boolean)
		--: returns()
		callback(http_response_from_result(result, is_immutable))
	end
	local encoded_argument = ("&" .. query):match("&with=([^&]*)")
	local argument, parse_error_message = nil, nil
	--: is(argument, Optional(Json))
	if encoded_argument then argument, parse_error_message = json.parse_surrogateescape(percent_encoding.decode(encoded_argument)) end
	if parse_error_message then
		send_result(results.failed("Invalid request."), false)
		return { cancel = function() end }
	end
	if method_name == "" then
		-- Request the current object, and include its type, which a page can't know otherwise.
		return self:reload_object(address, function(result)
			if result.discriminator ~= "done" then return send_result(result, false) end
			local registered_object = result.value
			callback({ status = 200, response_content_type = "application/json", body = '{"discriminator":"done","type":' .. json.serialize_text(registered_object.type_name) .. ',"value":' .. json.serialize_surrogateescape(registered_object.object_json_value) .. "}", response_sensitivity = registered_object.sensitivity, is_response_immutable = false })
		end)
	end
	return call_method(self, address, method_name, argument, nil, send_result)
end

-- Opens the content of an object that has read_part, such as a file. Call this for each request, so that a device can't read an object that
-- it can no longer access.
function ResourceServer:open_content(address, callback)
	--: is(self, ResourceServer); is(address, String); is(callback, results.ResultCallback(ContentReader))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	resolve_address(self, address, operation_sequence, function(result)
		if result.discriminator ~= "done" then return callback(result) end
		local registered_object = result.value
		local read_part_method = registered_object.remote_methods.read_part
		if not read_part_method or read_part_method.side_effects ~= "reads" then return callback(results.failed("This isn't supported.")) end
		local object_value, cached_object = registered_object.object_json_value, find_cached_object(self, address:match("^[^#]*") or "")
		local file_json_codec = self.file_json_codec
		local is_read, size_bytes = pcall(function() return file_json_codec.read(object_value).size_bytes end)
		if not is_read then size_bytes = nil end
		local file_byte_range_codec = self.file_byte_range_codec
		local content_reader = { size_bytes = size_bytes, content_tag = cached_object and cached_object.includes_change_time and cached_object.values_hash ~= "" and cached_object.values_hash or nil, read_byte_range = function(start_offset, byte_count, on_bytes)
			-- The result path can be empty because bytes contain no objects.
			return read_part_method.call(file_byte_range_codec.write({ from_byte = start_offset, byte_count = byte_count }, ""), "", function(part_result)
				if part_result.discriminator == "bytes" then return on_bytes(results.success(part_result.bytes)) end
				if part_result.discriminator == "done" then return on_bytes(results.failed("The response has no content.")) end
				on_bytes(part_result)
			end)
		end } --: is(content_reader, ContentReader)
		callback(results.success(content_reader))
	end)
	return operation_sequence.operation
end

-- Gives an object an address as if the list that contains it had been read. Returns its JSON.
-- write_resource(endpoint, path): As a JsonCodec's write.
function ResourceServer:publish_resource(path, write_resource)
	--: is(self, ResourceServer); is(path, String); is(write_resource, Function({ codec.Endpoint, String }, { Json }))
	--: returns(Optional(Json))
	local endpoint = self.endpoint
	if not endpoint then return nil end
	codec.reset_sensitivity()
	return write_resource(endpoint, path)
end

-- Forgets an object and its ancestors up to the result of a method, so that this method is called again.
local function forget_ancestors(self, path)
	--: is(self, ResourceServer)
	--: is(path, String)
	--: returns()
	-- Results of changes and objects without a key can't be found again.
	if path:sub(1, 6) == "calls/" or path:find("/~", 1, true) then return end
	while true do
		local cache = get_cache(self, path)
		cache.current_generation[path], cache.previous_generation[path] = nil, nil
		local parent_path, path_segment = path:match("^(.*)/([^/]*)$")
		if not parent_path or not path_segment then return end
		local cached_object = find_cached_object(self, parent_path)
		if cached_object and cached_object.registered_object.remote_methods[path_segment:match("^[%w_]*") or ""] then return end
		path = parent_path
	end
end

-- Finds the object that is at the address now, by calling the last method in its path again.
function ResourceServer:reload_object(address, callback)
	--: is(address, String)
	--: is(callback, results.ResultCallback(codec.RegisteredObject))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	forget_ancestors(self, address:match("^[^#]*") or "")
	resolve_address(self, address, operation_sequence, callback)
	return operation_sequence.operation
end

-- Calls any method, for viewers in this program. The result of a change gets a path that begins with "calls/".
function ResourceServer:call(address, method_name, argument, callback)
	--: is(address, String); is(method_name, String); is(argument, Optional(Json)); is(callback, Function({ codec.EncodedResult }, {}))
	--: returns(results.Operation)
	local create_change_key = self.create_change_key
	return call_method(self, address, method_name, argument, create_change_key and "calls/" .. create_change_key(), callback)
end

-- Like call, but returns an HTTP response. The result gets the path "calls/{call_key}".
function ResourceServer:handle_post(call_key, address, method_name, argument, callback)
	--: is(call_key, String)
	--: is(callback, Function({ HttpResponse }, {}))
	--: is(address, String); is(method_name, String); is(argument, Optional(Json))
	--: returns(results.Operation)
	return call_method(self, address, method_name, argument, self.create_change_key and "calls/" .. call_key or nil, function(result) callback(http_response_from_result(result, false)) end)
end

-- Cancels every results.ContentWriter that is neither finished nor canceled.
function ResourceServer:close()
	--: returns()
	local content_writers = self.content_writers
	self.content_writers = {}
	for _, content_writer in pairs(content_writers) do
		local cancel_method = content_writer.registered_object.remote_methods.cancel
		if cancel_method then cancel_method.call(nil, "", function() end) end
	end
end

function ResourceServer:subscribe_to_events(address, method_name, callback)
	--: is(address, String)
	--: is(method_name, String)
	--: is(callback, Function({ codec.EncodedSubscriptionEvent }, {}))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	resolve_address(self, address, operation_sequence, function(result)
		if result.discriminator == "stopped" then return end
		if result.discriminator ~= "done" then return callback({ discriminator = "interrupted", error_message = result.error_message }) end
		local remote_method = result.value.remote_methods[method_name]
		local subscribe_to_events = remote_method and remote_method.subscribe_to_events
		if not subscribe_to_events then return callback({ discriminator = "interrupted", error_message = "Live updates aren't supported for this." }) end
		operation_sequence.set_current_operation(subscribe_to_events(resource_addresses.create_read_result_address(result.value.address, method_name, nil), callback))
	end)
	return operation_sequence.operation
end

function ResourceServer:create_read_result_address(address, method_name, argument)
	--: is(address, String); is(method_name, String); is(argument, Optional(Json))
	--: returns(String)
	return resource_addresses.create_read_result_address(address, method_name, argument)
end

function ResourceServer:create_sibling_address(address, key)
	--: is(address, String)
	--: is(key, String)
	--: returns(String)
	return resource_addresses.create_sibling_address(address, key)
end

M.ResourceServer = ResourceServer

return M
