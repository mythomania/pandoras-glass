-- Requests to the running kernel and events from it over netlink sockets (netlink.7): networks, wireless, devices, and everything else that
-- has a description in data/kernel/netlink. kernel.netlink encodes and decodes the messages.
local codec = require("kernel.netlink")
local libc = require("c.libc")
local memories = require("bind.memory")
local protocol = require("library_process.protocol")
local socket_event_loops = require("linux.socket_event_loop")

--: local Descriptor = libc.Descriptor
--: local Value = protocol.Value
--: local Fields = protocol.Fields
-- read_family_description(family_name): Returns the content of its file in data/kernel/netlink, or nil.
--: NetlinkDependencies = { c = libc.Library, memory = memories.Memory, socket_event_loop = socket_event_loops.SocketEventLoop, read_family_description = Function({ String }, { Optional(String) }) }
--: is_data_type(NetlinkDependencies)
-- error_category: "kernel_error": the kernel reported an error. "permission_denied": this user may not do that. "unsupported": this kernel
--   doesn't have it. "invalid_request": the family's description doesn't have it. "closed": the connection was closed.
-- errno: 0 if there is none.
--: NetlinkError = { error_category = OneOf("kernel_error", "permission_denied", "unsupported", "invalid_request", "closed"), error_message = String, errno = Number }
--: NetlinkReplyCallback = Function({ Optional(List(Fields)), Optional(NetlinkError) }, {})
-- on_message(message_name, fields): message_name is "lost" and fields is empty if messages were lost. Whoever follows a state then has to
--   request it again.
--: MessageListener = Function({ String, Fields }, {})
--: SubscribedCallback = Function({ Optional(NetlinkError) }, {})
-- A connection with the permissions of this user.
-- send_netlink_request(operation_name, request_mode, fields, callback): request_mode: "one", "all" or "new". The callback gets the replies,
--   or nil and the error.
-- subscribe_to_group(group_name, on_message, callback): Calls on_message for each message to this multicast group. The callback gets nil
--   once it is subscribed, or the error.
-- close(): Ends the open requests with an error.
--: NetlinkConnection = {
--:   send_netlink_request = Method({ String, String, Map(String, Value), NetlinkReplyCallback }, {}),
--:   subscribe_to_group = Method({ String, MessageListener, SubscribedCallback }, {}),
--:   close = Method({}, {}),
--: }
-- on_device_event(action, device_path, properties): action: "add", "remove", "change", "bind" and so on, or "lost" if events were lost.
--   device_path: Below /sys. properties: Such as SUBSYSTEM and DEVNAME. With "lost", both are empty.
--: DeviceEventListener = Function({ String, String, Map(String, String) }, {})
-- Events of devices on all buses. Returns a function that unsubscribes, or nil and an error message.
--: SubscribeToDeviceEvents = Function({ DeviceEventListener }, { Optional(Function({}, {})), Optional(String) })
-- connect(family_name): family_name: That of a description, such as "rt-link" or "nl80211". Returns nil and an error message if it fails.
--: NetlinkClient = { connect = Function({ String }, { Optional(NetlinkConnection), Optional(String) }), subscribe_to_device_events = SubscribeToDeviceEvents }
--: PendingNetlinkRequest = { replies = List(Fields), callback = NetlinkReplyCallback }
--: QueuedNetlinkRequest = { netlink_operation = String, request_mode = String, fields = Map(String, Value), callback = NetlinkReplyCallback }

-- linux/netlink.h. Lower message types than MIN_FAMILY_MESSAGE_TYPE don't belong to a family.
local NLMSG_ERROR, NLMSG_DONE, MIN_FAMILY_MESSAGE_TYPE = 2, 3, 16
local RECEIVE_BUFFER_BYTES = 65536
-- NETLINK_GENERIC and GENL_ID_CTRL (linux/genetlink.h), the family that returns the IDs of the others.
local NETLINK_GENERIC, GENL_ID_CTRL = 16, 16

local function create_netlink_error(error_category, error_message, errno)
	--: is(error_category, OneOf("kernel_error", "permission_denied", "unsupported", "invalid_request", "closed")); is(error_message, String); is(errno, Number)
	--: returns(NetlinkError)
	return { error_category = error_category, error_message = error_message, errno = errno }
end

local M = {}

function M.create_netlink_client(dependencies)
	--: is(dependencies, NetlinkDependencies)
	--: returns(NetlinkClient)
	local c, memory, socket_event_loop = dependencies.c, dependencies.memory, dependencies.socket_event_loop

	-- group_mask: The first 32 multicast groups as bits. Returns nil and errno if it fails.
	local function open_netlink_socket(netlink_protocol, group_mask)
		--: is(netlink_protocol, Number); is(group_mask, Number)
		--: returns(Optional(Descriptor), Optional(Number))
		local fd, socket_errno = c.socket(c.AF_NETLINK, c.SOCK_RAW + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, netlink_protocol)
		if not fd then return nil, socket_errno end
		-- struct sockaddr_nl: family, padding, port ID (0: the kernel chooses it), groups
		local address = memory.Bytes(12)
		address:set(0, c.AF_NETLINK)
		for index = 0, 3 do address:set(8 + index, math.floor(group_mask / 256 ^ index) % 256) end
		local has_succeeded, bind_errno = c.bind(fd, address)
		if not has_succeeded then
			c.close(fd)
			return nil, bind_errno
		end
		return fd
	end

	local function netlink_error_from_errno(errno)
		--: is(errno, Number)
		--: returns(NetlinkError)
		local error_message = c.strerror(errno) or "error " .. errno
		if errno == c.EPERM or errno == c.EACCES then return create_netlink_error("permission_denied", error_message, errno) end
		return create_netlink_error(errno == c.EOPNOTSUPP and "unsupported" or "kernel_error", error_message, errno)
	end

	local Connection = {}
	Connection.__index = Connection

	local function finish_request(self, sequence_number, netlink_error)
		--: is(self, Connection); is(sequence_number, Number); is(netlink_error, Optional(NetlinkError))
		--: returns()
		local pending_request = self.pending_requests[sequence_number]
		self.pending_requests[sequence_number] = nil
		if pending_request then pending_request.callback(not netlink_error and pending_request.replies or nil, netlink_error) end
	end

	local function send_now(self, request)
		--: is(self, Connection); is(request, QueuedNetlinkRequest)
		--: returns()
		self.last_sequence_number = self.last_sequence_number + 1
		local sequence_number, fd = self.last_sequence_number, self.fd
		local request_bytes, error_message = self.family:ask(request.netlink_operation, request.request_mode, request.fields, sequence_number, self.family_id)
		if not fd then return request.callback(nil, create_netlink_error("closed", "it was closed", 0)) end
		if not request_bytes then return request.callback(nil, create_netlink_error("invalid_request", error_message ?? "", 0)) end
		local pending_request = { replies = {}, callback = request.callback }
		--: is(pending_request, PendingNetlinkRequest)
		self.pending_requests[sequence_number] = pending_request
		local is_sent, errno = c.write(fd, memory.view(request_bytes))
		if not is_sent then finish_request(self, sequence_number, netlink_error_from_errno(errno ?? 0)) end
	end

	local function receive_messages(self)
		--: is(self, Connection)
		--: returns()
		local fd = self.fd
		if not fd then return end
		local buffer = memory.Bytes(RECEIVE_BUFFER_BYTES)
		local received_bytes, errno = c.read(fd, buffer)
		if not received_bytes then
			if errno == c.ENOBUFS then
				local no_fields = { discriminator = "fields", fields = {} }
				--: is(no_fields, Fields)
				for _, on_message in ipairs(self.message_listeners) do on_message("lost", no_fields) end
				-- The lost messages can include replies.
				for sequence_number in pairs(self.pending_requests) do finish_request(self, sequence_number, create_netlink_error("kernel_error", "the kernel said more than could be read in time", c.ENOBUFS)) end
			elseif errno ~= c.EAGAIN and errno ~= c.EINTR then
				self.close_error = netlink_error_from_errno(errno ?? 0)
				self:close()
			end
			return
		end
		for _, message in ipairs(codec.split(buffer:text(0, received_bytes))) do
			local pending_request = self.pending_requests[message.number]
			if message.message_type == NLMSG_ERROR then
				local negative_errno = 0
				for index = 4, 1, -1 do negative_errno = negative_errno * 256 + (message.body:byte(index) or 0) end
				-- 0 means success.
				local reply_errno = negative_errno == 0 and 0 or 2 ^ 32 - negative_errno
				finish_request(self, message.number, reply_errno ~= 0 and netlink_error_from_errno(reply_errno) or nil)
			elseif message.message_type == NLMSG_DONE then
				finish_request(self, message.number, nil)
			elseif message.message_type >= MIN_FAMILY_MESSAGE_TYPE then
				local message_name, fields = self.family:decode_message(message.message_type, message.body, pending_request == nil)
				if message_name and type(fields) == "table" then
					if pending_request and message.number ~= 0 then pending_request.replies[#pending_request.replies + 1] = fields
					else
						for _, on_message in ipairs(self.message_listeners) do on_message(message_name, fields) end
					end
				end
			end
		end
	end

	function Connection:close()
		--: returns()
		local fd = self.fd
		if not fd then return end
		self.fd = nil
		socket_event_loop.watch_descriptor(fd, nil)
		c.close(fd)
		local close_error = self.close_error or create_netlink_error("closed", "it was closed", 0)
		for sequence_number in pairs(self.pending_requests) do finish_request(self, sequence_number, close_error) end
		local queued_requests = self.queued_requests
		self.queued_requests = {}
		for _, request in ipairs(queued_requests) do request.callback(nil, close_error) end
	end

	function Connection:send_netlink_request(operation_name, request_mode, fields, callback)
		--: is(operation_name, String); is(request_mode, String); is(fields, Map(String, Value)); is(callback, NetlinkReplyCallback)
		--: returns()
		local request = { netlink_operation = operation_name, request_mode = request_mode, fields = fields, callback = callback }
		--: is(request, QueuedNetlinkRequest)
		if self.is_ready then send_now(self, request) else self.queued_requests[#self.queued_requests + 1] = request end
	end

	local function join_group(self, group_name, on_message, callback)
		--: is(self, Connection); is(group_name, String); is(on_message, MessageListener); is(callback, SubscribedCallback)
		--: returns()
		local group_id, fd = self.group_ids[group_name], self.fd
		if not group_id or not fd then return callback(create_netlink_error(self.family.groups[group_name] and "unsupported" or "invalid_request", self.family.name .. " has no group " .. group_name, 0)) end
		local option_value = memory.UInt32s(1)
		option_value:set(0, group_id)
		local has_succeeded, errno = c.setsockopt_NETLINK_ADD_MEMBERSHIP(fd, c.SOL_NETLINK, option_value:bytes())
		if not has_succeeded then return callback(netlink_error_from_errno(errno ?? 0)) end
		self.message_listeners[#self.message_listeners + 1] = on_message
		callback(nil)
	end

	function Connection:subscribe_to_group(group_name, on_message, callback)
		--: is(group_name, String); is(on_message, MessageListener); is(callback, SubscribedCallback)
		--: returns()
		if self.is_ready then return join_group(self, group_name, on_message, callback) end
		self.ready_callbacks[#self.ready_callbacks + 1] = function() join_group(self, group_name, on_message, callback) end
	end

	local function load_family(family_name)
		--: is(family_name, String)
		local description = family_name:find("^[%w_-]+$") and dependencies.read_family_description(family_name)
		if not description then return nil, "there's no description of " .. family_name end
		return codec.netlink(description)
	end

	local function set_ready(self)
		--: is(self, Connection)
		--: returns()
		self.is_ready = true
		local queued_requests, ready_callbacks = self.queued_requests, self.ready_callbacks
		self.queued_requests, self.ready_callbacks = {}, {}
		for _, ready_callback in ipairs(ready_callbacks) do ready_callback() end
		for _, request in ipairs(queued_requests) do send_now(self, request) end
	end

	local function connect(family_name)
		--: is(family_name, String)
		--: returns(Optional(Connection), Optional(String))
		local family, error_message = load_family(family_name)
		if not family then return nil, error_message end
		local fd, errno = open_netlink_socket(family.is_generic and NETLINK_GENERIC or family.protocol, 0)
		if not fd then return nil, c.strerror(errno ?? 0) end
		local self = setmetatable({ family = family, fd = fd, family_id = family_name == "nlctrl" and GENL_ID_CTRL or 0, last_sequence_number = 0, pending_requests = {}, queued_requests = {}, ready_callbacks = {}, message_listeners = {}, group_ids = {},
			is_ready = not family.is_generic or family_name == "nlctrl", close_error = nil }, Connection)
		--: is(self.fd, Optional(Descriptor)); is(self.pending_requests, Map(Number, PendingNetlinkRequest)); is(self.queued_requests, List(QueuedNetlinkRequest)); is(self.ready_callbacks, List(Function({}, {})))
		--: is(self.message_listeners, List(MessageListener)); is(self.group_ids, Map(String, Number)); is(self.close_error, Optional(NetlinkError))
		for group_name, group_id in pairs(family.groups) do
			if group_id > 0 then self.group_ids[group_name] = group_id end
		end
		socket_event_loop.watch_descriptor(fd, function() receive_messages(self) end)
		if self.is_ready then return self end
		-- The running kernel assigns the IDs of generic families.
		local controller, connect_error = connect("nlctrl")
		if not controller then
			self:close()
			return nil, connect_error
		end
		local request_fields = {}
		--: is(request_fields, Map(String, Value))
		request_fields["family-name"] = family.name
		controller:send_netlink_request("getfamily", "one", request_fields, function(replies, netlink_error)
			controller:close()
			local reply = replies and replies[1]
			local family_id = reply and reply.fields["family-id"]
			if type(family_id) ~= "number" then
				self.close_error = create_netlink_error("unsupported", "this kernel has no " .. family.name .. (netlink_error and ": " .. netlink_error.error_message or ""), netlink_error and netlink_error.errno or 0)
				return self:close()
			end
			self.family_id = family_id
			local groups = reply and reply.fields["mcast-groups"]
			for _, group in ipairs(groups ~= nil and codec.items_of(groups) or {}) do
				local group_fields = codec.fields_of(group)
				local group_name, group_id = group_fields and group_fields.name, group_fields and group_fields.id
				if type(group_name) == "string" and type(group_id) == "number" then self.group_ids[group_name] = group_id end
			end
			set_ready(self)
		end)
		return self
	end
	--: extends(Connection, NetlinkConnection)

	return { connect = connect, subscribe_to_device_events = function(on_device_event)
		--: is(on_device_event, DeviceEventListener)
		-- Group 1 has the events of the kernel, group 2 those of udev after it has processed them.
		local fd, socket_errno = open_netlink_socket(c.NETLINK_KOBJECT_UEVENT, 1)
		if not fd then return nil, c.strerror(socket_errno ?? 0) end
		socket_event_loop.watch_descriptor(fd, function()
			local buffer = memory.Bytes(RECEIVE_BUFFER_BYTES)
			local received_bytes, errno = c.read(fd, buffer)
			if not received_bytes then
				if errno == c.ENOBUFS then on_device_event("lost", "", {}) end
				return
			end
			local text, properties = buffer:text(0, received_bytes), {}
			--: is(properties, Map(String, String))
			local action, device_path = text:match("^(%l+)@([^%z]*)")
			for key, value in text:gmatch("%z([^%z=]+)=([^%z]*)") do properties[key] = value end
			if action then on_device_event(action, device_path ?? "", properties) end
		end)
		return function()
			socket_event_loop.watch_descriptor(fd, nil)
			c.close(fd)
		end
	end }
end

return M
