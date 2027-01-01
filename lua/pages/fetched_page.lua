-- Web pages as the site sends them: no script of theirs runs, so of those that are made by scripts there is only what they are without.
-- pages.webdriver_page has the others.
--
--   fetched({ tools, visitor, read, most_bytes }) -> a page.Web. visitor: net.url_fetcher's, whose cookies make it one visit. read:
--   pages.html's reader
local addresses = require("net.urls")
local http = require("net.http")
local message = require("mail.message")
local pages = require("pages.page")
local reading = require("pages.page_content")
local results = require("results")
local visiting = require("net.url_fetcher")
local xml = require("net.xml")

--: Options = { tools = results.EventLoop, visitor = visiting.UrlFetcher, read = Function({ String }, { xml.XmlElement }), most_bytes = Number }
--: local Running = results.Operation
--: local Told = results.ResultCallback(pages.Page)

return function(options)
	--: is(options, Options)
	local tools, visitor = options.tools, options.visitor
	local ask
	local function open(address, told)
		--: is(address, addresses.Url)
		--: is(told, Told)
		--: returns(Running)
		return ask({ method = "GET", url = address, headers = {}, body = "" }, told)
	end
	local function page_of(content, kind, address)
		--: is(content, String)
		--: is(kind, String)
		--: is(address, addresses.Url)
		--: returns(pages.Page)
		local charset = kind:match("[Cc][Hh][Aa][Rr][Ss][Ee][Tt]=\"?([%w_-]+)") or content:sub(1, 1024):match("<[Mm][Ee][Tt][Aa][^>]-[Cc][Hh][Aa][Rr][Ss][Ee][Tt]=[\"']?([%w_-]+)")
		local text = message.to_utf8(content:gsub("^\239\187\191", ""), (charset or "utf-8"):lower())
		if kind:lower():find("^text/plain") then
			return { address = addresses.serialize_url(address), title = "", language = "", text = text, links = {}, forms = {}, feeds = {}, facts = {} }
		end
		local seen = reading.extract(options.read(text), address)
		local links, forms = {}, {}
		--: is(links, List(pages.Link)); is(forms, List(pages.Form))
		for i, one in ipairs(seen.links) do
			links[i] = { text = one.text, address = one.address, relation = one.relation, open = function(told)
				local leads_to = addresses.parse_url(one.address)
				if not leads_to then return results.deliver_later(tools, told, results.failed("the address isn't valid")) end
				return open(leads_to, told)
			end }
		end
		for i, one in ipairs(seen.forms) do
			forms[i] = { name = one.name, fields = one.fields, button = one.button, submit = function(answers, told)
				local pairs_to_send, why = reading.create_form_data(one, answers)
				if not pairs_to_send then return results.deliver_later(tools, told, results.failed(why or "")) end
				if one.media == "multipart/form-data" and one.method == "POST" then return results.deliver_later(tools, told, results.failed("forms that upload files aren't supported")) end
				local parts = {}
				--: is(parts, List(String))
				for at, each in ipairs(pairs_to_send) do parts[at] = http.percent_encode(each.name):gsub("%%20", "+") .. "=" .. http.percent_encode((each.value:gsub("\r?\n", "\r\n"))):gsub("%%20", "+") end
				local body = table.concat(parts, "&")
				if one.method == "POST" then return ask({ method = "POST", url = one.address, headers = { { "Content-Type", "application/x-www-form-urlencoded" } }, body = body }, told) end
				local to = one.address
				return open({ scheme = to.scheme, userinfo = to.userinfo, host = to.host, port = to.port, path = to.path, query = body, fragment = nil }, told)
			end }
		end
		return { address = addresses.serialize_url(address), title = seen.title, language = seen.language, text = seen.text, links = links, forms = forms, feeds = seen.feeds, facts = seen.facts }
	end
	ask = function(request, told)
		--: is(request, visiting.UrlRequest)
		--: is(told, Told)
		--: returns(Running)
		local pieces, count, from, kind, status, reason, is_too_much = {}, 0, request.url, "", 0, "", false
		--: is(pieces, List(String))
		local running = nil
		--: is(running, Optional(Running))
		local own = visitor.request_url(request, { on_response_head = function(address, head)
			from, kind, status, reason = address, head.headers["content-type"] or "text/html", head.status, head.reason
		end, on_response_bytes = function(bytes)
			count = count + #bytes
			if is_too_much then return end
			pieces[#pieces + 1] = bytes
			if count > options.most_bytes then
				is_too_much = true
				if running then running.cancel() end
			end
		end, on_ended = function(trouble)
			if is_too_much then return told(results.failed("the page is too large")) end
			if trouble then return told(trouble) end
			if status == 429 or status == 503 then return told({ discriminator = "not now", error_message = reason }) end
			if status < 200 or status > 299 then return told(results.failed(("%d %s"):format(status, reason))) end
			local small = kind:lower()
			if not (small:find("html", 1, true) or small:find("^text/plain") or small:find("xml", 1, true)) then return told(results.failed("it isn't a web page, but " .. kind)) end
			told(results.success(page_of(table.concat(pieces), kind, from)))
		end })
		running = own
		return own
	end
	return { open = function(text, told)
		local address = addresses.parse_url(text)
		if not address then return results.deliver_later(tools, told, results.failed("the address isn't valid")) end
		return open(address, told)
	end }
end
