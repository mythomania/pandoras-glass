-- Folders on other machines, by their addresses (folders.remote_address): keeps one login per machine and user, and says what has become of it.
--
--   remote.new({ tools, program, read, changed }) -> Remote
--     program(arguments, token) -> a Reach (net.streams) that starts `ssh` with these arguments. token: what its questions to the person come with, so that
--       whoever answers them knows which machine asks (server_of_token)
--     read: net.sftp's Read. changed(server): the state of a machine is another one
--   Remote:
--     open(text, told) -> a Running: told(the folder.Folder at this address), once the machine has let the person in and has such a folder
--     connect(text): the person wants the server of this address: the next thing that is asked of it logs in. Without it, a server is away ("Not connected") and open tells a
--       folder that says so when it's listed, so that nothing asks for a password by itself, such as a window of the last run
--     folder_at(text) -> a Folder for this address without asking the machine whether there is one, or nil if it isn't an address: what is asked of it fails if there is none
--     folder_of(text) -> the Folder that open told for this address, or nil: for whoever copies with the folders themselves
--     state(server) -> a State. server: remote_address.server_of's
--       is: "none": nothing was asked of it. "connecting": `ssh` runs, and may be asking the person. "there": it answers. "away": why
--     reconnect(server): the next thing that is asked of it starts `ssh` again. Until then, a machine that is away stays away, so that
--       a window that looks again by itself doesn't ask for a password again
--     disconnect(server): ends its login. servers() -> those that anything was asked of
--     server_of_token(token) -> the server, or nil. close(): ends all of them
--
-- `ssh` is the person's own, so their keys, agent and settings (ssh_config(5)) apply, and a name that their settings give a machine is a host. What it is told here: no forwarding of
-- any kind, and to ask the machine every 15 s whether it's still there, so that a connection that is gone is noticed within a minute.
local remote_address = require("folders.remote_address")
local folders = require("folders.folder")
local json = require("web.json")
local reconnecting_session = require("net.reconnecting_session")
local results = require("results")
local schema = require("net.schema")
local services = require("net.service")
local sftp = require("net.sftp")
local sftp_folder = require("folders.sftp_folder")
local streams = require("net.streams")

local M = {}

--: RemoteFoldersDependencies = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(RemoteFoldersDependencies, sftp_folder.EventLoopWithRandom)
--: extends(RemoteFoldersDependencies, reconnecting_session.EventLoop)
--: RemoteFoldersOptions = { dependencies = RemoteFoldersDependencies, create_ssh_connector = Function({ List(String), String }, { streams.Connector }), protocol_description = sftp.ProtocolDescription, on_server_state_changed = Function({ String }, {}) }
--: ServerState = { discriminator = OneOf("none", "connecting", "there", "away"), error_message = String }
--: ServerConnection = { token = String, current_state = ServerState, is_login_blocked = Boolean, login_connection = Optional(services.Connection), host = String }
--: RemoteFolders = { open_remote_folder = Function({ String, results.ResultCallback(folders.Folder) }, { results.Operation }), folder_from_address = Function({ String }, { Optional(folders.Folder) }), find_opened_folder = Function({ String }, { Optional(folders.Folder) }), allow_login = Function({ String }, {}), get_server_state = Function({ String }, { ServerState }), reconnect = Function({ String }, {}), disconnect = Function({ String }, {}), list_servers = Function({}, { List(String) }), find_server_by_token = Function({ String }, { Optional(String) }), close = Function({}, {}) }

local NOT_REQUESTED = { discriminator = "none", error_message = "" } --: is(NOT_REQUESTED, ServerState)
local NO_FIELDS = {} --: is(NO_FIELDS, Map(String, json.Json))
-- S_IFMT and S_IFDIR of POSIX, as folders.sftp has them.
local FILE_TYPE_LIMIT, PERMISSION_LIMIT, DIRECTORY_TYPE = 0x10000, 0x1000, 0x4000

-- What `ssh` says last when it gives up, as a sentence. The text is OpenSSH's own (sshconnect.c, sshconnect2.c, ssh.c).
local function message_from_ssh_error(error_message, host)
	--: is(error_message, String); is(host, String)
	--: returns(String)
	local ssh_message = error_message:match("^it ended: (.*)$") or error_message
	if ssh_message:find("Permission denied", 1, true) then return "“" .. host .. "” refused the login." end
	if ssh_message:find("Host key verification failed", 1, true) then return "The identity of “" .. host .. "” couldn't be verified. If its key changed, ssh's known_hosts file has to be corrected first." end
	if ssh_message:find("Could not resolve hostname", 1, true) then return "“" .. host .. "” wasn't found." end
	if ssh_message:find("Connection refused", 1, true) then return "“" .. host .. "” refused the connection." end
	if ssh_message:find("timed out", 1, true) or ssh_message:find("Timeout, server", 1, true) then return "“" .. host .. "” doesn't answer." end
	if ssh_message:find("No route to host", 1, true) or ssh_message:find("Network is unreachable", 1, true) then return "“" .. host .. "” can't be reached." end
	if ssh_message == "closed" then return "The connection to “" .. host .. "” ended." end
	return "The connection to “" .. host .. "” ended: " .. ssh_message
end

-- A stream that tells when it has ended, whoever reads it.
local ObservedStream = {}
ObservedStream.__index = ObservedStream
function ObservedStream:read(max)
	--: is(max, Number)
	local data, error_message = self.stream:read(max)
	if not data then self.ended(error_message or "closed") end
	return data, error_message
end
function ObservedStream:write(data)
	--: is(data, String)
	return self.stream:write(data)
end
function ObservedStream:watch(handler, mode)
	--: is(handler, Optional(Function({}, {})))
	--: is(mode, Optional(String))
	self.stream:watch(handler, mode)
end
function ObservedStream:close() self.stream:close() end
--: extends(ObservedStream, streams.Stream)

function M.new(options)
	--: is(options, RemoteFoldersOptions)
	--: returns(RemoteFolders)
	local event_loop = options.dependencies
	local servers_by_name, connections_by_name, server_names_by_token, opened_folders_by_address, folder_factories_by_server = {}, {}, {}, {}, {}
	--: is(servers_by_name, Map(String, ServerConnection)); is(connections_by_name, Map(String, services.Connection)); is(server_names_by_token, Map(String, String)); is(opened_folders_by_address, Map(String, folders.Folder))

	local function ssh_arguments_from_address(address)
		--: is(address, remote_address.RemoteAddress)
		--: returns(List(String))
		local ssh_arguments = { "-s", "-a", "-x", "-o", "ClearAllForwardings=yes", "-o", "ControlMaster=no", "-o", "ServerAliveInterval=15", "-o", "ServerAliveCountMax=3" } --: is(ssh_arguments, List(String))
		local port, user = address.port, address.user
		if port then ssh_arguments[#ssh_arguments + 1], ssh_arguments[#ssh_arguments + 2] = "-p", tostring(port) end
		if user then ssh_arguments[#ssh_arguments + 1], ssh_arguments[#ssh_arguments + 2] = "-l", user end
		ssh_arguments[#ssh_arguments + 1], ssh_arguments[#ssh_arguments + 2], ssh_arguments[#ssh_arguments + 3] = "--", address.host, "sftp"
		return ssh_arguments
	end

	local function set_server_state(server_name, server, new_state)
		--: is(server_name, String); is(server, ServerConnection); is(new_state, ServerState)
		--: returns()
		if server.current_state.discriminator == new_state.discriminator and server.current_state.error_message == new_state.error_message then return end
		server.current_state = new_state
		options.on_server_state_changed(server_name)
	end

	local function get_server(address)
		--: is(address, remote_address.RemoteAddress)
		--: returns(ServerConnection, services.Connection)
		local server_name = remote_address.server_from_address(address)
		local known_server, connection = servers_by_name[server_name], connections_by_name[server_name]
		if known_server and connection then return known_server, connection end
		local token = (event_loop.random(16):gsub(".", function(random_byte) return ("%02x"):format(random_byte:byte() or 0) end))
		local ssh_connector = options.create_ssh_connector(ssh_arguments_from_address(address), token)
		-- Nobody is asked to log in before the person has said so (connect), so a window of the last run comes back without a question.
		local new_server = { token = token, current_state = { discriminator = "away", error_message = "Not connected to “" .. address.host .. "”." }, is_login_blocked = true, login_connection = nil, host = address.host } --: is(new_server, ServerConnection)
		-- Each login is a Connection of its own, as one that has failed waits ever longer before it tries again (net.reconnecting_session), and here the person says when.
		local function create_login_connection()
			--: returns(services.Connection)
			local is_current = true
			local login_connection = sftp.connect(event_loop, { name = ssh_connector.name, open = function(stream_callback)
				set_server_state(server_name, new_server, { discriminator = "connecting", error_message = "" })
				return ssh_connector.open(function(stream, error_message)
					if not stream then
						if is_current then
							new_server.is_login_blocked = true
							set_server_state(server_name, new_server, { discriminator = "away", error_message = message_from_ssh_error(error_message or "ssh can't be started", address.host) })
						end
						return stream_callback(nil, error_message)
					end
					local observed_stream = setmetatable({ stream = stream, ended = function(end_message)
						--: is(end_message, String)
						if not is_current then return end
						is_current, new_server.is_login_blocked = false, true
						set_server_state(server_name, new_server, { discriminator = "away", error_message = message_from_ssh_error(end_message, address.host) })
					end }, ObservedStream)
					stream_callback(observed_stream, nil)
				end)
			end }, options.protocol_description)
			return login_connection
		end
		local server_connection = { service_description = options.protocol_description.service_description, call = function(operation, arguments, call_listener)
			if new_server.is_login_blocked then
				local error_message = new_server.current_state.error_message
				local is_ended = false
				event_loop.schedule(function() if not is_ended then call_listener.on_ended({ discriminator = "not now", error_message = error_message, after_ms = nil }) end end, event_loop.now_ms())
				return { cancel = function()
					if is_ended then return end
					is_ended = true
					call_listener.on_ended({ discriminator = "stopped", was_sent = false })
				end }
			end
			local login_connection = new_server.login_connection
			if not login_connection then
				login_connection = create_login_connection()
				new_server.login_connection = login_connection
			end
			return login_connection.call(operation, arguments, { on_partial_result = call_listener.on_partial_result, progress = call_listener.progress, on_ended = function(outcome)
				-- Both mean that the machine itself has answered.
				local has_answered = outcome.discriminator == "answer" or outcome.discriminator == "refused"
				if has_answered and not new_server.is_login_blocked then set_server_state(server_name, new_server, { discriminator = "there", error_message = "" }) end
				if outcome.discriminator == "not now" and new_server.current_state.discriminator == "away" then return call_listener.on_ended({ discriminator = "not now", error_message = new_server.current_state.error_message, after_ms = nil }) end
				call_listener.on_ended(outcome)
			end })
		end } --: is(server_connection, services.Connection)
		servers_by_name[server_name], connections_by_name[server_name], server_names_by_token[token] = new_server, server_connection, server_name
		return new_server, server_connection
	end

	-- The folder at a path of the server of this address. All of one server come from one call of folders.sftp, which only moves things between its own.
	local function get_folder(address, connection, path)
		--: is(address, remote_address.RemoteAddress); is(connection, services.Connection); is(path, String)
		--: returns(folders.Folder)
		local server_name = remote_address.server_from_address(address)
		local create_folder = folder_factories_by_server[server_name]
		if not create_folder then
			local _, create_folder_at = sftp_folder({ event_loop = event_loop, connection = connection, path = "." })
			create_folder, folder_factories_by_server[server_name] = create_folder_at, create_folder_at
		end
		return create_folder(path)
	end

	local function close_login_connection(server)
		--: is(server, ServerConnection)
		--: returns()
		local login_connection = server.login_connection
		server.login_connection = nil
		local close = login_connection and login_connection.close
		if close then close() end
	end

	local remote_folders = { open_remote_folder = function(text, callback)
		local address, error_message = remote_address.parse_address(text, true)
		if not address then return results.deliver_later(event_loop, callback, results.failed(error_message or "Not a valid address.")) end
		local server, connection = get_server(address)
		-- While it's away, the folder is told without asking: what is asked of it says why not, and goes on after reconnect.
		if server.is_login_blocked then return results.deliver_later(event_loop, callback, results.success(get_folder(address, connection, address.path == "" and "." or address.path))) end
		local is_finished, call = false, nil --: is(call, Optional(services.Call))
		local function report_failure(outcome, folder_label)
			--: is(outcome, services.CallOutcome); is(folder_label, String)
			--: returns()
			if outcome.discriminator == "stopped" then return callback({ discriminator = "stopped" }) end
			if outcome.discriminator == "refused" then return callback(results.failed(outcome.code == "NO_SUCH_FILE" and "“" .. folder_label .. "” doesn't exist on “" .. address.host .. "”." or outcome.code == "PERMISSION_DENIED" and "You don't have permission to open “" .. folder_label .. "” on “" .. address.host .. "”." or "Can't open “" .. folder_label .. "”: " .. (outcome.error_message ~= "" and outcome.error_message or outcome.code))) end
			if outcome.discriminator == "not now" then return callback(results.failed(outcome.error_message)) end
			if server.current_state.discriminator == "away" then return callback(results.failed(server.current_state.error_message)) end
			if outcome.discriminator == "unclear" then return callback(results.failed("Can't open “" .. folder_label .. "”: " .. outcome.error_message)) end
			if outcome.discriminator == "broken" then return callback(results.failed("Can't open “" .. folder_label .. "”: " .. outcome.error_message)) end
			callback(results.failed("Can't open “" .. folder_label .. "”: the answer can't be understood"))
		end
		-- The path as the machine has it, so that a folder that is renamed or left is found from its top.
		call = connection.call("realpath", { path = address.path == "" and "." or address.path }, { on_ended = function(outcome)
			if is_finished then return end
			local first_item = outcome.discriminator == "answer" and (schema.items(outcome.value) or {})[1] or nil
			local path = (schema.fields(first_item) or NO_FIELDS).filename
			if outcome.discriminator ~= "answer" or type(path) ~= "string" then return report_failure(outcome, address.path == "" and address.host or address.path) end
			call = connection.call("stat", { path = path }, { on_ended = function(stat_outcome)
				if is_finished then return end
				local permissions = stat_outcome.discriminator == "answer" and (schema.fields(stat_outcome.value) or NO_FIELDS).permissions or nil
				if stat_outcome.discriminator ~= "answer" then return report_failure(stat_outcome, path) end
				if type(permissions) == "number" and permissions % FILE_TYPE_LIMIT - permissions % PERMISSION_LIMIT ~= DIRECTORY_TYPE then return callback(results.failed("“" .. path .. "” on “" .. address.host .. "” isn't a folder.")) end
				local address_text = remote_address.text_from_address(address)
				local folder = opened_folders_by_address[address_text] or get_folder(address, connection, path)
				opened_folders_by_address[address_text] = folder
				callback(results.success(folder))
			end })
		end })
		return { cancel = function()
			if is_finished then return end
			is_finished = true
			if call then call.cancel() end
		end }
	end, folder_from_address = function(text)
		local address = remote_address.parse_address(text, true)
		if not address then return nil end
		local _, connection = get_server(address)
		return get_folder(address, connection, address.path == "" and "." or address.path)
	end, find_opened_folder = function(text)
		local address = remote_address.parse_address(text, true)
		return address and opened_folders_by_address[remote_address.text_from_address(address)] or nil
	end, get_server_state = function(server_name)
		local server = servers_by_name[server_name]
		return server and server.current_state or NOT_REQUESTED
	end, allow_login = function(text)
		local address = remote_address.parse_address(text, true)
		if not address then return end
		local server = get_server(address)
		if server.is_login_blocked then
			close_login_connection(server)
			server.is_login_blocked = false
			set_server_state(remote_address.server_from_address(address), server, NOT_REQUESTED)
		end
	end, reconnect = function(server_name)
		local server = servers_by_name[server_name]
		if not server or not server.is_login_blocked then return end
		close_login_connection(server)
		server.is_login_blocked = false
		set_server_state(server_name, server, NOT_REQUESTED)
	end, disconnect = function(server_name)
		local server = servers_by_name[server_name]
		if not server then return end
		close_login_connection(server)
		server.is_login_blocked = true
		set_server_state(server_name, server, { discriminator = "away", error_message = "Disconnected from “" .. server.host .. "”." })
	end, list_servers = function()
		local server_names = {} --: is(server_names, List(String))
		for server_name in pairs(servers_by_name) do server_names[#server_names + 1] = server_name end
		table.sort(server_names)
		return server_names
	end, find_server_by_token = function(token) return server_names_by_token[token] end, close = function()
		for _, server in pairs(servers_by_name) do close_login_connection(server) end
	end } --: is(remote_folders, RemoteFolders)
	return remote_folders
end

return M
