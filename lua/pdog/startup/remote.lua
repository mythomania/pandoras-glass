-- Folders on other machines (folders.remote_folders): how `ssh` is started here, and how its questions reach the person.
--
--   remote({ root, state, log, confirm, changed, settings, again }, file_system, event_loop, get_current_unix_seconds, generate_random_bytes, installed_programs, network_access, serve_request_socket, list_environment_variables) -> { place, remote, places, saved, close }
--     settings(): pdog.settings', once there are any, for the saved places. again(server): as pdog.remote_locations'. places: the pdog.remote_locations Places, saved(): the saved places; both nil without ssh
--     root: where the program's files are. state: the app's own folder, where `ssh` finds the app to ask through it. confirm(asked): pdog.confirmation_dialog's, in a window
--     changed(server): as folders.remote_folders's
--     place(address, told): pdog.local_opener's. remote: the folders.remote_folders Remote. close(): ends every login
--
-- `ssh` gets the app's environment, so the person's agent (SSH_AUTH_SOCK) and home are the ones their terminal has, and SSH_ASKPASS with SSH_ASKPASS_REQUIRE=force (ssh(1)), so that every
-- question comes to bin/pdog-askpass, which asks here. Nothing that is typed is kept: `ssh` gets it and the window is gone.
local file_systems = require("files.file_system")
local networks = require("net.network")
local request_socket = require("linux.request_socket")
local abilities = require("computer.platform_interface")
local own_settings = require("pdog.settings")
local confirms = require("pdog.confirmation_dialog")
local folders = require("folders.folder")
local installed = require("commands.installed_programs")
local questions = require("folders.ssh_prompts")
local remote_places = require("pdog.remote_locations")
local remotes = require("folders.remote_folders")
local results = require("results")
local sftp = require("net.sftp")
local codec = require("web.codec")
local disk_module = require("pdog.disk")
local resource_opener_codec = require("pdog.resource_opener_codec")
local disk_addresses = disk_module.create_disk_addresses({ folder_to_open_json_codec = resource_opener_codec.Where(codec.DATA_ONLY_ENDPOINT), archive_to_open_json_codec = resource_opener_codec.Inside(codec.DATA_ONLY_ENDPOINT), remote_place_to_open_json_codec = resource_opener_codec.Place(codec.DATA_ONLY_ENDPOINT) })

-- What isn't for a program that the app starts, or is set anew here.
local LEFT_OUT = { XDG_ACTIVATION_TOKEN = true, DESKTOP_STARTUP_ID = true, SSH_ASKPASS = true, SSH_ASKPASS_REQUIRE = true, SSH_ASKPASS_PROMPT = true, PDOG_ASKPASS_SOCKET = true, PDOG_ASKPASS_TOKEN = true }
--: is(LEFT_OUT, Set(String))

-- remote, places, saved: nil where no server can be reached
--: Remote = {
--:   place = Function({ String, results.ResultCallback(folders.Folder) }, { results.Operation }),
--:   remote = Optional(remotes.RemoteFolders),
--:   places = Optional(remote_places.Places),
--:   saved = Optional(Function({}, { List(remote_places.Saved) })),
--:   close = Function({}, {}),
--: }
--: Options = {
--:   root = String,
--:   state = String,
--:   log = Function({ String }, {}),
--:   confirm = Function({ confirms.Asked }, {}),
--:   changed = Function({ String }, {}),
--:   settings = Function({}, { own_settings.Settings }),
--:   again = Function({ String }, {}),
--: }
--: is_data_type(Options)

return function(o, file_system, event_loop, get_current_unix_seconds, generate_random_bytes, installed_programs, network_access, serve_request_socket, list_environment_variables)
	--: is(o, Options)
	--: is(file_system, file_systems.FileSystem); is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(generate_random_bytes, Function({ Number }, { String })); is(installed_programs, Optional(installed.InstalledPrograms)); is(network_access, networks.Network); is(serve_request_socket, Optional(Function({ String, Function({ String, request_socket.RequestConnection }, {}) }, { Optional(Function({}, {})), Optional(String) }))); is(list_environment_variables, Optional(Function({}, { List(String) })))
	local tools = { now_ms = event_loop.now_ms, now_unix_seconds = get_current_unix_seconds, schedule = event_loop.schedule, random_bytes = generate_random_bytes } --: is(tools, remotes.RemoteFoldersDependencies)
	local ssh = installed_programs and installed.find_program_path(installed_programs, "ssh")
	if not ssh or not network_access or not serve_request_socket or not list_environment_variables then
		local why = results.failed("Folders on servers need the program “ssh”, which isn't installed.")
		local nothing = { place = function(_, told)
			--: is(told, results.ResultCallback(folders.Folder))
			return results.deliver_later(tools, told, why)
		end, remote = nil, close = function() end } --: is(nothing, Remote)
		return nothing
	end
	local environment = {} --: is(environment, List(String))
	for _, one in ipairs(list_environment_variables()) do if not LEFT_OUT[one:match("^[^=]*") or ""] then environment[#environment + 1] = one end end
	local remote = nil --: is(remote, Optional(remotes.RemoteFolders))
	-- How often each question was asked for a login, to say that an answer was wrong. Forgotten once the machine answers.
	local asked_before = {} --: is(asked_before, Map(String, Number))
	local socket_path = o.state .. "/askpass.socket"
	local stop, trouble = serve_request_socket(socket_path, function(line, waiter)
		local token, kind, hex = line:match("^(%x+) (%a+) (%x*)$")
		local server = token and remote and remote.find_server_by_token(token)
		if not server or not kind or not hex then return waiter.send_response("1\n") end
		local text = hex:gsub("%x%x", function(two) return string.char(tonumber(two, 16) or 0) end)
		local key = server .. "\0" .. text
		local times = asked_before[key] or 0
		asked_before[key] = times + 1
		local question = questions.prompt_from_ssh(kind, text, server:match("([^@]*)$") or server, times)
		local label, answer = question.input_label, nil --: is(answer, Optional(String))
		local asked = { question = question.title, description = question.description, yes = question.confirm_button_label, field = label and { label = label, is_password = question.is_hidden } or nil,
			typed = function(typed) answer = question.response_from_input(typed) end,
			run = function() waiter.send_response("0\n" .. (answer or question.response_from_input(""))) end,
			-- After run() this does nothing, as an answer is sent once.
			closed = function() waiter.send_response("1\n") end } --: is(asked, confirms.Asked)
		o.confirm(asked)
	end)
	if not stop then o.log("Can't ask for passwords of servers: " .. tostring(trouble)) end
	local made = remotes.create_remote_folders({ dependencies = tools, protocol_description = sftp.parse_description(assert((file_system.read_file(o.root .. "/data/net/sftp.packets")))), on_server_state_changed = function(server)
		if remote and remote.get_server_state(server).discriminator == "there" then for key in pairs(asked_before) do if key:sub(1, #server + 1) == server .. "\0" then asked_before[key] = nil end end end
		o.changed(server)
	end, create_ssh_connector = function(arguments, token)
		local all = {} --: is(all, List(String))
		for i, one in ipairs(environment) do all[i] = one end
		local given = arguments
		if stop then
			all[#all + 1] = "SSH_ASKPASS=" .. o.root .. "/bin/pdog-askpass"
			all[#all + 1] = "SSH_ASKPASS_REQUIRE=force"
			all[#all + 1] = "PDOG_ASKPASS_SOCKET=" .. socket_path
			all[#all + 1] = "PDOG_ASKPASS_TOKEN=" .. token
		else
			-- Nobody could answer, so it's not to ask.
			given = { "-o", "BatchMode=yes" }
			for _, one in ipairs(arguments) do given[#given + 1] = one end
		end
		return network_access.create_program_connector(ssh, given, all)
	end })
	remote = made
	local function saved()
		local own, out = o.settings().now().saved_servers, {} --: is(out, List(remote_places.Saved))
		for _, name in ipairs(own.names) do out[#out + 1] = { name = name, address = own.get_table(name).address.value } end
		table.sort(out, function(a, b) return a.name < b.name end)
		return out
	end
	local places = remote_places(disk_addresses, { remote = made, saved = saved, again = o.again,
		save = function(name, address) return o.settings().change({ o.settings().now().saved_servers.get_table(name).address.create_change(address) }) end,
		forget = function(name) return o.settings().change({ o.settings().now().saved_servers.create_remove_change(name) }) end })
	local made = { place = made.open_remote_folder, remote = made, places = places, saved = saved, close = function()
		made.close()
		if stop then stop() end
	end } --: is(made, Remote)
	return made
end
