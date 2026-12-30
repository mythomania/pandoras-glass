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
local addresses = require("folders.remote_address")
local folders = require("folders.folder")
local json = require("web.json")
local keeping = require("net.reconnecting_session")
local results = require("results")
local schema = require("net.schema")
local services = require("net.service")
local sftp = require("net.sftp")
local sftp_folder = require("folders.sftp")
local streams = require("net.streams")

local M = {}

--: RemoteFoldersDependencies = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(RemoteFoldersDependencies, sftp_folder.Tools)
--: extends(RemoteFoldersDependencies, keeping.EventLoop)
--: Options = { dependencies = RemoteFoldersDependencies, program = Function({ List(String), String }, { streams.Connector }), read = sftp.ProtocolDescription, on_server_state_changed = Function({ String }, {}) }
--: State = { discriminator = OneOf("none", "connecting", "there", "away"), error_message = String }
--: Server = { token = String, state = State, is_held = Boolean, inner = Optional(services.Connection), host = String }
--: Remote = { open = Function({ String, results.ResultCallback(folders.Folder) }, { results.Operation }), folder_from_address = Function({ String }, { Optional(folders.Folder) }), folder_of = Function({ String }, { Optional(folders.Folder) }), connect = Function({ String }, {}), state = Function({ String }, { State }), reconnect = Function({ String }, {}), disconnect = Function({ String }, {}), servers = Function({}, { List(String) }), server_of_token = Function({ String }, { Optional(String) }), close = Function({}, {}) }

local NONE = { discriminator = "none", error_message = "" } --: is(NONE, State)
local NO_FIELDS = {} --: is(NO_FIELDS, Map(String, json.Json))
-- S_IFMT and S_IFDIR of POSIX, as folders.sftp has them.
local KINDS, RIGHTS, FOLDER = 0x10000, 0x1000, 0x4000

-- What `ssh` says last when it gives up, as a sentence. The text is OpenSSH's own (sshconnect.c, sshconnect2.c, ssh.c).
local function said(why, host)
	--: is(why, String); is(host, String)
	--: returns(String)
	local words = why:match("^it ended: (.*)$") or why
	if words:find("Permission denied", 1, true) then return "“" .. host .. "” refused the login." end
	if words:find("Host key verification failed", 1, true) then return "The identity of “" .. host .. "” couldn't be verified. If its key changed, ssh's known_hosts file has to be corrected first." end
	if words:find("Could not resolve hostname", 1, true) then return "“" .. host .. "” wasn't found." end
	if words:find("Connection refused", 1, true) then return "“" .. host .. "” refused the connection." end
	if words:find("timed out", 1, true) or words:find("Timeout, server", 1, true) then return "“" .. host .. "” doesn't answer." end
	if words:find("No route to host", 1, true) or words:find("Network is unreachable", 1, true) then return "“" .. host .. "” can't be reached." end
	if words == "closed" then return "The connection to “" .. host .. "” ended." end
	return "The connection to “" .. host .. "” ended: " .. words
end

-- A stream that tells when it has ended, whoever reads it.
local Heard = {}
Heard.__index = Heard
function Heard:read(max)
	--: is(max, Number)
	local data, why = self.stream:read(max)
	if not data then self.ended(why or "closed") end
	return data, why
end
function Heard:write(data)
	--: is(data, String)
	return self.stream:write(data)
end
function Heard:watch(handler, mode)
	--: is(handler, Optional(Function({}, {})))
	--: is(mode, Optional(String))
	self.stream:watch(handler, mode)
end
function Heard:close() self.stream:close() end
--: extends(Heard, streams.Stream)

function M.new(o)
	--: is(o, Options)
	--: returns(Remote)
	local tools = o.dependencies
	local servers, connections, by_token, opened, makers = {}, {}, {}, {}, {}
	--: is(servers, Map(String, Server)); is(connections, Map(String, services.Connection)); is(by_token, Map(String, String)); is(opened, Map(String, folders.Folder))

	local function arguments_of(address)
		--: is(address, addresses.Address)
		--: returns(List(String))
		local all = { "-s", "-a", "-x", "-o", "ClearAllForwardings=yes", "-o", "ControlMaster=no", "-o", "ServerAliveInterval=15", "-o", "ServerAliveCountMax=3" } --: is(all, List(String))
		local port, user = address.port, address.user
		if port then all[#all + 1], all[#all + 2] = "-p", tostring(port) end
		if user then all[#all + 1], all[#all + 2] = "-l", user end
		all[#all + 1], all[#all + 2], all[#all + 3] = "--", address.host, "sftp"
		return all
	end

	local function be(name, own, state)
		--: is(name, String); is(own, Server); is(state, State)
		--: returns()
		if own.state.discriminator == state.discriminator and own.state.error_message == state.error_message then return end
		own.state = state
		o.on_server_state_changed(name)
	end

	local function server_for(address)
		--: is(address, addresses.Address)
		--: returns(Server, services.Connection)
		local name = addresses.server_of(address)
		local known, connection = servers[name], connections[name]
		if known and connection then return known, connection end
		local token = (tools.random(16):gsub(".", function(one) return ("%02x"):format(one:byte() or 0) end))
		local reach = o.program(arguments_of(address), token)
		-- Nobody is asked to log in before the person has said so (connect), so a window of the last run comes back without a question.
		local own = { token = token, state = { discriminator = "away", error_message = "Not connected to “" .. address.host .. "”." }, is_held = true, inner = nil, host = address.host } --: is(own, Server)
		-- Each login is a Connection of its own, as one that has failed waits ever longer before it tries again (net.reconnecting_session), and here the person says when.
		local function connect()
			--: returns(services.Connection)
			local is_current = true
			local inner = sftp.connect(tools, { name = reach.name, open = function(done)
				be(name, own, { discriminator = "connecting", error_message = "" })
				return reach.open(function(stream, why)
					if not stream then
						if is_current then
							own.is_held = true
							be(name, own, { discriminator = "away", error_message = said(why or "ssh can't be started", address.host) })
						end
						return done(nil, why)
					end
					local heard = setmetatable({ stream = stream, ended = function(trouble)
						--: is(trouble, String)
						if not is_current then return end
						is_current, own.is_held = false, true
						be(name, own, { discriminator = "away", error_message = said(trouble, address.host) })
					end }, Heard)
					done(heard, nil)
				end)
			end }, o.read)
			return inner
		end
		local outer = { service_description = o.read.service_description, call = function(operation, arguments, hearing)
			if own.is_held then
				local why = own.state.error_message
				local is_over = false
				tools.schedule(function() if not is_over then hearing.on_ended({ discriminator = "not now", error_message = why, after_ms = nil }) end end, tools.now_ms())
				return { cancel = function()
					if is_over then return end
					is_over = true
					hearing.on_ended({ discriminator = "stopped", was_sent = false })
				end }
			end
			local inner = own.inner
			if not inner then
				inner = connect()
				own.inner = inner
			end
			return inner.call(operation, arguments, { on_partial_result = hearing.on_partial_result, progress = hearing.progress, on_ended = function(outcome)
				-- Both mean that the machine itself has answered.
				local has_answered = outcome.discriminator == "answer" or outcome.discriminator == "refused"
				if has_answered and not own.is_held then be(name, own, { discriminator = "there", error_message = "" }) end
				if outcome.discriminator == "not now" and own.state.discriminator == "away" then return hearing.on_ended({ discriminator = "not now", error_message = own.state.error_message, after_ms = nil }) end
				hearing.on_ended(outcome)
			end })
		end } --: is(outer, services.Connection)
		servers[name], connections[name], by_token[token] = own, outer, name
		return own, outer
	end

	-- The folder at a path of the server of this address. All of one server come from one call of folders.sftp, which only moves things between its own.
	local function folder_on(address, connection, path)
		--: is(address, addresses.Address); is(connection, services.Connection); is(path, String)
		--: returns(folders.Folder)
		local name = addresses.server_of(address)
		local make = makers[name]
		if not make then
			local _, at = sftp_folder({ tools = tools, connection = connection, path = "." })
			make, makers[name] = at, at
		end
		return make(path)
	end

	local function leave(own)
		--: is(own, Server)
		--: returns()
		local inner = own.inner
		own.inner = nil
		local close = inner and inner.close
		if close then close() end
	end

	local remote = { open = function(text, told)
		local address, problem = addresses.read(text, true)
		if not address then return results.deliver_later(tools, told, results.failed(problem or "Not a valid address.")) end
		local own, connection = server_for(address)
		-- While it's away, the folder is told without asking: what is asked of it says why not, and goes on after reconnect.
		if own.is_held then return results.deliver_later(tools, told, results.success(folder_on(address, connection, address.path == "" and "." or address.path))) end
		local is_over, call = false, nil --: is(call, Optional(services.Call))
		local function fail(outcome, what)
			--: is(outcome, services.CallOutcome); is(what, String)
			--: returns()
			if outcome.discriminator == "stopped" then return told({ discriminator = "stopped" }) end
			if outcome.discriminator == "refused" then return told(results.failed(outcome.code == "NO_SUCH_FILE" and "“" .. what .. "” doesn't exist on “" .. address.host .. "”." or outcome.code == "PERMISSION_DENIED" and "You don't have permission to open “" .. what .. "” on “" .. address.host .. "”." or "Can't open “" .. what .. "”: " .. (outcome.error_message ~= "" and outcome.error_message or outcome.code))) end
			if outcome.discriminator == "not now" then return told(results.failed(outcome.error_message)) end
			if own.state.discriminator == "away" then return told(results.failed(own.state.error_message)) end
			if outcome.discriminator == "unclear" then return told(results.failed("Can't open “" .. what .. "”: " .. outcome.error_message)) end
			if outcome.discriminator == "broken" then return told(results.failed("Can't open “" .. what .. "”: " .. outcome.error_message)) end
			told(results.failed("Can't open “" .. what .. "”: the answer can't be understood"))
		end
		-- The path as the machine has it, so that a folder that is renamed or left is found from its top.
		call = connection.call("realpath", { path = address.path == "" and "." or address.path }, { on_ended = function(outcome)
			if is_over then return end
			local first = outcome.discriminator == "answer" and (schema.items(outcome.value) or {})[1] or nil
			local path = (schema.fields(first) or NO_FIELDS).filename
			if outcome.discriminator ~= "answer" or type(path) ~= "string" then return fail(outcome, address.path == "" and address.host or address.path) end
			call = connection.call("stat", { path = path }, { on_ended = function(looked)
				if is_over then return end
				local rights = looked.discriminator == "answer" and (schema.fields(looked.value) or NO_FIELDS).permissions or nil
				if looked.discriminator ~= "answer" then return fail(looked, path) end
				if type(rights) == "number" and rights % KINDS - rights % RIGHTS ~= FOLDER then return told(results.failed("“" .. path .. "” on “" .. address.host .. "” isn't a folder.")) end
				local key = addresses.write(address)
				local folder = opened[key] or folder_on(address, connection, path)
				opened[key] = folder
				told(results.success(folder))
			end })
		end })
		return { cancel = function()
			if is_over then return end
			is_over = true
			if call then call.cancel() end
		end }
	end, folder_from_address = function(text)
		local address = addresses.read(text, true)
		if not address then return nil end
		local _, connection = server_for(address)
		return folder_on(address, connection, address.path == "" and "." or address.path)
	end, folder_of = function(text)
		local address = addresses.read(text, true)
		return address and opened[addresses.write(address)] or nil
	end, state = function(name)
		local own = servers[name]
		return own and own.state or NONE
	end, connect = function(text)
		local address = addresses.read(text, true)
		if not address then return end
		local own = server_for(address)
		if own.is_held then
			leave(own)
			own.is_held = false
			be(addresses.server_of(address), own, NONE)
		end
	end, reconnect = function(name)
		local own = servers[name]
		if not own or not own.is_held then return end
		leave(own)
		own.is_held = false
		be(name, own, NONE)
	end, disconnect = function(name)
		local own = servers[name]
		if not own then return end
		leave(own)
		own.is_held = true
		be(name, own, { discriminator = "away", error_message = "Disconnected from “" .. own.host .. "”." })
	end, servers = function()
		local all = {} --: is(all, List(String))
		for name in pairs(servers) do all[#all + 1] = name end
		table.sort(all)
		return all
	end, server_of_token = function(token) return by_token[token] end, close = function()
		for _, own in pairs(servers) do leave(own) end
	end } --: is(remote, Remote)
	return remote
end

return M
