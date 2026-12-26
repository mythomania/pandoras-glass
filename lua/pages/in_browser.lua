-- Web pages in a real browser, by WebDriver (https://www.w3.org/TR/webdriver2/), so scripts run and there is what they make. For browsers that have a driver, such as
-- Chromium and Firefox. The browser is one for this alone, without what the user has in theirs.
--
--   in_browser({ tools, connection, read, capabilities, settle_ms }) -> a page.Web, and close(told), which ends the browser
--     connection: services.webdriver's. read: pages.html's reader. capabilities: Json: what kind of browser, and how it starts
--     settle_ms: how long the page has to stay the same until it's read; a page that never does is read after ten times that
-- It has one window. A form is sent on its page: if another one is there by now, that is opened again before, and what was typed there is lost.
local addresses = require("net.addresses")
local json = require("web.json")
local outcomes = require("services.outcomes")
local pages = require("pages.page")
local reading = require("pages.reading")
local results = require("results")
local schema = require("net.schema")
local services = require("net.service")
local webdriver = require("services.webdriver")
local xml = require("net.xml")

--: Options = { tools = results.Tools, connection = services.Connection, read = Function({ String }, { xml.Element }), capabilities = json.Json, settle_ms = Number }
--: local Running = results.Running
--: local Told = results.Told(pages.Page)
--: Fail = Function({ results.Trouble }, {})
--: extends(results.Told(T), Fail)

-- Fills in as a user does, so that scripts of the page hear of it, and presses the button. arguments: number of the form, { { name, value } }.
local SEND = [[
const [at, answers] = arguments, form = document.querySelectorAll("form")[at - 1]
if (!form) return "the form isn't there any more"
const wanted = new Map()
for (const [name, value] of answers) wanted.set(name, [...(wanted.get(name) || []), value])
for (const one of form.elements) {
	if (!one.name || one.disabled || one.type == "hidden" || one.type == "file" || /^(submit|button|image|reset)$/.test(one.type)) continue
	const values = wanted.get(one.name) || []
	if (one.type == "checkbox" || one.type == "radio") { if (one.checked != values.includes(one.value)) one.click() }
	else if (one.tagName == "SELECT") for (const option of one.options) option.selected = values.includes(option.value)
	else {
		const own = one.tagName == "TEXTAREA" ? HTMLTextAreaElement : HTMLInputElement
		Object.getOwnPropertyDescriptor(own.prototype, "value").set.call(one, values.shift() ?? "")
	}
	one.dispatchEvent(new Event("input", { bubbles: true }))
	one.dispatchEvent(new Event("change", { bubbles: true }))
}
const button = [...form.elements].find(one => one.type == "submit" || one.type == "image")
button ? button.click() : form.requestSubmit()
return ""
]]
local LOOK = "return [document.readyState, document.documentElement ? document.documentElement.outerHTML.length : 0, location.href].join(' ')"

return function(options)
	--: is(options, Options)
	local tools, connection = options.tools, options.connection
	local session, count = nil, 0
	--: is(session, Optional(String))
	-- One thing after the other, as there is one window.
	local waiting, is_busy = {}, false
	--: is(waiting, List(Function({}, {})))
	local function next_one()
		local one = table.remove(waiting, 1)
		is_busy = one ~= nil
		if one then one() end
	end
	local function in_turn(told, start)
		--: is(told, Told)
		--: is(start, Function({ results.Steps, Told }, {}))
		local steps, is_over = results.steps(), false
		local function finish(result)
			--: is(result, results.Result(pages.Page))
			if is_over then return end
			is_over = true
			if not steps.is_stopped() then told(result) end
			next_one()
		end
		--: is(finish, Told)
		waiting[#waiting + 1] = function()
			if steps.is_stopped() then return next_one() end
			start(steps, finish)
		end
		if not is_busy then
			is_busy = true
			tools.wake(next_one, tools.now_ms())
		end
		local running = steps.running
		return { stop = function()
			running.stop()
			if not is_over and is_busy then tools.wake(function() if not is_over then
				is_over = true
				next_one()
			end end, tools.now_ms()) end
		end }
	end
	--: is_function(in_turn, { Told, Function({ results.Steps, Told }, {}) }, { Running })

	local function with_session(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Fail)
		--: is(next_, Function({ String }, {}))
		local own = session
		if own then return next_(own) end
		steps.now(webdriver.newSession(connection, { body = { capabilities = options.capabilities } }, function(answer, outcome)
			if not answer then return fail(outcomes.trouble(outcome, false)) end
			session = answer.value.sessionId
			next_(answer.value.sessionId)
		end))
	end
	--: is_function(with_session, { results.Steps, Fail, Function({ String }, {}) }, {})
	local function script(steps, own, text, arguments, fail, next_)
		--: is(steps, results.Steps)
		--: is(own, String)
		--: is(text, String)
		--: is(arguments, List(json.Json))
		--: is(fail, Fail)
		--: is(next_, Function({ String }, {}))
		steps.now(webdriver.executeScript(connection, { session = own, body = { script = text, args = arguments } }, function(answer, outcome)
			if not answer then return fail(outcomes.trouble(outcome, true)) end
			next_(schema.text(answer.value) or "")
		end))
	end
	--: is_function(script, { results.Steps, String, String, List(json.Json), Fail, Function({ String }, {}) }, {})

	local go, page_of
	-- Once nothing changes any more.
	local function settle(steps, own, told)
		--: is(steps, results.Steps)
		--: is(own, String)
		--: is(told, Told)
		local last, since, first = "", tools.now_ms(), tools.now_ms()
		local function look()
			if steps.is_stopped() then return end
			script(steps, own, LOOK, {}, told, function(state)
				local now = tools.now_ms()
				if state ~= last then last, since = state, now end
				if not (state:find("^complete ") and now - since >= options.settle_ms) and now - first < 10 * options.settle_ms then return tools.wake(look, now + options.settle_ms / 5) end
				steps.now(webdriver.getPageSource(connection, { session = own }, function(answer, outcome)
					if not answer then return told(outcomes.trouble(outcome, false)) end
					local address = addresses.read(state:match("^%S+ %S+ (.*)$") or "")
					-- Chromium shows one of its own if there is none.
					if not address or address.scheme ~= "http" and address.scheme ~= "https" then return told(results.failed("the browser found no page there")) end
					count = count + 1
					told(results.done(page_of(answer.value, address, count)))
				end))
			end)
		end
		--: is_function(look, {}, {})
		look()
	end
	--: is_function(settle, { results.Steps, String, Told }, {})
	page_of = function(content, address, at)
		--: is(content, String)
		--: is(address, addresses.Address)
		--: is(at, Number)
		local seen = reading.reading(options.read(content), address)
		local own_address, links, forms = addresses.write(address), {}, {}
		--: is(links, List(pages.Link)); is(forms, List(pages.Form))
		for i, one in ipairs(seen.links) do links[i] = { text = one.text, address = one.address, relation = one.relation, open = function(told) return go(one.address, told) end } end
		for i, one in ipairs(seen.forms) do
			forms[i] = { name = one.name, fields = one.fields, button = one.button, send = function(answers, told)
				local pairs_to_send, why = reading.with(one, answers)
				if not pairs_to_send then return results.later(tools, told, results.failed(why or "")) end
				local list = {}
				--: is(list, List(json.Json))
				for _, each in ipairs(pairs_to_send) do if not each.is_hidden then list[#list + 1] = { is = "list", items = { each.name, each.value } } end end
				return in_turn(told, function(steps, finish)
					with_session(steps, finish, function(own)
						local function send()
							script(steps, own, SEND, { one.at, { is = "list", items = list } }, finish, function(problem)
								if problem ~= "" then return finish(results.failed(problem)) end
								settle(steps, own, finish)
							end)
						end
						if count == at then return send() end
						steps.now(webdriver.navigateTo(connection, { session = own, body = { url = own_address } }, function(answer, outcome) if outcome.is == "answer" then send() else finish(outcomes.trouble(outcome, false)) end end))
					end)
				end)
			end }
		end
		return { address = own_address, title = seen.title, language = seen.language, text = seen.text, links = links, forms = forms, feeds = seen.feeds, facts = seen.facts }
	end
	--: is_function(page_of, { String, addresses.Address, Number }, { pages.Page })
	go = function(address, told)
		--: is(address, String)
		--: is(told, Told)
		return in_turn(told, function(steps, finish)
			local read = addresses.read(address)
			if not read or read.scheme ~= "http" and read.scheme ~= "https" then return finish(results.failed("it isn't an address of a page")) end
			with_session(steps, finish, function(own)
				steps.now(webdriver.navigateTo(connection, { session = own, body = { url = addresses.write(read) } }, function(_, outcome)
					if outcome.is ~= "answer" then return finish(outcomes.trouble(outcome, false)) end
					script(steps, own, "return String((performance.getEntriesByType('navigation')[0] || {}).responseStatus || '')", {}, finish, function(status)
						local number = tonumber(status) or 200
						if number >= 400 then
							count = count + 1
							return finish((number == 503 or number == 429) and { is = "not now", why = status } or results.failed(status))
						end
						settle(steps, own, finish)
					end)
				end))
			end)
		end)
	end
	--: is_function(go, { String, Told }, { Running })
	local web = { open = go } --: is(web, pages.Web)
	return web, function(told)
		--: is(told, results.Told(results.Nothing))
		local own = session
		session = nil
		if not own then return results.later(tools, told, results.nothing) end
		return webdriver.deleteSession(connection, { session = own }, function(_, outcome) if outcome.is == "answer" then told(results.nothing) else told(outcomes.trouble(outcome, true)) end end)
	end
end
