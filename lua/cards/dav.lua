-- Cards on a server that speaks CalDAV or CardDAV (net.dav).
--
--   dav_cards.cards({ tools, connection, path, kind }) -> card.Cards. path: of one calendar or address book, with "/" at both ends, not escaped.
--     kind: "calendar" or "contacts"
--   dav_cards.collections({ connection, path, kind }, told): { path, name, components } of each that is directly in `path`. components: what can be in it, or nil if it
--     doesn't say
--   dav_cards.home({ connection, path, kind }, told): the path in which they are, as the server says. path: where to ask, such as "/"
--   dav_cards.add_collection({ connection, path, kind, component, name, folder_name }, told): the path of the new one
local card = require("cards.card")
local days = require("times.days")
local dav = require("services.dav")
local http = require("net.http")
local outcomes = require("services.outcomes")
local results = require("results")
local services = require("net.service")

local M = {}

--: local Card = card.Card
--: local Running = results.Running
--: Kind = OneOf("calendar", "contacts")
--: Options = { tools = results.Tools, connection = services.Connection, path = String, kind = Kind }
--: Place = { connection = services.Connection, path = String, kind = Kind }
--: Collection = { path = String, name = String, components = Optional(Set(String)) }
--: NewCollection = { connection = services.Connection, path = String, kind = Kind, component = String, name = String, folder_name = String }

local function href(path)
	--: is(path, String)
	return http.escape(path, "/")
end
local function path_of(own)
	--: is(own, String)
	return http.unescape((own:gsub("^%a[%w+.-]*://[^/]*", "")))
end

local function utc(unix_seconds)
	--: is(unix_seconds, Number)
	local day, hour, minute, second = days.parts(math.floor(unix_seconds))
	return ("%04d%02d%02dT%02d%02d%02dZ"):format(day.year, day.month, day.day, hour, minute, second)
end

function M.cards(options)
	--: is(options, Options)
	local connection, kind = options.connection, options.kind
	local ending, media = kind == "calendar" and ".ics" or ".vcf", kind == "calendar" and "text/calendar; charset=utf-8" or "text/vcard; charset=utf-8"
	local make

	-- What was put there, as it is now: a server may have changed it, and says so by leaving out the ETag (RFC 4791, section 5.3.4).
	local function put(path, text, before, told)
		--: is(path, String)
		--: is(text, String)
		--: is(before, Optional(String))
		--: is(told, results.Told(Card))
		local steps = results.steps()
		steps.now(dav.put(connection, { href = href(path), content = text, ["content-type"] = media, ["if-match"] = before, ["if-none-match"] = not before and "*" or nil }, function(answer, outcome)
			if outcome.is == "refused" and outcome.code == "412" then return told(results.failed(before and "it was changed since" or "there is one already")) end
			if outcome.is ~= "answer" then return told(outcomes.trouble(outcome, true)) end
			local tag = answer and answer.etag
			if tag then return told(results.done(make(path, text, tag))) end
			steps.now(dav.get(connection, { href = href(path) }, function(got)
				local now = got and got.content
				local own = got and got.etag
				if now and own then return told(results.done(make(path, now, own))) end
				told({ is = "unclear", why = "it was written, but can't be read" })
			end))
		end))
		return steps.running
	end
	--: is_function(put, { String, String, Optional(String), results.Told(Card) }, { Running })

	make = function(path, text, tag)
		--: is(path, String)
		--: is(text, String)
		--: is(tag, String)
		return { key = path, text = text, replace = function(new, told) return put(path, new, tag, told) end, remove = function(told)
			return dav.delete(connection, { href = href(path), ["if-match"] = tag }, function(_, outcome)
				if outcome.is == "answer" then return told(results.nothing) end
				if outcome.is == "refused" and (outcome.code == "412" or outcome.code == "404") then return told(results.failed("it was changed since")) end
				told(outcomes.trouble(outcome, true))
			end)
		end }
	end
	--: is_function(make, { String, String, String }, { Card })

	local function hearing(told)
		--: is(told, results.Told(List(Card)))
		return outcomes.expect(false, told, function(answer)
			--: is(answer, dav.DAV_multistatus)
			local all = {}
			--: is(all, List(Card))
			for _, response in ipairs(answer.response or {}) do
				local own = response.href and response.href[1]
				for _, some in ipairs(response.propstat or {}) do
					local prop = some.prop
					local calendar, contacts = prop["calendar-data"], prop["address-data"]
					local text, tag = calendar and calendar[""] or contacts and contacts[""], prop.getetag
					if own and text and tag and some.status:find(" 2%d%d") then all[#all + 1] = make(path_of(own), text, tag) end
				end
			end
			told(results.done(all))
		end)
	end
	local function query(filter, told)
		--: is(filter, dav.Urn_ietf_params_xml_ns_caldav_comp_filter); is(told, results.Told(List(Card)))
		return dav.calendar_query(connection, { href = href(options.path), depth = "1", ["calendar-query"] = { prop = { "getetag", "calendar-data" },
			filter = { ["comp-filter"] = { name = "VCALENDAR", ["comp-filter"] = { filter } } } } }, hearing(told))
	end
	--: is_function(query, { dav.Urn_ietf_params_xml_ns_caldav_comp_filter, results.Told(List(Card)) }, { Running })

	return { list = function(wanted, told)
		if kind == "contacts" then
			return dav.addressbook_query(connection, { href = href(options.path), depth = "1", ["addressbook-query"] = { prop = { "getetag", "address-data" }, filter = {} } }, hearing(told))
		end
		local from, before = wanted.from_unix_seconds, wanted.before_unix_seconds
		local range = nil
		--: is(range, Optional(dav.Urn_ietf_params_xml_ns_caldav_time_range))
		if from and before then range = { start = utc(from), ["end"] = utc(before) } end
		return query({ name = wanted.component, ["time-range"] = range }, told)
	end, find_one = function(key, told)
		-- Another path would be none of these cards.
		if key:sub(1, #options.path) ~= options.path or not key:find("^[^/]+$", #options.path + 1) then return results.later(options.tools, told, results.done(nil)) end
		return dav.get(connection, { href = href(key) }, function(got, outcome)
			if outcome.is == "refused" and (outcome.code == "404" or outcome.code == "410") then return told(results.done(nil)) end
			if outcome.is ~= "answer" then return told(outcomes.trouble(outcome, false)) end
			local text, tag = got and got.content, got and got.etag
			if text and tag then told(results.done(make(key, text, tag))) else told(results.failed("the server doesn't say which version it is")) end
		end)
	end, list_parts = kind == "calendar" and function(uid, told)
		return query({ name = "VTODO", ["prop-filter"] = { { name = "RELATED-TO", ["text-match"] = { [""] = uid } } } }, told)
	end or nil, add = function(new, told)
		-- What others called it can have anything in it.
		return put(options.path .. new.uid:gsub("[^%w@._-]", "-"):sub(1, 200) .. ending, new.text, nil, told)
	end, remove_all = function(told)
		return dav.delete(connection, { href = href(options.path) }, function(_, outcome)
			if outcome.is == "answer" then told(results.nothing) else told(outcomes.trouble(outcome, true)) end
		end)
	end }
end
--: is_function(M.cards, { Options }, { card.Cards })

function M.collections(place, told)
	--: is(place, Place)
	--: is(told, results.Told(List(Collection)))
	return dav.propfind(place.connection, { href = href(place.path), depth = "1", propfind = { prop = { "resourcetype", "displayname", "supported-calendar-component-set" } } }, outcomes.expect(false, told, function(answer)
		--: is(answer, dav.DAV_multistatus)
		local all = {}
		--: is(all, List(Collection))
		for _, response in ipairs(answer.response or {}) do
			local own = response.href and response.href[1]
			for _, some in ipairs(response.propstat or {}) do
				local kind = some.prop.resourcetype
				if own and kind and some.status:find(" 2%d%d") and (place.kind == "calendar" and kind.calendar or place.kind == "contacts" and kind.addressbook) then
					local path, said, components = path_of(own), some.prop["supported-calendar-component-set"], nil
					--: is(components, Optional(Set(String)))
					if said then
						local names = {}
						--: is(names, Set(String))
						for _, one in ipairs(said.comp or {}) do names[one.name] = true end
						components = names
					end
					all[#all + 1] = { path = path, name = some.prop.displayname or path:match("([^/]+)/?$") or "", components = components }
				end
			end
		end
		told(results.done(all))
	end))
end
--: is_function(M.collections, { Place, results.Told(List(Collection)) }, { Running })

-- Asks along the way that RFC 6764, section 6 says.
function M.home(place, told)
	--: is(place, Place)
	--: is(told, results.Told(String))
	local steps = results.steps()
	local function ask(path, prop, next_)
		--: is(path, String)
		--: is(prop, String)
		--: is(next_, Function({ dav.DAV_prop }, { Optional(String) }))
		return function(found)
			--: is(found, Function({ Optional(String) }, {}))
			steps.now(dav.propfind(place.connection, { href = href(path), depth = "0", propfind = { prop = { prop } } }, outcomes.expect(false, told, function(answer)
				--: is(answer, dav.DAV_multistatus)
				for _, response in ipairs(answer.response or {}) do
					for _, some in ipairs(response.propstat or {}) do
						local own = next_(some.prop)
						if own then return found(path_of(own)) end
					end
				end
				found(nil)
			end)))
		end
	end
	--: is_function(ask, { String, String, Function({ dav.DAV_prop }, { Optional(String) }) }, { Function({ Function({ Optional(String) }, {}) }, {}) })
	ask(place.path, "current-user-principal", function(prop)
		local own = prop["current-user-principal"]
		return own and own.href
	end)(function(principal)
		ask(principal or place.path, place.kind == "calendar" and "calendar-home-set" or "addressbook-home-set", function(prop)
			local own = place.kind == "calendar" and prop["calendar-home-set"] or prop["addressbook-home-set"]
			local all = own and own.href
			return all and all[1]
		end)(function(home)
			if home then told(results.done(home)) else told(results.failed("the server doesn't say where its " .. (place.kind == "calendar" and "calendars" or "address books") .. " are")) end
		end)
	end)
	return steps.running
end
--: is_function(M.home, { Place, results.Told(String) }, { Running })

function M.add_collection(new, told)
	--: is(new, NewCollection)
	--: is(told, results.Told(String))
	local path = new.path .. new.folder_name .. "/"
	local function hear(_, outcome)
		--: is(outcome, services.Outcome)
		if outcome.is == "answer" then return told(results.done(path)) end
		told(outcomes.trouble(outcome, true))
	end
	if new.kind == "calendar" then
		return dav.mkcalendar(new.connection, { href = href(path), mkcalendar = { set = { prop = { displayname = new.name, ["supported-calendar-component-set"] = { comp = { { name = new.component } } } } } } }, hear)
	end
	local kind = { collection = {}, addressbook = {} } --: is(kind, dav.DAV_resourcetype)
	return dav.mkcol(new.connection, { href = href(path), mkcol = { set = { { prop = { resourcetype = kind, displayname = new.name } } } } }, hear)
end
--: is_function(M.add_collection, { NewCollection, results.Told(String) }, { Running })

return M
