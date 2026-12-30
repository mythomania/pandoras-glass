-- What a device reaches of what it was given, at addresses that are the way there: "home/list/Pictures/list/sea.jpg/file" is what `list` of `home` gives, in it the
-- one that has the key "Pictures", and so on. docs/interfaces.md, "From elsewhere", has the reasons.
--
--   reaching.new({ begins, log(message), change_key }) -> Reached, for one device; begins: by name, what writes it: function(side) folder_codec.Folder(side).write(home, "home") end
--     change_key() -> another one each time, also after a new start; nil: nothing can be changed from there, and what is there only says what reads
--   reached:get(at, name, query, hear) -> a Running. at: an address; name: of the function that is called, or "": the thing itself, whose answer has its type, too. query: "with=", what it takes as
--     JSON, if it takes something. All else in it only makes the address another one for a browser
--   Answer: status, type and body as HTTP has them; lasts: the same address gives the same for good, as the function is results.Lasting, and each thing that it's
--     about has a hash in its address with the time of its last change in it; holds: what is in it, by what results.Content and Password mark; again_in_seconds: only for a 503
--   reached:content(at, told) -> a Running: told(a Result of a Stream), of a thing that has read_part, such as a file. It's asked for each time, so that it's only found while the device may see it.
--     size_bytes: nil if unknown. tag: names this content for good, or nil. read(from_byte, count_bytes, told): fewer bytes only at its end
--   For whoever shows things in this very program:
--   reached:find(at, told): the Entry of what is there by now, for which the last function on the way is called again. reached:call(at, name, given, hear) -> a Running: any function; given: what it takes, or nil. What comes of one that changes something is at
--     "calls/…", which is there as long as it's kept, and the way to it is never gone again, as that would change something again
--   reached:follow(at, name, hear) -> a Running
--   reached:change(key, at, name, given, hear): as call, but hear gets an Answer, and what comes of it is at "calls/{key}/…"
--   reached:put(at, write) -> the JSON of a thing that is given out without having been asked for there. write(side, at): as its kind's Carried
--   reached:close(): every results.Writing that such a call gave, and that is neither finished nor given up, is given up. Until then it's there, however much else was given out
--   reached:way_of(at, name, given) -> the address of what a function that reads gives. reached:way_beside(at, key) -> that of another one in the same list
--
-- A thing that was given out is kept for a while. If it's no longer there, the way is gone again from where something is, by calling what reads. An address ends in "#" and a
-- hash of what the thing was told with, so that what was done for one doesn't reach another that is at its place now.
local resource_addresses = require("web.resource_addresses")
local codec = require("web.codec")
local hash = require("web.hash")
local percent_encoding = require("web.percent_encoding")
local json = require("web.json")
local results = require("results")

local M = {}

-- After so many things, those that weren't used since the last time this many came are forgotten. Those that a list gave are found again when they're needed; what a change gave isn't, nor what nothing tells from others beside it,
-- so more of it is kept, and long lists don't push it out. With a file goes about 5 KB.
local MAX_LIST_CACHE_INSERTS, MAX_RESULT_CACHE_INSERTS = 1500, 20000
-- What results.Writing has: it holds something until one of the last two.
local CONTENT_WRITER_METHODS = { "write", "finish", "cancel" }
-- Of the hash (hex digits).
local HASH_DIGITS = 12

--: local Json = json.Json
--: RootWriters = Map(String, Function({ codec.Endpoint }, { String }))
--: HttpResponse = { status = Number, response_content_type = String, body = String, response_sensitivity = codec.Sensitivity, is_response_immutable = Boolean, retry_after_seconds = Optional(Number) }
--: ContentReader = { size_bytes = Optional(Number), content_tag = Optional(String), read_byte_range = Function({ Number, Number, results.ResultCallback(String) }, { results.Operation }) }
--: ResourceServerOptions = { root_writers = RootWriters, log = Function({ String }, {}), create_change_key = Optional(Function({}, { String })) }
-- is_dated: when it was changed is in the hash.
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

-- So that the next one who goes there asks for it anew. Returns whether that can lead to it again: not to a result that is only kept here, nor to what is being written.
local function forget_object(self, path)
	--: is(self, ResourceServer)
	--: is(path, String)
	--: returns(Boolean)
	if path:find("/~", 1, true) or self.root_writers[path] or self.content_writers[path] then return false end
	local cache = get_cache(self, path)
	cache.current_generation[path], cache.previous_generation[path] = nil, nil
	return true
end

function M.new(options)
	--: is(options, ResourceServerOptions)
	--: returns(ResourceServer)
	local function create_cache(max_insert_count)
		--: is(max_insert_count, Number)
		--: returns(GenerationCache)
		return { current_generation = {}, previous_generation = {}, insert_count = 0, max_insert_count = max_insert_count }
	end
	local server = setmetatable({ root_writers = options.root_writers, log = options.log, list_cache = create_cache(MAX_LIST_CACHE_INSERTS), result_cache = create_cache(MAX_RESULT_CACHE_INSERTS), unkeyed_object_count = 0, endpoint = nil, content_writers = {}, create_change_key = options.create_change_key }, ResourceServer)
	--: is(server.endpoint, Optional(codec.Endpoint))
	server.content_writers = {}
	--: is(server.content_writers, Map(String, CachedObject))
	server.endpoint = {
		register_object = function(path, type_name, fields_json, remote_methods)
			local values_hash, method_names_json = "", {}
			--: is(method_names_json, List(String))
			if fields_json ~= "" then values_hash = hash.hex_from_bytes(hash.sha256(fields_json)):sub(1, HASH_DIGITS)
			elseif path:find("/~%d+$") then
				-- Nothing tells it from another one at the same place.
				server.unkeyed_object_count = server.unkeyed_object_count + 1
				values_hash = ("n%d"):format(server.unkeyed_object_count)
			end
			for name, remote_method in pairs(remote_methods) do if remote_method.side_effects == "reads" or server.create_change_key then method_names_json[#method_names_json + 1] = json.serialize_surrogateescape_text(name) end end
			table.sort(method_names_json)
			local address = values_hash == "" and path or path .. "#" .. values_hash
			local object_json = "{" .. codec.join_fields({ codec.serialize_field("at", json.serialize_surrogateescape_text(address)), '"can":[' .. table.concat(method_names_json, ",") .. "]", fields_json }) .. "}"
			local registered_object = { address = address, type_name = type_name, object_json = object_json, remote_methods = remote_methods, sensitivity = codec.get_sensitivity() } --: is(registered_object, codec.RegisteredObject)
			local cached_object = { registered_object = registered_object, values_hash = values_hash, includes_change_time = fields_json:find('"changed_at_unix_seconds":', 1, true) ~= nil } --: is(cached_object, CachedObject)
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
			return cached_object and cached_object.values_hash == values_hash and cached_object.registered_object or nil
		end,
		create_item_path = function(path, key, item_number)
			if key then return (path:gsub("%++$", "")) .. "/" .. percent_encoding.encode_key(key) end
			return path .. ("/~%d"):format(item_number)
		end,
		send_request = function() error("only a page asks", 0) end,
	}
	return server
end

local NOT_FOUND_MESSAGE = "It no longer exists."

-- Makes sure that what is at an address is there, and tells its entry.
local function resolve_address(self, address, operation_sequence, callback)
	--: is(self, ResourceServer)
	--: is(address, String)
	--: is(operation_sequence, results.OperationSequence)
	--: is(callback, results.ResultCallback(codec.RegisteredObject))
	--: returns()
	local path, values_hash = address:match("^([^#]*)#?(.*)$")
	if not path then return callback(results.failed(NOT_FOUND_MESSAGE)) end
	-- How many parts of what a function gives were asked for on this way.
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
		-- The last thing on the way that is there, and the part after it.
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
		-- One of a list by its key.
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

-- The addresses of all things in what a function is given.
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

-- Goes to an address and to those of all things in what is given there, and then: act(entry, is_dated). is_dated: each of them has a hash that says which one it is. What a
-- device begins at has none, as it's no other one later.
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

-- change_way: where what comes of a change is; nil: it can't change anything.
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
		if method_name == "" then return callback({ discriminator = "done", value = registered_object.object_json, sensitivity = registered_object.sensitivity }, false) end
		local remote_method = registered_object.remote_methods[method_name]
		if not remote_method then
			-- An address without a hash is of whatever is there now, and what is kept of it can be from before: a program that has been paused since can go on.
			if is_retry or address:find("#", 1, true) or not forget_object(self, address) then return fail(results.failed("This isn't supported.")) end
			is_retry = true
			return resolve()
		end
		local result_path = change_path
		-- What a change is given can be a whole file, and isn't in its address.
		if remote_method.side_effects == "reads" then result_path = resource_addresses.create_call_address(registered_object.address, method_name, argument) end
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
		-- What is there by now, and of which type, as nothing else says that to a page.
		return self:reload_object(address, function(result)
			if result.discriminator ~= "done" then return send_result(result, false) end
			local registered_object = result.value
			callback({ status = 200, response_content_type = "application/json", body = '{"discriminator":"done","type":' .. json.serialize_text(registered_object.type_name) .. ',"value":' .. registered_object.object_json .. "}", response_sensitivity = registered_object.sensitivity, is_response_immutable = false })
		end)
	end
	return call_method(self, address, method_name, argument, nil, send_result)
end

function ResourceServer:open_content(address, callback)
	--: is(self, ResourceServer); is(address, String); is(callback, results.ResultCallback(ContentReader))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	resolve_address(self, address, operation_sequence, function(result)
		if result.discriminator ~= "done" then return callback(result) end
		local registered_object = result.value
		local read_part_method = registered_object.remote_methods.read_part
		if not read_part_method or read_part_method.side_effects ~= "reads" then return callback(results.failed("This isn't supported.")) end
		local object_value, cached_object = json.parse_surrogateescape(registered_object.object_json), find_cached_object(self, address:match("^[^#]*") or "")
		local size_bytes = type(object_value) == "table" and object_value.discriminator == "object" and object_value.fields.size_bytes or nil
		local content_reader = { size_bytes = type(size_bytes) == "number" and size_bytes or nil, content_tag = cached_object and cached_object.includes_change_time and cached_object.values_hash ~= "" and cached_object.values_hash or nil, read_byte_range = function(start_offset, byte_count, on_bytes)
			-- Bytes have no things in them, which would need an address.
			return read_part_method.call({ discriminator = "object", fields = { from_byte = start_offset, count_bytes = byte_count } }, "", function(part_result)
				if part_result.discriminator == "bytes" then return on_bytes(results.success(part_result.bytes)) end
				if part_result.discriminator == "done" then return on_bytes(results.failed("The response has no content.")) end
				on_bytes(part_result)
			end)
		end } --: is(content_reader, ContentReader)
		callback(results.success(content_reader))
	end)
	return operation_sequence.operation
end

-- What is at an address is given out without being asked for there, and its JSON returned: as if the list that it's in had been read. write: of the kind's Carried.
function ResourceServer:publish_resource(path, write_resource)
	--: is(self, ResourceServer); is(path, String); is(write_resource, Function({ codec.Endpoint, String }, { String }))
	--: returns(Optional(String))
	local endpoint = self.endpoint
	if not endpoint then return nil end
	codec.reset_sensitivity()
	return write_resource(endpoint, path)
end

-- Forgets a thing and what it's a part of, up to what a function gave, so that this function is called again.
local function forget_ancestors(self, path)
	--: is(self, ResourceServer)
	--: is(path, String)
	--: returns()
	-- What came of a change can't be had again, nor what nothing tells from others beside it.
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

function ResourceServer:reload_object(address, callback)
	--: is(address, String)
	--: is(callback, results.ResultCallback(codec.RegisteredObject))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	forget_ancestors(self, address:match("^[^#]*") or "")
	resolve_address(self, address, operation_sequence, callback)
	return operation_sequence.operation
end

function ResourceServer:call(address, method_name, argument, callback)
	--: is(address, String); is(method_name, String); is(argument, Optional(Json)); is(callback, Function({ codec.EncodedResult }, {}))
	--: returns(results.Operation)
	local create_change_key = self.create_change_key
	return call_method(self, address, method_name, argument, create_change_key and "calls/" .. create_change_key(), callback)
end

function ResourceServer:handle_post(call_key, address, method_name, argument, callback)
	--: is(call_key, String)
	--: is(callback, Function({ HttpResponse }, {}))
	--: is(address, String); is(method_name, String); is(argument, Optional(Json))
	--: returns(results.Operation)
	return call_method(self, address, method_name, argument, self.create_change_key and "calls/" .. call_key or nil, function(result) callback(http_response_from_result(result, false)) end)
end

function ResourceServer:close()
	local content_writers = self.content_writers
	self.content_writers = {}
	for _, content_writer in pairs(content_writers) do
		local cancel_method = content_writer.registered_object.remote_methods.give_up
		if cancel_method then cancel_method.call(nil, "", function() end) end
	end
end

function ResourceServer:subscribe(address, method_name, callback)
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
		operation_sequence.set_current_operation(subscribe_to_events(resource_addresses.create_call_address(result.value.address, method_name, nil), callback))
	end)
	return operation_sequence.operation
end

function ResourceServer:create_call_address(address, method_name, argument)
	--: is(address, String); is(method_name, String); is(argument, Optional(Json))
	--: returns(String)
	return resource_addresses.create_call_address(address, method_name, argument)
end

function ResourceServer:create_sibling_address(address, key)
	--: is(address, String)
	--: is(key, String)
	--: returns(String)
	return resource_addresses.create_sibling_address(address, key)
end

M.ResourceServer = ResourceServer

return M
