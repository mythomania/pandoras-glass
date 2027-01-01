-- Global shortcuts through the desktop portal org.freedesktop.portal.GlobalShortcuts, which GNOME, KDE and Hyprland implement, but not
-- Sway.
--
-- GNOME asks the user the first time, and whenever there is a new shortcut. Hyprland assigns no keys itself: the user has to add the
-- shortcut to its configuration.
local results_from_bus_calls = require("services.results_from_bus_calls")
local keys = require("keys.global_shortcuts")
local problems = require("dbus.call_errors")
local registry_interface = require("dbus.made.org_freedesktop_host_portal_Registry")
local request_interface = require("dbus.made.org_freedesktop_portal_Request")
local results = require("results")
local services = require("dbus.service")
local session_interface = require("dbus.made.org_freedesktop_portal_Session")
local shortcuts_interface = require("dbus.made.org_freedesktop_portal_GlobalShortcuts")
local values = require("dbus.variant_values")

local PORTAL_PATH = "/org/freedesktop/portal/desktop"
local CALL_OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS } --: is(CALL_OPTIONS, services.CallOptions)
-- The XDG shortcuts specification uses the keysym names of xkbcommon. Contains the ones that differ from ours.
local KEYSYM_NAMES_BY_KEY_NAME = { tab = "Tab", enter = "Return", space = "space", escape = "Escape", backspace = "BackSpace", delete = "Delete", insert = "Insert",
	left = "Left", right = "Right", up = "Up", down = "Down", page_up = "Page_Up", page_down = "Page_Down", home = "Home", ["end"] = "End", menu = "Menu", print = "Print" }
--: is(KEYSYM_NAMES_BY_KEY_NAME, Map(String, String))

--: local Variants = Map(String, values.Variant)

local function trigger_text_from_trigger(trigger)
	--: is(trigger, keys.ShortcutTrigger)
	--: returns(String)
	local key_name = KEYSYM_NAMES_BY_KEY_NAME[trigger.key_name] or trigger.key_name:match("^f%d+$") and trigger.key_name:upper() or trigger.key_name
	return (trigger.has_ctrl and "CTRL+" or "") .. (trigger.has_alt and "ALT+" or "") .. (trigger.has_shift and "SHIFT+" or "") .. (trigger.has_super and "LOGO+" or "") .. key_name
end

local function variant_from_text(text)
	--: is(text, String)
	--: returns(values.Variant)
	return values.variant("s", values.text(text))
end

local function as_variant(value)
	--: is(value, values.Value)
	--: returns(Optional(values.Variant))
	if value.discriminator == "variant" then return value else return nil end
end

-- service: "org.freedesktop.portal.Desktop" on the session bus.
-- app_id: GNOME only accepts it if an application with this name is installed, as app_id.desktop. It stores the shortcuts under this name,
-- and shows them in its settings.
return function(event_loop, service, app_id)
	--: is(event_loop, results.EventLoop)
	--: is(service, services.Service)
	--: is(app_id, String)
	--: returns(keys.GlobalShortcuts)
	local object = service.object(PORTAL_PATH)
	local token_count = 0
	local function create_handle_token()
		token_count = token_count + 1
		return "pdog" .. token_count
	end

	-- Calls of the portal return the path of a request object, which sends the actual response as a signal.
	-- on_response: Gets the results, or nil and an error message.
	local function subscribe_to_response(request_path, on_response)
		--: is(request_path, String)
		--: is(on_response, Function({ Optional(Variants), String }, {}))
		--: returns(Function({}, {}))
		local unsubscribe = nil --: is(unsubscribe, Optional(Function({}, {})))
		unsubscribe = request_interface.hear.Response(object.get_object(request_path), function(response)
			if unsubscribe then unsubscribe() end
			if not response then on_response(nil, "unreadable response from the desktop's portal")
			elseif response.response == 0 then on_response(response.results, "")
			else on_response(nil, response.response == 1 and "canceled" or "the desktop refused it") end
		end)
		return unsubscribe
	end

	local function bind_shortcuts(shortcut_requests, listener)
		--: is(shortcut_requests, List(keys.ShortcutRequest))
		--: is(listener, results.EventListener(keys.GlobalShortcutEvent))
		--: returns(results.Operation)
		local ordered_listener = results.create_order_enforcing_listener(listener)
		local is_canceled, was_available, session_path = false, false, nil
		--: is(session_path, Optional(String))
		local cancel_functions = {} --: is(cancel_functions, List(Function({}, {})))
		local function close_session()
			for _, cancel in ipairs(cancel_functions) do cancel() end
			cancel_functions = {}
			local closed_session_path = session_path
			session_path = nil
			if closed_session_path then session_interface.call.Close(object.get_object(closed_session_path), CALL_OPTIONS, function() end) end
		end
		local function find_request(shortcut_id)
			--: is(shortcut_id, String)
			--: returns(Optional(keys.ShortcutRequest))
			for _, shortcut_request in ipairs(shortcut_requests) do if shortcut_request.shortcut_id == shortcut_id then return shortcut_request end end
			return nil
		end
		local function report_assigned_triggers(bound_shortcuts)
			--: is(bound_shortcuts, List(shortcuts_interface.Struct_saDsvE))
			--: returns()
			for _, shortcut_request in ipairs(shortcut_requests) do
				local trigger_description = nil --: is(trigger_description, Optional(String))
				for _, bound_shortcut in ipairs(bound_shortcuts) do
					if bound_shortcut.item1 == shortcut_request.shortcut_id then
						trigger_description = values.as_text(values.find_value(bound_shortcut.item2, "trigger_description"))
					end
				end
				if trigger_description == "" then trigger_description = nil end
				ordered_listener.on_event({ discriminator = "assigned", shortcut_request = shortcut_request, trigger_description = trigger_description })
			end
		end
		local function error_message_from_problem(problem)
			--: is(problem, Optional(problems.Problem))
			--: returns(String)
			local error_result = results_from_bus_calls.error_result_from_problem(problem, false)
			return results.error_message_from_result(error_result)
		end
		local function send_bind_request(bound_session_path)
			--: is(bound_session_path, String)
			--: returns()
			local portal_shortcuts = {} --: is(portal_shortcuts, List(shortcuts_interface.Struct_saDsvE))
			for position, shortcut_request in ipairs(shortcut_requests) do
				local shortcut_options = { description = variant_from_text(shortcut_request.description) } --: is(shortcut_options, Variants)
				local trigger = shortcut_request.preferred_trigger
				if trigger then shortcut_options.preferred_trigger = variant_from_text(trigger_text_from_trigger(trigger)) end
				portal_shortcuts[position] = { item1 = shortcut_request.shortcut_id, item2 = shortcut_options }
			end
			cancel_functions[#cancel_functions + 1] = shortcuts_interface.hear.Activated(object, function(signal)
				local shortcut_request = signal and signal.session_handle == bound_session_path and find_request(signal.shortcut_id)
				if shortcut_request then ordered_listener.on_event({ discriminator = "pressed", shortcut_request = shortcut_request }) end
			end)
			cancel_functions[#cancel_functions + 1] = shortcuts_interface.hear.ShortcutsChanged(object, function(signal)
				if signal and signal.session_handle == bound_session_path then report_assigned_triggers(signal.shortcuts) end
			end)
			cancel_functions[#cancel_functions + 1] = shortcuts_interface.call.BindShortcuts(object, bound_session_path, portal_shortcuts, "", { handle_token = variant_from_text(create_handle_token()) }, CALL_OPTIONS, function(reply, problem)
				if not reply then return ordered_listener.on_interrupted(error_message_from_problem(problem)) end
				cancel_functions[#cancel_functions + 1] = subscribe_to_response(reply.request_handle, function(results_by_name, error_message)
					if not results_by_name then return ordered_listener.on_interrupted(error_message) end
					ordered_listener.on_started({ can_have_missed_events = true })
					-- This response contains the triggers, too, but its form varies, so they are requested separately.
					cancel_functions[#cancel_functions + 1] = shortcuts_interface.call.ListShortcuts(object, bound_session_path, { handle_token = variant_from_text(create_handle_token()) }, CALL_OPTIONS, function(list_reply)
						if not list_reply then return end
						cancel_functions[#cancel_functions + 1] = subscribe_to_response(list_reply.request_handle, function(list_results)
							local shortcuts_value = list_results and values.find_value(list_results, "shortcuts")
							if not shortcuts_value then return end
							local bound_shortcuts = {} --: is(bound_shortcuts, List(shortcuts_interface.Struct_saDsvE))
							for _, shortcut_value in ipairs(values.as_items(shortcuts_value) or {}) do
								local shortcut_fields = values.as_items(shortcut_value)
								local shortcut_id = shortcut_fields and values.as_text(shortcut_fields[1])
								local shortcut_options = {} --: is(shortcut_options, Variants)
								for _, option_value in ipairs(shortcut_fields and values.as_items(shortcut_fields[2]) or {}) do
									local option_fields = values.as_items(option_value) or {}
									local option_name, option_variant = values.as_text(option_fields[1]), option_fields[2] and as_variant(option_fields[2])
									if option_name and option_variant then shortcut_options[option_name] = option_variant end
								end
								if shortcut_id then bound_shortcuts[#bound_shortcuts + 1] = { item1 = shortcut_id, item2 = shortcut_options } end
							end
							report_assigned_triggers(bound_shortcuts)
						end)
					end)
				end)
			end)
		end
		local function register_and_create_session()
			local function create_session()
				cancel_functions[#cancel_functions + 1] = shortcuts_interface.call.CreateSession(object, { handle_token = variant_from_text(create_handle_token()), session_handle_token = variant_from_text(create_handle_token()) }, CALL_OPTIONS, function(reply, problem)
					if not reply then return ordered_listener.on_interrupted(error_message_from_problem(problem)) end
					cancel_functions[#cancel_functions + 1] = subscribe_to_response(reply.handle, function(results_by_name, error_message)
						local session_handle_value = results_by_name and values.find_value(results_by_name, "session_handle")
						local new_session_path = session_handle_value and values.as_text(session_handle_value)
						if not new_session_path then return ordered_listener.on_interrupted(error_message ~= "" and error_message or "the desktop's portal returned no session") end
						session_path = new_session_path
						cancel_functions[#cancel_functions + 1] = session_interface.hear.Closed(object.get_object(new_session_path), function()
							session_path = nil
							ordered_listener.on_interrupted("the desktop doesn't listen for it any more")
						end)
						send_bind_request(new_session_path)
					end)
				end)
			end
			-- Errors are ignored: portals before 1.20 don't have this method, and only the first call of each connection succeeds. If the
			-- registration was necessary, the next call fails.
			cancel_functions[#cancel_functions + 1] = registry_interface.call.Register(object, app_id, {}, CALL_OPTIONS, function() if not is_canceled then create_session() end end)
		end
		local stop_watching_availability = service.subscribe_to_availability(function(is_available, problem)
			if is_canceled then return end
			if is_available and not was_available then
				was_available = true
				return register_and_create_session()
			elseif is_available then return end
			session_path = nil
			close_session()
			if was_available then ordered_listener.on_interrupted("the desktop's portal is gone") elseif problem then ordered_listener.on_interrupted(error_message_from_problem(problem)) else
				-- Any call starts the portal if it's installed.
				cancel_functions[#cancel_functions + 1] = shortcuts_interface.read.version(object, CALL_OPTIONS, function(_, version_problem) if version_problem then ordered_listener.on_interrupted("this desktop has no global shortcuts portal: " .. error_message_from_problem(version_problem)) end end)
			end
			was_available = false
		end)
		return { cancel = function()
			if is_canceled then return end
			is_canceled = true
			stop_watching_availability()
			close_session()
		end }
	end

	local global_shortcuts = { bind_shortcuts = bind_shortcuts } --: is(global_shortcuts, keys.GlobalShortcuts)
	return global_shortcuts
end
