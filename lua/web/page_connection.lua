-- This computer's side of the line between a page and the things it was handed: who reads what, what was asked and what
-- was changed, for any number of devices and pages. The messages are those of docs/javascript.md, "Messages". It knows of
-- no sockets; web.server has those.
--
--   line.new({ things, stamp, now_ms(), log(message), soon(), records }) -> line
--     things(device) -> by name, their functions by name: { kind, prepare }, see Crossing. A device is handed its own, which can do
--       only what this device may, as no message says who asks. Called once for each, until it's forgotten. stamp: which program the pages
--       have to be made for. soon(): turn has to be called in the next turn of the program. records: what remembers for the next start how far
--       each page has come, so that no change is done twice, a Records; or nil, then a page finds nothing of itself after that. is_going():
--       whether changes are under way of which it's certain that their end will be told, however long it takes; or nil, then none is
--   line:connect(device, wire) -> connection; device: a text, of somebody who has been let in. wire: { next() -> the next
--     whole message or nil, send(text), unsent() -> how many bytes haven't left yet, close(code) }; once closed, the line
--     calls none of them again.
--   connection:alive(): something came; connection:gone(): it has ended by itself
--   line:turn() -> after how many ms it has to be called again, or nil: deals with one message of each page, then tells
--     each what is different. Also to be called when something came, or left.
--   line:first(device, asked) -> for a page that this device gets, as JSON: what these readings give now, for page/live.js. asked: each
--     as JSON, '["songs","get",["s12"]]'. One that is waiting is left out.
--   line:forget(device): ends it, at once and for all of its pages. Nothing of it is done or told from then on.
--   line:pages(device) -> how many are connected; line.changes: a device is written when that is another number
--   line:stop(): says that the program ends
--   line.done(n) -> what a page is told of its change n if it was done
local changes = require("object_store.change_tracking")
local json = require("web.json")
local json_validation = require("web.argument_validation")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local MAX_READINGS, MAX_UNACKNOWLEDGED_CHANGES, MAX_RUNNING_QUERIES, MAX_PAGES_PER_DEVICE = 4096, 64, 32, 16
-- With more bytes waiting to leave, nothing is added.
local MAX_UNSENT_BYTES = 65536
-- Whoever has sent nothing for so long says that it's still there; who is silent for much longer is gone (ms).
local KEEP_ALIVE_INTERVAL_MS, SILENCE_TIMEOUT_MS = 15000, 45000

-- After so long without a word of how a change ended, its page goes on without that (ms).
local CHANGE_TIMEOUT_MS = 60000
local CHANGE_TIMEOUT_MESSAGE = "The connection timed out. The change may or may not have been made."

local INVALID_MESSAGE_CODE, UNAUTHORIZED_CODE, REPLACED_CODE, OTHER_BUILD_CODE, GOING_AWAY_CODE = 4000, 4001, 4002, 4003, 1001

--: local Json = json.Json
-- prepare reads the arguments, with web.argument_validation, and gives what then does the call. So an error of prepare is the page's
-- fault, and one of the call is the thing's.
-- What a reading's gives is JSON, or nil while it's waiting. It's called again whenever something it read has changed.
--: ReadMethod = { discriminator = "read", prepare = Function({ List(Json) }, { Function({}, { Optional(String) }) }) }
-- What a question's gets is told the answer, as a function that writes it as JSON.
--: AnswerWriterCallback = Function({ Function({}, { String }) }, {})
--: QueryMethod = { discriminator = "ask", prepare = Function({ List(Json) }, { Function({ AnswerWriterCallback }, {}) }) }
-- What a change's gets is told once how it ended, now or later: why it's refused, for the person to read, "" if nothing is known of that, or
-- nil. Until then no other change of that page is begun. What it reads and asks is answered meanwhile, as it's then, so that a page can go on
-- showing things; a question about a change that hasn't ended has to wait by itself.
--: ChangeResultCallback = Function({ Optional(String) }, {})
--: ChangeMethod = { discriminator = "change", prepare = Function({ List(Json) }, { Function({ ChangeResultCallback }, {}) }) }
--: SharedMethod = OneOf(ReadMethod, QueryMethod, ChangeMethod)
--: SharedObjects = Map(String, Map(String, SharedMethod))

-- since: when it was begun
--: RunningChange = { page_state = PageState, change_started_at_ms = Number, finish_change = ChangeResultCallback }
-- last: how many of its changes were begun, of which only that one can be open: not ended yet. known: up to where it has heard how they ended.
-- answers: to each change after that, as it's sent. seen: larger for those that said hello later
-- noted: up to where the records have how they ended. What isn't there yet isn't told either: if the program were killed then, the page would
-- know of a change that the next program doesn't.
--: PageState = { last_saved_change = Number, last_started_change = Number, last_acknowledged_change = Number, connection_order = Number, is_change_running = Boolean, change_responses = Map(Number, String) }
-- begins: change n of that page is begun. If the program ends before put, pages has to say whether it was done. ended(why): why that
-- couldn't be written, then it isn't done. put: writes how that page is, but for a change that is open, and
-- calls ended once that is written, or can't be
--: PageStateStore = { load_pages = Function({ String }, { Map(String, PageState) }), record_change_start = Function({ String, String, Number, ChangeResultCallback }, {}),
--:     save_page = Function({ String, String, PageState, Function({}, {}) }, {}), delete_pages = Function({ String, Optional(String) }, {}) }
--: WebSocketConnection = { read_message = Function({}, { Optional(String) }), send = Function({ String }, {}), get_unsent_byte_count = Function({}, { Number }), close = Function({ Number }, {}) }
-- told: what was sent last, as it was sent. run: gives the entry to send, or "" if there's nothing to say yet.
--: ActiveReading = { reader = changes.ChangeReader, last_sent_entry = String, evaluate_reading = Function({}, { String }) }
--: SharedObjectServerOptions = { has_running_changes = Optional(Function({}, { Boolean })), create_shared_objects = Function({ String }, { SharedObjects }), page_build_id = String, now_ms = Function({}, { Number }), log = Function({ String }, {}), schedule_processing = Function({}, {}), page_state_store = Optional(PageStateStore) }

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
	return setmetatable({ has_running_changes = options.has_running_changes or function() return false end, create_shared_objects = options.create_shared_objects, shared_objects_by_device = shared_objects_by_device, page_build_id = options.page_build_id, now_ms = options.now_ms, log = options.log, schedule_processing = options.schedule_processing, page_state_store = options.page_state_store, pages_by_device = pages_by_device, running_changes = running_changes, connections = connections, hello_count = 0, changes = changes.new() }, SharedObjectServer)
end

-- The pages of a device, also from before the start.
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

function SharedObjectServer:connect(device_id, websocket)
	--: is(device_id, String)
	--: is(websocket, WebSocketConnection)
	--: returns(Connection)
	local readings, pending_entries, queued_changes, now_ms = {}, {}, {}, self.now_ms()
	--: is(readings, Map(Number, ActiveReading))
	--: is(pending_entries, List(String))
	--: is(queued_changes, List(List(Json)))
	-- later: the changes that wait for the end of one before them.
	local connection = setmetatable({ shared_object_server = self, device_id = device_id, shared_objects = get_shared_objects(self, device_id), websocket = websocket, is_closed = false, page_id = nil, page_state = nil, has_received_hello = false, readings = readings,
		next_reading = 1, reading_count = 0, next_question = 1, question_count = 0, pending_entries = pending_entries, queued_changes = queued_changes, has_invalidated_readings = false, last_received_at_ms = now_ms, last_sent_at_ms = now_ms }, Connection)
	--: is(connection.page_id, Optional(String))
	--: is(connection.page_state, Optional(PageState))
	self.connections[#self.connections + 1] = connection
	self.changes:record_change(device_id)
	return connection
end

function Connection:on_data_received() self.last_received_at_ms = self.shared_object_server.now_ms() end

function Connection:on_connection_closed()
	if self.is_closed then return end
	self.is_closed = true
	for _, reading in pairs(self.readings) do changes.forget(reading.reader) end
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

function SharedObjectServer:count_connected_pages(device_id)
	--: is(device_id, String)
	--: returns(Number)
	self.changes:read(device_id)
	return #list_connections(self, device_id)
end

function SharedObjectServer:remove_device(device_id)
	--: is(device_id, String)
	--: returns()
	self.pages_by_device[device_id], self.shared_objects_by_device[device_id] = nil, nil
	if self.page_state_store then self.page_state_store.delete_pages(device_id, nil) end
	for _, connection in ipairs(list_connections(self, device_id)) do close_connection(connection, UNAUTHORIZED_CODE) end
end

function SharedObjectServer:stop()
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
	-- One that knows of later changes than this program was told of them by a program that lost them.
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
		-- As a page that has sent something is told that nothing is known of it if this isn't there.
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
	local change_reader = changes.reader(function()
		self.has_invalidated_readings = true
		server.schedule_processing()
	end)
	change_reader.is_invalidated, self.has_invalidated_readings = true, true
	local reading_number_json = json.serialize_number(reading_number)
	local reading = { reader = change_reader, last_sent_entry = "", evaluate_reading = function()
		local entry_json, error_message = changes.track_reads(change_reader, function()
			local value_json = evaluate()
			-- Here it isn't there yet either: the page goes on waiting.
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
		changes.forget(reading.reader)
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
		-- It came before, and the line broke before its answer was there.
		local change_response = page_state.change_responses[change_number]
		if not change_response then error("a change whose answer is known", 0) end
		self.pending_entries[#self.pending_entries + 1] = change_response
		return
	end
	if change_number ~= page_state.last_started_change + 1 then reject_message("a change out of order") end
	if change_number - page_state.last_acknowledged_change > MAX_UNACKNOWLEDGED_CHANGES then reject_message("too many changes without an answer") end
	-- Counted before it is done, so that nothing that happens meanwhile can do it a second time.
	page_state.last_started_change, page_state.is_change_running = change_number, true
	local device_id, page_id, page_state_store, has_returned, start_error_message = self.device_id, self.page_id or "", server.page_state_store, false, nil
	--: is(start_error_message, Optional(String))
	local function send_change_response()
		local change_response = page_state.change_responses[change_number]
		if not change_response or change_number <= page_state.last_saved_change then return end
		page_state.last_saved_change = change_number
		-- Its device may have been ended by just this, or it can have connected again.
		for _, connection in ipairs(list_connections(server, device_id)) do
			if connection.page_state == page_state then connection.pending_entries[#connection.pending_entries + 1] = change_response end
		end
		if has_returned then server.schedule_processing() end
	end
	local function save_change_response()
		local pages = server.pages_by_device[device_id]
		if page_state_store and pages and pages[page_id] == page_state then page_state_store.save_page(device_id, page_id, page_state, send_change_response) else send_change_response() end
	end
	local function finish_change(refusal_message)
		--: is(refusal_message, Optional(String))
		if not page_state.is_change_running or page_state.last_started_change ~= change_number then return end
		page_state.is_change_running = false
		page_state.change_responses[change_number] = refusal_message and '["refused",' .. json.serialize_number(change_number) .. "," .. json.serialize_text(refusal_message) .. "]" or serialize_done_entry(change_number)
		if has_returned then save_change_response() end
	end
	--: is(finish_change, ChangeResultCallback)
	if page_state_store then page_state_store.record_change_start(device_id, page_id, change_number, function(error_message) start_error_message = error_message end) end
	if start_error_message then
		finish_change(start_error_message)
	else
		local is_started, error_message = pcall(function()
			start_change(finish_change)
		end)
		if not is_started then
			server.log("a change failed: " .. error_message)
			finish_change("")
		end
	end
	if page_state.is_change_running then
		local running_change = { page_state = page_state, change_started_at_ms = server.now_ms(), finish_change = finish_change }
		--: is(running_change, RunningChange)
		server.running_changes[#server.running_changes + 1] = running_change
	end
	-- Also if it hasn't ended: then this waits behind it.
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

-- f: raises an error if what the page sent is wrong, which ends its connection.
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

-- The changes that waited, up to one that hasn't ended yet. -> whether there was any
local function run_queued_changes(self)
	--: is(self, Connection)
	--: returns(Boolean)
	local has_run_changes = false
	close_on_error(self, function()
		-- A change can end the connection of any page, also this one.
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

-- One message with all that is different by now.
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

function SharedObjectServer:process_pending_work()
	--: returns(Optional(Number))
	local now_ms, has_more_work, remaining_changes = self.now_ms(), false, {}
	--: is(remaining_changes, List(RunningChange))
	for _, running_change in ipairs(self.running_changes) do
		if running_change.page_state.is_change_running and self.has_running_changes() then running_change.change_started_at_ms = now_ms end
		if running_change.page_state.is_change_running and now_ms - running_change.change_started_at_ms >= CHANGE_TIMEOUT_MS then
			self.log("a change hasn't said for a minute how it ended")
			running_change.finish_change(CHANGE_TIMEOUT_MESSAGE)
		end
		if running_change.page_state.is_change_running then remaining_changes[#remaining_changes + 1] = running_change end
	end
	self.running_changes = remaining_changes
	local connections = list_connections(self, nil)
	for _, connection in ipairs(connections) do
		-- One before it may have ended it.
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

return M
