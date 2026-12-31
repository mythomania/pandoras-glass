-- Mailbox.find for impls whose server can look for some of it: it leaves out what it can, and what it tells is looked at here. No condition is left out silently.
--
--   finding.find(knows_text, list, conditions, told): list(narrowed, told): the mails that a server finds, the newest first. knows_text: whether it can look in the text alone
--     Narrowed: nil: it doesn't matter. A server can tell too many, as when it only knows days. label: the whole
--       texts: all of them have to be there. where: "anywhere": also in what is no property here; "text", "title": the subject, "sender", "recipient": also of copies and
--         hidden ones: in the name or the address. No text has a blank, a quotation mark or a line break
--   finding.properties_of(mail) -> its properties and what is unread. "title": the subject. "text": unread, without looks, or the html if there's only that. "person": whoever it names, by name and address, and "sender"
--     and "recipient". "tag": its labels. "arrived_at", "is_read", "is_flagged"
--
-- That a word is somewhere in a mail or in its text, the server is believed, as every mail that it finds would have to be read otherwise. Conditions within "not" and "any of" aren't
-- asked for, but looked at here, which reads mails if it's about their text.
local create_searchable_from_requests = require("search.searchable").create_searchable_from_requests
local mails = require("mail.mail")
local property = require("search.property")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Mail = mails.Mail
--: Where = OneOf("anywhere", "text", "title", "sender", "recipient")
--: AskedText = { where = Where, text = String }
--: Narrowed = { texts = List(AskedText), label = Optional(String), is_read = Optional(Boolean), arrived_since_unix_seconds = Optional(Number), arrived_before_unix_seconds = Optional(Number) }

function M.properties_of(mail)
	--: is(mail, Mail)
	--: returns(List(property.Property), Optional(List(property.UnreadText)))
	local all = { property.create_title_property(mail.subject), { discriminator = "time", name = "arrived_at", unix_seconds = mail.arrived_at_unix_seconds }, { discriminator = "yes or no", name = "is_read", is_true = mail.is_read } }
	--: is(all, List(property.Property))
	local flagged, sender = mail.is_flagged, mail.sender
	if flagged ~= nil then all[#all + 1] = { discriminator = "yes or no", name = "is_flagged", is_true = flagged } end
	local function add(name, person)
		--: is(name, String); is(person, mails.Person)
		--: returns()
		for _, kind in ipairs({ name, property.names.person }) do
			all[#all + 1] = { discriminator = "text", name = kind, text = person.address }
			if person.name ~= "" then all[#all + 1] = { discriminator = "text", name = kind, text = person.name } end
		end
	end
	if sender then add("sender", sender) end
	for _, list in ipairs({ mail.recipients, mail.copy_recipients, mail.hidden_recipients }) do for _, one in ipairs(list) do add("recipient", one) end end
	for _, one in ipairs(mail.labels) do all[#all + 1] = property.create_tag_property(one) end
	local text = { name = property.names.text, read = function(told)
		return mail.read(function(read) if read.discriminator == "done" then told(results.success(read.value.text or read.value.html or "")) else told(read) end end)
	end }
	--: is(text, property.UnreadText)
	return all, { text }
end

-- The longest piece of it that every server can be asked for, or nil.
local function longest_in(text)
	--: is(text, String)
	--: returns(Optional(String))
	local longest = nil
	--: is(longest, Optional(String))
	for piece in text:gmatch('[^%s%c"]+') do if not longest or #piece > #longest then longest = piece end end
	return longest
end

local WHERE = { text = "text", title = "title", sender = "sender", recipient = "recipient" }
--: is(WHERE, Map(String, Where))

-- What to ask the server for, and the conditions that have to be looked at here as well.
local function narrowed_by(conditions, knows_text)
	--: is(conditions, List(property.Condition))
	--: is(knows_text, Boolean)
	--: returns(Narrowed, List(property.Condition))
	local asked, rest = { texts = {} }, {}
	--: is(asked, Narrowed); is(rest, List(property.Condition))
	local function ask_for(name, text)
		--: is(name, Optional(String)); is(text, String)
		--: returns(Boolean)
		local where, piece = "anywhere", longest_in(text)
		--: is(where, Optional(Where))
		if name then where = WHERE[name] end
		if where == nil or not piece then return false end
		asked.texts[#asked.texts + 1] = { where = where, text = piece }
		return piece == text and (where == "anywhere" or where == "text" and knows_text)
	end
	for _, one in ipairs(conditions) do
		local is_all_asked = false
		if one.discriminator == "text has" then is_all_asked = ask_for(one.name, one.text)
		elseif one.discriminator == "text is" then
			ask_for(one.name, one.text)
			-- Others aren't names of labels in IMAP.
			if one.name == property.names.tag and one.text:find("^[%w_.-]+$") then asked.label = one.text end
		elseif one.discriminator == "time from before" then
			if one.name == "arrived_at" then asked.arrived_since_unix_seconds, asked.arrived_before_unix_seconds = one.from_unix_seconds, one.before_unix_seconds end
		elseif one.discriminator == "is so" then
			if one.name == "is_read" then asked.is_read = one.is_true end
		else is_all_asked = false end
		if not is_all_asked then rest[#rest + 1] = one end
	end
	return asked, rest
end

function M.search_mails(knows_text, list, conditions, told)
	--: is(knows_text, Boolean)
	--: is(list, Function({ Narrowed, results.ResultCallback(results.ListPage(Mail)) }, { Running }))
	--: is(conditions, List(property.Condition))
	--: is(told, results.ResultCallback(results.ListPage(Mail)))
	--: returns(Running)
	local asked, rest = narrowed_by(conditions, knows_text)
	return create_searchable_from_requests(function(hear) return list(asked, hear) end, function(_, mail, _, next_) return next_(M.properties_of(mail)) end).find_items(rest, told)
end

return M
