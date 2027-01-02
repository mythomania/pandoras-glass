-- Runs ALSA's library in a separate process (library_process/alsa.lua). audio_io.alsa_pcm_streams and audio_io.alsa_devices each need their own AlsaProcess, so that reading a card's properties can't delay playback.
local file_system = require("files.file_system")
local libraries = require("library_process.libraries")
local results = require("results")
local path = require("path")
local protocol = require("library_process.protocol")

--: local Value = protocol.Value
--: local DirectoryEntry = path.DirectoryEntry
-- The part of linux.files that is needed here.
--: FileReader = { stat = Function({ String }, { Optional(file_system.FileStatus), Optional(String) }), list_directory = Function({ String }, { Optional(List(DirectoryEntry)), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }) }
-- What ALSA's plugin for a sound server needs.
--   socket_path: exists as long as the server runs
--   read_paths, write_paths: what the process can access besides. Missing read_paths are ignored
--   plugin_directory: contains libasound_module_pcm_*.so
--   needs_semaphores: whether the process can use System V semaphores
--   allows_unrestricted_sockets: whether to start the process even if the kernel's Landlock can't restrict which sockets it connects to. It could then reach every program of the user
--: SoundServer = { socket_path = String, read_paths = List(String), write_paths = List(String), plugin_directory = String, environment = Map(String, String), needs_semaphores = Boolean, allows_unrestricted_sockets = Boolean }
-- library_path: of libasound.so.2. home_directory: whose .asoundrc can choose the default card, nil for none. server: nil for the kernel's sound cards.
--: AlsaProcessOptions = { start_library = Function({ libraries.LibraryDescription }, { Optional(libraries.Library), Optional(String) }), library_path = String, files = FileReader, event_loop = results.EventLoop, home_directory = Optional(String), server = Optional(SoundServer) }
-- The process starts with the first call, and again with the next call after it has ended.
--   read(function_name, arguments, callback), change(function_name, arguments, callback): call a function of library_process/alsa.lua. The result is "not now" if the device is busy or the server isn't running, and "failed" if there
--     is no card. If the process ends during a change, the result is "unclear". Only read() can be canceled
--   create_callback_reference(callback): can be passed as an argument, also to later processes, until release_callback_reference()
--   subscribe_to_exit(callback): calls back with the reason each time that the process ends, which ends all its streams
--   close(): ends the process
--: AlsaProcess = { read = Function({ String, List(Value), results.ResultCallback(List(Value)) }, { results.Operation }), change = Function({ String, List(Value), results.ResultCallback(List(Value)) }, { results.Operation }), create_callback_reference = Function({ Function({ List(Value) }, {}) }, { protocol.CallbackReference }), release_callback_reference = Function({ protocol.CallbackReference }, {}),
--:     has_sound_cards = Function({}, { Boolean }), subscribe_to_exit = Function({ Function({ String }, {}) }, {}), close = Function({}, {}) }

local M = {}

local SOUND_DEVICE_DIRECTORY = "/dev/snd"
-- What alsa.conf includes ("@hooks"). ALSA fails if one of these exists and can't be read.
local SYSTEM_CONFIGURATION_PATHS, USER_CONFIGURATION_PATHS = { "/etc/asound.conf", "/etc/alsa" }, { ".asoundrc", ".config/alsa/asoundrc" }
local EAGAIN, EBUSY = 11, 16

function M.start_on_demand(options)
	--: is(options, AlsaProcessOptions)
	--: returns(AlsaProcess)
	local files, exit_callbacks, callback_by_id, last_callback_id = options.files, {}, {}, 0
	--: is(exit_callbacks, List(Function({ String }, {}))); is(callback_by_id, Map(Number, Function({ List(Value) }, {})))
	local library, was_ready = nil, false
	--: is(library, Optional(libraries.Library))
	local function exists(path)
		--: is(path, String)
		--: returns(Boolean)
		return files.stat(path) ~= nil
	end

	local function start()
		--: returns(Optional(libraries.Library), Optional(String))
		local permissions = libraries.no_permissions()
		local server = options.server
		if server then
			permissions.sockets[1], permissions.semaphores, permissions.may_be_open = server.socket_path, server.needs_semaphores, server.allows_unrestricted_sockets
			for index, path in ipairs(server.write_paths) do permissions.write[index] = path end
			permissions.read[1] = server.plugin_directory
			for _, path in ipairs(server.read_paths) do if exists(path) then permissions.read[#permissions.read + 1] = path end end
			for name, value in pairs(server.environment) do permissions.environment[name] = value end
			permissions.environment.ALSA_PLUGIN_DIR = server.plugin_directory
		else permissions.write[1] = SOUND_DEVICE_DIRECTORY end
		for _, path in ipairs(SYSTEM_CONFIGURATION_PATHS) do if exists(path) then permissions.read[#permissions.read + 1] = path end end
		local home_directory = options.home_directory
		if home_directory then
			permissions.environment.HOME = home_directory
			for _, relative_path in ipairs(USER_CONFIGURATION_PATHS) do
				local path = home_directory .. "/" .. relative_path
				if exists(path) then permissions.read[#permissions.read + 1] = path end
			end
		end
		local description = { adapter_name = "alsa", name = "alsa", version = "", path = options.library_path, directories = {}, library = options.library_path, permissions = permissions, adapter_options = {} } --: is(description, libraries.LibraryDescription)
		local started_library, error_message = options.start_library(description)
		if not started_library then return nil, error_message end
		library, was_ready = started_library, false
		-- Our references outlive the process, so it gets a single callback for all of them. Each message starts with the ID of the reference that it is for.
		started_library:call("hear", { started_library:create_callback_reference(function(message)
			local callback, arguments = callback_by_id[tonumber(message[1]) or 0], {}
			--: is(arguments, List(Value))
			for index = 2, #message do arguments[index - 1] = message[index] end
			if callback then callback(arguments) end
			return nil
		end) }, function() end)
		started_library:on_change(function(state, reason)
			if library ~= started_library then return end
			if state == "there" then was_ready = true end
			if state ~= "gone" then return end
			library = nil
			for _, callback in ipairs(exit_callbacks) do callback(reason or "ALSA's process has ended") end
		end)
		return started_library
	end

	local function call(function_name, arguments, is_change, callback)
		--: is(function_name, String); is(arguments, List(Value)); is(is_change, Boolean); is(callback, results.ResultCallback(List(Value)))
		--: returns(results.Operation)
		local server = options.server
		if server and not exists(server.socket_path) then return results.deliver_later(options.event_loop, callback, { discriminator = "not now", error_message = "the sound server isn't there" }) end
		if not server and not exists(SOUND_DEVICE_DIRECTORY) then return results.deliver_later(options.event_loop, callback, results.failed("this computer has no sound card")) end
		local called_library, start_error_message = library, nil
		if not called_library then called_library, start_error_message = start() end
		if not called_library then return results.deliver_later(options.event_loop, callback, results.failed(start_error_message or "ALSA can't be started")) end
		local is_finished = false
		local function finish(result)
			--: is(result, results.Result(List(Value)))
			--: returns()
			if is_finished then return end
			is_finished = true
			callback(result)
		end
		called_library:call(function_name, arguments, function(values, call_error)
			if values then return finish(results.success(values)) end
			local error_message, error_type = call_error and call_error.text or "", call_error and call_error.discriminator or ""
			if call_error and (call_error.code == EAGAIN or call_error.code == EBUSY) then finish({ discriminator = "not now", error_message = error_message })
			elseif error_type ~= "gone" or not was_ready then finish(results.failed(error_message))
			elseif is_change then finish({ discriminator = "unclear", error_message = error_message })
			else finish({ discriminator = "not now", error_message = error_message }) end
		end)
		-- A change can't be undone, so its result is still delivered after cancel().
		return { cancel = function() if not is_change then finish({ discriminator = "stopped" }) end end }
	end
	local function read(function_name, arguments, callback)
		--: is(function_name, String); is(arguments, List(Value)); is(callback, results.ResultCallback(List(Value)))
		--: returns(results.Operation)
		return call(function_name, arguments, false, callback)
	end
	local function change(function_name, arguments, callback)
		--: is(function_name, String); is(arguments, List(Value)); is(callback, results.ResultCallback(List(Value)))
		--: returns(results.Operation)
		return call(function_name, arguments, true, callback)
	end
	local function create_callback_reference(callback)
		--: is(callback, Function({ List(Value) }, {}))
		--: returns(protocol.CallbackReference)
		last_callback_id = last_callback_id + 1
		callback_by_id[last_callback_id] = callback
		return { discriminator = "hearer", id = last_callback_id }
	end
	local function release_callback_reference(reference)
		--: is(reference, protocol.CallbackReference)
		--: returns()
		callback_by_id[reference.id] = nil
	end
	local function subscribe_to_exit(callback)
		--: is(callback, Function({ String }, {}))
		--: returns()
		exit_callbacks[#exit_callbacks + 1] = callback
	end
	local function close()
		local running_library = library
		if running_library then running_library:close() end
	end
	return { read = read, change = change, create_callback_reference = create_callback_reference, release_callback_reference = release_callback_reference, has_sound_cards = function() return exists(SOUND_DEVICE_DIRECTORY) end, subscribe_to_exit = subscribe_to_exit, close = close }
end

-- The following functions return 0, "", false or no items if the value is missing or has another type.

function M.get_number_field(fields, name)
	--: is(fields, protocol.Fields); is(name, String)
	--: returns(Number)
	local value = fields.fields[name]
	return type(value) == "number" and value or 0
end
function M.get_text_field(fields, name)
	--: is(fields, protocol.Fields); is(name, String)
	--: returns(String)
	local value = fields.fields[name]
	return type(value) == "string" and value or ""
end
function M.get_boolean_field(fields, name)
	--: is(fields, protocol.Fields); is(name, String)
	--: returns(Boolean)
	return fields.fields[name] == true
end
function M.fields_from_value(value)
	--: is(value, Optional(Value))
	--: returns(protocol.Fields)
	if type(value) == "table" and value.discriminator == "fields" then return value end
	return { discriminator = "fields", fields = {} }
end
function M.items_from_value(value)
	--: is(value, Optional(Value))
	--: returns(List(Value))
	if type(value) == "table" and value.discriminator == "items" then return value.items end
	return {}
end

return M
