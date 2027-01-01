-- Implements pages.web_engine with the MiniBrowser of WPE WebKit in Playwright's build, the only build that can be controlled from outside.
-- It's headless, draws without a graphics card, and is controlled through the protocol of its inspector, which its protocol.json describes.
-- Tested with the WebKit of Playwright 1.60.
--
-- Three layers keep it off the network: the page's content security policy, interception of each request, and an unreachable proxy for
-- everything else, such as dns-prefetch and preconnect, which bypass the first two. In a sandbox (commands.process_runner), the program
-- has no network at all. That's the only layer that doesn't depend on WebKit being correct.
-- Drawing needs Mesa, also without a graphics card. On NixOS, a sandbox has to allow reading /run/opengl-driver.
local json_pipe = require("pages.json_pipe")
local commands = require("commands.process_runner")
local web_engine = require("pages.web_engine")
local hash = require("web.hash")
local json = require("web.json")
local png_decoders = require("draw.png_decoder")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local engine_control = require("pages.engine_control")

local find_nested_number, create_object, find_nested_text = json_pipe.find_nested_number, json_pipe.create_object, json_pipe.find_nested_text

local M = {}

-- build_folder: the folder with Playwright's build, minibrowser-wpe. program: bin/MiniBrowser in it.
-- data_folder: a folder only for this that the program can write to. Its content isn't needed any more when no page is open.
--: Options = { event_loop = results.EventLoop, build_folder = String, program = commands.Program, data_folder = path_capabilities.PathCapability, png_decoder = png_decoders.PngDecoder, arguments = Optional(List(String)) }
--: DomNode = { dom_node_id = Number, node_type = Number, node_value = String, children = List(DomNode) }
-- exists: whether WebKit has an accessibility object for the element. If not, the other properties have default values.
--: AccessibilityProperties = { role = String, name = String, exists = Boolean, is_hidden = Boolean, level = Optional(Number), is_focused = Boolean }
--: ElementState = { rectangle = Optional(web_engine.ElementRectangle), field_value = Optional(String) }

-- MAX_OPEN_MS: how long the first image may take. MAX_FRAME_PIXELS: larger images are rejected.
local MAX_OPEN_MS, MAX_FRAME_PIXELS = 30000, 2 ^ 26
-- WebKit doesn't always report the last of several changes, so each reported change is followed by another screenshot after this time (ms).
local LAST_FRAME_DELAY_MS = 150
local ELEMENT_NODE, TEXT_NODE = 1, 3
-- Returns [x, y, width, height, field value or null] for each element in document order.
local ELEMENT_STATES_SCRIPT = [==[JSON.stringify([...Element.prototype.querySelectorAll.call(document.documentElement, "*")].map((element) => {
	const rectangle = Element.prototype.getBoundingClientRect.call(element)
	const value = element instanceof HTMLInputElement && element.type !== "password" || element instanceof HTMLTextAreaElement || element instanceof HTMLSelectElement ? element.value : null
	return [rectangle.x, rectangle.y, rectangle.width, rectangle.height, value]
}))]==]

local function ignore_response() end --: is(ignore_response, json_pipe.EngineResponseCallback)

-- Adds a style sheet with this font size. The protocol can't set WebKit's default font size. This rule has the lowest specificity, so the
-- effect is the same, except for `font-size: medium` and form fields. It comes after the doctype, because the page would otherwise be in
-- quirks mode.
local function add_font_size(html, font_size_px)
	--: is(html, String)
	--: is(font_size_px, Number)
	--: returns(String)
	local insert_position = html:match("^\239\187\191()") or 1
	while true do
		local next_position = html:match("^%s+()", insert_position) or html:match("^<!%-%-.-%-%->()", insert_position)
		if not next_position then break end
		insert_position = next_position
	end
	insert_position = html:match("^<![Dd][Oo][Cc][Tt][Yy][Pp][Ee][^>]*>()", insert_position) or insert_position
	return html:sub(1, insert_position - 1) .. ("<style>:where(html){font-size:%gpx}</style>"):format(font_size_px) .. html:sub(insert_position)
end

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
		local viewport, page_proxy_id, target_id, main_frame_id, node_ids, execution_context_ids = source.viewport, nil, nil, nil, weak_map(), {}
		--: is(page_proxy_id, Optional(String)); is(target_id, Optional(String)); is(main_frame_id, Optional(String)); is(node_ids, Map(web_engine.AccessibilityNode, Number)); is(execution_context_ids, Map(String, Number))
		local pipe, control = nil, nil
		--: is(pipe, Optional(json_pipe.JsonPipe)); is(control, Optional(engine_control.EngineControl))
		local is_screenshot_pending, has_changed_since, is_document_parsed, pressed_buttons, screencast_generation = false, false, false, 0, 0
		-- Commands for the page itself are wrapped in a message to its process, and have IDs of their own.
		local pending_callbacks, request_count, is_document_request = {}, 0, {}
		--: is(pending_callbacks, Map(Number, json_pipe.EngineResponseCallback)); is(is_document_request, Map(String, Boolean))

		-- For commands about the page that the browser process handles.
		local function send_browser_request(method, params, callback)
			--: is(method, String)
			--: is(params, json_pipe.Fields)
			--: is(callback, json_pipe.EngineResponseCallback)
			--: returns()
			local current_pipe = pipe
			if current_pipe and page_proxy_id then current_pipe.send_engine_request(method, params, { pageProxyId = page_proxy_id }, callback) end
		end
		local function send_page_request(method, params, callback, receiving_target_id)
			--: is(method, String)
			--: is(params, json_pipe.Fields)
			--: is(callback, json_pipe.EngineResponseCallback)
			--: is(receiving_target_id, Optional(String))
			--: returns()
			local known_target_id = receiving_target_id or target_id
			if not known_target_id then return end
			request_count = request_count + 1
			local request_id = request_count
			pending_callbacks[request_id] = callback
			send_browser_request("Target.sendMessageToTarget", { targetId = known_target_id, message = json.serialize(create_object({ id = request_id, method = method, params = create_object(params) })) }, function(response, error_message)
				if response or not pending_callbacks[request_id] then return end
				pending_callbacks[request_id] = nil
				callback(nil, error_message)
			end)
		end

		local function apply_viewport()
			send_browser_request("Emulation.setDeviceMetricsOverride", { width = viewport.width, height = viewport.height, fixedLayout = false, deviceScaleFactor = viewport.device_pixel_ratio }, ignore_response)
			send_page_request("Page.overrideUserPreference", { name = "PrefersColorScheme", value = viewport.is_dark and "Dark" or "Light" }, ignore_response)
		end
		-- WebKit's screencast frames are JPEG, so they only serve as a sign that the page has changed.
		local function take_screenshot()
			if is_screenshot_pending then
				has_changed_since = true
				return
			end
			local current_pipe = pipe
			if not current_pipe or not page_proxy_id then return end
			is_screenshot_pending, has_changed_since = true, false
			current_pipe.send_engine_request("Playwright.takePageScreenshot", { pageProxyId = page_proxy_id, x = 0, y = 0, width = viewport.width, height = viewport.height }, {}, function(response)
				is_screenshot_pending = false
				local base64_position = (find_nested_text(response, "dataURL") or ""):match("^data:image/png;base64,()")
				local data_url = find_nested_text(response, "dataURL")
				local decoded_frame = base64_position and data_url and options.png_decoder.decode(hash.bytes_from_base64(data_url:sub(base64_position)), MAX_FRAME_PIXELS)
				if decoded_frame and control then control.handle_frame(decoded_frame) end
				if has_changed_since then take_screenshot() end
			end)
		end

		-- Children that DOM.setChildNodes has reported instead of the response.
		local child_nodes_by_parent_id = {} --: is(child_nodes_by_parent_id, Map(Number, List(json.Json)))
		local function take_last_screenshot() take_screenshot() end
		local is_page_sent = false
		local function handle_intercepted_request(params, source_target_id)
			--: is(params, Optional(json.Json))
			--: is(source_target_id, String)
			--: returns()
			local request_id, url, current_control = find_nested_text(params, "requestId"), find_nested_text(params, "request", "url"), control
			if not request_id or not url or not current_control then return end
			local known_request_id, policy = request_id, engine_control.get_content_security_policy(source.runs_scripts)
			local function fulfill_request(content, media_type)
				--: is(content, String); is(media_type, String)
				--: returns()
				send_page_request("Network.interceptRequestWithResponse", { requestId = known_request_id, status = 200, statusText = "OK", mimeType = media_type:match("^[^;%s]*") or media_type, base64Encoded = true, content = hash.base64_from_bytes(content),
					headers = create_object({ ["Content-Type"] = media_type, ["Content-Security-Policy"] = policy, ["Access-Control-Allow-Origin"] = "*", ["X-Content-Type-Options"] = "nosniff" }) }, ignore_response, source_target_id)
			end
			if url == engine_control.PAGE_URL and not is_page_sent then
				is_page_sent = true
				return fulfill_request(add_font_size(source.html, source.font_size_px), "text/html; charset=utf-8")
			end
			local function respond(content, media_type)
				if content then fulfill_request(content, media_type) else send_page_request("Network.interceptRequestWithError", { requestId = known_request_id, errorType = "General" }, ignore_response, source_target_id) end
			end
			--: is(respond, engine_control.Respond)
			if find_nested_text(params, "request", "method") ~= "GET" then return respond(nil, "") end
			current_control.handle_request({ url = url, is_page_navigation = is_document_request[known_request_id] == true, respond = respond })
		end

		-- Sets up a process of the page, before it's allowed to run.
		local function prepare_target(new_target_id, on_prepared)
			--: is(new_target_id, String)
			--: is(on_prepared, Function({}, {}))
			--: returns()
			local pending_count = 4
			local function on_step_done(response, error_message)
				if not response then
					if control then control.handle_exit("WebKit lacks a required feature: " .. (error_message or "")) end
					if pipe then pipe.stop() end
					return
				end
				pending_count = pending_count - 1
				if pending_count == 0 then on_prepared() end
			end
			--: is(on_step_done, json_pipe.EngineResponseCallback)
			send_page_request("Page.enable", {}, on_step_done, new_target_id)
			send_page_request("Network.enable", {}, on_step_done, new_target_id)
			send_page_request("Network.setInterceptionEnabled", { enabled = true }, on_step_done, new_target_id)
			send_page_request("Network.addInterception", { url = ".*", stage = "request", isRegex = true }, on_step_done, new_target_id)
		end

		local function handle_page_message(message, source_target_id)
			--: is(message, json.Json)
			--: is(source_target_id, String)
			--: returns()
			local request_id, method, params = find_nested_number(message, "id"), find_nested_text(message, "method"), json_pipe.find_nested_value(message, "params")
			if request_id then
				local callback = pending_callbacks[request_id]
				pending_callbacks[request_id] = nil
				local error_message = find_nested_text(message, "error", "message")
				if callback then if error_message then callback(nil, error_message) else callback(json_pipe.find_nested_value(message, "result") or create_object({})) end end
			elseif method == "Network.requestWillBeSent" then
				local network_request_id = find_nested_text(params, "requestId")
				if network_request_id then is_document_request[network_request_id] = find_nested_text(params, "type") == "Document" end
			elseif method == "Network.requestIntercepted" then handle_intercepted_request(params, source_target_id)
			elseif method == "Runtime.executionContextCreated" then
				local frame_id, execution_context_id = find_nested_text(params, "context", "frameId"), find_nested_number(params, "context", "id")
				if frame_id and execution_context_id and find_nested_text(params, "context", "name") == "ours" then execution_context_ids[frame_id] = execution_context_id end
			elseif method == "DOM.setChildNodes" then
				local parent_id = find_nested_number(params, "parentId")
				if parent_id then child_nodes_by_parent_id[parent_id] = json_pipe.list_nested_items(params, "nodes") end
			elseif method == "Page.frameNavigated" then
				if find_nested_text(params, "frame", "url") == engine_control.PAGE_URL and not find_nested_text(params, "frame", "parentId") then main_frame_id = find_nested_text(params, "frame", "id") end
			elseif method == "Page.domContentEventFired" then
				if is_document_parsed or not main_frame_id or find_nested_text(params, "frameId") ~= main_frame_id then return end
				is_document_parsed = true
				if control then control.handle_document_parsed() end
				send_browser_request("Screencast.startScreencast", { width = viewport.width, height = viewport.height, toolbarHeight = 0, quality = 1 }, function(response) screencast_generation = find_nested_number(response, "generation") or 0 end)
			end
		end

		local start_page = function() end
		local function handle_message(message)
			--: is(message, json.Json)
			--: returns()
			local method, params, message_proxy_id = find_nested_text(message, "method"), json_pipe.find_nested_value(message, "params"), find_nested_text(message, "pageProxyId")
			if method == "Target.dispatchMessageFromTarget" then
				local page_message = json.parse(find_nested_text(params, "message") or "", 600)
				if page_message and message_proxy_id == page_proxy_id then handle_page_message(page_message, find_nested_text(params, "targetId") or "") end
			elseif method == "Screencast.screencastFrame" then
				send_browser_request("Screencast.screencastFrameAck", { generation = screencast_generation }, ignore_response)
				if not is_document_parsed then return end
				take_screenshot()
				event_loop.schedule(take_last_screenshot, event_loop.now_ms() + LAST_FRAME_DELAY_MS)
			elseif method == "Target.targetCreated" then
				local created_target_id = find_nested_text(params, "targetInfo", "targetId")
				if not created_target_id or not message_proxy_id then return end
				local known_target_id = created_target_id
				local function resume_target()
					if pipe then pipe.send_engine_request("Target.resume", { targetId = known_target_id }, { pageProxyId = message_proxy_id }, ignore_response) end
				end
				if page_proxy_id and message_proxy_id ~= page_proxy_id then
					-- A new window, which the policy already forbids. WebKit hangs if it's closed immediately.
					resume_target()
					return event_loop.schedule(function() if pipe then pipe.send_engine_request("Playwright.closePage", { pageProxyId = message_proxy_id }, {}, ignore_response) end end, event_loop.now_ms() + 500)
				end
				-- WebKit starts another process for a navigation, which needs the same setup.
				if json_pipe.find_nested_value(params, "targetInfo", "isProvisional") == true then return prepare_target(known_target_id, resume_target) end
				target_id, page_proxy_id = known_target_id, message_proxy_id
				start_page()
			elseif method == "Target.didCommitProvisionalTarget" then target_id = find_nested_text(params, "newTargetId")
			elseif method == "Target.targetDestroyed" and message_proxy_id == page_proxy_id and json_pipe.find_nested_value(params, "crashed") == true and control then
				control.handle_exit("the page crashed")
				if pipe then pipe.stop() end
			end
		end

		local function get_modifier_bits(is_alt_pressed, is_ctrl_pressed, is_shift_pressed)
			--: is(is_alt_pressed, Boolean); is(is_ctrl_pressed, Boolean); is(is_shift_pressed, Boolean)
			--: returns(Number)
			return (is_shift_pressed and 1 or 0) + (is_ctrl_pressed and 2 or 0) + (is_alt_pressed and 4 or 0)
		end
		local function call_on_node(node, function_text, on_handled)
			--: is(node, web_engine.AccessibilityNode)
			--: is(function_text, String)
			--: is(on_handled, engine_control.OnHandled)
			--: returns()
			local dom_node_id = node_ids[node]
			if not dom_node_id then return on_handled() end
			send_page_request("DOM.resolveNode", { nodeId = dom_node_id }, function(response)
				local object_id = find_nested_text(response, "object", "objectId")
				if not object_id then return on_handled() end
				send_page_request("Runtime.callFunctionOn", { objectId = object_id, functionDeclaration = function_text, emulateUserGesture = true }, function() on_handled() end)
			end)
		end
		local function evaluate(script, on_result)
			--: is(script, String)
			--: is(on_result, Function({ Optional(String) }, {}))
			--: returns()
			local execution_context_id = main_frame_id and execution_context_ids[main_frame_id]
			if not execution_context_id then return on_result(nil) end
			send_page_request("Runtime.evaluate", { expression = script, contextId = execution_context_id, returnByValue = true, emulateUserGesture = true }, function(response) on_result(find_nested_text(response, "result", "value")) end)
		end

		local function parse_dom_node(json_node)
			--: is(json_node, Optional(json.Json))
			--: returns(DomNode)
			local children = {} --: is(children, List(DomNode))
			local dom_node_id = find_nested_number(json_node, "nodeId") or 0
			local json_children = json_pipe.list_nested_items(json_node, "children")
			for _, json_child in ipairs(#json_children > 0 and json_children or child_nodes_by_parent_id[dom_node_id] or {}) do children[#children + 1] = parse_dom_node(json_child) end
			return { dom_node_id = dom_node_id, node_type = find_nested_number(json_node, "nodeType") or 0, node_value = find_nested_text(json_node, "nodeValue") or "", children = children }
		end

		local function parse_element_states(states_text)
			--: is(states_text, Optional(String))
			--: returns(List(ElementState))
			local element_states, json_states = {}, states_text and json.parse(states_text) or nil --: is(element_states, List(ElementState))
			for _, json_state in ipairs(json_pipe.list_nested_items(json_states)) do
				local element_state = { rectangle = nil, field_value = nil } --: is(element_state, ElementState)
				local state_values = json_pipe.list_nested_items(json_state)
				local x, y, width, height, field_value = state_values[1], state_values[2], state_values[3], state_values[4], state_values[5]
				if type(x) == "number" and type(y) == "number" and type(width) == "number" and type(height) == "number" and width > 0 and height > 0 then element_state.rectangle = { x = x, y = y, width = width, height = height } end
				if type(field_value) == "string" then element_state.field_value = field_value end
				element_states[#element_states + 1] = element_state
			end
			return element_states
		end

		local function request_accessibility_tree(root, document_name, element_states, callback)
			--: is(root, DomNode)
			--: is(document_name, String)
			--: is(element_states, List(ElementState))
			--: is(callback, results.ResultCallback(web_engine.AccessibilityNode))
			--: returns()
			local properties_by_node_id, elements, pending_count = {}, {}, 0
			--: is(properties_by_node_id, Map(Number, AccessibilityProperties)); is(elements, List(DomNode))
			local function collect_elements(node)
				--: is(node, DomNode)
				--: returns()
				for _, child in ipairs(node.children) do
					if child.node_type == ELEMENT_NODE then
						elements[#elements + 1] = child
						collect_elements(child)
					end
				end
			end
			collect_elements(root)
			-- If the numbers differ, the page has changed in between, and the states can't be assigned to elements.
			local states_by_node_id = {} --: is(states_by_node_id, Map(Number, ElementState))
			if #element_states == #elements then
				for i, element in ipairs(elements) do states_by_node_id[element.dom_node_id] = element_states[i] end
			end
			local function add_node(node, parent_children, inherited_rectangle)
				--: is(node, DomNode)
				--: is(parent_children, List(web_engine.AccessibilityNode))
				--: is(inherited_rectangle, Optional(web_engine.ElementRectangle))
				--: returns()
				local properties, element_state = properties_by_node_id[node.dom_node_id], states_by_node_id[node.dom_node_id]
				if properties and properties.is_hidden then return end
				local children, nearest_rectangle = parent_children, element_state and element_state.rectangle or inherited_rectangle
				local exists = properties and properties.exists or false
				if properties and exists and properties.role ~= "" and properties.role ~= "generic" and properties.role ~= "presentation" and properties.role ~= "none" then
					local accessibility_node = { role = properties.role, name = properties.name, value = element_state and element_state.field_value, level = properties.level, is_focused = properties.is_focused, rectangle = element_state and element_state.rectangle, children = {} } --: is(accessibility_node, web_engine.AccessibilityNode)
					node_ids[accessibility_node] = node.dom_node_id
					parent_children[#parent_children + 1], children = accessibility_node, accessibility_node.children
				end
				for _, child in ipairs(node.children) do
					if child.node_type == ELEMENT_NODE then add_node(child, children, nearest_rectangle)
					elseif child.node_type == TEXT_NODE and exists and child.node_value:find("%S") then
						local text_node = { role = "text", name = child.node_value:gsub("%s+", " "), value = nil, level = nil, is_focused = false, rectangle = nearest_rectangle, children = {} } --: is(text_node, web_engine.AccessibilityNode)
						node_ids[text_node] = child.dom_node_id
						children[#children + 1] = text_node
					end
				end
			end
			local function create_tree()
				local root_children = {} --: is(root_children, List(web_engine.AccessibilityNode))
				for _, root_child in ipairs(root.children) do if root_child.node_type == ELEMENT_NODE then add_node(root_child, root_children, nil) end end
				local document_node = { role = "document", name = document_name, value = nil, level = nil, is_focused = false, rectangle = { x = 0, y = 0, width = viewport.width, height = viewport.height }, children = root_children } --: is(document_node, web_engine.AccessibilityNode)
				callback(results.success(document_node))
			end
			pending_count = #elements
			if pending_count == 0 then return create_tree() end
			for _, element in ipairs(elements) do
				local dom_node_id = element.dom_node_id
				send_page_request("DOM.getAccessibilityPropertiesForNode", { nodeId = dom_node_id }, function(response)
					local json_properties = json_pipe.find_nested_value(response, "properties")
					properties_by_node_id[dom_node_id] = { role = find_nested_text(json_properties, "role") or "", name = find_nested_text(json_properties, "label") or "", exists = json_pipe.find_nested_value(json_properties, "exists") == true, is_hidden = json_pipe.find_nested_value(json_properties, "hidden") == true, level = find_nested_number(json_properties, "headingLevel"), is_focused = json_pipe.find_nested_value(json_properties, "focused") == true }
					pending_count = pending_count - 1
					if pending_count == 0 then create_tree() end
				end)
			end
		end

		local MOUSE_EVENT_TYPES = { down = "down", up = "up", move = "move", leave = "move" } --: is(MOUSE_EVENT_TYPES, Map(String, String))
		local BUTTON_BITS = { left = 1, right = 2, middle = 4 } --: is(BUTTON_BITS, Map(String, Number))
		local new_control = engine_control.create_control({ event_loop = event_loop, source = source, callbacks = callbacks, commands = {
			evaluate = evaluate,
			resize = function(new_viewport)
				viewport = new_viewport
				apply_viewport()
				take_screenshot()
			end,
			send_pointer_input = function(pointer_input, on_handled)
				local modifier_bits = get_modifier_bits(pointer_input.is_alt_pressed, pointer_input.is_ctrl_pressed, pointer_input.is_shift_pressed)
				if pointer_input.pointer_action == "wheel" then return send_browser_request("Input.dispatchWheelEvent", { x = pointer_input.x, y = pointer_input.y, deltaX = pointer_input.scroll_x, deltaY = pointer_input.scroll_y, modifiers = modifier_bits }, function() on_handled() end) end
				local button_bit = BUTTON_BITS[pointer_input.button] or 0
				if pointer_input.pointer_action == "down" then pressed_buttons = button_bit elseif pointer_input.pointer_action == "up" then pressed_buttons = 0 end
				local has_left = pointer_input.pointer_action == "leave"
				send_browser_request("Input.dispatchMouseEvent", { type = MOUSE_EVENT_TYPES[pointer_input.pointer_action] or "move", x = has_left and -1 or pointer_input.x, y = has_left and -1 or pointer_input.y, button = pointer_input.button, buttons = pressed_buttons, clickCount = pointer_input.press_count, modifiers = modifier_bits }, function() on_handled() end)
			end,
			send_key_input = function(key_input, on_handled)
				local engine_key, modifier_bits = engine_control.get_engine_key(key_input), get_modifier_bits(key_input.is_alt_pressed, key_input.is_ctrl_pressed, key_input.is_shift_pressed)
				local fields = { type = "keyDown", key = engine_key.dom_key, code = engine_key.dom_code, windowsVirtualKeyCode = engine_key.windows_key_code, modifiers = modifier_bits } --: is(fields, json_pipe.Fields)
				if engine_key.text then fields.text, fields.unmodifiedText = engine_key.text, engine_key.text end
				send_browser_request("Input.dispatchKeyEvent", fields, ignore_response)
				send_browser_request("Input.dispatchKeyEvent", { type = "keyUp", key = engine_key.dom_key, code = engine_key.dom_code, windowsVirtualKeyCode = engine_key.windows_key_code, modifiers = modifier_bits }, function() on_handled() end)
			end,
			insert_text = function(inserted_text, on_handled) send_page_request("Page.insertText", { text = inserted_text }, function() on_handled() end) end,
			read_accessibility_tree = function(callback)
				evaluate(ELEMENT_STATES_SCRIPT, function(states_text)
					local element_states = parse_element_states(states_text)
					child_nodes_by_parent_id = {}
					send_page_request("DOM.getDocument", {}, function(document_response)
						local html_node = nil --: is(html_node, Optional(json.Json))
						for _, json_child in ipairs(json_pipe.list_nested_items(document_response, "root", "children")) do if find_nested_number(json_child, "nodeType") == ELEMENT_NODE then html_node = json_child end end
						local html_node_id = find_nested_number(html_node, "nodeId")
						if not html_node_id then return callback(results.failed("the page didn't answer")) end
						local document_properties = nil --: is(document_properties, Optional(json.Json))
						send_page_request("DOM.getAccessibilityPropertiesForNode", { nodeId = find_nested_number(document_response, "root", "nodeId") or 0 }, function(properties_response) document_properties = json_pipe.find_nested_value(properties_response, "properties") end)
						send_page_request("DOM.requestChildNodes", { nodeId = html_node_id, depth = -1 }, function()
							request_accessibility_tree(parse_dom_node(html_node), find_nested_text(document_properties, "label") or "", element_states, callback)
						end)
					end)
				end)
			end,
			activate = function(node, on_handled) call_on_node(node, engine_control.ACTIVATE_FUNCTION, on_handled) end,
			scroll_into_view = function(node, on_handled) call_on_node(node, engine_control.SCROLL_INTO_VIEW_FUNCTION, on_handled) end,
			stop = function() if pipe then pipe.stop() end end } }, on_opened)
		control = new_control
		local profile_folder = options.data_folder.path .. "/webkit-" .. opened_count
		local arguments = { "--inspector-pipe", "--headless", "--no-startup-window" } --: is(arguments, List(String))
		for _, argument in ipairs(options.arguments or {}) do arguments[#arguments + 1] = argument end
		local started_pipe, error_message = json_pipe.start_engine_process({ program = options.program, data_folder = options.data_folder, environment = { "HOME=" .. profile_folder, "XDG_CONFIG_HOME=" .. profile_folder, "XDG_CACHE_HOME=" .. profile_folder, "XDG_DATA_HOME=" .. profile_folder, "XDG_RUNTIME_DIR=" .. profile_folder,
			"DBUS_SESSION_BUS_ADDRESS=disabled:", "LIBGL_ALWAYS_SOFTWARE=1",
			"WEBKIT_EXEC_PATH=" .. options.build_folder .. "/bin", "WEBKIT_INJECTED_BUNDLE_PATH=" .. options.build_folder .. "/lib", "WEBKIT_INSPECTOR_RESOURCES_PATH=" .. options.build_folder .. "/share", "LD_LIBRARY_PATH=" .. options.build_folder .. "/lib:" .. options.build_folder .. "/sys/lib" } }, arguments, { on_engine_message = handle_message, on_ended = function(reason)
				event_loop.schedule(take_last_screenshot, nil)
				new_control.handle_exit("WebKit " .. reason)
			end })
		if not started_pipe then return results.deliver_later(event_loop, on_opened, results.failed(error_message or "WebKit can't be started")) end
		local known_pipe = started_pipe
		pipe = known_pipe
		event_loop.schedule(function()
			if new_control.has_view() or new_control.is_closed() then return end
			new_control.handle_exit("WebKit didn't draw the page")
			known_pipe.stop()
		end, event_loop.now_ms() + MAX_OPEN_MS)

		-- Security and appearance depend on each of these commands, so the page isn't shown if one fails.
		local function require_success(on_success)
			--: is(on_success, Function({ json.Json }, {}))
			--: returns(json_pipe.EngineResponseCallback)
			return function(response, request_error)
				if response then return on_success(response) end
				new_control.handle_exit("WebKit lacks a required feature: " .. (request_error or ""))
				known_pipe.stop()
			end
		end
		start_page = function()
			local first_target_id, known_proxy_id = target_id, page_proxy_id
			if not first_target_id or not known_proxy_id then return end
			prepare_target(first_target_id, function()
				send_browser_request("Emulation.setJavaScriptEnabled", { enabled = source.runs_scripts }, require_success(function()
					send_page_request("Runtime.enable", {}, require_success(function()
						-- WebRTC resolves host names itself, bypassing the proxy, and WebKit has no content security policy for it.
						send_page_request("Page.setBootstrapScript", { source = "delete globalThis.RTCPeerConnection; delete globalThis.webkitRTCPeerConnection" }, require_success(function()
							send_page_request("Page.createUserWorld", { name = "ours" }, require_success(function()
								send_browser_request("Emulation.setActiveAndFocused", { active = true }, ignore_response)
								apply_viewport()
								send_browser_request("Target.resume", { targetId = first_target_id }, ignore_response)
								known_pipe.send_engine_request("Playwright.navigate", { url = engine_control.PAGE_URL, pageProxyId = known_proxy_id }, {}, require_success(function() end))
							end))
						end))
					end))
				end))
			end)
		end
		known_pipe.send_engine_request("Playwright.enable", {}, {}, require_success(function()
			-- Nothing listens on port 9, "discard".
			known_pipe.send_engine_request("Playwright.createContext", { proxyServer = "http://127.0.0.1:9" }, {}, require_success(function(context_response)
				known_pipe.send_engine_request("Playwright.setDownloadBehavior", { behavior = "deny", browserContextId = find_nested_text(context_response, "browserContextId") or "" }, {}, ignore_response)
				known_pipe.send_engine_request("Playwright.createPage", { browserContextId = find_nested_text(context_response, "browserContextId") or "" }, {}, require_success(function() end))
			end))
		end))
		return { cancel = new_control.cancel }
	end

	return { name = "WebKit", open_page = open_page }
end

return M
