-- Lets pages call functions of objects on the computer over a WebSocket. docs/javascript.md describes the messages ("WebSocket messages") and what
-- the functions can be ("WebSocket protocol for calling shared objects"); page/line.js is the other end. web.server provides the connections.
-- lua/annotated_lua/javascript/handed.lua generates the function that makes SharedObjects of a program's own objects.
--
-- An invalid message closes the connection of its page. An error in a called function doesn't: it is logged, and the page only learns that
-- the call failed.
local changes = require("object_store.change_tracking")
local event_stream = require("web.event_stream")
local json = require("web.json")
local json_validation = require("web.json_validation")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local MAX_READINGS, MAX_UNACKNOWLEDGED_CHANGES, MAX_RUNNING_QUERIES, MAX_PAGES_PER_DEVICE = 4096, 64, 32, 16
-- No updates are sent while more than this is unsent. After that, only the newest value of each reading is sent.
local MAX_UNSENT_BYTES = 65536
-- KEEP_ALIVE_INTERVAL_MS: Send an empty message when nothing has been sent for this long.
-- SILENCE_TIMEOUT_MS: Close the connection when nothing has been received for this long.
local KEEP_ALIVE_INTERVAL_MS, SILENCE_TIMEOUT_MS = 15000, 45000

-- How long a change may run without calling back. After that, the page is told that the result is unknown, and its next change can start.
local CHANGE_TIMEOUT_MS = 60000

local INVALID_MESSAGE_CODE, UNAUTHORIZED_CODE, REPLACED_CODE, OTHER_BUILD_CODE, GOING_AWAY_CODE = 4000, 4001, 4002, 4003, 1001

--: local Json = json.Json
-- In each kind of method, prepare(arguments) checks the arguments with web.json_validation and returns a function that makes the call. An
-- error in prepare means that the page sent invalid arguments.
--
-- Reads a value. The call returns it as JSON, or nil if it isn't available yet. It is repeated whenever something that it read has changed
-- (object_store.change_tracking).
--: ReadMethod = { discriminator = "read", prepare = Function({ List(Json) }, { Function({}, { Optional(String) }) }) }
--: is_data_type(ReadMethod)
-- Receives a function that returns the answer as JSON.
--: AnswerWriterCallback = Function({ Function({}, { String }) }, {})
--: QueryMethod = { discriminator = "ask", prepare = Function({ List(Json) }, { Function({ AnswerWriterCallback }, {}) }) }
--: is_data_type(QueryMethod)
-- Receives the result of a change once, immediately or later: nil if it was made, or else a message for the user that says why not, "" if
-- the reason isn't known.
--: ChangeResultCallback = Function({ Optional(String) }, {})
-- Changes something. The next change of the page starts after this one has called back. Readings and questions of the page are answered
-- meanwhile, with the state at that time. So a question that depends on the result of a running change has to wait for it itself.
--: ChangeMethod = { discriminator = "change", prepare = Function({ List(Json) }, { Function({ ChangeResultCallback }, {}) }) }
--: is_data_type(ChangeMethod)
--: SharedMethod = OneOf(ReadMethod, QueryMethod, ChangeMethod)
-- By object name, the methods by name.
--: SharedObjects = Map(String, Map(String, SharedMethod))

-- change_started_at_ms: When CHANGE_TIMEOUT_MS starts. While has_running_changes() returns true, it is set to the current time.
-- finish_as_unknown(): Ends the change without knowing whether it was made.
--: RunningChange = { page_state = PageState, change_started_at_ms = Number, finish_as_unknown = Function({}, {}) }
-- What is known of the changes of a page, which numbers them from 1.
-- last_started_change: Only this one can still be running.
-- last_saved_change: The PageStateStore has the responses up to this one. Later ones aren't sent yet: if the program were killed, the page
--   would know of a change that the next run of the program doesn't know.
-- last_acknowledged_change: The page has received the responses up to this one.
-- change_responses: By change number, the entries with the responses after last_acknowledged_change, as JSON.
-- connection_order: Higher for pages that connected later.
--: PageState = { last_saved_change = Number, last_started_change = Number, last_acknowledged_change = Number, connection_order = Number, is_change_running = Boolean, change_responses = Map(Number, String) }
-- Saves the state of the pages, so that no change is made twice if the program is restarted.
-- load_pages(device_id): Returns the states by page ID.
-- record_change_start(device_id, page_id, change_number, callback): Called before a change is made. Calls back with an error message if it
--   can't record that, before it returns; the change is then refused. If the program ends before the next save_page, load_pages has to find
--   out whether the change was made.
-- save_page(device_id, page_id, page_state, callback): Saves the state, except for a change that is still running. Calls back when that is
--   done or has failed.
-- delete_pages(device_id, page_id): Deletes all pages of the device if page_id is nil.
local PageStateStore = {} --: is_interface(PageStateStore)
function PageStateStore.load_pages(device_id)
	--: is(device_id, String)
	--: returns(Map(String, PageState))
end
function PageStateStore.record_change_start(device_id, page_id, change_number, on_recorded)
	--: is(device_id, String); is(page_id, String); is(change_number, Number); is(on_recorded, ChangeResultCallback)
	--: returns()
end
function PageStateStore.save_page(device_id, page_id, page_state, on_saved)
	--: is(device_id, String); is(page_id, String); is(page_state, PageState); is(on_saved, Function({}, {}))
	--: returns()
end
function PageStateStore.delete_pages(device_id, page_id)
	--: is(device_id, String); is(page_id, Optional(String))
	--: returns()
end
-- last_sent_entry: As JSON.
-- evaluate_reading(): Returns the entry with the current value as JSON, or "" if the value isn't available yet.
--: ActiveReading = { reader = changes.ChangeReader, last_sent_entry = String, evaluate_reading = Function({}, { String }) }
-- create_shared_objects(device_id): Returns the objects for a device. They may only allow what this device is allowed to do, because the
--   functions aren't told which device calls them. The result is kept until remove_device().
-- page_build_id: Identifies the version of the page's program. If a page has another one, its connection is closed with a code that makes
--   it reload.
-- schedule_processing(): Has to make the event loop call process_pending_work() soon.
-- page_state_store: If nil, pages can't find out after a restart of the program which of their changes were made.
-- has_running_changes(): Returns whether changes are running that are certain to call back, however long that takes. They don't time out
--   then. If the function is nil, all changes can time out.
--: SharedObjectServerOptions = { has_running_changes = Optional(Function({}, { Boolean })), create_shared_objects = Function({ String }, { SharedObjects }), page_build_id = String, now_ms = Function({}, { Number }), log = Function({ String }, {}), schedule_processing = Function({}, {}), page_state_store = Optional(PageStateStore) }
--: is_data_type(SharedObjectServerOptions)

local SharedObjectServer = {}
SharedObjectServer.__index = SharedObjectServer

local Connection = {}
Connection.__index = Connection

local function reject_message(error_message)
	--: is(error_message, String)
	--: returns()
	error(error_message, 0)
end

local function expect_integer(value, min_integer)
	--: is(value, Optional(Json))
	--: is(min_integer, Number)
	--: returns(Number)
	if type(value) ~= "number" or value < min_integer or value ~= floor(value) or value >= 2 ^ 53 then error("not a number of this kind", 0) end
	return value
end

local expect_text, expect_items = json_validation.expect_text, json_validation.expect_items

-- Returns the entry that tells a page that a change was made, as JSON.
local function serialize_done_entry(change_number)
	--: is(change_number, Number)
	--: returns(String)
	return '["done",' .. json.serialize_number(change_number) .. "]"
end
M.serialize_done_entry = serialize_done_entry

function M.new(options)
	--: is(options, SharedObjectServerOptions)
	--: returns(SharedObjectServer)
	local pages_by_device, connections = {}, {}
	--: is(pages_by_device, Map(String, Map(String, PageState)))
	--: is(connections, List(Connection))
	local shared_objects_by_device, running_changes = {}, {}
	--: is(shared_objects_by_device, Map(String, SharedObjects))
	--: is(running_changes, List(RunningChange))
	local function never_has_running_changes()
		--: returns(Boolean)
		return false
	end
	return setmetatable({ has_running_changes = options.has_running_changes or never_has_running_changes, create_shared_objects = options.create_shared_objects, shared_objects_by_device = shared_objects_by_device, page_build_id = options.page_build_id, now_ms = options.now_ms, log = options.log, schedule_processing = options.schedule_processing, page_state_store = options.page_state_store, pages_by_device = pages_by_device, running_changes = running_changes, connections = connections, hello_count = 0, changes = changes.create_change_log() }, SharedObjectServer)
end

-- Returns the states of all pages of a device, including those from before the program was started.
local function get_pages(self, device_id)
	--: is(self, SharedObjectServer)
	--: is(device_id, String)
	--: returns(Map(String, PageState))
	local loaded_pages, no_pages = self.pages_by_device[device_id], {}
	--: is(no_pages, Map(String, PageState))
	if loaded_pages then return loaded_pages end
	local pages = self.page_state_store and self.page_state_store.load_pages(device_id) or no_pages
	for _, page in pairs(pages) do self.hello_count = max(self.hello_count, page.connection_order) end
	self.pages_by_device[device_id] = pages
	return pages
end

local function find_method(shared_objects, object_name, method_name)
	--: is(shared_objects, SharedObjects)
	--: is(object_name, Optional(Json))
	--: is(method_name, Optional(Json))
	--: returns(SharedMethod)
	local methods_by_name = shared_objects[expect_text(object_name)]
	return methods_by_name and methods_by_name[expect_text(method_name)] or error("nothing of this name is handed out", 0)
end

local function get_shared_objects(self, device_id)
	--: is(self, SharedObjectServer)
	--: is(device_id, String)
	--: returns(SharedObjects)
	local shared_objects = self.shared_objects_by_device[device_id] or self.create_shared_objects(device_id)
	self.shared_objects_by_device[device_id] = shared_objects
	return shared_objects
end

-- Returns values that can be sent along with the HTML of a page, for the option `first` of page/line.js: a JSON list of
-- [object, method, arguments, value]. Omits values that aren't available yet.
-- requested_readings: Each as JSON, such as '["songs","get",["s12"]]'.
function SharedObjectServer:read_initial_values(device_id, requested_readings)
	--: is(device_id, String)
	--: is(requested_readings, List(String))
	--: returns(String)
	local shared_objects, parts = get_shared_objects(self, device_id), {}
	--: is(parts, List(String))
	for _, reading_json in ipairs(requested_readings) do
		local entry = expect_items(json.parse(reading_json))
		local method = find_method(shared_objects, entry[1], entry[2])
		if method.discriminator ~= "read" then error("not a reading: " .. reading_json, 0) end
		local value_json = method.prepare(expect_items(entry[3]))()
		if value_json then parts[#parts + 1] = reading_json:sub(1, -2) .. "," .. value_json .. "]" end
	end
	return "[" .. table.concat(parts, ",") .. "]"
end

-- Adds the connection of a page. The caller has to have checked that the device is authorized.
function SharedObjectServer:connect(device_id, websocket)
	--: is(device_id, String)
	--: is(websocket, event_stream.WebSocketConnection)
	--: returns(Connection)
	local readings, pending_entries, queued_changes, now_ms = {}, {}, {}, self.now_ms()
	--: is(readings, Map(Number, ActiveReading))
	--: is(pending_entries, List(String))
	--: is(queued_changes, List(List(Json)))
	local connection = setmetatable({ shared_object_server = self, device_id = device_id, shared_objects = get_shared_objects(self, device_id), websocket = websocket, is_closed = false, page_id = nil, page_state = nil, has_received_hello = false, readings = readings,
		next_reading = 1, reading_count = 0, next_question = 1, question_count = 0, pending_entries = pending_entries, queued_changes = queued_changes, has_invalidated_readings = false, last_received_at_ms = now_ms, last_sent_at_ms = now_ms }, Connection)
	--: is(connection.page_id, Optional(String))
	--: is(connection.page_state, Optional(PageState))
	self.connections[#self.connections + 1] = connection
	self.changes:record_change(device_id)
	return connection
end

function Connection:on_data_received()
	--: returns()
	self.last_received_at_ms = self.shared_object_server.now_ms()
end

function Connection:on_connection_closed()
	--: returns()
	if self.is_closed then return end
	self.is_closed = true
	for _, reading in pairs(self.readings) do changes.stop_tracking_reads(reading.reader) end
	self.readings, self.pending_entries, self.queued_changes = {}, {}, {}
	local connections = self.shared_object_server.connections
	for index, connection in ipairs(connections) do
		if connection == self then
			table.remove(connections, index)
			break
		end
	end
	self.shared_object_server.changes:record_change(self.device_id)
end

local function close_connection(self, close_code)
	--: is(self, Connection)
	--: is(close_code, Number)
	--: returns()
	if self.is_closed then return end
	self:on_connection_closed()
	self.websocket.close(close_code)
end

local function list_connections(self, device_id)
	--: is(self, SharedObjectServer)
	--: is(device_id, Optional(String))
	--: returns(List(Connection))
	local connections = {}
	--: is(connections, List(Connection))
	for _, connection in ipairs(self.connections) do
		if not device_id or connection.device_id == device_id then connections[#connections + 1] = connection end
	end
	return connections
end

-- Returns the number of connected pages of a device. Readers of `changes` are notified when it changes, under the ID of the device.
function SharedObjectServer:count_connected_pages(device_id)
	--: is(device_id, String)
	--: returns(Number)
	self.changes:record_read(device_id)
	return #list_connections(self, device_id)
end

-- Closes the connections of a device immediately and deletes what is stored about its pages. The rest of a message that is being handled is
-- ignored.
function SharedObjectServer:remove_device(device_id)
	--: is(device_id, String)
	--: returns()
	self.pages_by_device[device_id], self.shared_objects_by_device[device_id] = nil, nil
	if self.page_state_store then self.page_state_store.delete_pages(device_id, nil) end
	for _, connection in ipairs(list_connections(self, device_id)) do close_connection(connection, UNAUTHORIZED_CODE) end
end

function SharedObjectServer:stop()
	--: returns()
	for _, connection in ipairs(list_connections(self, nil)) do close_connection(connection, GOING_AWAY_CODE) end
end

local function handle_hello(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	--: returns()
	local server = self.shared_object_server
	local page_build_id, page_id, acknowledged_change, sent_change = expect_text(entry[2]), expect_text(entry[3]), expect_integer(entry[4], 0), expect_integer(entry[5], 0)
	if #page_id ~= 32 or not page_id:find("^[0-9a-f]+$") then reject_message("not the name of a page") end
	if sent_change < acknowledged_change then reject_message("more known than sent") end
	self.has_received_hello = true
	if page_build_id ~= server.page_build_id then return close_connection(self, OTHER_BUILD_CODE) end
	for _, other_connection in ipairs(list_connections(server, self.device_id)) do
		if other_connection.page_id == page_id then close_connection(other_connection, REPLACED_CODE) end
	end
	self.page_id = page_id
	local pages, page_state_store = get_pages(server, self.device_id), server.page_state_store
	local page_state = pages[page_id]
	-- The page knows of changes that aren't stored here, so this program has lost their results.
	if not page_state and sent_change > 0 or page_state and acknowledged_change > page_state.last_started_change then
		pages[page_id] = nil
		if page_state_store then page_state_store.delete_pages(self.device_id, page_id) end
		self.pending_entries[#self.pending_entries + 1] = '["hello",null]'
		return
	end
	if page_state and sent_change < page_state.last_started_change then reject_message("fewer sent than have come") end
	server.hello_count = server.hello_count + 1
	if not page_state then
		local page_count, oldest_page_id, oldest_connection_order = 0, nil, server.hello_count
		--: is(oldest_page_id, Optional(String))
		for other_page_id, other_page_state in pairs(pages) do
			page_count = page_count + 1
			if other_page_state.connection_order < oldest_connection_order then oldest_page_id, oldest_connection_order = other_page_id, other_page_state.connection_order end
		end
		if page_count >= MAX_PAGES_PER_DEVICE and oldest_page_id then
			pages[oldest_page_id] = nil
			if page_state_store then page_state_store.delete_pages(self.device_id, oldest_page_id) end
			for _, other_connection in ipairs(list_connections(server, self.device_id)) do
				if other_connection.page_id == oldest_page_id then close_connection(other_connection, INVALID_MESSAGE_CODE) end
			end
		end
		local change_responses = {}
		--: is(change_responses, Map(Number, String))
		local new_page_state = { last_saved_change = 0, last_started_change = 0, last_acknowledged_change = 0, connection_order = server.hello_count, is_change_running = false, change_responses = change_responses }
		--: is(new_page_state, PageState)
		pages[page_id], self.page_state = new_page_state, new_page_state
		-- Saved before the first change: a page that has sent changes and isn't found after a restart is told that their results are unknown.
		if page_state_store then page_state_store.save_page(self.device_id, page_id, new_page_state, function() end) end
		self.pending_entries[#self.pending_entries + 1] = '["hello",0]'
		return
	end
	page_state.connection_order, self.page_state = server.hello_count, page_state
	self.pending_entries[#self.pending_entries + 1] = '["hello",' .. json.serialize_number(page_state.last_started_change) .. "]"
	for change_number = page_state.last_acknowledged_change + 1, page_state.last_started_change do
		if change_number <= acknowledged_change then page_state.change_responses[change_number] = nil end
		local change_response = page_state.change_responses[change_number]
		if change_response and change_number <= page_state.last_saved_change then self.pending_entries[#self.pending_entries + 1] = change_response end
	end
	page_state.last_acknowledged_change = acknowledged_change
end

local function handle_read(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	--: returns()
	local reading_number, method = expect_integer(entry[2], 1), find_method(self.shared_objects, entry[3], entry[4])
	if reading_number ~= self.next_reading then reject_message("a reading out of order") end
	if method.discriminator ~= "read" then error("not a reading", 0) end
	local evaluate, server = method.prepare(expect_items(entry[5])), self.shared_object_server
	self.next_reading, self.reading_count = reading_number + 1, self.reading_count + 1
	if self.reading_count > MAX_READINGS then reject_message("too many readings") end
	local change_reader = changes.create_change_reader(function()
		self.has_invalidated_readings = true
		server.schedule_processing()
	end)
	change_reader.is_invalidated, self.has_invalidated_readings = true, true
	local reading_number_json = json.serialize_number(reading_number)
	local reading = { reader = change_reader, last_sent_entry = "", evaluate_reading = function()
		local entry_json, error_message = changes.track_reads(change_reader, function()
			local value_json = evaluate()
			-- The value isn't available here yet either, so the page continues to wait.
			return value_json and '["value",' .. reading_number_json .. "," .. value_json .. "]" or ""
		end)
		if entry_json then return entry_json end
		server.log("a reading failed: " .. (error_message or "unknown error"))
		return '["failed","read",' .. reading_number_json .. "]"
	end }
	--: is(reading, ActiveReading)
	self.readings[reading_number] = reading
end

local function handle_drop(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	--: returns()
	for _, item in ipairs(expect_items(entry[2])) do
		local reading_number = expect_integer(item, 1)
		local reading = self.readings[reading_number]
		if not reading then error("no such reading", 0) end
		changes.stop_tracking_reads(reading.reader)
		self.readings[reading_number], self.reading_count = nil, self.reading_count - 1
	end
end

local function handle_query(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	--: returns()
	local query_number, method = expect_integer(entry[2], 1), find_method(self.shared_objects, entry[3], entry[4])
	if query_number ~= self.next_question then reject_message("a question out of order") end
	if method.discriminator ~= "ask" then error("not a question", 0) end
	local start_query, server, is_running = method.prepare(expect_items(entry[5])), self.shared_object_server, true
	self.next_question, self.question_count = query_number + 1, self.question_count + 1
	if self.question_count > MAX_RUNNING_QUERIES then reject_message("too many questions") end
	local function finish_query(entry_json)
		--: is(entry_json, String)
		--: returns()
		is_running = false
		self.question_count = self.question_count - 1
		self.pending_entries[#self.pending_entries + 1] = entry_json
		server.schedule_processing()
	end
	local function fail_query(error_message)
		--: is(error_message, Optional(String))
		--: returns()
		if not is_running or self.is_closed then return end
		server.log("a question failed: " .. (error_message or "unknown error"))
		finish_query('["failed","ask",' .. json.serialize_number(query_number) .. "]")
	end
	local is_started, error_message = pcall(function()
		start_query(function(serialize_answer)
			--: is(serialize_answer, Function({}, { String }))
			if not is_running or self.is_closed then return end
			local is_success, answer_json = pcall(serialize_answer)
			if is_success then finish_query('["answer",' .. json.serialize_number(query_number) .. "," .. answer_json .. "]") else fail_query(answer_json) end
		end)
	end)
	if not is_started then fail_query(error_message) end
end

local function handle_change(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	--: returns()
	local page_state, server = self.page_state, self.shared_object_server
	if not page_state then error("a change of a page that isn't known", 0) end
	local change_number, method = expect_integer(entry[2], 1), find_method(self.shared_objects, entry[3], entry[4])
	if method.discriminator ~= "change" then error("not a change", 0) end
	local start_change = method.prepare(expect_items(entry[5]))
	if change_number <= page_state.last_started_change then
		-- The page sent the change again, because the connection broke before it received the response.
		local change_response = page_state.change_responses[change_number]
		if not change_response then error("a change whose answer is known", 0) end
		self.pending_entries[#self.pending_entries + 1] = change_response
		return
	end
	if change_number ~= page_state.last_started_change + 1 then reject_message("a change out of order") end
	if change_number - page_state.last_acknowledged_change > MAX_UNACKNOWLEDGED_CHANGES then reject_message("too many changes without an answer") end
	-- Set before the change is made, so that nothing that happens meanwhile can make it a second time.
	page_state.last_started_change, page_state.is_change_running = change_number, true
	local device_id, page_id, page_state_store, has_returned, start_error_message = self.device_id, self.page_id or "", server.page_state_store, false, nil
	--: is(start_error_message, Optional(String))
	local function send_change_response()
		local change_response = page_state.change_responses[change_number]
		if not change_response or change_number <= page_state.last_saved_change then return end
		page_state.last_saved_change = change_number
		-- The change may have removed its own device, or the page may have connected again.
		for _, connection in ipairs(list_connections(server, device_id)) do
			if connection.page_state == page_state then connection.pending_entries[#connection.pending_entries + 1] = change_response end
		end
		if has_returned then server.schedule_processing() end
	end
	local function save_change_response()
		local pages = server.pages_by_device[device_id]
		if page_state_store and pages and pages[page_id] == page_state then page_state_store.save_page(device_id, page_id, page_state, send_change_response) else send_change_response() end
	end
	local function finish_with_entry(entry_json)
		--: is(entry_json, String)
		if not page_state.is_change_running or page_state.last_started_change ~= change_number then return end
		page_state.is_change_running = false
		page_state.change_responses[change_number] = entry_json
		if has_returned then save_change_response() end
	end
	local function finish_change(refusal_message)
		--: is(refusal_message, Optional(String))
		finish_with_entry(refusal_message and '["refused",' .. json.serialize_number(change_number) .. "," .. json.serialize_text(refusal_message) .. "]" or serialize_done_entry(change_number))
	end
	--: is(finish_change, ChangeResultCallback)
	local function finish_as_unknown()
		finish_with_entry('["unknown",' .. json.serialize_number(change_number) .. "]")
	end
	if page_state_store then page_state_store.record_change_start(device_id, page_id, change_number, function(error_message) start_error_message = error_message end) end
	if start_error_message then
		finish_change(start_error_message)
	else
		local is_started, error_message = pcall(function()
			start_change(finish_change)
		end)
		if not is_started then
			server.log("a change failed: " .. error_message)
			-- It can have changed something before the error.
			finish_as_unknown()
		end
	end
	if page_state.is_change_running then
		local running_change = { page_state = page_state, change_started_at_ms = server.now_ms(), finish_as_unknown = finish_as_unknown }
		--: is(running_change, RunningChange)
		server.running_changes[#server.running_changes + 1] = running_change
	end
	-- Also called if the change is still running: a store that makes its writes in order then saves the state after the change. Without a
	-- response this sends nothing, and finish_change calls it again.
	save_change_response()
	has_returned = true
end

local function handle_known(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	--: returns()
	local page_state, acknowledged_change = self.page_state, expect_integer(entry[2], 1)
	if not page_state then error("answers to a page that isn't known", 0) end
	if acknowledged_change < page_state.last_acknowledged_change or acknowledged_change > page_state.last_started_change then reject_message("an answer that nobody gave") end
	for change_number = page_state.last_acknowledged_change + 1, acknowledged_change do page_state.change_responses[change_number] = nil end
	page_state.last_acknowledged_change = acknowledged_change
end

--: EntryHandler = { part_count = Number, handle_entry = Function({ Connection, List(Json) }, {}) }
local ENTRY_HANDLERS = { hello = { part_count = 5, handle_entry = handle_hello }, read = { part_count = 5, handle_entry = handle_read }, drop = { part_count = 2, handle_entry = handle_drop },
	ask = { part_count = 5, handle_entry = handle_query }, change = { part_count = 5, handle_entry = handle_change }, known = { part_count = 2, handle_entry = handle_known } }
--: is(ENTRY_HANDLERS, Map(String, EntryHandler))

-- Runs a function that handles data of the page. If it raises an error, the data is invalid, and the connection is closed.
local function close_on_error(self, action)
	--: is(self, Connection)
	--: is(action, Function({}, {}))
	--: returns()
	local is_success, error_message = pcall(function()
		action()
	end)
	if is_success or self.is_closed then return end
	self.shared_object_server.log("a page was refused: " .. (error_message or "unknown error"))
	close_connection(self, INVALID_MESSAGE_CODE)
end

local function is_change_running(self)
	--: is(self, Connection)
	--: returns(Boolean)
	return self.page_state ~= nil and self.page_state.is_change_running
end

-- Makes the queued changes, up to the first one that doesn't finish immediately. Returns whether there were any.
local function run_queued_changes(self)
	--: is(self, Connection)
	--: returns(Boolean)
	local has_run_changes = false
	close_on_error(self, function()
		-- A change can close the connection of any page, including this one.
		while not self.is_closed and not is_change_running(self) do
			local entry = table.remove(self.queued_changes, 1)
			if not entry then break end
			has_run_changes = true
			handle_change(self, entry)
		end
	end)
	return has_run_changes
end

local function handle_message(self, message)
	--: is(self, Connection)
	--: is(message, String)
	--: returns()
	close_on_error(self, function()
		local value, error_message = json.parse(message)
		if value == nil then error(error_message or "not JSON", 0) end
		for _, item in ipairs(expect_items(value)) do
			if self.is_closed then return end
			local entry = expect_items(item)
			local entry_name = expect_text(entry[1])
			local handler = ENTRY_HANDLERS[entry_name]
			if not handler then error("an unknown kind of entry", 0) end
			if #entry ~= handler.part_count then error("an entry with too many or too few parts", 0) end
			if (entry_name == "hello") == self.has_received_hello then error("hello has to be first, and once", 0) end
			if entry_name == "change" and (is_change_running(self) or self.queued_changes[1]) then
				if #self.queued_changes >= MAX_UNACKNOWLEDGED_CHANGES then reject_message("too many changes without an answer") end
				self.queued_changes[#self.queued_changes + 1] = entry
			else handler.handle_entry(self, entry) end
		end
	end)
end

-- Sends everything that has changed as one message. Changed values come before the responses to the changes that caused them.
local function send_updates(self, now_ms)
	--: is(self, Connection)
	--: is(now_ms, Number)
	--: returns()
	if self.is_closed or not self.has_invalidated_readings and #self.pending_entries == 0 and now_ms - self.last_sent_at_ms < KEEP_ALIVE_INTERVAL_MS or self.websocket.get_unsent_byte_count() > MAX_UNSENT_BYTES then return end
	local entries, pending_entries, start_index = {}, self.pending_entries, 1
	--: is(entries, List(String))
	self.pending_entries = {}
	local first_entry = pending_entries[1]
	if first_entry and first_entry:sub(1, 8) == '["hello"' then entries[1], start_index = first_entry, 2 end
	if self.has_invalidated_readings then
		self.has_invalidated_readings = false
		local reading_numbers = {}
		--: is(reading_numbers, List(Number))
		for reading_number in pairs(self.readings) do reading_numbers[#reading_numbers + 1] = reading_number end
		table.sort(reading_numbers)
		for _, reading_number in ipairs(reading_numbers) do
			local reading = self.readings[reading_number]
			if reading and reading.reader.is_invalidated then
				local entry_json = reading.evaluate_reading()
				if self.is_closed then return end
				if entry_json ~= "" and entry_json ~= reading.last_sent_entry then
					reading.last_sent_entry = entry_json
					entries[#entries + 1] = entry_json
				end
			end
		end
	end
	for index = start_index, #pending_entries do entries[#entries + 1] = pending_entries[index] end
	if #entries == 0 and now_ms - self.last_sent_at_ms < KEEP_ALIVE_INTERVAL_MS then return end
	self.last_sent_at_ms = now_ms
	self.websocket.send("[" .. table.concat(entries, ",") .. "]")
end

-- Handles one message of each page and sends updates to all pages. Returns after how many milliseconds it has to be called again, or nil if
-- there are no connections. Also has to be called when data was received or sent.
function SharedObjectServer:process_pending_work()
	--: returns(Optional(Number))
	local now_ms, has_more_work, remaining_changes = self.now_ms(), false, {}
	--: is(remaining_changes, List(RunningChange))
	for _, running_change in ipairs(self.running_changes) do
		if running_change.page_state.is_change_running and self.has_running_changes() then running_change.change_started_at_ms = now_ms end
		if running_change.page_state.is_change_running and now_ms - running_change.change_started_at_ms >= CHANGE_TIMEOUT_MS then
			self.log("a change hasn't said for a minute how it ended")
			running_change.finish_as_unknown()
		end
		if running_change.page_state.is_change_running then remaining_changes[#remaining_changes + 1] = running_change end
	end
	self.running_changes = remaining_changes
	local connections = list_connections(self, nil)
	for _, connection in ipairs(connections) do
		-- An earlier connection in this loop may have closed this one.
		if not connection.is_closed and connection.queued_changes[1] and run_queued_changes(connection) then has_more_work = true end
		local message = not connection.is_closed and connection.websocket.read_message() or nil
		if message and not connection.is_closed then
			has_more_work, connection.last_received_at_ms = true, now_ms
			handle_message(connection, message)
		end
	end
	local next_wait_ms = nil
	--: is(next_wait_ms, Optional(Number))
	for _, connection in ipairs(connections) do
		if not connection.is_closed and now_ms - connection.last_received_at_ms >= SILENCE_TIMEOUT_MS then close_connection(connection, GOING_AWAY_CODE) end
		send_updates(connection, now_ms)
		if not connection.is_closed then
			local wait_ms = min(connection.last_received_at_ms + SILENCE_TIMEOUT_MS, max(connection.last_sent_at_ms + KEEP_ALIVE_INTERVAL_MS, now_ms + 1000)) - now_ms
			next_wait_ms = next_wait_ms and min(next_wait_ms, wait_ms) or wait_ms
		end
	end
	return has_more_work and 0 or next_wait_ms
end

M.SharedObjectServer = SharedObjectServer
M.Connection = Connection

M.PageStateStore = PageStateStore
return M
