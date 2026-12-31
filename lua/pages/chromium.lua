-- Chromium as a pages.web_engine, without a window, drawing without a graphics card: spoken with over its DevTools protocol,
-- https://chromedevtools.github.io/devtools-protocol/ Tried with 158.
--
--   chromium(options) -> an Engine. options: tools, place, program: Chromium, as linux.commands opens it, png: draw.png_decoder. place: a
--     folder of its own to write to. What is left in it is of no use once no page is open. arguments: more for the program, such as
--     "--no-sandbox" where a wall (linux.commands) around it doesn't let it make its own
--
-- What keeps it off the network, one behind the other: the policy that the page is sent with, each request being asked for here, no name
-- being found, and a proxy where nobody listens for everything else. dns-prefetch, preconnect and what Chromium does for itself go past the
-- first two. A program in a wall has no network at all, which is the only one of these that doesn't rely on Chromium being right.
local asking = require("pages.json_pipe")
local commands = require("commands.process_runner")
local engine = require("pages.web_engine")
local hash = require("web.hash")
local json = require("web.json")
local pixel_images = require("draw.pixel_image")
local places = require("commands.path_capabilities")
local results = require("results")
local steering = require("pages.engine_control")

local list, number, object, text = asking.list, asking.number, asking.object, asking.text

--: Png = { decode = Function({ String, Optional(Number) }, { Optional(pixel_images.PixelImage), Optional(String) }) }
--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, png = Png, arguments = Optional(List(String)) }

local ARGUMENTS = { "--headless", "--remote-debugging-pipe", "--disable-gpu", "--no-first-run", "--no-default-browser-check", "--disable-background-networking", "--disable-component-update",
	"--disable-sync", "--disable-default-apps", "--disable-extensions", "--disable-breakpad", "--password-store=basic", "--mute-audio", "--hide-scrollbars", "--disable-smooth-scrolling", "--no-pings",
	-- Port 9 is "discard", where nothing is. "<-loopback>": also for this computer itself.
	"--proxy-server=127.0.0.1:9", "--proxy-bypass-list=<-loopback>", "--host-resolver-rules=MAP * ~NOTFOUND", "--webrtc-ip-handling-policy=disable_non_proxied_udp" }
--: is(ARGUMENTS, List(String))
-- How long it may take until there's something to be seen (ms), and how large a picture can be (pixels).
local PATIENCE_MS, MOST_PIXELS = 30000, 2 ^ 26
-- The last of several changes isn't always told, so one more picture is taken this long after nothing changed any more (ms).
local SETTLED_MS = 150

-- Chromium's own names for roles, where they aren't ARIA's. false: only what is in it counts.
local ROLES = { StaticText = "text", RootWebArea = "document", ListMarker = "text", DescriptionListTerm = "term", DescriptionListDetail = "definition", DescriptionList = "list", InlineTextBox = false, LineBreak = false, none = false,
	generic = false, LabelText = false, image = "image" }
--: is(ROLES, Map(String, OneOf(String, Boolean)))

local function nothing() end --: is(nothing, asking.Told)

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
		local size, session, context, frame, ids = source.size, nil, nil, nil, weak_map()
		--: is(session, Optional(String)); is(context, Optional(Number)); is(frame, Optional(String)); is(ids, Map(engine.Spoken, Number))
		local asked, steered = nil, nil
		--: is(asked, Optional(asking.Asked)); is(steered, Optional(steering.Steered))
		-- A picture is asked for once more if something changed while one was on its way.
		local is_shooting, is_stale, buttons, last_cast = false, false, 0, nil --: is(last_cast, Optional(String))

		local function ask(method, params, hear)
			--: is(method, String)
			--: is(params, asking.Fields)
			--: is(hear, asking.Told)
			--: returns()
			local own = asked
			if own and session then own.ask(method, params, { sessionId = session }, hear) end
		end
		local function tell(method, params)
			--: is(method, String)
			--: is(params, asking.Fields)
			--: returns()
			ask(method, params, nothing)
		end

		local function look()
			tell("Emulation.setDeviceMetricsOverride", { width = size.w, height = size.h, deviceScaleFactor = size.scale, mobile = false })
			tell("Emulation.setEmulatedMedia", { features = list({ object({ name = "prefers-color-scheme", value = size.is_dark and "dark" or "light" }) }) })
		end
		local function drew(data)
			--: is(data, Optional(String))
			--: returns()
			local picture = data and options.png.decode(hash.bytes_from_base64(data), MOST_PIXELS)
			if picture and steered then steered.drew(picture) end
		end
		local function shoot()
			if is_shooting then
				is_stale = true
				return
			end
			is_shooting, is_stale = true, false
			ask("Page.captureScreenshot", { format = "png", optimizeForSpeed = true }, function(answer)
				is_shooting = false
				drew(text(answer, "data"))
				if is_stale then shoot() end
			end)
		end

		local function settled() shoot() end

		local function reply(id, status, media_type, content, policy)
			--: is(id, String); is(status, Number); is(media_type, String); is(content, String); is(policy, String)
			--: returns()
			tell("Fetch.fulfillRequest", { requestId = id, responseCode = status, body = hash.base64_from_bytes(content), responseHeaders = list({ object({ name = "Content-Type", value = media_type }),
				object({ name = "Content-Security-Policy", value = policy }), object({ name = "Access-Control-Allow-Origin", value = "*" }), object({ name = "X-Content-Type-Options", value = "nosniff" }) }) })
		end
		local is_sent = false
		local function paused(params)
			--: is(params, Optional(json.Json))
			--: returns()
			local id, address = text(params, "requestId"), text(params, "request", "url")
			if not id or not address then return end
			local policy = steering.policy(source.runs_scripts)
			if address == steering.ADDRESS and not is_sent then
				is_sent = true
				return reply(id, 200, "text/html; charset=utf-8", source.html, policy)
			end
			local request, is_going = id, text(params, "resourceType") == "Document"
			local function answer(content, media_type)
				if content then reply(request, 200, media_type, content, policy) else tell("Fetch.failRequest", { requestId = request, errorReason = "Aborted" }) end
			end
			--: is(answer, steering.Answer)
			-- Chromium's own wish, which no page asked for.
			local shown = steered
			if not shown or address == steering.ORIGIN .. "/favicon.ico" or text(params, "request", "method") ~= "GET" then return answer(nil, "") end
			shown.wanted({ address = address .. (is_going and text(params, "request", "urlFragment") or ""), is_going = is_going, answer = answer })
		end

		local function is_read()
			local own = frame
			if context or not own then return end
			ask("Page.createIsolatedWorld", { frameId = own, worldName = "ours" }, function(answer)
				context = number(answer, "executionContextId")
				if steered then steered.ready() end
				tell("Page.startScreencast", { format = "png" })
			end)
		end

		local function heard(message)
			--: is(message, json.Json)
			--: returns()
			local method, params = text(message, "method"), asking.find_nested_value(message, "params")
			if method == "Page.screencastFrame" then
				-- These come in logical pixels, however fine the screen is. Taking a picture can bring another one of these, which is the
				-- same then.
				local data = text(params, "data")
				if data ~= last_cast then
					last_cast = data
					if size.scale == 1 then drew(data) else shoot() end
					tools.schedule(settled, tools.now_ms() + SETTLED_MS)
				end
				tell("Page.screencastFrameAck", { sessionId = number(params, "sessionId") or 0 })
			elseif method == "Fetch.requestPaused" then paused(params)
			elseif method == "Page.frameNavigated" then
				if text(params, "frame", "url") == steering.ADDRESS and not text(params, "frame", "parentId") then frame = text(params, "frame", "id") end
			elseif method == "Page.domContentEventFired" then is_read()
			elseif method == "Page.windowOpen" then
				local address = text(params, "url")
				if address and steered then steered.wanted({ address = address, is_going = true, answer = function() end }) end
			elseif method == "Inspector.targetCrashed" and steered then
				steered.ended("the page crashed")
				if asked then asked.stop() end
			end
		end

		local function modifiers(alt, ctrl, shift)
			--: is(alt, Boolean); is(ctrl, Boolean); is(shift, Boolean)
			--: returns(Number)
			return (alt and 1 or 0) + (ctrl and 2 or 0) + (shift and 8 or 0)
		end
		local function call(spoken, declared, done)
			--: is(spoken, engine.Spoken)
			--: is(declared, String)
			--: is(done, steering.Done)
			--: returns()
			local id = ids[spoken]
			if not id or not context then return done() end
			ask("DOM.resolveNode", { backendNodeId = id, executionContextId = context }, function(answer)
				local found = text(answer, "object", "objectId")
				if not found then return done() end
				ask("Runtime.callFunctionOn", { objectId = found, functionDeclaration = declared, userGesture = true }, function() done() end)
			end)
		end

		-- Where each node is, by its number: from the upper left corner of what is seen.
		local function boxes_of(answer)
			--: is(answer, Optional(json.Json))
			--: returns(Map(Number, engine.Box))
			local boxes, document = {}, asking.items(answer, "documents")[1]
			--: is(boxes, Map(Number, engine.Box))
			local by_index, at, bounds = asking.items(document, "nodes", "backendNodeId"), asking.items(document, "layout", "nodeIndex"), asking.items(document, "layout", "bounds")
			local left, top = number(document, "scrollOffsetX") or 0, number(document, "scrollOffsetY") or 0
			for i, index in ipairs(at) do
				local id, bound = type(index) == "number" and by_index[index + 1], asking.items(bounds[i])
				if type(id) == "number" then
					local x, y, w, h = bound[1], bound[2], bound[3], bound[4]
					if type(x) == "number" and type(y) == "number" and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
						boxes[id] = { x = x / size.scale - left, y = y / size.scale - top, w = w / size.scale, h = h / size.scale }
					end
				end
			end
			return boxes
		end

		local function tree(answer, boxes)
			--: is(answer, Optional(json.Json))
			--: is(boxes, Map(Number, engine.Box))
			--: returns(Optional(engine.Spoken))
			local by_id, root = {}, nil
			--: is(by_id, Map(String, json.Json)); is(root, Optional(json.Json))
			for _, node in ipairs(asking.items(answer, "nodes")) do
				local id = text(node, "nodeId")
				if id then by_id[id] = node end
				if not root then root = node end
			end
			if not root then return nil end
			local function add(node, into)
				--: is(node, json.Json)
				--: is(into, List(engine.Spoken))
				--: returns()
				local own = text(node, "role", "value") or "none"
				local role, inside = ROLES[own], into
				if role == nil then role = own:find("^%u") and "group" or own end
				if asking.find_nested_value(node, "ignored") ~= true and type(role) == "string" then
					local level, is_focused = nil, false
					--: is(level, Optional(Number))
					for _, one in ipairs(asking.items(node, "properties")) do
						local name = text(one, "name")
						if name == "level" then level = number(one, "value", "value")
						elseif name == "focused" then is_focused = asking.find_nested_value(one, "value", "value") == true end
					end
					local value, id = asking.find_nested_value(node, "value", "value"), number(node, "backendDOMNodeId")
					local spoken = { role = role, name = text(node, "name", "value") or "", value = type(value) == "string" and value or type(value) == "number" and tostring(value) or nil, level = level,
						is_focused = is_focused, box = id and boxes[id], nodes = {} }
					--: is(spoken, engine.Spoken)
					if id then ids[spoken] = id end
					into[#into + 1], inside = spoken, spoken.nodes
					if role == "text" then return end
				end
				for _, child in ipairs(asking.items(node, "childIds")) do
					local below = type(child) == "string" and by_id[child]
					if below then add(below, inside) end
				end
			end
			local found = {} --: is(found, List(engine.Spoken))
			add(root, found)
			return found[1]
		end

		local MOUSE = { down = "mousePressed", up = "mouseReleased", move = "mouseMoved", leave = "mouseMoved", wheel = "mouseWheel" } --: is(MOUSE, Map(String, String))
		local BUTTONS = { left = 1, right = 2, middle = 4 } --: is(BUTTONS, Map(String, Number))
		local own = steering.view({ tools = tools, source = source, hearing = hearing, hands = {
			evaluate = function(script, hear)
				if not context then return hear(nil) end
				ask("Runtime.evaluate", { expression = script, contextId = context, returnByValue = true, userGesture = true }, function(answer) hear(text(answer, "result", "value")) end)
			end,
			resize = function(wanted)
				size = wanted
				look()
				shoot()
			end,
			point = function(pointed, done)
				local bit = BUTTONS[pointed.button] or 0
				if pointed.does == "down" then buttons = bit elseif pointed.does == "up" then buttons = 0 end
				local is_away = pointed.does == "leave"
				ask("Input.dispatchMouseEvent", { type = MOUSE[pointed.does] or "mouseMoved", x = is_away and -1 or pointed.x, y = is_away and -1 or pointed.y, button = pointed.button, buttons = buttons,
					clickCount = pointed.count, deltaX = pointed.by_x, deltaY = pointed.by_y, modifiers = modifiers(pointed.alt, pointed.ctrl, pointed.shift) }, function() done() end)
			end,
			key = function(pressed, done)
				local key = steering.key(pressed)
				local fields = { key = key.key, code = key.code, windowsVirtualKeyCode = key.number, modifiers = modifiers(pressed.alt, pressed.ctrl, pressed.shift), type = key.text and "keyDown" or "rawKeyDown" } --: is(fields, asking.Fields)
				if key.text then fields.text = key.text end
				tell("Input.dispatchKeyEvent", fields)
				ask("Input.dispatchKeyEvent", { key = key.key, code = key.code, windowsVirtualKeyCode = key.number, modifiers = modifiers(pressed.alt, pressed.ctrl, pressed.shift), type = "keyUp" }, function() done() end)
			end,
			type = function(written, done) ask("Input.insertText", { text = written }, function() done() end) end,
			read = function(hear)
				ask("DOMSnapshot.captureSnapshot", { computedStyles = list({}) }, function(places_)
					ask("Accessibility.getFullAXTree", {}, function(answer)
						local found = tree(answer, boxes_of(places_))
						if found then hear(results.success(found)) else hear(results.failed("the page didn't answer")) end
					end)
				end)
			end,
			press = function(spoken, done) call(spoken, steering.PRESS, done) end,
			show = function(spoken, done) call(spoken, steering.SHOW, done) end,
			stop = function() if asked then asked.stop() end end } }, told)
		steered = own

		local folder = options.place.path .. "/chromium-" .. count
		local arguments = { "--user-data-dir=" .. folder } --: is(arguments, List(String))
		for _, one in ipairs(ARGUMENTS) do arguments[#arguments + 1] = one end
		for _, one in ipairs(options.arguments or {}) do arguments[#arguments + 1] = one end
		arguments[#arguments + 1] = "about:blank"
		local started, why = asking.start({ program = options.program, place = options.place, environment = { "HOME=" .. folder, "XDG_CONFIG_HOME=" .. folder, "XDG_CACHE_HOME=" .. folder, "XDG_RUNTIME_DIR=" .. folder, "DBUS_SESSION_BUS_ADDRESS=disabled:" } },
			arguments, { heard = heard, ended = function(reason)
				tools.schedule(settled, nil)
				own.ended("Chromium " .. reason)
			end })
		if not started then return results.deliver_later(tools, told, results.failed(why or "Chromium can't be started")) end
		local program = started
		asked = program
		tools.schedule(function()
			if own.is_shown() or own.is_over() then return end
			own.ended("Chromium didn't draw the page")
			program.stop()
		end, tools.now_ms() + PATIENCE_MS)

		local function failed(reason)
			--: is(reason, Optional(String))
			--: returns()
			own.ended("Chromium lacks a required feature: " .. (reason or ""))
			program.stop()
		end
		program.ask("Browser.setDownloadBehavior", { behavior = "deny" }, {}, nothing)
		program.ask("Target.createTarget", { url = "about:blank" }, {}, function(made, refused)
			local target = text(made, "targetId")
			if not target then return failed(refused) end
			program.ask("Target.attachToTarget", { targetId = target, flatten = true }, {}, function(attached, not_attached)
				session = text(attached, "sessionId")
				if not session then return failed(not_attached) end
				-- Whatever isn't done here would be missing where it counts, so nothing is shown then.
				local left = 5
				local function step(answer, reason)
					if not answer then return failed(reason) end
					left = left - 1
					if left == 0 then
						tell("Page.navigate", { url = steering.ADDRESS })
					end
				end
				--: is(step, asking.Told)
				ask("Page.enable", {}, step)
				ask("Fetch.enable", { patterns = list({ object({ urlPattern = "*" }) }) }, step)
				ask("Emulation.setScriptExecutionDisabled", { value = not source.runs_scripts }, step)
				ask("Page.setFontSizes", { fontSizes = object({ standard = source.text_px, fixed = math.floor(source.text_px * 13 / 16 + 0.5) }) }, step)
				ask("Page.setInterceptFileChooserDialog", { enabled = true }, step)
				tell("Emulation.setFocusEmulationEnabled", { enabled = true })
				look()
			end)
		end)
		return { cancel = own.stop }
	end

	return { name = "Chromium", open = open }
end
