-- What is the same for all web engines that are spoken with from outside (pages.chromium, pages.webkit): what a page may ask for, what our own script does in
-- it, and most of a View. For impls.
--
--   steering.ORIGIN, steering.ADDRESS: where the engine is told that the page is. Nothing is there, and no such name can exist (RFC 6761)
--   steering.policy(runs_scripts): the Content-Security-Policy that the page is sent with
--   steering.written(address): an address as the engine has it -> as it was written in the page
--   steering.key(pressed) -> a Key: what the engines call it, and what is written with it
--   steering.PRESS, steering.SHOW: functions in JavaScript, for `this` being a node
--   steering.view(options, told) -> a Steered. told: once there is something to be seen. options: Options: tools, source, hearing: of the interface. hands: what
--     only this engine does. evaluate(script, told): runs it in a world of its own beside the page's, and tells the text it returns, or nil
--   Steered: wanted(Request): the engine is asked for something. answer(status, media_type, content): what the page gets, or answer(nil): it fails
--     ready(): the page is read. drew(picture). ended(why). is_over(), is_shown()
local engine = require("pages.engine")
local json = require("web.json")
local raster = require("draw.raster")
local results = require("results")

local M = {}

M.ORIGIN = "http://document.invalid"
-- As deep as nobody writes "../", so that it can be told apart from what begins with "/".
local DEEP = 24
M.ADDRESS = M.ORIGIN .. "/" .. ("-/"):rep(DEEP)
-- Below this are the links of the page, each as it was written.
local WRITTEN = "/written/"
-- A page with scripts can go somewhere by itself. It was the person if they did something this long before (ms).
local JUST_NOW_MS = 1000

--: Answer = Function({ Optional(String), String }, {})
--: Request = { address = String, is_going = Boolean, answer = Answer }
-- done: is called once the engine has dealt with it.
--: Done = Function({}, {})
--: Hands = { evaluate = Function({ String, Function({ Optional(String) }, {}) }, {}), resize = Function({ engine.Size }, {}), point = Function({ engine.Pointed, Done }, {}), key = Function({ engine.Pressed, Done }, {}), type = Function({ String, Done }, {}), read = Function({ results.Told(engine.Spoken) }, {}), press = Function({ engine.Spoken, Done }, {}), show = Function({ engine.Spoken, Done }, {}), stop = Function({}, {}) }
--: Options = { tools = results.Tools, source = engine.Source, hearing = engine.Hearing, hands = Hands }
--: Steered = { wanted = Function({ Request }, {}), ready = Function({}, {}), drew = Function({ raster.Image }, {}), ended = Function({ String }, {}), is_over = Function({}, { Boolean }), is_shown = Function({}, { Boolean }), stop = Function({}, {}) }

-- Without a word of its own, everything fails before it is asked for. What is left out of `sandbox` is forbidden: opening windows, sending forms, dialogs,
-- downloads, and with scripts forbidden also being sent on by <meta http-equiv=refresh>. Sound and video come only from the page itself, as WebKit
-- stands still when such a request is answered from outside.
function M.policy(runs_scripts)
	--: is(runs_scripts, Boolean)
	return "sandbox" .. (runs_scripts and " allow-scripts" or "") .. "; default-src 'none'; style-src http: https: data: 'unsafe-inline'; img-src http: https: data: blob:; font-src http: https: data:; media-src data: blob:; form-action 'none'"
		.. (runs_scripts and "; script-src http: https: data: blob: 'unsafe-inline' 'unsafe-eval'; connect-src http: https: data: blob:; webrtc 'block'" or "")
end

local function decoded(text)
	--: is(text, String)
	return (text:gsub("%%(%x%x)", function(digits)
		--: is(digits, String)
		return string.char(tonumber(digits, 16) or 0)
	end))
end
--: is_function(decoded, { String }, { String })

function M.written(address)
	--: is(address, String)
	if address:sub(1, #M.ORIGIN + 1) ~= M.ORIGIN .. "/" then return address end
	local path = address:sub(#M.ORIGIN + 1)
	if path:sub(1, #WRITTEN) == WRITTEN then return decoded(path:sub(#WRITTEN + 1)) end
	local depth, at = 0, 2
	while depth < DEEP and path:sub(at, at + 1) == "-/" do
		depth, at = depth + 1, at + 2
	end
	-- Less than half of it left is no "../": it began with "/".
	if depth < DEEP / 2 then return path end
	return ("../"):rep(DEEP - depth) .. path:sub(at)
end
--: is_function(M.written, { String }, { String })

-- Runs in the page, but in a world of its own: scripts of the page see nothing of it. `what` and `value` are put before it.
-- Attributes of the page can hide what `document` has (<img name=body>), so that is taken from where it's defined.
local SCRIPT = [==[
const of = (proto, name, it) => Object.getOwnPropertyDescriptor(proto, name).get.call(it)
const root = of(Document.prototype, "documentElement", document), body = of(Document.prototype, "body", document) || root
const all = (what) => [...Document.prototype.querySelectorAll.call(document, what)]
const scroller = of(Document.prototype, "scrollingElement", document) || root
const active = of(Document.prototype, "activeElement", document)
const selection = window.getSelection()
const isField = active instanceof HTMLTextAreaElement || active instanceof HTMLInputElement
const place = () => { const most = scroller.scrollHeight - innerHeight; return most > 0 ? Math.min(1, Math.max(0, scroller.scrollTop / most)) : 0 }
const doing = {
	place: () => String(place()),
	go: () => { scroller.scrollTo({ top: value * (scroller.scrollHeight - innerHeight), behavior: "instant" }); return "" },
	copy: () => isField && active.selectionStart !== null && active.selectionStart !== active.selectionEnd ? active.value.slice(active.selectionStart, active.selectionEnd) : selection.toString(),
	select_all: () => { if (isField) active.select(); else selection.selectAllChildren(body); return "" },
	// Links are changed to addresses that say how they were written, as some would leave nothing to be heard: mailto:, or in a window of its own.
	// What isn't loaded at all is told once.
	ready: () => {
		const base = all("base[href]")[0]
		for (const one of all("base[target]")) one.removeAttribute("target")
		for (const one of all("a[href], area[href]")) {
			const written = Element.prototype.getAttribute.call(one, "href").trim()
			for (const name of ["target", "ping", "download"]) Element.prototype.removeAttribute.call(one, name)
			if (written === "" || written.startsWith("#") || /^javascript:/i.test(written)) continue
			let whole = written
			if (base) try { whole = new URL(written, base.href).href } catch { continue }
			Element.prototype.setAttribute.call(one, "href", ORIGIN + "/written/" + encodeURIComponent(whole.toWellFormed()))
		}
		const missing = new Set()
		for (const [what, name] of [["iframe", "src"], ["frame", "src"], ["embed", "src"], ["object", "data"], ["video", "src"], ["audio", "src"], ["source", "src"]])
			for (const one of all(what + "[" + name + "]")) {
				const written = Element.prototype.getAttribute.call(one, name).trim()
				if (written && !/^(data|about|javascript|blob):/i.test(written)) missing.add(base ? new URL(written, base.href).href : written)
			}
		return JSON.stringify([...missing])
	},
	find: () => {
		const state = globalThis.found ??= { wanted: "", at: -1 }, marks = CSS.highlights
		marks?.delete("found")
		// "<by> <wanted>"
		const by = parseInt(value), wanted = value.slice(value.indexOf(" ") + 1).replace(/\s+/g, " ").toLowerCase()
		if (wanted === "") { state.wanted = ""; selection.removeAllRanges(); return "0 0 " }
		// The text as it is seen: white space is one space, and a new block isn't the same line. where[i]: the node and offset of its letter i.
		let text = "", last = null
		const nodes = [], offsets = [], seen = new Map()
		const block = (one) => { while (one && one !== body && getComputedStyle(one).display.startsWith("inline")) one = one.parentElement; return one }
		const walker = Document.prototype.createTreeWalker.call(document, body, NodeFilter.SHOW_TEXT)
		for (let node; (node = walker.nextNode());) {
			const parent = node.parentElement
			let about = seen.get(parent)
			if (!about) seen.set(parent, about = { shown: Element.prototype.checkVisibility.call(parent, { visibilityProperty: true }) && !(parent instanceof HTMLTextAreaElement), block: block(parent) })
			if (!about.shown) continue
			if (about.block !== last) { text += "\n"; nodes.push(null); offsets.push(0); last = about.block }
			const data = node.data
			for (let i = 0; i < data.length; i++) {
				const is_space = /\s/.test(data[i])
				if (is_space && /\s$/.test(text.slice(-1))) continue
				const small = data[i].toLowerCase()
				text += is_space ? " " : small.length === 1 ? small : data[i]
				nodes.push(node); offsets.push(i)
			}
		}
		const ranges = [], places = []
		for (let at = 0; (at = text.indexOf(wanted, at)) >= 0; at += wanted.length) {
			const range = new Range(), to = at + wanted.length - 1
			if (!nodes[at] || !nodes[to]) continue
			range.setStart(nodes[at], offsets[at]); range.setEnd(nodes[to], offsets[to] + 1)
			ranges.push(range); places.push(at)
		}
		if (ranges.length === 0) { state.wanted = ""; selection.removeAllRanges(); return "0 0 " }
		if (state.wanted === wanted && by !== 0) state.at = (((state.at + by) % ranges.length) + ranges.length) % ranges.length
		else {
			// Beginning with what can be seen.
			state.wanted = wanted
			state.at = Math.max(0, ranges.findIndex((one) => one.getBoundingClientRect().bottom > 0))
		}
		if (marks) {
			if (!state.sheet) { state.sheet = new CSSStyleSheet(); state.sheet.replaceSync("::highlight(found) { background-color: #ffe08a; color: #000 }") }
			if (!document.adoptedStyleSheets.includes(state.sheet)) document.adoptedStyleSheets.push(state.sheet)
			marks.set("found", new Highlight(...ranges))
		}
		const range = ranges[state.at], box = range.getBoundingClientRect()
		selection.removeAllRanges(); selection.addRange(range)
		if (box.top < 0 || box.bottom > innerHeight || box.left < 0 || box.right > innerWidth) range.startContainer.parentElement.scrollIntoView({ block: "center", inline: "nearest", behavior: "instant" })
		// What is around it in the same block, in whole words.
		const at = places[state.at], start = text.lastIndexOf("\n", at) + 1, stop = text.indexOf("\n", at)
		const before = text.slice(start, at), after = text.slice(at + wanted.length, stop < 0 ? undefined : stop)
		return ranges.length + " " + (state.at + 1) + " " + ((before.length > 40 ? before.slice(-40).replace(/^\S*\s/, "") : before) + wanted + (after.length > 40 ? after.slice(0, 40).replace(/\s\S*$/, "") : after)).trim()
	},
}
return doing[what]()
]==]

M.PRESS = [==[function () {
	const one = this.nodeType === 1 ? this : this.parentElement
	one.scrollIntoView({ block: "nearest", inline: "nearest", behavior: "instant" })
	if (one instanceof HTMLElement) { HTMLElement.prototype.focus.call(one); HTMLElement.prototype.click.call(one) }
	else one.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true, view: window }))
}]==]
M.SHOW = [==[function () { (this.nodeType === 1 ? this : this.parentElement).scrollIntoView({ block: "center", inline: "nearest", behavior: "instant" }) }]==]

--: Key = { key = String, code = String, number = Number, text = Optional(String) }
-- number: Windows' virtual key code, which is what both protocols have for a key.
local KEYS = { up = { "ArrowUp", 38 }, down = { "ArrowDown", 40 }, left = { "ArrowLeft", 37 }, right = { "ArrowRight", 39 }, page_up = { "PageUp", 33 }, page_down = { "PageDown", 34 },
	home = { "Home", 36 }, ["end"] = { "End", 35 }, enter = { "Enter", 13 }, escape = { "Escape", 27 }, tab = { "Tab", 9 }, backspace = { "Backspace", 8 }, delete = { "Delete", 46 }, space = { " ", 32 } }
--: is(KEYS, Map(String, { String, Number }))

function M.key(pressed)
	--: is(pressed, engine.Pressed)
	local known, name = KEYS[pressed.key], pressed.key
	local text = not pressed.ctrl and not pressed.alt and pressed.text or nil
	if known then
		return { key = known[1], code = name == "space" and "Space" or known[1], number = known[2], text = name == "enter" and "\r" or name == "space" and not pressed.ctrl and " " or nil }
	end
	local letter = name:match("^%a$")
	return { key = pressed.text or name, code = letter and "Key" .. letter:upper() or name:match("^%d$") and "Digit" .. name or "", number = (letter or name:match("^%d$")) and name:upper():byte() or 0, text = text }
end
--: is_function(M.key, { engine.Pressed }, { Key })

function M.script(what, value)
	--: is(what, String)
	--: is(value, json.Json)
	return "(() => {\nconst ORIGIN = " .. json.text(M.ORIGIN) .. ", what = " .. json.text(what) .. ", value = " .. json.write(value) .. "\n" .. SCRIPT .. "})()"
end
--: is_function(M.script, { String, json.Json }, { String })

-- Engines take what the pointer and the keys do on another way than what is asked of the page, so one can overtake the other. So whatever isn't the pointer or a
-- key waits for all before it, and these wait for it, but not for each other. start(done): done has to be called once it's over.
--: Waiting = { is_input = Boolean, start = Function({ Done }, {}) }
function M.in_order()
	local queue, inputs, others = {}, 0, 0 --: is(queue, List(Waiting))
	local function go_on()
		while true do
			local first = queue[1]
			if not first or others > 0 or not first.is_input and inputs > 0 then return end
			table.remove(queue, 1)
			if first.is_input then inputs = inputs + 1 else others = others + 1 end
			local is_done = false
			first.start(function()
				if is_done then return end
				is_done = true
				if first.is_input then inputs = inputs - 1 else others = others - 1 end
				go_on()
			end)
		end
	end
	--: is_function(go_on, {}, {})
	return function(is_input, start)
		--: is(is_input, Boolean)
		--: is(start, Function({ Done }, {}))
		queue[#queue + 1] = { is_input = is_input, start = start }
		go_on()
	end
end
--: is_function(M.in_order, {}, { Function({ Boolean, Function({ Done }, {}) }, {}) })

function M.view(options, told)
	--: is(options, Options)
	--: is(told, results.Told(engine.View))
	local tools, source, hearing, hands = options.tools, options.source, options.hearing, options.hands
	local is_over, is_ready = false, false
	local place, acted_ms, view = 0, -math.huge, nil --: is(view, Optional(engine.View))
	local loading, was_told = {}, {}
	--: is(loading, Map(Request, results.Running)); is(was_told, Map(String, Boolean))

	local order = M.in_order()
	local function evaluate(script, hear)
		--: is(script, String)
		--: is(hear, Function({ Optional(String) }, {}))
		order(false, function(done)
			hands.evaluate(script, function(text)
				hear(text)
				done()
			end)
		end)
	end

	local function finish()
		is_over = true
		for _, running in pairs(loading) do running.stop() end
		loading = {}
	end
	local function missed(address)
		--: is(address, String)
		if is_over or was_told[address] then return end
		was_told[address] = true
		hearing.asked_for({ address = address, is_link = false })
	end
	local function ask(what, value, hear)
		--: is(what, String)
		--: is(value, json.Json)
		--: is(hear, Function({ Optional(String) }, {}))
		if is_over then return end
		evaluate(M.script(what, value), function(text) if not is_over then hear(text) end end)
	end
	--: is_function(ask, { String, json.Json, Function({ Optional(String) }, {}) }, {})
	local function did() acted_ms = tools.now_ms() end
	local function nothing() end

	-- Asks our script, and tells what it said unless it was stopped before.
	local function telling(what, value, hear, read)
		--: is(what, String)
		--: is(value, json.Json)
		--: is(hear, results.Told(T))
		--: is(read, Function({ String }, { Optional(T) }))
		if is_over then return results.later(tools, hear, results.failed("the page is no longer open")) end
		local is_told = false
		local function tell(result)
			--: is(result, results.Result(T))
			if is_told then return end
			is_told = true
			hear(result)
		end
		--: is_function(tell, { results.Result(T) }, {})
		evaluate(M.script(what, value), function(text)
			local found = text and read(text)
			if found ~= nil then tell({ is = "done", value = found }) else tell(results.failed("the page didn't answer")) end
		end)
		return { stop = function() tools.wake(function() tell({ is = "stopped" }) end, tools.now_ms()) end }
	end
	--: is_function(telling, { String, json.Json, results.Told(T), Function({ String }, { Optional(T) }) }, { results.Running })

	local function found_in(text)
		--: is(text, String)
		local count, at, said = text:match("^(%d+) (%d+) (.*)$")
		local many, which = tonumber(count or ""), tonumber(at or "")
		if not many or not which then return nil end
		return { count = many, at = which, said = said or "" }
	end
	--: is_function(found_in, { String }, { Optional(engine.Found) })

	local function build()
		return { resize = function(size) if not is_over then hands.resize(size) end end,
			point = function(pointed)
				if is_over then return end
				if pointed.does == "down" or pointed.does == "up" then did() end
				order(true, function(done) hands.point(pointed, done) end)
			end,
			key = function(pressed)
				if is_over then return end
				did()
				order(true, function(done) hands.key(pressed, done) end)
			end,
			type = function(text) if not is_over and text ~= "" then order(false, function(done) hands.type(text, done) end) end end,
			find = function(wanted, by, hear) return telling("find", ("%d "):format(by) .. wanted, hear, found_in) end,
			copy = function(hear) return telling("copy", "", hear, function(text) return text end) end,
			select_all = function() ask("select_all", "", nothing) end,
			read = function(hear)
				if is_over then return results.later(tools, hear, results.failed("the page is no longer open")) end
				local is_told = false
				local function tell(result)
					if is_told then return end
					is_told = true
					hear(result)
				end
				--: is(tell, results.Told(engine.Spoken))
				order(false, function(done)
					hands.read(function(result)
						tell(result)
						done()
					end)
				end)
				return { stop = function() tools.wake(function() tell({ is = "stopped" }) end, tools.now_ms()) end }
			end,
			press = function(spoken)
				if is_over then return end
				did()
				order(false, function(done) hands.press(spoken, done) end)
			end,
			show = function(spoken) if not is_over then order(false, function(done) hands.show(spoken, done) end) end end,
			place = function() return place end,
			go = function(to) ask("go", math.max(0, math.min(1, to)), nothing) end,
			close = function()
				if is_over then return end
				finish()
				hands.stop()
			end }
	end
	--: is_function(build, {}, { engine.View })

	local function draw(picture)
		--: is(picture, raster.Image)
		hearing.drew(picture)
		if is_over then return end
		ask("place", "", function(text) place = tonumber(text or "") or place end)
		hearing.changed()
	end

	local function wanted(request)
		--: is(request, Request)
		local address = M.written(request.address)
		if is_over then return end
		if request.is_going then
			request.answer(nil, "")
			-- Without scripts nothing but a link goes anywhere, as the policy forbids the rest.
			if not source.runs_scripts or tools.now_ms() - acted_ms < JUST_NOW_MS then return hearing.asked_for({ address = address, is_link = true }) end
			return missed(address)
		end
		local load = source.load
		if not load then
			request.answer(nil, "")
			return missed(address)
		end
		loading[request] = load(address, function(result)
			loading[request] = nil
			if is_over then return end
			if result.is == "done" then return request.answer(result.value.content, result.value.media_type) end
			request.answer(nil, "")
			missed(address)
		end)
	end
	return { wanted = wanted, is_over = function() return is_over end, is_shown = function() return view ~= nil end,
		ready = function()
			if is_ready then return end
			is_ready = true
			ask("ready", "", function(text)
				local missing = text and json.read(text)
				if type(missing) ~= "table" or missing.is ~= "list" then return end
				for _, one in ipairs(missing.items) do if type(one) == "string" then missed(one) end end
			end)
		end,
		drew = function(picture)
			if is_over then return end
			if not view then
				local own = build()
				view = own
				told(results.done(own))
			end
			draw(picture)
		end,
		ended = function(why)
			if is_over then return end
			finish()
			if view then hearing.ended(why) else told(results.failed(why)) end
		end,
		stop = function()
			if is_over or view then return end
			finish()
			hands.stop()
			tools.wake(function() told({ is = "stopped" }) end, tools.now_ms())
		end }
end
--: is_function(M.view, { Options, results.Told(engine.View) }, { Steered })

return M
