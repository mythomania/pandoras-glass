-- WebKit as a pages.web_engine: the MiniBrowser of WPE WebKit as Playwright builds it, without a window, drawing without a graphics card.
-- Only that build can be steered from outside. Spoken with over its inspector's protocol, which its protocol.json describes. Tried with
-- WebKit of playwright 1.60.
--
--   webkit(options) -> an Engine. options: tools, place, folder: where that build is, minibrowser-wpe, program: bin/MiniBrowser in it, as
--   linux.commands opens it, png: draw.png_decoder.
--     place: a folder of its own to write to. What is left in it is of no use once no page is open. arguments: more for the program
--
-- What keeps it off the network, one behind the other: the policy that the page is sent with, each request being asked for here, and a
-- proxy where nobody listens for everything else, such as dns-prefetch and preconnect, which go past the first two. A program in a wall has
-- no network at all, which is the only one of these that doesn't rely on WebKit being right.
-- Its drawing needs Mesa, also without a graphics card: on NixOS a wall has to let it read /run/opengl-driver.
local asking = require("pages.json_pipe")
local commands = require("commands.process_runner")
local engine = require("pages.web_engine")
local hash = require("web.hash")
local json = require("web.json")
local pixel_images = require("draw.pixel_image")
local places = require("commands.path_capabilities")
local results = require("results")
local steering = require("pages.engine_control")

local number, object, text = asking.number, asking.object, asking.text

--: Png = { decode = Function({ String, Optional(Number) }, { Optional(pixel_images.PixelImage), Optional(String) }) }
--: Options = { tools = results.EventLoop, folder = String, program = commands.Program, place = places.PathCapability, png = Png, arguments = Optional(List(String)) }
--: Node = { id = Number, kind = Number, value = String, nodes = List(Node) }
-- What WebKit says of an element, and whether it did by now.
--: Said = { role = String, name = String, is_there = Boolean, is_hidden = Boolean, level = Optional(Number), is_focused = Boolean }
--: Placed = { box = Optional(engine.Box), value = Optional(String) }

local PATIENCE_MS, MOST_PIXELS = 30000, 2 ^ 26
-- The last of several changes isn't always told, so one more picture is taken this long after nothing changed any more (ms).
local SETTLED_MS = 150
local ELEMENT, TEXT = 1, 3
-- Where each element is, in the order of the page, and what is written in fields.
local PLACES = [==[JSON.stringify([...Element.prototype.querySelectorAll.call(document.documentElement, "*")].map((one) => {
	const box = Element.prototype.getBoundingClientRect.call(one)
	const value = one instanceof HTMLInputElement && one.type !== "password" || one instanceof HTMLTextAreaElement || one instanceof HTMLSelectElement ? one.value : null
	return [box.x, box.y, box.width, box.height, value]
}))]==]

local function nothing() end --: is(nothing, asking.Told)

-- WebKit's text size can't be set from outside. A rule that anything in the page goes before is the same but for \`font-size: medium\` and
-- fields. It stands behind the doctype, without which the page would be laid out as one of the nineties.
local function with_text_size(html, px)
	--: is(html, String)
	--: is(px, Number)
	--: returns(String)
	local at = html:match("^\239\187\191()") or 1
	while true do
		local after = html:match("^%s+()", at) or html:match("^<!%-%-.-%-%->()", at)
		if not after then break end
		at = after
	end
	at = html:match("^<![Dd][Oo][Cc][Tt][Yy][Pp][Ee][^>]*>()", at) or at
	return html:sub(1, at - 1) .. ("<style>:where(html){font-size:%gpx}</style>"):format(px) .. html:sub(at)
end

return function(options)
	--: is(options, Options)
	local tools = options.tools
	local count = 0

	local function open(source, hearing, told)
		--: is(source, engine.Source)
		--: is(hearing, engine.Hearing)
		--: is(told, results.ResultCallback(engine.View))
		--: returns(results.Operation)
		count = count + 1
		local size, proxy, target, frame, ids, contexts = source.size, nil, nil, nil, weak_map(), {}
		--: is(proxy, Optional(String)); is(target, Optional(String)); is(frame, Optional(String)); is(ids, Map(engine.Spoken, Number)); is(contexts, Map(String, Number))
		local asked, steered = nil, nil
		--: is(asked, Optional(asking.Asked)); is(steered, Optional(steering.Steered))
		local is_shooting, is_stale, is_there, buttons, cast = false, false, false, 0, 0
		-- What is asked of the page goes in a message to its process.
		local waiting, asked_count, documents = {}, 0, {}
		--: is(waiting, Map(Number, asking.Told)); is(documents, Map(String, Boolean))

		-- Of the browser, for this page.
		local function ask(method, params, hear)
			--: is(method, String)
			--: is(params, asking.Fields)
			--: is(hear, asking.Told)
			--: returns()
			local own = asked
			if own and proxy then own.ask(method, params, { pageProxyId = proxy }, hear) end
		end
		local function ask_page(method, params, hear, of)
			--: is(method, String)
			--: is(params, asking.Fields)
			--: is(hear, asking.Told)
			--: is(of, Optional(String))
			--: returns()
			local where = of or target
			if not where then return end
			asked_count = asked_count + 1
			local id = asked_count
			waiting[id] = hear
			ask("Target.sendMessageToTarget", { targetId = where, message = json.serialize(object({ id = id, method = method, params = object(params) })) }, function(answer, why)
				if answer or not waiting[id] then return end
				waiting[id] = nil
				hear(nil, why)
			end)
		end

		local function look()
			ask("Emulation.setDeviceMetricsOverride", { width = size.w, height = size.h, fixedLayout = false, deviceScaleFactor = size.scale }, nothing)
			ask_page("Page.overrideUserPreference", { name = "PrefersColorScheme", value = size.is_dark and "Dark" or "Light" }, nothing)
		end
		-- The pictures that it sends by itself are JPEG and only say that there is something new.
		local function shoot()
			if is_shooting then
				is_stale = true
				return
			end
			local own = asked
			if not own or not proxy then return end
			is_shooting, is_stale = true, false
			own.ask("Playwright.takePageScreenshot", { pageProxyId = proxy, x = 0, y = 0, width = size.w, height = size.h }, {}, function(answer)
				is_shooting = false
				local data = (text(answer, "dataURL") or ""):match("^data:image/png;base64,()")
				local whole = text(answer, "dataURL")
				local picture = data and whole and options.png.decode(hash.bytes_from_base64(whole:sub(data)), MOST_PIXELS)
				if picture and steered then steered.drew(picture) end
				if is_stale then shoot() end
			end)
		end

		-- What is in each node, where that came by itself.
		local gained = {} --: is(gained, Map(Number, List(json.Json)))
		local function settled() shoot() end
		local is_sent = false
		local function intercepted(params, from)
			--: is(params, Optional(json.Json))
			--: is(from, String)
			--: returns()
			local id, address, shown = text(params, "requestId"), text(params, "request", "url"), steered
			if not id or not address or not shown then return end
			local request, policy = id, steering.policy(source.runs_scripts)
			local function reply(content, media_type)
				--: is(content, String); is(media_type, String)
				--: returns()
				ask_page("Network.interceptRequestWithResponse", { requestId = request, status = 200, statusText = "OK", mimeType = media_type:match("^[^;%s]*") or media_type, base64Encoded = true, content = hash.base64_from_bytes(content),
					headers = object({ ["Content-Type"] = media_type, ["Content-Security-Policy"] = policy, ["Access-Control-Allow-Origin"] = "*", ["X-Content-Type-Options"] = "nosniff" }) }, nothing, from)
			end
			if address == steering.ADDRESS and not is_sent then
				is_sent = true
				return reply(with_text_size(source.html, source.text_px), "text/html; charset=utf-8")
			end
			local function answer(content, media_type)
				if content then reply(content, media_type) else ask_page("Network.interceptRequestWithError", { requestId = request, errorType = "General" }, nothing, from) end
			end
			--: is(answer, steering.Answer)
			if text(params, "request", "method") ~= "GET" then return answer(nil, "") end
			shown.wanted({ address = address, is_going = documents[request] == true, answer = answer })
		end

		-- Each process that a page is in is told the same, before it may do anything.
		local function prepare(which, next_)
			--: is(which, String)
			--: is(next_, Function({}, {}))
			--: returns()
			local left = 4
			local function step(answer, why)
				if not answer then
					if steered then steered.ended("WebKit lacks a required feature: " .. (why or "")) end
					if asked then asked.stop() end
					return
				end
				left = left - 1
				if left == 0 then next_() end
			end
			--: is(step, asking.Told)
			ask_page("Page.enable", {}, step, which)
			ask_page("Network.enable", {}, step, which)
			ask_page("Network.setInterceptionEnabled", { enabled = true }, step, which)
			ask_page("Network.addInterception", { url = ".*", stage = "request", isRegex = true }, step, which)
		end

		local function from_page(message, from)
			--: is(message, json.Json)
			--: is(from, String)
			--: returns()
			local id, method, params = number(message, "id"), text(message, "method"), asking.find_nested_value(message, "params")
			if id then
				local hear = waiting[id]
				waiting[id] = nil
				local why = text(message, "error", "message")
				if hear then if why then hear(nil, why) else hear(asking.find_nested_value(message, "result") or object({})) end end
			elseif method == "Network.requestWillBeSent" then
				local request = text(params, "requestId")
				if request then documents[request] = text(params, "type") == "Document" end
			elseif method == "Network.requestIntercepted" then intercepted(params, from)
			elseif method == "Runtime.executionContextCreated" then
				local of, context = text(params, "context", "frameId"), number(params, "context", "id")
				if of and context and text(params, "context", "name") == "ours" then contexts[of] = context end
			elseif method == "DOM.setChildNodes" then
				local parent = number(params, "parentId")
				if parent then gained[parent] = asking.items(params, "nodes") end
			elseif method == "Page.frameNavigated" then
				if text(params, "frame", "url") == steering.ADDRESS and not text(params, "frame", "parentId") then frame = text(params, "frame", "id") end
			elseif method == "Page.domContentEventFired" then
				if is_there or not frame or text(params, "frameId") ~= frame then return end
				is_there = true
				if steered then steered.ready() end
				ask("Screencast.startScreencast", { width = size.w, height = size.h, toolbarHeight = 0, quality = 1 }, function(answer) cast = number(answer, "generation") or 0 end)
			end
		end

		local begin = function() end
		local function heard(message)
			--: is(message, json.Json)
			--: returns()
			local method, params, of = text(message, "method"), asking.find_nested_value(message, "params"), text(message, "pageProxyId")
			if method == "Target.dispatchMessageFromTarget" then
				local inner = json.parse(text(params, "message") or "", 600)
				if inner and of == proxy then from_page(inner, text(params, "targetId") or "") end
			elseif method == "Screencast.screencastFrame" then
				ask("Screencast.screencastFrameAck", { generation = cast }, nothing)
				if not is_there then return end
				shoot()
				tools.schedule(settled, tools.now_ms() + SETTLED_MS)
			elseif method == "Target.targetCreated" then
				local which = text(params, "targetInfo", "targetId")
				if not which or not of then return end
				local id = which
				local function resume()
					if asked then asked.ask("Target.resume", { targetId = id }, { pageProxyId = of }, nothing) end
				end
				if proxy and of ~= proxy then
					-- A window of its own, which the policy forbids already. WebKit stands still if it is closed at once.
					resume()
					return tools.schedule(function() if asked then asked.ask("Playwright.closePage", { pageProxyId = of }, {}, nothing) end end, tools.now_ms() + 500)
				end
				-- To go to another place, WebKit starts another process, which is asked in the same way until it fails.
				if asking.find_nested_value(params, "targetInfo", "isProvisional") == true then return prepare(id, resume) end
				target, proxy = id, of
				begin()
			elseif method == "Target.didCommitProvisionalTarget" then target = text(params, "newTargetId")
			elseif method == "Target.targetDestroyed" and of == proxy and asking.find_nested_value(params, "crashed") == true and steered then
				steered.ended("the page crashed")
				if asked then asked.stop() end
			end
		end

		local function modifiers(alt, ctrl, shift)
			--: is(alt, Boolean); is(ctrl, Boolean); is(shift, Boolean)
			--: returns(Number)
			return (shift and 1 or 0) + (ctrl and 2 or 0) + (alt and 4 or 0)
		end
		local function call(spoken, declared, done)
			--: is(spoken, engine.Spoken)
			--: is(declared, String)
			--: is(done, steering.Done)
			--: returns()
			local id = ids[spoken]
			if not id then return done() end
			ask_page("DOM.resolveNode", { nodeId = id }, function(answer)
				local found = text(answer, "object", "objectId")
				if not found then return done() end
				ask_page("Runtime.callFunctionOn", { objectId = found, functionDeclaration = declared, emulateUserGesture = true }, function() done() end)
			end)
		end
		local function evaluate(script, hear)
			--: is(script, String)
			--: is(hear, Function({ Optional(String) }, {}))
			--: returns()
			local context = frame and contexts[frame]
			if not context then return hear(nil) end
			ask_page("Runtime.evaluate", { expression = script, contextId = context, returnByValue = true, emulateUserGesture = true }, function(answer) hear(text(answer, "result", "value")) end)
		end

		local function node_of(value)
			--: is(value, Optional(json.Json))
			--: returns(Node)
			local nodes = {} --: is(nodes, List(Node))
			local id = number(value, "nodeId") or 0
			local inside = asking.items(value, "children")
			for _, one in ipairs(#inside > 0 and inside or gained[id] or {}) do nodes[#nodes + 1] = node_of(one) end
			return { id = id, kind = number(value, "nodeType") or 0, value = text(value, "nodeValue") or "", nodes = nodes }
		end

		local function placed_of(answer)
			--: is(answer, Optional(String))
			--: returns(List(Placed))
			local placed, read = {}, answer and json.parse(answer) or nil --: is(placed, List(Placed))
			for _, one in ipairs(asking.items(read)) do
				local own = { box = nil, value = nil } --: is(own, Placed)
				local five = asking.items(one)
				local x, y, w, h, value = five[1], five[2], five[3], five[4], five[5]
				if type(x) == "number" and type(y) == "number" and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then own.box = { x = x, y = y, w = w, h = h } end
				if type(value) == "string" then own.value = value end
				placed[#placed + 1] = own
			end
			return placed
		end

		local function read_tree(root, name, placed, hear)
			--: is(root, Node)
			--: is(name, String)
			--: is(placed, List(Placed))
			--: is(hear, results.ResultCallback(engine.Spoken))
			--: returns()
			local said, order, left = {}, {}, 0
			--: is(said, Map(Number, Said)); is(order, List(Node))
			local function gather(node)
				--: is(node, Node)
				--: returns()
				for _, one in ipairs(node.nodes) do
					if one.kind == ELEMENT then
						order[#order + 1] = one
						gather(one)
					end
				end
			end
			gather(root)
			-- If the page changed in between, nobody knows which place is whose.
			local places_ = {} --: is(places_, Map(Number, Placed))
			if #placed == #order then
				for i, one in ipairs(order) do places_[one.id] = placed[i] end
			end
			local function add(node, into, box)
				--: is(node, Node)
				--: is(into, List(engine.Spoken))
				--: is(box, Optional(engine.Box))
				--: returns()
				local own, at = said[node.id], places_[node.id]
				if own and own.is_hidden then return end
				local inside, below = into, at and at.box or box
				local is_there_ = own and own.is_there or false
				if own and is_there_ and own.role ~= "" and own.role ~= "generic" and own.role ~= "presentation" and own.role ~= "none" then
					local spoken = { role = own.role, name = own.name, value = at and at.value, level = own.level, is_focused = own.is_focused, box = at and at.box, nodes = {} } --: is(spoken, engine.Spoken)
					ids[spoken] = node.id
					into[#into + 1], inside = spoken, spoken.nodes
				end
				for _, one in ipairs(node.nodes) do
					if one.kind == ELEMENT then add(one, inside, below)
					elseif one.kind == TEXT and is_there_ and one.value:find("%S") then
						local spoken = { role = "text", name = one.value:gsub("%s+", " "), value = nil, level = nil, is_focused = false, box = below, nodes = {} } --: is(spoken, engine.Spoken)
						ids[spoken] = one.id
						inside[#inside + 1] = spoken
					end
				end
			end
			local function finish()
				local nodes = {} --: is(nodes, List(engine.Spoken))
				for _, one in ipairs(root.nodes) do if one.kind == ELEMENT then add(one, nodes, nil) end end
				local whole = { role = "document", name = name, value = nil, level = nil, is_focused = false, box = { x = 0, y = 0, w = size.w, h = size.h }, nodes = nodes } --: is(whole, engine.Spoken)
				hear(results.success(whole))
			end
			left = #order
			if left == 0 then return finish() end
			for _, one in ipairs(order) do
				local id = one.id
				ask_page("DOM.getAccessibilityPropertiesForNode", { nodeId = id }, function(answer)
					local of = asking.find_nested_value(answer, "properties")
					said[id] = { role = text(of, "role") or "", name = text(of, "label") or "", is_there = asking.find_nested_value(of, "exists") == true, is_hidden = asking.find_nested_value(of, "hidden") == true, level = number(of, "headingLevel"), is_focused = asking.find_nested_value(of, "focused") == true }
					left = left - 1
					if left == 0 then finish() end
				end)
			end
		end

		local MOUSE = { down = "down", up = "up", move = "move", leave = "move" } --: is(MOUSE, Map(String, String))
		local BUTTONS = { left = 1, right = 2, middle = 4 } --: is(BUTTONS, Map(String, Number))
		local own = steering.view({ tools = tools, source = source, hearing = hearing, hands = {
			evaluate = evaluate,
			resize = function(wanted)
				size = wanted
				look()
				shoot()
			end,
			point = function(pointed, done)
				local keys = modifiers(pointed.alt, pointed.ctrl, pointed.shift)
				if pointed.does == "wheel" then return ask("Input.dispatchWheelEvent", { x = pointed.x, y = pointed.y, deltaX = pointed.by_x, deltaY = pointed.by_y, modifiers = keys }, function() done() end) end
				local bit = BUTTONS[pointed.button] or 0
				if pointed.does == "down" then buttons = bit elseif pointed.does == "up" then buttons = 0 end
				local is_away = pointed.does == "leave"
				ask("Input.dispatchMouseEvent", { type = MOUSE[pointed.does] or "move", x = is_away and -1 or pointed.x, y = is_away and -1 or pointed.y, button = pointed.button, buttons = buttons, clickCount = pointed.count, modifiers = keys }, function() done() end)
			end,
			key = function(pressed, done)
				local key, keys = steering.key(pressed), modifiers(pressed.alt, pressed.ctrl, pressed.shift)
				local fields = { type = "keyDown", key = key.key, code = key.code, windowsVirtualKeyCode = key.number, modifiers = keys } --: is(fields, asking.Fields)
				if key.text then fields.text, fields.unmodifiedText = key.text, key.text end
				ask("Input.dispatchKeyEvent", fields, nothing)
				ask("Input.dispatchKeyEvent", { type = "keyUp", key = key.key, code = key.code, windowsVirtualKeyCode = key.number, modifiers = keys }, function() done() end)
			end,
			type = function(written, done) ask_page("Page.insertText", { text = written }, function() done() end) end,
			read = function(hear)
				evaluate(PLACES, function(answer)
					local placed = placed_of(answer)
					gained = {}
					ask_page("DOM.getDocument", {}, function(got)
						local html = nil --: is(html, Optional(json.Json))
						for _, one in ipairs(asking.items(got, "root", "children")) do if number(one, "nodeType") == ELEMENT then html = one end end
						local id = number(html, "nodeId")
						if not id then return hear(results.failed("the page didn't answer")) end
						local document_said = nil --: is(document_said, Optional(json.Json))
						ask_page("DOM.getAccessibilityPropertiesForNode", { nodeId = number(got, "root", "nodeId") or 0 }, function(of) document_said = asking.find_nested_value(of, "properties") end)
						ask_page("DOM.requestChildNodes", { nodeId = id, depth = -1 }, function()
							read_tree(node_of(html), text(document_said, "label") or "", placed, hear)
						end)
					end)
				end)
			end,
			press = function(spoken, done) call(spoken, steering.PRESS, done) end,
			show = function(spoken, done) call(spoken, steering.SHOW, done) end,
			stop = function() if asked then asked.stop() end end } }, told)
		steered = own
		local folder = options.place.path .. "/webkit-" .. count
		local arguments = { "--inspector-pipe", "--headless", "--no-startup-window" } --: is(arguments, List(String))
		for _, one in ipairs(options.arguments or {}) do arguments[#arguments + 1] = one end
		local started, why = asking.start({ program = options.program, place = options.place, environment = { "HOME=" .. folder, "XDG_CONFIG_HOME=" .. folder, "XDG_CACHE_HOME=" .. folder, "XDG_DATA_HOME=" .. folder, "XDG_RUNTIME_DIR=" .. folder,
			"DBUS_SESSION_BUS_ADDRESS=disabled:", "LIBGL_ALWAYS_SOFTWARE=1",
			"WEBKIT_EXEC_PATH=" .. options.folder .. "/bin", "WEBKIT_INJECTED_BUNDLE_PATH=" .. options.folder .. "/lib", "WEBKIT_INSPECTOR_RESOURCES_PATH=" .. options.folder .. "/share", "LD_LIBRARY_PATH=" .. options.folder .. "/lib:" .. options.folder .. "/sys/lib" } }, arguments, { heard = heard, ended = function(reason)
				tools.schedule(settled, nil)
				own.ended("WebKit " .. reason)
			end })
		if not started then return results.deliver_later(tools, told, results.failed(why or "WebKit can't be started")) end
		local program = started
		asked = program
		tools.schedule(function()
			if own.is_shown() or own.is_over() then return end
			own.ended("WebKit didn't draw the page")
			program.stop()
		end, tools.now_ms() + PATIENCE_MS)

		-- Whatever isn't done here would be missing where it counts, so nothing is shown then.
		local function needed(next_)
			--: is(next_, Function({ json.Json }, {}))
			--: returns(asking.Told)
			return function(answer, refused)
				if answer then return next_(answer) end
				own.ended("WebKit lacks a required feature: " .. (refused or ""))
				program.stop()
			end
		end
		begin = function()
			local first, of = target, proxy
			if not first or not of then return end
			prepare(first, function()
				ask("Emulation.setJavaScriptEnabled", { enabled = source.runs_scripts }, needed(function()
					ask_page("Runtime.enable", {}, needed(function()
						-- It asks for the names of servers by itself, past the proxy, and knows no policy against it.
						ask_page("Page.setBootstrapScript", { source = "delete globalThis.RTCPeerConnection; delete globalThis.webkitRTCPeerConnection" }, needed(function()
							ask_page("Page.createUserWorld", { name = "ours" }, needed(function()
								ask("Emulation.setActiveAndFocused", { active = true }, nothing)
								look()
								ask("Target.resume", { targetId = first }, nothing)
								program.ask("Playwright.navigate", { url = steering.ADDRESS, pageProxyId = of }, {}, needed(function() end))
							end))
						end))
					end))
				end))
			end)
		end
		program.ask("Playwright.enable", {}, {}, needed(function()
			-- Port 9 is "discard", where nothing is.
			program.ask("Playwright.createContext", { proxyServer = "http://127.0.0.1:9" }, {}, needed(function(made)
				program.ask("Playwright.setDownloadBehavior", { behavior = "deny", browserContextId = text(made, "browserContextId") or "" }, {}, nothing)
				program.ask("Playwright.createPage", { browserContextId = text(made, "browserContextId") or "" }, {}, needed(function() end))
			end))
		end))
		return { cancel = own.stop }
	end

	return { name = "WebKit", open = open }
end
