-- Implements pages.web_engine with headless Chromium through its DevTools protocol, https://chromedevtools.github.io/devtools-protocol/.
-- It draws without a graphics card. Tested with Chromium 158.
--
-- Four layers keep it off the network: the page's content security policy, interception of each request, a resolver rule by which no host
-- name is found, and an unreachable proxy for everything else. dns-prefetch, preconnect and Chromium's own requests bypass the first two.
-- In a sandbox (commands.process_runner), the program has no network at all. That's the only layer that doesn't depend on Chromium being
-- correct.
local json_pipe = require("pages.json_pipe")
local commands = require("commands.process_runner")
local web_engine = require("pages.web_engine")
local hash = require("web.hash")
local json = require("web.json")
local png_decoders = require("draw.png_decoder")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local engine_control = require("pages.engine_control")

local create_list, find_nested_number, create_object, find_nested_text = json_pipe.create_list, json_pipe.find_nested_number, json_pipe.create_object, json_pipe.find_nested_text

local M = {}

-- program: Chromium. data_folder: a folder only for this that Chromium can write to. Its content isn't needed any more when no page is
-- open.
-- arguments: additional arguments, such as "--no-sandbox" if the program is in a sandbox that doesn't let it create its own.
--: Options = { event_loop = results.EventLoop, program = commands.Program, data_folder = path_capabilities.PathCapability, png_decoder = png_decoders.PngDecoder, arguments = Optional(List(String)) }

local ARGUMENTS = { "--headless", "--remote-debugging-pipe", "--disable-gpu", "--no-first-run", "--no-default-browser-check", "--disable-background-networking", "--disable-component-update",
	"--disable-sync", "--disable-default-apps", "--disable-extensions", "--disable-breakpad", "--password-store=basic", "--mute-audio", "--hide-scrollbars", "--disable-smooth-scrolling", "--no-pings",
	-- Nothing listens on port 9, "discard". "<-loopback>": use the proxy for this computer as well.
	"--proxy-server=127.0.0.1:9", "--proxy-bypass-list=<-loopback>", "--host-resolver-rules=MAP * ~NOTFOUND", "--webrtc-ip-handling-policy=disable_non_proxied_udp" }
--: is(ARGUMENTS, List(String))
-- MAX_OPEN_MS: how long the first image may take. MAX_FRAME_PIXELS: larger images are rejected.
local MAX_OPEN_MS, MAX_FRAME_PIXELS = 30000, 2 ^ 26
-- Chromium doesn't always report the last of several changes, so each reported change is followed by another screenshot after this time
-- (ms).
local LAST_FRAME_DELAY_MS = 150

-- ARIA roles by Chromium's name, where that differs. false: the node is replaced by its children.
local ARIA_ROLES = { StaticText = "text", RootWebArea = "document", ListMarker = "text", DescriptionListTerm = "term", DescriptionListDetail = "definition", DescriptionList = "list", InlineTextBox = false, LineBreak = false, none = false,
	generic = false, LabelText = false, image = "image" }
--: is(ARIA_ROLES, Map(String, OneOf(String, Boolean)))

local function ignore_response() end --: is(ignore_response, json_pipe.EngineResponseCallback)

function M.create_engine(options)
	--: is(options, Options)
	--: returns(web_engine.WebEngine)
	local event_loop = options.event_loop
	local opened_count = 0

	local function open_page(source, callbacks, on_opened)
		--: is(source, web_engine.EngineSource)
		--: is(callbacks, web_engine.EngineCallbacks)
		--: is(on_opened, results.ResultCallback(web_engine.EngineView))
		--: returns(results.Operation)
		opened_count = opened_count + 1
		local viewport, session_id, execution_context_id, main_frame_id, node_ids = source.viewport, nil, nil, nil, weak_map()
		--: is(session_id, Optional(String)); is(execution_context_id, Optional(Number)); is(main_frame_id, Optional(String)); is(node_ids, Map(web_engine.AccessibilityNode, Number))
		local pipe, control = nil, nil
		--: is(pipe, Optional(json_pipe.JsonPipe)); is(control, Optional(engine_control.EngineControl))
		-- has_changed_since: the page has changed while a screenshot was pending, so another one is needed.
		local is_screenshot_pending, has_changed_since, pressed_buttons, last_screencast_data = false, false, 0, nil --: is(last_screencast_data, Optional(String))

		local function send_engine_request(method, params, callback)
			--: is(method, String)
			--: is(params, json_pipe.Fields)
			--: is(callback, json_pipe.EngineResponseCallback)
			--: returns()
			local current_pipe = pipe
			if current_pipe and session_id then current_pipe.send_engine_request(method, params, { sessionId = session_id }, callback) end
		end
		local function send_command(method, params)
			--: is(method, String)
			--: is(params, json_pipe.Fields)
			--: returns()
			send_engine_request(method, params, ignore_response)
		end

		local function apply_viewport()
			send_command("Emulation.setDeviceMetricsOverride", { width = viewport.width, height = viewport.height, deviceScaleFactor = viewport.device_pixel_ratio, mobile = false })
			send_command("Emulation.setEmulatedMedia", { features = create_list({ create_object({ name = "prefers-color-scheme", value = viewport.is_dark and "dark" or "light" }) }) })
		end
		local function handle_frame_data(base64_data)
			--: is(base64_data, Optional(String))
			--: returns()
			local decoded_frame = base64_data and options.png_decoder.decode(hash.bytes_from_base64(base64_data), MAX_FRAME_PIXELS)
			if decoded_frame and control then control.handle_frame(decoded_frame) end
		end
		local function take_screenshot()
			if is_screenshot_pending then
				has_changed_since = true
				return
			end
			is_screenshot_pending, has_changed_since = true, false
			send_engine_request("Page.captureScreenshot", { format = "png", optimizeForSpeed = true }, function(response)
				is_screenshot_pending = false
				handle_frame_data(find_nested_text(response, "data"))
				if has_changed_since then take_screenshot() end
			end)
		end

		local function take_last_screenshot() take_screenshot() end

		local function fulfill_request(request_id, status_code, media_type, content, policy)
			--: is(request_id, String); is(status_code, Number); is(media_type, String); is(content, String); is(policy, String)
			--: returns()
			send_command("Fetch.fulfillRequest", { requestId = request_id, responseCode = status_code, body = hash.base64_from_bytes(content), responseHeaders = create_list({ create_object({ name = "Content-Type", value = media_type }),
				create_object({ name = "Content-Security-Policy", value = policy }), create_object({ name = "Access-Control-Allow-Origin", value = "*" }), create_object({ name = "X-Content-Type-Options", value = "nosniff" }) }) })
		end
		local is_page_sent = false
		local function handle_paused_request(params)
			--: is(params, Optional(json.Json))
			--: returns()
			local request_id, url = find_nested_text(params, "requestId"), find_nested_text(params, "request", "url")
			if not request_id or not url then return end
			local policy = engine_control.get_content_security_policy(source.runs_scripts)
			if url == engine_control.PAGE_URL and not is_page_sent then
				is_page_sent = true
				return fulfill_request(request_id, 200, "text/html; charset=utf-8", source.html, policy)
			end
			local known_request_id, is_page_navigation = request_id, find_nested_text(params, "resourceType") == "Document"
			local function respond(content, media_type)
				if content then fulfill_request(known_request_id, 200, media_type, content, policy) else send_command("Fetch.failRequest", { requestId = known_request_id, errorReason = "Aborted" }) end
			end
			--: is(respond, engine_control.Respond)
			-- Chromium requests the favicon itself, not the page.
			local current_control = control
			if not current_control or url == engine_control.PAGE_ORIGIN .. "/favicon.ico" or find_nested_text(params, "request", "method") ~= "GET" then return respond(nil, "") end
			current_control.handle_request({ url = url .. (is_page_navigation and find_nested_text(params, "request", "urlFragment") or ""), is_page_navigation = is_page_navigation, respond = respond })
		end

		local function handle_document_parsed()
			local known_frame_id = main_frame_id
			if execution_context_id or not known_frame_id then return end
			send_engine_request("Page.createIsolatedWorld", { frameId = known_frame_id, worldName = "ours" }, function(response)
				execution_context_id = find_nested_number(response, "executionContextId")
				if control then control.handle_document_parsed() end
				send_command("Page.startScreencast", { format = "png" })
			end)
		end

		local function handle_message(message)
			--: is(message, json.Json)
			--: returns()
			local method, params = find_nested_text(message, "method"), json_pipe.find_nested_value(message, "params")
			if method == "Page.screencastFrame" then
				-- Screencast frames are always in logical pixels, so other screens need a screenshot. A screenshot can cause another,
				-- identical frame.
				local base64_data = find_nested_text(params, "data")
				if base64_data ~= last_screencast_data then
					last_screencast_data = base64_data
					if viewport.device_pixel_ratio == 1 then handle_frame_data(base64_data) else take_screenshot() end
					event_loop.schedule(take_last_screenshot, event_loop.now_ms() + LAST_FRAME_DELAY_MS)
				end
				send_command("Page.screencastFrameAck", { sessionId = find_nested_number(params, "sessionId") or 0 })
			elseif method == "Fetch.requestPaused" then handle_paused_request(params)
			elseif method == "Page.frameNavigated" then
				if find_nested_text(params, "frame", "url") == engine_control.PAGE_URL and not find_nested_text(params, "frame", "parentId") then main_frame_id = find_nested_text(params, "frame", "id") end
			elseif method == "Page.domContentEventFired" then handle_document_parsed()
			elseif method == "Page.windowOpen" then
				local url = find_nested_text(params, "url")
				if url and control then control.handle_request({ url = url, is_page_navigation = true, respond = function() end }) end
			elseif method == "Inspector.targetCrashed" and control then
				control.handle_exit("the page crashed")
				if pipe then pipe.stop() end
			end
		end

		local function get_modifier_bits(is_alt_pressed, is_ctrl_pressed, is_shift_pressed)
			--: is(is_alt_pressed, Boolean); is(is_ctrl_pressed, Boolean); is(is_shift_pressed, Boolean)
			--: returns(Number)
			return (is_alt_pressed and 1 or 0) + (is_ctrl_pressed and 2 or 0) + (is_shift_pressed and 8 or 0)
		end
		local function call_on_node(node, function_text, on_handled)
			--: is(node, web_engine.AccessibilityNode)
			--: is(function_text, String)
			--: is(on_handled, engine_control.OnHandled)
			--: returns()
			local node_id = node_ids[node]
			if not node_id or not execution_context_id then return on_handled() end
			send_engine_request("DOM.resolveNode", { backendNodeId = node_id, executionContextId = execution_context_id }, function(response)
				local object_id = find_nested_text(response, "object", "objectId")
				if not object_id then return on_handled() end
				send_engine_request("Runtime.callFunctionOn", { objectId = object_id, functionDeclaration = function_text, userGesture = true }, function() on_handled() end)
			end)
		end

		-- Returns the rectangles by the backend ID of the node.
		local function parse_rectangles(snapshot)
			--: is(snapshot, Optional(json.Json))
			--: returns(Map(Number, web_engine.ElementRectangle))
			local rectangles, document_snapshot = {}, json_pipe.list_nested_items(snapshot, "documents")[1]
			--: is(rectangles, Map(Number, web_engine.ElementRectangle))
			local node_ids_by_index, node_indexes, bounds_list = json_pipe.list_nested_items(document_snapshot, "nodes", "backendNodeId"), json_pipe.list_nested_items(document_snapshot, "layout", "nodeIndex"), json_pipe.list_nested_items(document_snapshot, "layout", "bounds")
			local left, top = find_nested_number(document_snapshot, "scrollOffsetX") or 0, find_nested_number(document_snapshot, "scrollOffsetY") or 0
			for i, node_index in ipairs(node_indexes) do
				local node_id, node_bounds = type(node_index) == "number" and node_ids_by_index[node_index + 1], json_pipe.list_nested_items(bounds_list[i])
				if type(node_id) == "number" then
					local x, y, width, height = node_bounds[1], node_bounds[2], node_bounds[3], node_bounds[4]
					if type(x) == "number" and type(y) == "number" and type(width) == "number" and type(height) == "number" and width > 0 and height > 0 then
						rectangles[node_id] = { x = x / viewport.device_pixel_ratio - left, y = y / viewport.device_pixel_ratio - top, width = width / viewport.device_pixel_ratio, height = height / viewport.device_pixel_ratio }
					end
				end
			end
			return rectangles
		end

		local function parse_accessibility_tree(response, rectangles)
			--: is(response, Optional(json.Json))
			--: is(rectangles, Map(Number, web_engine.ElementRectangle))
			--: returns(Optional(web_engine.AccessibilityNode))
			local json_nodes_by_id, json_root = {}, nil
			--: is(json_nodes_by_id, Map(String, json.Json)); is(json_root, Optional(json.Json))
			for _, json_node in ipairs(json_pipe.list_nested_items(response, "nodes")) do
				local node_id = find_nested_text(json_node, "nodeId")
				if node_id then json_nodes_by_id[node_id] = json_node end
				if not json_root then json_root = json_node end
			end
			if not json_root then return nil end
			local function add_node(json_node, parent_children)
				--: is(json_node, json.Json)
				--: is(parent_children, List(web_engine.AccessibilityNode))
				--: returns()
				local chromium_role = find_nested_text(json_node, "role", "value") or "none"
				local role, children = ARIA_ROLES[chromium_role], parent_children
				if role == nil then role = chromium_role:find("^%u") and "group" or chromium_role end
				if json_pipe.find_nested_value(json_node, "ignored") ~= true and type(role) == "string" then
					local level, is_focused = nil, false
					--: is(level, Optional(Number))
					for _, property in ipairs(json_pipe.list_nested_items(json_node, "properties")) do
						local name = find_nested_text(property, "name")
						if name == "level" then level = find_nested_number(property, "value", "value")
						elseif name == "focused" then is_focused = json_pipe.find_nested_value(property, "value", "value") == true end
					end
					local value, node_id = json_pipe.find_nested_value(json_node, "value", "value"), find_nested_number(json_node, "backendDOMNodeId")
					local accessibility_node = { role = role, name = find_nested_text(json_node, "name", "value") or "", value = type(value) == "string" and value or type(value) == "number" and tostring(value) or nil, level = level,
						is_focused = is_focused, rectangle = node_id and rectangles[node_id], children = {} }
					--: is(accessibility_node, web_engine.AccessibilityNode)
					if node_id then node_ids[accessibility_node] = node_id end
					parent_children[#parent_children + 1], children = accessibility_node, accessibility_node.children
					if role == "text" then return end
				end
				for _, child_id in ipairs(json_pipe.list_nested_items(json_node, "childIds")) do
					local json_child = type(child_id) == "string" and json_nodes_by_id[child_id]
					if json_child then add_node(json_child, children) end
				end
			end
			local root_nodes = {} --: is(root_nodes, List(web_engine.AccessibilityNode))
			add_node(json_root, root_nodes)
			return root_nodes[1]
		end

		local MOUSE_EVENT_TYPES = { down = "mousePressed", up = "mouseReleased", move = "mouseMoved", leave = "mouseMoved", wheel = "mouseWheel" } --: is(MOUSE_EVENT_TYPES, Map(String, String))
		local BUTTON_BITS = { left = 1, right = 2, middle = 4 } --: is(BUTTON_BITS, Map(String, Number))
		local new_control = engine_control.create_control({ event_loop = event_loop, source = source, callbacks = callbacks, commands = {
			evaluate = function(script, on_result)
				if not execution_context_id then return on_result(nil) end
				send_engine_request("Runtime.evaluate", { expression = script, contextId = execution_context_id, returnByValue = true, userGesture = true }, function(response) on_result(find_nested_text(response, "result", "value")) end)
			end,
			resize = function(new_viewport)
				viewport = new_viewport
				apply_viewport()
				take_screenshot()
			end,
			send_pointer_input = function(pointer_input, on_handled)
				local button_bit = BUTTON_BITS[pointer_input.button] or 0
				if pointer_input.pointer_action == "down" then pressed_buttons = button_bit elseif pointer_input.pointer_action == "up" then pressed_buttons = 0 end
				local has_left = pointer_input.pointer_action == "leave"
				send_engine_request("Input.dispatchMouseEvent", { type = MOUSE_EVENT_TYPES[pointer_input.pointer_action] or "mouseMoved", x = has_left and -1 or pointer_input.x, y = has_left and -1 or pointer_input.y, button = pointer_input.button, buttons = pressed_buttons,
					clickCount = pointer_input.press_count, deltaX = pointer_input.scroll_x, deltaY = pointer_input.scroll_y, modifiers = get_modifier_bits(pointer_input.is_alt_pressed, pointer_input.is_ctrl_pressed, pointer_input.is_shift_pressed) }, function() on_handled() end)
			end,
			send_key_input = function(key_input, on_handled)
				local engine_key = engine_control.get_engine_key(key_input)
				local fields = { key = engine_key.dom_key, code = engine_key.dom_code, windowsVirtualKeyCode = engine_key.windows_key_code, modifiers = get_modifier_bits(key_input.is_alt_pressed, key_input.is_ctrl_pressed, key_input.is_shift_pressed), type = engine_key.text and "keyDown" or "rawKeyDown" } --: is(fields, json_pipe.Fields)
				if engine_key.text then fields.text = engine_key.text end
				send_command("Input.dispatchKeyEvent", fields)
				send_engine_request("Input.dispatchKeyEvent", { key = engine_key.dom_key, code = engine_key.dom_code, windowsVirtualKeyCode = engine_key.windows_key_code, modifiers = get_modifier_bits(key_input.is_alt_pressed, key_input.is_ctrl_pressed, key_input.is_shift_pressed), type = "keyUp" }, function() on_handled() end)
			end,
			insert_text = function(inserted_text, on_handled) send_engine_request("Input.insertText", { text = inserted_text }, function() on_handled() end) end,
			read_accessibility_tree = function(callback)
				send_engine_request("DOMSnapshot.captureSnapshot", { computedStyles = create_list({}) }, function(snapshot)
					send_engine_request("Accessibility.getFullAXTree", {}, function(response)
						local root_node = parse_accessibility_tree(response, parse_rectangles(snapshot))
						if root_node then callback(results.success(root_node)) else callback(results.failed("the page didn't answer")) end
					end)
				end)
			end,
			activate = function(node, on_handled) call_on_node(node, engine_control.ACTIVATE_FUNCTION, on_handled) end,
			scroll_into_view = function(node, on_handled) call_on_node(node, engine_control.SCROLL_INTO_VIEW_FUNCTION, on_handled) end,
			stop = function() if pipe then pipe.stop() end end } }, on_opened)
		control = new_control

		local profile_folder = options.data_folder.path .. "/chromium-" .. opened_count
		local arguments = { "--user-data-dir=" .. profile_folder } --: is(arguments, List(String))
		for _, argument in ipairs(ARGUMENTS) do arguments[#arguments + 1] = argument end
		for _, argument in ipairs(options.arguments or {}) do arguments[#arguments + 1] = argument end
		arguments[#arguments + 1] = "about:blank"
		local started_pipe, error_message = json_pipe.start_engine_process({ program = options.program, data_folder = options.data_folder, environment = { "HOME=" .. profile_folder, "XDG_CONFIG_HOME=" .. profile_folder, "XDG_CACHE_HOME=" .. profile_folder, "XDG_RUNTIME_DIR=" .. profile_folder, "DBUS_SESSION_BUS_ADDRESS=disabled:" } },
			arguments, { on_engine_message = handle_message, on_ended = function(reason)
				event_loop.schedule(take_last_screenshot, nil)
				new_control.handle_exit("Chromium " .. reason)
			end })
		if not started_pipe then return results.deliver_later(event_loop, on_opened, results.failed(error_message or "Chromium can't be started")) end
		local known_pipe = started_pipe
		pipe = known_pipe
		event_loop.schedule(function()
			if new_control.has_view() or new_control.is_closed() then return end
			new_control.handle_exit("Chromium didn't draw the page")
			known_pipe.stop()
		end, event_loop.now_ms() + MAX_OPEN_MS)

		local function fail(reason)
			--: is(reason, Optional(String))
			--: returns()
			new_control.handle_exit("Chromium lacks a required feature: " .. (reason or ""))
			known_pipe.stop()
		end
		known_pipe.send_engine_request("Browser.setDownloadBehavior", { behavior = "deny" }, {}, ignore_response)
		known_pipe.send_engine_request("Target.createTarget", { url = "about:blank" }, {}, function(target_response, target_error)
			local target_id = find_nested_text(target_response, "targetId")
			if not target_id then return fail(target_error) end
			known_pipe.send_engine_request("Target.attachToTarget", { targetId = target_id, flatten = true }, {}, function(session_response, session_error)
				session_id = find_nested_text(session_response, "sessionId")
				if not session_id then return fail(session_error) end
				-- Security and appearance depend on each of these commands, so the page isn't shown if one fails.
				local pending_count = 5
				local function on_step_done(response, reason)
					if not response then return fail(reason) end
					pending_count = pending_count - 1
					if pending_count == 0 then
						send_command("Page.navigate", { url = engine_control.PAGE_URL })
					end
				end
				--: is(on_step_done, json_pipe.EngineResponseCallback)
				send_engine_request("Page.enable", {}, on_step_done)
				send_engine_request("Fetch.enable", { patterns = create_list({ create_object({ urlPattern = "*" }) }) }, on_step_done)
				send_engine_request("Emulation.setScriptExecutionDisabled", { value = not source.runs_scripts }, on_step_done)
				send_engine_request("Page.setFontSizes", { fontSizes = create_object({ standard = source.font_size_px, fixed = math.floor(source.font_size_px * 13 / 16 + 0.5) }) }, on_step_done)
				send_engine_request("Page.setInterceptFileChooserDialog", { enabled = true }, on_step_done)
				send_command("Emulation.setFocusEmulationEnabled", { enabled = true })
				apply_viewport()
			end)
		end)
		return { cancel = new_control.cancel }
	end

	return { name = "Chromium", open_page = open_page }
end

return M
