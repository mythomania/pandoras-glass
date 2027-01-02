-- Lets KWin run scripts, which can do what its D-Bus interface and Wayland can't, such as listing and moving windows. Each request is a
-- script of its own, which KWin loads from a file and which responds with a D-Bus call, because a running script can't receive requests.
local desktop_script_positions = require("wayland.desktop_script_positions")
local file_system = require("files.file_system")
local json = require("web.json")
local services = require("dbus.service")

-- kwin_bus: A connection that is used for nothing else, because this module answers all calls on it. script: The content of
-- data/kwin/placing.js. script_folder_path: For the temporary script files. Only this user may be able to read it.
--: KwinScriptDependencies = {
--:   kwin_bus = services.Bus,
--:   script = String,
--:   files = file_system.FileSystem,
--:   script_folder_path = String,
--:   process_id = Number,
--:   schedule = Function({ Function({}, {}), Optional(Number) }, {}),
--:   now_ms = Function({}, { Number }),
--: }
--: is_data_type(KwinScriptDependencies)
--: PendingScript = { path = String, script_callback = Function({ Optional(String), Optional(String) }, {}), time_out = Function({}, {}) }

-- KWin responds within a few ms. Until this time is over, a window waits for its position.
local RESPONSE_TIMEOUT_MS = 2000

local M = {}

function M.create_kwin_script_request_function(dependencies)
	--: is(dependencies, KwinScriptDependencies)
	--: returns(desktop_script_positions.DesktopScriptRequestFunction)
	local kwin_bus, files = dependencies.kwin_bus, dependencies.files
	local kwin_service = kwin_bus.service("org.kde.KWin")
	local scripting = kwin_service.object("/Scripting")
	local own_bus_name = "pdog.Placing.p" .. dependencies.process_id
	local pending_scripts, script_count = {}, 0 --: is(pending_scripts, Map(String, PendingScript))
	-- Requests from before the bus name is acquired. nil afterwards.
	local waiting_requests, bus_name_error = {}, nil --: is(waiting_requests, Optional(List(Function({}, {})))); is(bus_name_error, Optional(String))

	local function finish(script_id, response, error_message)
		--: is(script_id, String); is(response, Optional(String)); is(error_message, Optional(String))
		--: returns()
		local pending_script = pending_scripts[script_id]
		if not pending_script then return end
		pending_scripts[script_id] = nil
		dependencies.schedule(pending_script.time_out, nil)
		files.remove_file_or_link(pending_script.path)
		scripting.call({ interface = "org.kde.kwin.Scripting", member = "unloadScript", signature = "s", write = function(writer) writer:s(own_bus_name .. "." .. script_id) end, silent = true }, function() end)
		pending_script.script_callback(response, error_message)
	end

	kwin_bus.offer(own_bus_name, function(call)
		if call.message.member ~= "Answer" then return call.refuse("org.freedesktop.DBus.Error.UnknownMethod", "there is only Answer") end
		local script_id, response = call.body:s(), call.body:s()
		call.reply("", function() end)
		finish(script_id, response, nil)
	end, function(offer_error)
		bus_name_error = offer_error and offer_error.text
		local requests = waiting_requests or {}
		waiting_requests = nil
		for _, run_request in ipairs(requests) do run_request() end
	end)

	local function request_script(request, callback)
		--: is(request, String); is(callback, Function({ Optional(String), Optional(String) }, {}))
		if waiting_requests then
			waiting_requests[#waiting_requests + 1] = function() request_script(request, callback) end
			return
		end
		if bus_name_error then return callback(nil, bus_name_error) end
		script_count = script_count + 1
		local script_id = tostring(script_count)
		local script_path = ("%s/%s.%s.js"):format(dependencies.script_folder_path, own_bus_name, script_id)
		local is_written, write_error = files.replace_file_without_sync(script_path, ("const asked = {pid: %d, id: %s, to: %s, request: %s};\n"):format(dependencies.process_id, json.serialize(script_id), json.serialize(own_bus_name), request) .. dependencies.script)
		if not is_written then return callback(nil, write_error) end
		local function time_out() finish(script_id, nil, "KWin doesn't respond") end
		pending_scripts[script_id] = { path = script_path, script_callback = callback, time_out = time_out }
		dependencies.schedule(time_out, dependencies.now_ms() + RESPONSE_TIMEOUT_MS)
		scripting.call({ interface = "org.kde.kwin.Scripting", member = "loadScript", signature = "ss", write = function(writer)
			writer:s(script_path)
			writer:s(own_bus_name .. "." .. script_id)
		end }, function(reply, load_error)
			if not reply then return finish(script_id, nil, load_error and load_error.text or "") end
			local script_number = reply.body:i()
			local function run_script(object_path, on_error)
				--: is(object_path, String); is(on_error, Function({ String }, {}))
				--: returns()
				kwin_service.object(object_path).call({ interface = "org.kde.kwin.Script", member = "run", signature = "", write = function() end }, function(run_reply, run_error) if not run_reply then on_error(run_error and run_error.text or "") end end)
			end
			-- The path in Plasma 6, then the one in Plasma 5.
			run_script("/Scripting/Script" .. script_number, function() run_script("/" .. script_number, function(error_message) finish(script_id, nil, error_message) end) end)
		end)
	end
	--: is(request_script, desktop_script_positions.DesktopScriptRequestFunction)
	return request_script
end

return M
