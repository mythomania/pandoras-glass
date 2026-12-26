-- Web pages as the site sends them: no script of theirs runs, so of those that are made by scripts there is only what they are without. pages.in_browser has the others.
--
--   fetched({ tools, visitor, read, most_bytes }) -> a page.Web. visitor: net.visiting's, whose cookies make it one visit. read: pages.html's reader
local addresses = require("net.addresses")
local http = require("net.http")
local message = require("mails.message")
local pages = require("pages.page")
local reading = require("pages.reading")
local results = require("results")
local visiting = require("net.visiting")
local xml = require("net.xml")

--: Options = { tools = results.Tools, visitor = visiting.Visitor, read = Function({ String }, { xml.Element }), most_bytes = Number }
--: local Running = results.Running
--: local Told = results.Told(pages.Page)

return function(options)
	--: is(options, Options)
	local tools, visitor = options.tools, options.visitor
	local ask
	local function open(address, told)
		--: is(address, addresses.Address)
		--: is(told, Told)
		return ask({ method = "GET", address = address, headers = {}, body = "" }, told)
	end
	--: is_function(open, { addresses.Address, Told }, { Running })
	local function page_of(content, kind, address)
		--: is(content, String)
		--: is(kind, String)
		--: is(address, addresses.Address)
		local charset = kind:match("[Cc][Hh][Aa][Rr][Ss][Ee][Tt]=\"?([%w_-]+)") or content:sub(1, 1024):match("<[Mm][Ee][Tt][Aa][^>]-[Cc][Hh][Aa][Rr][Ss][Ee][Tt]=[\"']?([%w_-]+)")
		local text = message.to_utf8(content:gsub("^\239\187\191", ""), (charset or "utf-8"):lower())
		if kind:lower():find("^text/plain") then
			return { address = addresses.write(address), title = "", language = "", text = text, links = {}, forms = {}, feeds = {}, facts = {} }
		end
		local seen = reading.reading(options.read(text), address)
		local links, forms = {}, {}
		--: is(links, List(pages.Link)); is(forms, List(pages.Form))
		for i, one in ipairs(seen.links) do
			links[i] = { text = one.text, address = one.address, relation = one.relation, open = function(told)
				local leads_to = addresses.read(one.address)
				if not leads_to then return results.later(tools, told, results.failed("it isn't an address")) end
				return open(leads_to, told)
			end }
		end
		for i, one in ipairs(seen.forms) do
			forms[i] = { name = one.name, fields = one.fields, button = one.button, send = function(answers, told)
				local pairs_to_send, why = reading.with(one, answers)
				if not pairs_to_send then return results.later(tools, told, results.failed(why or "")) end
				if one.media == "multipart/form-data" and one.method == "POST" then return results.later(tools, told, results.failed("this form is one for files, which can't be sent here")) end
				local parts = {}
				--: is(parts, List(String))
				for at, each in ipairs(pairs_to_send) do parts[at] = http.escape(each.name):gsub("%%20", "+") .. "=" .. http.escape((each.value:gsub("\r?\n", "\r\n"))):gsub("%%20", "+") end
				local body = table.concat(parts, "&")
				if one.method == "POST" then return ask({ method = "POST", address = one.address, headers = { { "Content-Type", "application/x-www-form-urlencoded" } }, body = body }, told) end
				local to = one.address
				return open({ scheme = to.scheme, login = to.login, host = to.host, port = to.port, path = to.path, query = body, fragment = nil }, told)
			end }
		end
		return { address = addresses.write(address), title = seen.title, language = seen.language, text = seen.text, links = links, forms = forms, feeds = seen.feeds, facts = seen.facts }
	end
	--: is_function(page_of, { String, String, addresses.Address }, { pages.Page })
	ask = function(request, told)
		--: is(request, visiting.Request)
		--: is(told, Told)
		local pieces, count, from, kind, status, reason, is_over = {}, 0, request.address, "", 0, "", false
		--: is(pieces, List(String))
		local running = nil
		--: is(running, Optional(Running))
		local function finish(result)
			--: is(result, results.Result(pages.Page))
			if is_over then return end
			is_over = true
			told(result)
		end
		--: is_function(finish, { results.Result(pages.Page) }, {})
		local own = visitor.ask(request, { head = function(address, head)
			from, kind, status, reason = address, head.headers["content-type"] or "text/html", head.status, head.reason
		end, body = function(bytes)
			count = count + #bytes
			pieces[#pieces + 1] = bytes
			if count > options.most_bytes and not is_over then
				if running then running.stop() end
				tools.wake(function() finish(results.failed("it's too much for a page")) end, tools.now_ms())
			end
		end, ended = function(trouble)
			if trouble then return finish(trouble) end
			if status == 429 or status == 503 then return finish({ is = "not now", why = reason }) end
			if status < 200 or status > 299 then return finish(results.failed(("%d %s"):format(status, reason))) end
			local small = kind:lower()
			if not (small:find("html", 1, true) or small:find("^text/plain") or small:find("xml", 1, true)) then return finish(results.failed("it isn't a page, but " .. kind)) end
			finish(results.done(page_of(table.concat(pieces), kind, from)))
		end })
		running = own
		return own
	end
	--: is_function(ask, { visiting.Request, Told }, { Running })
	return { open = function(text, told)
		local address = addresses.read(text)
		if not address then return results.later(tools, told, results.failed("it isn't an address")) end
		return open(address, told)
	end }
end
