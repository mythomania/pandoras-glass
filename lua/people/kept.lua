-- People made of cards (lua/cards/card.lua), each one vCard: 4.0 (RFC 6350), 3.0 (RFC 2426) or 2.1, as others wrote it.
--
--   kept.address_book({ tools, cards, format, name, poll_ms }) -> a people.AddressBook. format: net.content_lines', of data/net/vcard.abnf
--
-- New ones are 3.0, which each server has to take (RFC 6352, section 3), with a birthday without a year as Apple's programs write it, since only 4.0 has a way.
-- Pictures that are only an address somewhere else aren't fetched, and count as none.
local card = require("cards.card")
local content_lines = require("net.content_lines")
local days = require("times.days")
local fields = require("cards.fields")
local hash = require("web.hash")
local json = require("web.json")
local people = require("people.people")
local results = require("results")
local schema = require("net.schema")

local M = {}

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, cards = card.Cards, format = content_lines.Format, name = String, poll_ms = Number }
--: local Component = schema.Fields
--: local Person = people.Person
--: local Property = fields.Property
--: local Running = results.Running

local NO_YEAR = 1604
-- Which don't say what it's for.
local WITHOUT_MEANING = { pref = true, internet = true, voice = true, ["x-internet"] = true }
--: is(WITHOUT_MEANING, Set(String))

-- Of "a;b;c", where each part can be a list.
local function parts_of(property)
	--: is(property, Optional(Property))
	local all = {}
	--: is(all, List(String))
	if property then for i, one in ipairs(schema.items(property.value) or { property.value }) do all[i] = fields.plain(one) end end
	return all
end
--: is_function(parts_of, { Optional(Property) }, { List(String) })
local function structured(parts)
	--: is(parts, List(String))
	local items = {}
	--: is(items, List(json.Json))
	for i, one in ipairs(parts) do items[i] = fields.list({ one }) end
	return { is = "list", items = items }
end
--: is_function(structured, { List(String) }, { json.Json })

function M.address_book(options)
	--: is(options, Options)
	local tools, cards, format = options.tools, options.cards, options.format

	local function label_of(own, property)
		--: is(own, Component)
		--: is(property, Property)
		local group = fields.parameter(property, "group")
		if group ~= "" then
			for _, one in ipairs(fields.all(own, "X-ABLABEL")) do
				-- Apple's own are "_$!<Home>!$_".
				if fields.parameter(one, "group") == group then
					local label = fields.plain(one.value)
					local inner = label:match("^_%$!<(.*)>!%$_$")
					return inner and inner:lower() or label
				end
			end
		end
		local all = {}
		--: is(all, List(String))
		for one in fields.parameter(property, "TYPE"):lower():gmatch("[^,]+") do if not WITHOUT_MEANING[one] then all[#all + 1] = one end end
		return table.concat(all, " ")
	end
	--: is_function(label_of, { Component, Property }, { String })
	local function birthday_of(own)
		--: is(own, Component)
		local property = fields.first(own, "BDAY")
		if not property then return nil end
		local text = fields.plain(property.value):gsub("T.*$", "")
		local month, day = text:match("^%-%-(%d%d)%-?(%d%d)$")
		if month and day then return { year = nil, month = tonumber(month) or 0, day = tonumber(day) or 0 } end
		local y, m, d = text:match("^(%d%d%d%d)%-?(%d%d)%-?(%d%d)$")
		local year, own_month, own_day = tonumber(y or ""), tonumber(m or ""), tonumber(d or "")
		if not year or not own_month or not own_day then return nil end
		local left_out = tonumber(fields.parameter(property, "X-APPLE-OMIT-YEAR"))
		return { year = year ~= left_out and year or nil, month = own_month, day = own_day }
	end
	--: is_function(birthday_of, { Component }, { Optional(people.Birthday) })
	local function picture_of(own)
		--: is(own, Component)
		for _, property in ipairs(fields.all(own, "PHOTO")) do
			local text = fields.plain(property.value)
			local kind, content = text:match("^data:([%w/+.-]+);base64,(.*)$")
			if not kind and fields.parameter(property, "ENCODING"):lower():find("^b") then
				kind, content = fields.parameter(property, "TYPE"):lower(), text
				if not kind:find("/", 1, true) then kind = kind == "" and "application/octet-stream" or "image/" .. kind end
			end
			local bytes = content and hash.from_base64((content:gsub("%s", "")))
			if kind and bytes then return { content_type = kind, content = bytes } end
		end
		return nil
	end
	--: is_function(picture_of, { Component }, { Optional(people.Picture) })

	-- A list whose entries stay as they are, with all that isn't known here, if they are the same; which ones: by what is said of them.
	local function put_list(own, name, texts, labels, make)
		--: is(own, Component)
		--: is(name, String)
		--: is(texts, List(String))
		--: is(labels, List(String))
		--: is(make, Function({ Number, Map(String, String) }, { Property }))
		local before, all, gone = {}, {}, {}
		--: is(before, Map(String, Property)); is(all, List(Property)); is(gone, Set(String))
		for _, one in ipairs(fields.all(own, name)) do
			before[table.concat(parts_of(one), "\0"):gsub("^tel:", "") .. "\0" .. label_of(own, one)] = one

			gone[fields.parameter(one, "group")] = true
		end
		for i, text in ipairs(texts) do
			local label = labels[i] or ""
			local known = before[text .. "\0" .. label]
			if known then
				all[i] = known
				gone[fields.parameter(known, "group")] = nil
			else
				-- What a type can't be is a label of its own, as Apple's programs do it.
				local parameters = {}
				--: is(parameters, Map(String, String))
				if label:find("^[%w-]+$") then parameters.TYPE = label:upper()
				elseif label ~= "" then
					local group = "item" .. hash.hex(tools.random(3))
					parameters.group = group
					local labeled = fields.all(own, "X-ABLABEL")
					labeled[#labeled + 1] = fields.property(label, { group = group })
					fields.put_all(own, "X-ABLABEL", labeled)
				end
				all[i] = make(i, parameters)
			end
		end
		fields.put_all(own, name, all)
		local kept = {}
		--: is(kept, List(Property))
		for _, one in ipairs(fields.all(own, "X-ABLABEL")) do if not gone[fields.parameter(one, "group")] then kept[#kept + 1] = one end end
		fields.put_all(own, "X-ABLABEL", kept)
	end
	--: is_function(put_list, { Component, String, List(String), List(String), Function({ Number, Map(String, String) }, { Property }) }, {})

	local function apply(own, changes)
		--: is(own, Component)
		--: is(changes, people.PersonChanges)
		local is_new = fields.text(own, "VERSION"):find("^4") ~= nil
		local name, nicknames, organization, position, notes, labels, links = changes.name, changes.nicknames, changes.organization, changes.position, changes.notes, changes.labels, changes.links
		local mail_addresses, phone_numbers, postal_addresses, birthday, picture = changes.mail_addresses, changes.phone_numbers, changes.postal_addresses, changes.birthday, changes.picture
		if name then
			if not name:find("%S") then return "somebody without a name" end
			fields.put_text(own, "FN", name)
			-- Which part is which nobody said; the last word being the family's is only a guess that most programs make.
			local first, last = name:match("^(.-)%s+(%S+)$")
			fields.put(own, "N", fields.property(structured({ first and last or "", first or name, "", "", "" }), nil))
		end
		if nicknames then
			-- A line for each, as Radicale only keeps the first of a line.
			local all = {}
			--: is(all, List(Property))
			for i, one in ipairs(nicknames) do all[i] = fields.property(fields.list({ one }), nil) end
			fields.put_all(own, "NICKNAME", all)
		end
		if organization then
			local parts = parts_of(fields.first(own, "ORG"))
			parts[1] = organization
			local list = {}
			--: is(list, List(json.Json))
			for i, one in ipairs(parts) do list[i] = one end
			fields.put(own, "ORG", organization ~= "" and fields.property({ is = "list", items = list }, nil) or nil)
		end
		if position then fields.put_text(own, "TITLE", position) end
		if notes then fields.put_text(own, "NOTE", notes) end
		if labels then fields.put(own, "CATEGORIES", #labels > 0 and fields.property(fields.list(labels), nil) or nil) end
		if links then
			local all = {}
			--: is(all, List(Property))
			for i, one in ipairs(links) do all[i] = fields.property(one, nil) end
			fields.put_all(own, "URL", all)
		end
		if mail_addresses then
			local texts, for_what = {}, {}
			--: is(texts, List(String)); is(for_what, List(String))
			for i, one in ipairs(mail_addresses) do texts[i], for_what[i] = one.address, one.label end
			put_list(own, "EMAIL", texts, for_what, function(i, parameters) return fields.property(texts[i] or "", parameters) end)
		end
		if phone_numbers then
			local texts, for_what = {}, {}
			--: is(texts, List(String)); is(for_what, List(String))
			for i, one in ipairs(phone_numbers) do texts[i], for_what[i] = one.number, one.label end
			put_list(own, "TEL", texts, for_what, function(i, parameters) return fields.property(texts[i] or "", parameters) end)
		end
		if postal_addresses then
			local texts, for_what, parts = {}, {}, {}
			--: is(texts, List(String)); is(for_what, List(String)); is(parts, List(List(String)))
			for i, one in ipairs(postal_addresses) do
				parts[i] = { "", "", one.street, one.city, one.region, one.postal_code, one.country }
				texts[i], for_what[i] = table.concat(parts[i], "\0"), one.label
			end
			put_list(own, "ADR", texts, for_what, function(i, parameters) return fields.property(structured(parts[i] or {}), parameters) end)
		end
		if changes.is_without_birthday then fields.put(own, "BDAY", nil) end
		if birthday then
			local year = birthday.year
			if not days.is_real({ year = year or 2000, month = birthday.month, day = birthday.day }) then return "there is no such day" end
			if year then fields.put(own, "BDAY", fields.property(("%04d-%02d-%02d"):format(year, birthday.month, birthday.day):gsub("%-", is_new and "" or "-"), nil))
			elseif is_new then fields.put(own, "BDAY", fields.property(("--%02d%02d"):format(birthday.month, birthday.day), nil))
			else fields.put(own, "BDAY", fields.property(("%04d-%02d-%02d"):format(NO_YEAR, birthday.month, birthday.day), { ["X-APPLE-OMIT-YEAR"] = tostring(NO_YEAR) })) end
		end
		if changes.is_without_picture then fields.put(own, "PHOTO", nil) end
		if picture then
			if is_new then fields.put(own, "PHOTO", fields.property("data:" .. picture.content_type .. ";base64," .. hash.base64(picture.content), nil))
			else fields.put(own, "PHOTO", fields.property(hash.base64(picture.content), { ENCODING = "b", TYPE = picture.content_type:gsub("^image/", ""):upper() })) end
		end
		return nil
	end
	--: is_function(apply, { Component, people.PersonChanges }, { Optional(String) })
	local function text_of(own)
		--: is(own, Component)
		return content_lines.write(format, { is = "object", fields = own }, "VCARD")
	end
	--: is_function(text_of, { Component }, { String })
	local function no(told, why)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(why, String)
		local trouble = results.failed(why)
		tools.wake(function() told(trouble) end, tools.now_ms())
		return { stop = function() end }
	end
	--: is_function(no, { Function({ results.Trouble }, {}), String }, { Running })

	local make
	local function tell(told)
		--: is(told, results.Told(Person))
		return function(result)
			--: is(result, results.Result(card.Card))
			if result.is ~= "done" then return told(result) end
			local person = make(result.value)
			if person then told(results.done(person)) else told({ is = "unclear", why = "it was written, but can't be understood" }) end
		end
	end
	--: is_function(tell, { results.Told(Person) }, { results.Told(card.Card) })
	make = function(kept)
		--: is(kept, card.Card)
		local own, replace = schema.fields(content_lines.parse(format, kept.text)[1]), kept.replace
		if not own then return nil end
		local component = own
		local mail_addresses, phone_numbers, postal_addresses, links = {}, {}, {}, {}
		--: is(mail_addresses, List(people.MailAddress)); is(phone_numbers, List(people.PhoneNumber)); is(postal_addresses, List(people.PostalAddress)); is(links, List(String))
		for i, one in ipairs(fields.all(component, "EMAIL")) do mail_addresses[i] = { address = fields.plain(one.value), label = label_of(component, one) } end
		for i, one in ipairs(fields.all(component, "TEL")) do phone_numbers[i] = { number = fields.plain(one.value):gsub("^tel:", ""), label = label_of(component, one) } end
		for i, one in ipairs(fields.all(component, "ADR")) do
			local parts = parts_of(one)
			local street = {}
			--: is(street, List(String))
			for _, at in ipairs({ 1, 2, 3 }) do if (parts[at] or "") ~= "" then street[#street + 1] = parts[at] or "" end end
			postal_addresses[i] = { street = table.concat(street, "\n"), city = parts[4] or "", region = parts[5] or "", postal_code = parts[6] or "", country = parts[7] or "", label = label_of(component, one) }
		end
		for i, one in ipairs(fields.all(component, "URL")) do links[i] = fields.plain(one.value) end
		local name, organization = fields.text(component, "FN"), parts_of(fields.first(component, "ORG"))[1] or ""
		if name == "" then
			local parts = parts_of(fields.first(component, "N"))
			name = ((parts[2] or "") .. " " .. (parts[1] or "")):gsub("^%s+", ""):gsub("%s+$", "")
		end
		local first_mail, picture = mail_addresses[1], picture_of(component)

		if name == "" then name = organization ~= "" and organization or first_mail and first_mail.address or "" end
		return { key = kept.key, name = name, nicknames = fields.texts(component, "NICKNAME"), organization = organization, position = fields.text(component, "TITLE"), mail_addresses = mail_addresses, phone_numbers = phone_numbers,
			postal_addresses = postal_addresses, links = links, birthday = birthday_of(component), notes = fields.text(component, "NOTE"), labels = fields.texts(component, "CATEGORIES"), read_picture = picture and function(told)
				tools.wake(function() told(results.done(picture)) end, tools.now_ms())
				return { stop = function() end }
			end or nil, change = replace and function(changes, told)
				local new = fields.copy(component)
				local why = apply(new, changes)
				if why then return no(told, why) end
				return replace(text_of(new), tell(told))
			end or nil, remove = kept.remove }
	end
	--: is_function(make, { card.Card }, { Optional(Person) })

	local function look(told) return cards.list({ component = "VCARD",
 from_unix_seconds = nil, before_unix_seconds = nil }, told) end
	--: is_function(look, { results.Told(List(card.Card)) }, { Running })
	local function list(told)
		--: is(told, results.Told(results.Part(Person)))
		return look(function(listed)
			if listed.is ~= "done" then return told(listed) end
			local all, losses = {}, {}
			--: is(all, List(Person)); is(losses, List(results.Loss))
			for _, one in ipairs(listed.value) do
				local person = make(one)
				if person then all[#all + 1] = person else losses[#losses + 1] = { what = one.key, why = "it isn't a contact" } end
			end
			table.sort(all, function(a, b) return a.name:lower() < b.name:lower() end)
			told(results.part(all, nil, losses))
		end)
	end
	--: is_function(list, { results.Told(results.Part(Person)) }, { Running })
	local add = cards.add
	local function find_one(key, told)
		--: is(key, String); is(told, results.Told(Optional(Person)))
		return cards.find_one(key, function(found)
			if found.is ~= "done" then return told(found) end
			local own = found.value
			local person = own and make(own)
			if own and not person then return told(results.failed("it isn't a contact")) end
			told(results.done(person))
		end)
	end
	--: is_function(find_one, { String, results.Told(Optional(Person)) }, { Running })
	local book = { name = options.name, list_people = list, find_one = find_one, add_person = add and function(person, told)
		local uid, own = hash.hex(tools.random(16)), {}
		--: is(own, Component)
		fields.put(own, "VERSION", fields.property("3.0", nil))
		fields.put(own, "UID", fields.property(uid, nil))
		local why = apply(own, { name = person.name, nicknames = person.nicknames, organization = person.organization, position = person.position, mail_addresses = person.mail_addresses, phone_numbers = person.phone_numbers,
			postal_addresses = person.postal_addresses, links = person.links, birthday = person.birthday, notes = person.notes, labels = person.labels, picture = person.picture })
		if why then return no(told, why) end
		return add({ uid = uid, text = text_of(own) }, tell(told))
	end or nil, follow_changes = function(follower)
		return card.followed(tools, options.poll_ms, cards, { started = follower.started, interrupted = follower.interrupted, heard = function(changed)
			local person = make(changed.card)
			if not person then return end
			if changed.is == "added" then follower.heard({ is = "added", person = person }) elseif changed.is == "changed" then follower.heard({ is = "changed", person = person }) else follower.heard({ is = "removed", person = person }) end
		end })
	end, remove_with_all_people = cards.remove_all } --: is(book, people.AddressBook)
	people.sources[book] = card.source({ tools = tools, poll_ms = options.poll_ms, cards = cards, make = make, find_one = find_one, properties_of = people.properties_of })
	return book
end
--: is_function(M.address_book, { Options }, { people.AddressBook })

return M
