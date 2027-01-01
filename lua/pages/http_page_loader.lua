-- Loads web pages with HTTP requests. No script of a page runs, so content that scripts create is missing. pages.webdriver_page_loader
-- includes it.
local urls = require("net.urls")
local http = require("net.http")
local message = require("mail.message")
local page = require("pages.page")
local page_content = require("pages.page_content")
local results = require("results")
local url_fetchers = require("net.url_fetcher")
local xml = require("net.xml")

local M = {}

-- url_fetcher: keeps the cookies of the pages that it loads, if it was created with has_cookies.
-- parse_html: from pages.html.create_xml_tree_parser. max_bytes: loading a larger page fails.
--: HttpPageLoaderOptions = { event_loop = results.EventLoop, url_fetcher = url_fetchers.UrlFetcher, parse_html = Function({ String }, { xml.XmlElement }), max_bytes = Number }
--: local Running = results.Operation
--: local PageCallback = results.ResultCallback(page.Page)

function M.create_page_loader(options)
	--: is(options, HttpPageLoaderOptions)
	--: returns(page.PageLoader)
	local event_loop, url_fetcher = options.event_loop, options.url_fetcher
	local send_request
	local function open_url(url, callback)
		--: is(url, urls.Url)
		--: is(callback, PageCallback)
		--: returns(Running)
		return send_request({ method = "GET", url = url, headers = {}, body = "" }, callback)
	end
	local function create_page(content, content_type, url)
		--: is(content, String)
		--: is(content_type, String)
		--: is(url, urls.Url)
		--: returns(page.Page)
		local charset = content_type:match("[Cc][Hh][Aa][Rr][Ss][Ee][Tt]=\"?([%w_-]+)") or content:sub(1, 1024):match("<[Mm][Ee][Tt][Aa][^>]-[Cc][Hh][Aa][Rr][Ss][Ee][Tt]=[\"']?([%w_-]+)")
		local text = message.to_utf8(content:gsub("^\239\187\191", ""), (charset or "utf-8"):lower())
		if content_type:lower():find("^text/plain") then
			return { url = urls.serialize_url(url), title = "", language = "", text = text, links = {}, forms = {}, feeds = {}, structured_data_items = {} }
		end
		local extracted_content = page_content.extract_page_content(options.parse_html(text), url)
		local links, forms = {}, {}
		--: is(links, List(page.Link)); is(forms, List(page.Form))
		for i, extracted_link in ipairs(extracted_content.links) do
			links[i] = { text = extracted_link.text, url = extracted_link.url, relation = extracted_link.relation, load_target_page = function(callback)
				local target_url = urls.parse_url(extracted_link.url)
				if not target_url then return results.deliver_later(event_loop, callback, results.failed("the address isn't valid")) end
				return open_url(target_url, callback)
			end }
		end
		for i, extracted_form in ipairs(extracted_content.forms) do
			forms[i] = { name = extracted_form.name, fields = extracted_form.fields, submit_button_label = extracted_form.submit_button_label, submit = function(answers, callback)
				local entries, error_message = page_content.create_form_data(extracted_form, answers)
				if not entries then return results.deliver_later(event_loop, callback, results.failed(error_message or "")) end
				if extracted_form.encoding_type == "multipart/form-data" and extracted_form.method == "POST" then return results.deliver_later(event_loop, callback, results.failed("forms that upload files aren't supported")) end
				local encoded_entries = {}
				--: is(encoded_entries, List(String))
				for entry_index, entry in ipairs(entries) do encoded_entries[entry_index] = http.percent_encode(entry.name):gsub("%%20", "+") .. "=" .. http.percent_encode((entry.value:gsub("\r?\n", "\r\n"))):gsub("%%20", "+") end
				local body = table.concat(encoded_entries, "&")
				if extracted_form.method == "POST" then return send_request({ method = "POST", url = extracted_form.target_url, headers = { { "Content-Type", "application/x-www-form-urlencoded" } }, body = body }, callback) end
				local target_url = extracted_form.target_url
				return open_url({ scheme = target_url.scheme, userinfo = target_url.userinfo, host = target_url.host, port = target_url.port, path = target_url.path, query = body, fragment = nil }, callback)
			end }
		end
		return { url = urls.serialize_url(url), title = extracted_content.title, language = extracted_content.language, text = extracted_content.text, links = links, forms = forms, feeds = extracted_content.feeds, structured_data_items = extracted_content.structured_data_items }
	end
	send_request = function(request, callback)
		--: is(request, url_fetchers.UrlRequest)
		--: is(callback, PageCallback)
		--: returns(Running)
		local body_parts, byte_count, page_url, content_type, status, reason, is_too_large = {}, 0, request.url, "", 0, "", false
		--: is(body_parts, List(String))
		local operation = nil
		--: is(operation, Optional(Running))
		local started_operation = url_fetcher.request_url(request, { on_response_head = function(response_url, head)
			page_url, content_type, status, reason = response_url, head.headers["content-type"] or "text/html", head.status, head.reason
		end, on_response_bytes = function(bytes)
			byte_count = byte_count + #bytes
			if is_too_large then return end
			body_parts[#body_parts + 1] = bytes
			if byte_count > options.max_bytes then
				is_too_large = true
				if operation then operation.cancel() end
			end
		end, on_ended = function(error_result)
			if is_too_large then return callback(results.failed("the page is too large")) end
			if error_result then return callback(error_result) end
			if status == 429 or status == 503 then return callback({ discriminator = "not now", error_message = reason }) end
			if status < 200 or status > 299 then return callback(results.failed(("%d %s"):format(status, reason))) end
			local lowercase_type = content_type:lower()
			if not (lowercase_type:find("html", 1, true) or lowercase_type:find("^text/plain") or lowercase_type:find("xml", 1, true)) then return callback(results.failed("it isn't a web page, but " .. content_type)) end
			callback(results.success(create_page(table.concat(body_parts), content_type, page_url)))
		end })
		operation = started_operation
		return started_operation
	end
	return { load_page = function(url_text, callback)
		local url = urls.parse_url(url_text)
		if not url then return results.deliver_later(event_loop, callback, results.failed("the address isn't valid")) end
		return open_url(url, callback)
	end }
end

return M
