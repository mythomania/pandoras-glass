-- A stand-in for Notion with one data source, made from the published description of its API (https://developers.notion.com, version 2026-12-01) and not from Notion itself.
-- It has what lua/notes/notion.lua needs, and refuses what the description says is refused. How exactly Notion writes a text anew isn't described, so it only takes away empty lines that are too many.
--
--   new(tools, secret, columns, now) -> { reach, pages, new_page(values, text), source_id, refuse_next }. columns: name -> type. now() -> seconds since 1970
--     pages: id -> { id, values: name -> what a property has for its type, text, is_in_trash, edited }
--     refuse_next: how many requests from now on hear that there were too many
local server = require("pdog_tests.net_server")
local dates = require("documents.timestamps")
local json = require("web.json")

local M = {}

local NULL = { discriminator = "null" }
local function object(fields) return { discriminator = "object", fields = fields } end
local function list(items) return { discriminator = "list", items = items } end
local function plain(value) return value and (value.fields or value.items) or value end
local function normal(text) return (text:gsub("[ \t]+\n", "\n"):gsub("\n\n\n+", "\n\n"):gsub("^\n+", ""):gsub("%s+$", "")) end

-- What a page may be sent for a column, as what is kept of it; nil if that can't be.
local KEEP = {}
local function texts(value)
	local out = {}
	for i, one in ipairs(value.items or error("no list")) do
		local own = one.fields.text.fields.content
		if one.fields.type ~= "text" or #own > 2000 then return nil end
		out[i] = own
	end
	return table.concat(out)
end
KEEP.title, KEEP.rich_text = texts, texts
function KEEP.number(value) if type(value) == "number" then return value end end
function KEEP.checkbox(value) if type(value) == "boolean" then return value end end
function KEEP.url(value) if type(value) == "string" and value ~= "" then return value end end
function KEEP.select(value) local name = value.fields and value.fields.name if type(name) == "string" and name ~= "" and not name:find(",") then return name end end
function KEEP.multi_select(value)
	local all, known = {}, {}
	for _, one in ipairs(value.items) do
		local name = KEEP.select(one)
		if not name or known[name] then return nil end
		known[name], all[#all + 1] = true, name
	end
	return all
end
function KEEP.date(value) local start = value.fields and value.fields.start if type(start) == "string" and start:find("^%d%d%d%d%-%d%d%-%d%d") then return { start = start, ["end"] = plain(value.fields["end"]) } end end

local function rich(text) return list(text == "" and {} or { object({ type = "text", plain_text = text, href = NULL, text = object({ content = text, link = NULL }) }) }) end
local SHOW = { title = rich, rich_text = rich }
function SHOW.select(name) return object({ id = "x" .. #name, name = name, color = "default" }) end
function SHOW.multi_select(names) local all = {} for i, name in ipairs(names) do all[i] = SHOW.select(name) end return list(all) end
function SHOW.date(date) return object({ start = date.start, ["end"] = date["end"] or NULL, time_zone = NULL }) end
local EMPTY = { title = "", rich_text = "", multi_select = {}, checkbox = false }

function M.new(tools, secret, columns, now)
	local own = { pages = {}, source_id = "0f1e2d3c-0000-4000-8000-00000000abcd", refuse_next = 0 }
	local order = {}
	local function shown(page)
		local properties = {}
		for name, kind in pairs(columns) do
			local value = page.values[name]
			if value == nil then value = EMPTY[kind] end
			properties[name] = object({ id = name:lower(), type = kind, [kind] = value == nil and NULL or SHOW[kind] and SHOW[kind](value) or value })
		end
		return object({ object = "page", id = page.id, url = "https://www.notion.so/" .. page.id:gsub("%-", ""), in_trash = page.is_in_trash, last_edited_time = dates.serialize(math.floor(page.edited / 60) * 60), properties = object(properties) })
	end
	function own.new_page(values, text)
		local page = { id = ("%08x-1111-4111-8111-%012x"):format(#order + 1, #order + 1), values = values, text = normal(text), is_in_trash = false, edited = now() }
		order[#order + 1], own.pages[page.id], own.pages[(page.id:gsub("%-", ""))] = page, page, page
		return page
	end
	local function answer(status, value) return server.answer(status, "application/json", json.serialize(value)) end
	local function refuse(status, code, why) return answer(status .. " Refused", object({ object = "error", status = status, code = code, message = why })) end
	local function no(why) return refuse(400, "validation_error", why) end
	local function not_there() return refuse(404, "object_not_found", "Could not find page. Make sure the relevant pages are shared with your integration.") end
	-- Into `values`; why not, if one can't be.
	local function put(values, properties)
		for name, sent in pairs(properties.fields) do
			local kind = columns[name]
			if not kind then return name .. " is not a property that exists." end
			local value = sent.fields[kind]
			if value == nil then return name .. " is expected to be " .. kind .. "." end
			if type(value) == "table" and value.discriminator == "null" then values[name] = nil
			else
				local kept = KEEP[kind](value)
				if kept == nil then return name .. " is not a valid " .. kind .. "." end
				values[name] = kept
			end
		end
	end
	local function markdown_of(page) return answer("200 OK", object({ object = "page_markdown", id = page.id, markdown = page.text, truncated = false, unknown_block_ids = list({}) })) end
	-- From where to where `text` is in `whole`, and whether it's there again.
	local function found(whole, text)
		local from, to = whole:find(text, 1, true)
		return from, to, from ~= nil and whole:find(text, from + 1, true) ~= nil
	end

	local function handle(method, target, body, head)
		if not head:find("\r\nAuthorization: Bearer " .. secret, 1, true) then return refuse(401, "unauthorized", "API token is invalid.") end
		if not head:lower():find("\r\nnotion-version: 2026-12-01", 1, true) then return refuse(400, "missing_version", "Notion-Version header should be defined.") end
		if own.refuse_next > 0 then
			own.refuse_next = own.refuse_next - 1
			return server.answer("429 Too Many Requests", "application/json", json.serialize(object({ object = "error", status = 429, code = "rate_limited", message = "You have been rate limited." })), "Retry-After: 0\r\n")
		end
		local path, sent = target:match("^[^?]*"), body ~= "" and json.parse(body).fields or nil
		if path == "/v1/data_sources/" .. own.source_id then
			local all = {}
			for name, kind in pairs(columns) do all[name] = object({ id = name:lower(), name = name, type = kind }) end
			return answer("200 OK", object({ object = "data_source", id = own.source_id, properties = object(all) }))
		elseif path == "/v1/data_sources/" .. own.source_id .. "/query" and method == "POST" then
			-- Two at once, so that there's always more than one part.
			local first, all, more = tonumber(sent.start_cursor or 1), {}, nil
			for i = first, #order do
				if #all == 2 then more = tostring(i) break end
				if not order[i].is_in_trash then all[#all + 1] = shown(order[i]) end
			end
			return answer("200 OK", object({ object = "list", type = "page_or_data_source", results = list(all), has_more = more ~= nil, next_cursor = more or NULL }))
		elseif path == "/v1/pages" and method == "POST" then
			if sent.parent.fields.data_source_id ~= own.source_id then return not_there() end
			local values = {}
			local why = put(values, sent.properties)
			if why then return no(why) end
			return answer("200 OK", shown(own.new_page(values, sent.markdown or "")))
		end
		local id, rest = path:match("^/v1/pages/([%x-]+)(.*)$")
		local page = id and own.pages[id]
		if not page then return not_there() end
		if rest == "" and method == "GET" then return answer("200 OK", shown(page)) end
		if rest == "" and method == "PATCH" then
			if page.is_in_trash and sent.in_trash ~= false then return no("Can't edit block that is archived. You must unarchive the block before editing.") end
			local values = {}
			for name, value in pairs(page.values) do values[name] = value end
			local why = sent.properties and put(values, sent.properties)
			if why then return no(why) end
			page.values, page.edited = values, now()
			if sent.in_trash ~= nil then page.is_in_trash = sent.in_trash end
			return answer("200 OK", shown(page))
		end
		if rest ~= "/markdown" then return no("unknown path") end
		if method == "GET" then return markdown_of(page) end
		if page.is_in_trash then return no("Can't edit block that is archived.") end
		if sent.type == "insert_content" then
			page.text = normal(page.text .. "\n\n" .. sent.insert_content.fields.content)
		elseif sent.type == "update_content" then
			local text, count = page.text, 0
			for _, one in ipairs(sent.update_content.fields.content_updates.items) do
				local old, new = one.fields.old_str, one.fields.new_str
				if old == "" then return no("old_str is empty") end
				local from, to, is_again = found(text, old)
				if is_again then return no("old_str matches multiple locations") end
				if from then text, count = text:sub(1, from - 1) .. new .. text:sub(to + 1), count + 1 end
			end
			if count == 0 then return no("No match for old_str") end
			for inside in page.text:gmatch("<page url=\"[^\"]*\"") do
				if not text:find(inside, 1, true) and not sent.update_content.fields.allow_deleting_content then return no("This operation would delete child pages: " .. inside) end
			end
			page.text = normal(text)
		else return no("unknown type") end
		page.edited = now()
		return markdown_of(page)
	end
	own.reach = server.new(tools).reach(server.http(handle))
	return own
end

return M
