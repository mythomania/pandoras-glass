-- What pages.chromium and pages.webkit have in common: the content security policy, the URLs, the script that runs in the page, and the
-- order of commands.
local web_engine = require("pages.web_engine")
local json = require("web.json")
local pixel_images = require("draw.pixel_image")
local results = require("results")

local M = {}

-- The URL that the engine gets for the page. No host with this name can exist (RFC 6761).
M.PAGE_ORIGIN = "http://document.invalid"
-- Deeper than any page's "../" goes, so that relative URLs can be distinguished from those that start with "/".
local PATH_DEPTH = 24
M.PAGE_URL = M.PAGE_ORIGIN .. "/" .. ("-/"):rep(PATH_DEPTH)
-- PAGE_SCRIPT replaces the URL of each link by one with this path, which contains the original.
local ORIGINAL_URL_PATH = "/written/"
-- If a page with scripts navigates, this counts as the user's action only if it's at most this long after their last input (ms).
local MAX_MS_AFTER_INPUT = 1000

-- Gets the content and its media type. Without content, the request fails.
--: Respond = Function({ Optional(String), String }, {})
--: EngineRequest = { url = String, is_page_navigation = Boolean, respond = Respond }
--: is_data_type(EngineRequest)
-- Has to be called once the engine has processed the command.
--: OnHandled = Function({}, {})
-- What each engine implements itself.
-- evaluate(script, callback): runs the script in an isolated world of the page. Calls back with the string that it returns, or nil.
local EngineCommands = {} --: is_interface(EngineCommands)
function EngineCommands.evaluate(script, on_evaluated)
	--: is(script, String); is(on_evaluated, Function({ Optional(String) }, {}))
	--: returns()
end
function EngineCommands.resize(viewport)
	--: is(viewport, web_engine.EngineViewport)
	--: returns()
end
function EngineCommands.send_pointer_input(pointer_input, on_handled)
	--: is(pointer_input, web_engine.EnginePointerInput); is(on_handled, OnHandled)
	--: returns()
end
function EngineCommands.send_key_input(key_input, on_handled)
	--: is(key_input, web_engine.EngineKeyInput); is(on_handled, OnHandled)
	--: returns()
end
function EngineCommands.insert_text(inserted_text, on_handled)
	--: is(inserted_text, String); is(on_handled, OnHandled)
	--: returns()
end
function EngineCommands.read_accessibility_tree(on_tree_read)
	--: is(on_tree_read, results.ResultCallback(web_engine.AccessibilityNode))
	--: returns()
end
function EngineCommands.activate(accessibility_node, on_handled)
	--: is(accessibility_node, web_engine.AccessibilityNode); is(on_handled, OnHandled)
	--: returns()
end
function EngineCommands.scroll_into_view(accessibility_node, on_handled)
	--: is(accessibility_node, web_engine.AccessibilityNode); is(on_handled, OnHandled)
	--: returns()
end
function EngineCommands.stop()
	--: returns()
end
--: ControlOptions = { event_loop = results.EventLoop, source = web_engine.EngineSource, callbacks = web_engine.EngineCallbacks, commands = EngineCommands }
-- What the engine reports. handle_exit(error_message): the process has exited or can't be used.
--: EngineControl = { handle_request = Function({ EngineRequest }, {}), handle_document_parsed = Function({}, {}), handle_frame = Function({ pixel_images.PixelImage }, {}), handle_exit = Function({ String }, {}), is_closed = Function({}, { Boolean }), has_view = Function({}, { Boolean }), cancel = Function({}, {}) }

-- Returns the Content-Security-Policy header for the page. It blocks every type of request that it doesn't mention before it's made.
-- `sandbox` forbids opening windows, submitting forms, dialogs and downloads, and without scripts also <meta http-equiv=refresh>.
-- Audio and video can only be in the page itself, because WebKit hangs if such a request is answered by interception.
function M.get_content_security_policy(runs_scripts)
	--: is(runs_scripts, Boolean)
	--: returns(String)
	return "sandbox" .. (runs_scripts and " allow-scripts" or "") .. "; default-src 'none'; style-src http: https: data: 'unsafe-inline'; img-src http: https: data: blob:; font-src http: https: data:; media-src data: blob:; form-action 'none'"
		.. (runs_scripts and "; script-src http: https: data: blob: 'unsafe-inline' 'unsafe-eval'; connect-src http: https: data: blob:; webrtc 'block'" or "")
end

local function decode_percent_encoding(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%%(%x%x)", function(hex_digits)
		--: is(hex_digits, String)
		return string.char(tonumber(hex_digits, 16) or 0)
	end))
end

-- Returns a URL that the engine reports as it was written in the page.
function M.original_url_from_engine_url(url)
	--: is(url, String)
	--: returns(String)
	if url:sub(1, #M.PAGE_ORIGIN + 1) ~= M.PAGE_ORIGIN .. "/" then return url end
	local path = url:sub(#M.PAGE_ORIGIN + 1)
	if path:sub(1, #ORIGINAL_URL_PATH) == ORIGINAL_URL_PATH then return decode_percent_encoding(path:sub(#ORIGINAL_URL_PATH + 1)) end
	local depth, position = 0, 2
	while depth < PATH_DEPTH and path:sub(position, position + 1) == "-/" do
		depth, position = depth + 1, position + 2
	end
	-- If more than half of the depth is missing, the URL didn't use "../", but started with "/".
	if depth < PATH_DEPTH / 2 then return path end
	return ("../"):rep(PATH_DEPTH - depth) .. path:sub(position)
end

-- Runs in an isolated world of the page, which the scripts of the page can't see. create_script declares `command` and `value` before it.
-- An element can hide a property of `document` (<img name=body>), so the script gets these from the prototype.
local PAGE_SCRIPT = [==[
const get_property = (prototype, name, object) => Object.getOwnPropertyDescriptor(prototype, name).get.call(object)
const root = get_property(Document.prototype, "documentElement", document), body = get_property(Document.prototype, "body", document) || root
const query_all = (selector) => [...Document.prototype.querySelectorAll.call(document, selector)]
const scroller = get_property(Document.prototype, "scrollingElement", document) || root
const active_element = get_property(Document.prototype, "activeElement", document)
const selection = window.getSelection()
const is_field = active_element instanceof HTMLTextAreaElement || active_element instanceof HTMLInputElement
const get_scroll_fraction = () => { const max_scroll = scroller.scrollHeight - innerHeight; return max_scroll > 0 ? Math.min(1, Math.max(0, scroller.scrollTop / max_scroll)) : 0 }
const commands = {
	get_scroll_fraction: () => String(get_scroll_fraction()),
	scroll_to_fraction: () => { scroller.scrollTo({ top: value * (scroller.scrollHeight - innerHeight), behavior: "instant" }); return "" },
	read_selected_text: () => is_field && active_element.selectionStart !== null && active_element.selectionStart !== active_element.selectionEnd ? active_element.value.slice(active_element.selectionStart, active_element.selectionEnd) : selection.toString(),
	select_all: () => { if (is_field) active_element.select(); else selection.selectAllChildren(body); return "" },
	// Replaces the URLs of links by ones that contain the original, because the engine reports nothing for some links, such as mailto: or
	// those that open a new window. Returns the URLs of the elements that are never loaded.
	prepare_page: () => {
		const base = query_all("base[href]")[0]
		for (const element of query_all("base[target]")) element.removeAttribute("target")
		for (const link of query_all("a[href], area[href]")) {
			const original_url = Element.prototype.getAttribute.call(link, "href").trim()
			for (const name of ["target", "ping", "download"]) Element.prototype.removeAttribute.call(link, name)
			if (original_url === "" || original_url.startsWith("#") || /^javascript:/i.test(original_url)) continue
			let url = original_url
			if (base) try { url = new URL(original_url, base.href).href } catch { continue }
			Element.prototype.setAttribute.call(link, "href", PAGE_ORIGIN + ORIGINAL_URL_PATH + encodeURIComponent(url.toWellFormed()))
		}
		const unloaded_urls = new Set()
		for (const [element_name, attribute_name] of [["iframe", "src"], ["frame", "src"], ["embed", "src"], ["object", "data"], ["video", "src"], ["audio", "src"], ["source", "src"]])
			for (const element of query_all(element_name + "[" + attribute_name + "]")) {
				const url = Element.prototype.getAttribute.call(element, attribute_name).trim()
				if (url && !/^(data|about|javascript|blob):/i.test(url)) unloaded_urls.add(base ? new URL(url, base.href).href : url)
			}
		return JSON.stringify([...unloaded_urls])
	},
	// The value is "OFFSET SEARCH_TEXT". Returns "MATCH_COUNT MATCH_INDEX MATCH_TEXT".
	find_text: () => {
		const state = globalThis.search_state ??= { search_text: "", match_index: -1 }, highlights = CSS.highlights
		highlights?.delete("matches")
		const offset = parseInt(value), search_text = value.slice(value.indexOf(" ") + 1).replace(/\s+/g, " ").toLowerCase()
		if (search_text === "") { state.search_text = ""; selection.removeAllRanges(); return "0 0 " }
		// The text as it's displayed: collapses white space, and starts a line for each block. nodes[i], offsets[i]: where character i of
		// the text is in the page.
		let text = "", last_block = null
		const nodes = [], offsets = [], parent_info = new Map()
		const find_block = (element) => { while (element && element !== body && getComputedStyle(element).display.startsWith("inline")) element = element.parentElement; return element }
		const walker = Document.prototype.createTreeWalker.call(document, body, NodeFilter.SHOW_TEXT)
		for (let node; (node = walker.nextNode());) {
			const parent = node.parentElement
			let info = parent_info.get(parent)
			if (!info) parent_info.set(parent, info = { is_visible: Element.prototype.checkVisibility.call(parent, { visibilityProperty: true }) && !(parent instanceof HTMLTextAreaElement), block: find_block(parent) })
			if (!info.is_visible) continue
			if (info.block !== last_block) { text += "\n"; nodes.push(null); offsets.push(0); last_block = info.block }
			const data = node.data
			for (let i = 0; i < data.length; i++) {
				const is_space = /\s/.test(data[i])
				if (is_space && /\s$/.test(text.slice(-1))) continue
				const lowercase = data[i].toLowerCase()
				text += is_space ? " " : lowercase.length === 1 ? lowercase : data[i]
				nodes.push(node); offsets.push(i)
			}
		}
		const ranges = [], match_starts = []
		for (let start = 0; (start = text.indexOf(search_text, start)) >= 0; start += search_text.length) {
			const range = new Range(), last = start + search_text.length - 1
			if (!nodes[start] || !nodes[last]) continue
			range.setStart(nodes[start], offsets[start]); range.setEnd(nodes[last], offsets[last] + 1)
			ranges.push(range); match_starts.push(start)
		}
		if (ranges.length === 0) { state.search_text = ""; selection.removeAllRanges(); return "0 0 " }
		if (state.search_text === search_text && offset !== 0) state.match_index = (((state.match_index + offset) % ranges.length) + ranges.length) % ranges.length
		else {
			state.search_text = search_text
			state.match_index = Math.max(0, ranges.findIndex((range) => range.getBoundingClientRect().bottom > 0))
		}
		if (highlights) {
			if (!state.style_sheet) { state.style_sheet = new CSSStyleSheet(); state.style_sheet.replaceSync("::highlight(matches) { background-color: #ffe08a; color: #000 }") }
			if (!document.adoptedStyleSheets.includes(state.style_sheet)) document.adoptedStyleSheets.push(state.style_sheet)
			highlights.set("matches", new Highlight(...ranges))
		}
		const range = ranges[state.match_index], rectangle = range.getBoundingClientRect()
		selection.removeAllRanges(); selection.addRange(range)
		if (rectangle.top < 0 || rectangle.bottom > innerHeight || rectangle.left < 0 || rectangle.right > innerWidth) range.startContainer.parentElement.scrollIntoView({ block: "center", inline: "nearest", behavior: "instant" })
		// The match with about 40 characters before and after it from the same block, in whole words.
		const start = match_starts[state.match_index], block_start = text.lastIndexOf("\n", start) + 1, block_end = text.indexOf("\n", start)
		const text_before = text.slice(block_start, start), text_after = text.slice(start + search_text.length, block_end < 0 ? undefined : block_end)
		return ranges.length + " " + (state.match_index + 1) + " " + ((text_before.length > 40 ? text_before.slice(-40).replace(/^\S*\s/, "") : text_before) + search_text + (text_after.length > 40 ? text_after.slice(0, 40).replace(/\s\S*$/, "") : text_after)).trim()
	},
}
return commands[command]()
]==]

-- JavaScript functions to call with a node as `this`.
M.ACTIVATE_FUNCTION = [==[function () {
	const element = this.nodeType === 1 ? this : this.parentElement
	element.scrollIntoView({ block: "nearest", inline: "nearest", behavior: "instant" })
	if (element instanceof HTMLElement) { HTMLElement.prototype.focus.call(element); HTMLElement.prototype.click.call(element) }
	else element.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true, view: window }))
}]==]
M.SCROLL_INTO_VIEW_FUNCTION = [==[function () { (this.nodeType === 1 ? this : this.parentElement).scrollIntoView({ block: "center", inline: "nearest", behavior: "instant" }) }]==]

--: EngineKey = { dom_key = String, dom_code = String, windows_key_code = Number, text = Optional(String) }
-- dom_key, dom_code: `key` and `code` of a KeyboardEvent. windows_key_code: both protocols use the virtual key codes of Windows.
-- text: what the key types, or nil.
-- dom_key and windows_key_code by the names of ui.control.
local NAMED_KEYS = { up = { "ArrowUp", 38 }, down = { "ArrowDown", 40 }, left = { "ArrowLeft", 37 }, right = { "ArrowRight", 39 }, page_up = { "PageUp", 33 }, page_down = { "PageDown", 34 },
	home = { "Home", 36 }, ["end"] = { "End", 35 }, enter = { "Enter", 13 }, escape = { "Escape", 27 }, tab = { "Tab", 9 }, backspace = { "Backspace", 8 }, delete = { "Delete", 46 }, space = { " ", 32 } }
--: is(NAMED_KEYS, Map(String, { String, Number }))

function M.get_engine_key(key_input)
	--: is(key_input, web_engine.EngineKeyInput)
	--: returns(EngineKey)
	local named_key, key_name = NAMED_KEYS[key_input.key_name], key_input.key_name
	local text = not key_input.is_ctrl_pressed and not key_input.is_alt_pressed and key_input.text or nil
	if named_key then
		return { dom_key = named_key[1], dom_code = key_name == "space" and "Space" or named_key[1], windows_key_code = named_key[2], text = key_name == "enter" and "\r" or key_name == "space" and not key_input.is_ctrl_pressed and " " or nil }
	end
	local letter = key_name:match("^%a$")
	return { dom_key = key_input.text or key_name, dom_code = letter and "Key" .. letter:upper() or key_name:match("^%d$") and "Digit" .. key_name or "", windows_key_code = (letter or key_name:match("^%d$")) and key_name:upper():byte() or 0, text = text }
end

-- Returns a script that runs a command of PAGE_SCRIPT.
local function create_script(command, value)
	--: is(command, String)
	--: is(value, json.Json)
	--: returns(String)
	return "(() => {\nconst PAGE_ORIGIN = " .. json.serialize_text(M.PAGE_ORIGIN) .. ", ORIGINAL_URL_PATH = " .. json.serialize_text(ORIGINAL_URL_PATH) .. ", command = " .. json.serialize_text(command) .. ", value = " .. json.serialize(value) .. "\n" .. PAGE_SCRIPT .. "})()"
end

--: QueuedCommand = { is_input = Boolean, start = Function({ OnHandled }, {}) }
-- Returns a function that starts commands in order. Engines process pointer and key input separately from other commands, so that one
-- could overtake the other. So a command that isn't input waits for all before it, and input waits for such commands, but not for other
-- input. start(on_handled) has to call on_handled.
function M.create_command_queue()
	--: returns(Function({ Boolean, Function({ OnHandled }, {}) }, {}))
	local queue, running_input_count, running_other_count = {}, 0, 0 --: is(queue, List(QueuedCommand))
	local function start_next()
		--: returns()
		while true do
			local first_command = queue[1]
			if not first_command or running_other_count > 0 or not first_command.is_input and running_input_count > 0 then return end
			table.remove(queue, 1)
			if first_command.is_input then running_input_count = running_input_count + 1 else running_other_count = running_other_count + 1 end
			local is_done = false
			first_command.start(function()
				if is_done then return end
				is_done = true
				if first_command.is_input then running_input_count = running_input_count - 1 else running_other_count = running_other_count - 1 end
				start_next()
			end)
		end
	end
	return function(is_input, start)
		--: is(is_input, Boolean)
		--: is(start, Function({ OnHandled }, {}))
		queue[#queue + 1] = { is_input = is_input, start = start }
		start_next()
	end
end

-- Creates the view and what the engine reports to. Calls on_opened with the view when the first frame arrives.
function M.create_control(options, on_opened)
	--: is(options, ControlOptions)
	--: is(on_opened, results.ResultCallback(web_engine.EngineView))
	--: returns(EngineControl)
	local event_loop, source, callbacks, commands = options.event_loop, options.source, options.callbacks, options.commands
	local is_closed, is_document_parsed = false, false
	local scroll_fraction, last_input_ms, view = 0, -math.huge, nil --: is(view, Optional(web_engine.EngineView))
	local running_loads, is_reported = {}, {}
	--: is(running_loads, Map(EngineRequest, results.Operation)); is(is_reported, Map(String, Boolean))

	local run_in_order = M.create_command_queue()
	local function evaluate(script, on_result)
		--: is(script, String)
		--: is(on_result, Function({ Optional(String) }, {}))
		--: returns()
		run_in_order(false, function(on_handled)
			commands.evaluate(script, function(result_text)
				on_result(result_text)
				on_handled()
			end)
		end)
	end

	local function close()
		is_closed = true
		for _, load_operation in pairs(running_loads) do load_operation.cancel() end
		running_loads = {}
	end
	local function report_unloaded(url)
		--: is(url, String)
		--: returns()
		if is_closed or is_reported[url] then return end
		is_reported[url] = true
		callbacks.on_unloaded_request({ url = url, is_link = false })
	end
	local function run_command(command, value, on_result)
		--: is(command, String)
		--: is(value, json.Json)
		--: is(on_result, Function({ Optional(String) }, {}))
		--: returns()
		if is_closed then return end
		evaluate(create_script(command, value), function(result_text) if not is_closed then on_result(result_text) end end)
	end
	local function record_input() last_input_ms = event_loop.now_ms() end
	local function ignore_result() end

	local function request_result(command, value, callback, parse_result)
		--: is(command, String)
		--: is(value, json.Json)
		--: is(callback, results.ResultCallback(T))
		--: is(parse_result, Function({ String }, { Optional(T) }))
		--: returns(results.Operation)
		if is_closed then return results.deliver_later(event_loop, callback, results.failed("the page is no longer open")) end
		local is_answered = false
		local function answer(result)
			--: is(result, results.Result(T))
			--: returns()
			if is_answered then return end
			is_answered = true
			callback(result)
		end
		evaluate(create_script(command, value), function(result_text)
			local parsed_result = result_text and parse_result(result_text)
			if parsed_result ~= nil then answer({ discriminator = "done", value = parsed_result }) else answer(results.failed("the page didn't answer")) end
		end)
		return { cancel = function() event_loop.schedule(function() answer({ discriminator = "stopped" }) end, event_loop.now_ms()) end }
	end

	local function parse_search_state(text)
		--: is(text, String)
		--: returns(Optional(web_engine.EngineSearchState))
		local match_count, match_index, match_text = text:match("^(%d+) (%d+) (.*)$")
		local match_count_number, match_index_number = tonumber(match_count or ""), tonumber(match_index or "")
		if not match_count_number or not match_index_number then return nil end
		return { match_count = match_count_number, current_match_index = match_index_number > 0 and match_index_number or nil, current_match_text = match_text or "" }
	end

	local function create_view()
		--: returns(web_engine.EngineView)
		return { resize = function(viewport) if not is_closed then commands.resize(viewport) end end,
			send_pointer_input = function(pointer_input)
				if is_closed then return end
				if pointer_input.pointer_action == "down" or pointer_input.pointer_action == "up" then record_input() end
				run_in_order(true, function(on_handled) commands.send_pointer_input(pointer_input, on_handled) end)
			end,
			send_key_input = function(key_input)
				if is_closed then return end
				record_input()
				run_in_order(true, function(on_handled) commands.send_key_input(key_input, on_handled) end)
			end,
			insert_text = function(text) if not is_closed and text ~= "" then run_in_order(false, function(on_handled) commands.insert_text(text, on_handled) end) end end,
			find_text = function(search_text, offset, callback) return request_result("find_text", ("%d "):format(offset) .. search_text, callback, parse_search_state) end,
			read_selected_text = function(callback) return request_result("read_selected_text", "", callback, function(text) return text end) end,
			select_all = function() run_command("select_all", "", ignore_result) end,
			read_accessibility_tree = function(callback)
				if is_closed then return results.deliver_later(event_loop, callback, results.failed("the page is no longer open")) end
				local is_answered = false
				local function answer(result)
					if is_answered then return end
					is_answered = true
					callback(result)
				end
				--: is(answer, results.ResultCallback(web_engine.AccessibilityNode))
				run_in_order(false, function(on_handled)
					commands.read_accessibility_tree(function(result)
						answer(result)
						on_handled()
					end)
				end)
				return { cancel = function() event_loop.schedule(function() answer({ discriminator = "stopped" }) end, event_loop.now_ms()) end }
			end,
			activate = function(node)
				if is_closed then return end
				record_input()
				run_in_order(false, function(on_handled) commands.activate(node, on_handled) end)
			end,
			scroll_into_view = function(node) if not is_closed then run_in_order(false, function(on_handled) commands.scroll_into_view(node, on_handled) end) end end,
			get_scroll_fraction = function() return scroll_fraction end,
			scroll_to_fraction = function(new_scroll_fraction) run_command("scroll_to_fraction", math.max(0, math.min(1, new_scroll_fraction)), ignore_result) end,
			close = function()
				if is_closed then return end
				close()
				commands.stop()
			end }
	end

	local function handle_drawn_frame(frame)
		--: is(frame, pixel_images.PixelImage)
		--: returns()
		callbacks.on_frame(frame)
		if is_closed then return end
		run_command("get_scroll_fraction", "", function(result_text) scroll_fraction = tonumber(result_text or "") or scroll_fraction end)
		callbacks.on_content_changed()
	end

	local function handle_request(request)
		--: is(request, EngineRequest)
		--: returns()
		local url = M.original_url_from_engine_url(request.url)
		if is_closed then return end
		if request.is_page_navigation then
			request.respond(nil, "")
			-- Without scripts, only links navigate, because the policy blocks everything else.
			if not source.runs_scripts or event_loop.now_ms() - last_input_ms < MAX_MS_AFTER_INPUT then return callbacks.on_unloaded_request({ url = url, is_link = true }) end
			return report_unloaded(url)
		end
		local load_page_resource = source.load_page_resource
		if not load_page_resource then
			request.respond(nil, "")
			return report_unloaded(url)
		end
		running_loads[request] = load_page_resource(url, function(result)
			running_loads[request] = nil
			if is_closed then return end
			if result.discriminator == "done" then return request.respond(result.value.content, result.value.media_type) end
			request.respond(nil, "")
			report_unloaded(url)
		end)
	end
	return { handle_request = handle_request, is_closed = function() return is_closed end, has_view = function() return view ~= nil end,
		handle_document_parsed = function()
			if is_document_parsed then return end
			is_document_parsed = true
			run_command("prepare_page", "", function(result_text)
				local unloaded_urls = result_text and json.parse(result_text)
				if type(unloaded_urls) ~= "table" or unloaded_urls.discriminator ~= "list" then return end
				for _, url in ipairs(unloaded_urls.items) do if type(url) == "string" then report_unloaded(url) end end
			end)
		end,
		handle_frame = function(frame)
			if is_closed then return end
			if not view then
				local new_view = create_view()
				view = new_view
				on_opened(results.success(new_view))
			end
			handle_drawn_frame(frame)
		end,
		handle_exit = function(error_message)
			if is_closed then return end
			close()
			if view then callbacks.on_ended(error_message) else on_opened(results.failed(error_message)) end
		end,
		cancel = function()
			if is_closed or view then return end
			close()
			commands.stop()
			event_loop.schedule(function() on_opened({ discriminator = "stopped" }) end, event_loop.now_ms())
		end }
end

M.EngineCommands = EngineCommands
return M
