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
local by_asking = require("finding.finding").by_asking
local mails = require("mails.mail")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Mail = mails.Mail
--: Where = OneOf("anywhere", "text", "title", "sender", "recipient")
--: AskedText = { where = Where, text = String }
--: Narrowed = { texts = List(AskedText), label = Optional(String), is_read = Optional(Boolean), arrived_since_unix_seconds = Optional(Number), arrived_before_unix_seconds = Optional(Number) }

function M.properties_of(mail)
	--: is(mail, Mail)
	local all = { property.title(mail.subject), { is = "time", name = "arrived_at", unix_seconds = mail.arrived_at_unix_seconds }, { is = "yes or no", name = "is_read", is_so = mail.is_read } }
	--: is(all, List(property.Property))
	local flagged, sender = mail.is_flagged, mail.sender
	if flagged ~= nil then all[#all + 1] = { is = "yes or no", name = "is_flagged", is_so = flagged } end
	local function add(name, person)
		--: is(name, String); is(person, mails.Person)
		for _, kind in ipairs({ name, property.names.person }) do
			all[#all + 1] = { is = "text", name = kind, text = person.address }
			if person.name ~= "" then all[#all + 1] = { is = "text", name = kind, text = person.name } end
		end
	end
	if sender then add("sender", sender) end
	for _, list in ipairs({ mail.recipients, mail.copy_recipients, mail.hidden_recipients }) do for _, one in ipairs(list) do add("recipient", one) end end
	for _, one in ipairs(mail.labels) do all[#all + 1] = property.tag(one) end
	local text = { name = property.names.text, read = function(told)
		return mail.read(function(read) if read.is == "done" then told(results.done(read.value.text or read.value.html or "")) else told(read) end end)
	end }
	--: is(text, property.UnreadText)
	return all, { text }
end
--: is_function(M.properties_of, { Mail }, { List(property.Property), Optional(List(property.UnreadText)) })

-- The longest piece of it that every server can be asked for, or nil.
local function longest_in(text)
	--: is(text, String)
	local longest = nil
	--: is(longest, Optional(String))
	for piece in text:gmatch('[^%s%c"]+') do if not longest or #piece > #longest then longest = piece end end
	return longest
end
--: is_function(longest_in, { String }, { Optional(String) })

local WHERE = { text = "text", title = "title", sender = "sender", recipient = "recipient" }
--: is(WHERE, Map(String, Where))

-- What to ask the server for, and the conditions that have to be looked at here as well.
local function narrowed_by(conditions, knows_text)
	--: is(conditions, List(property.Condition))
	--: is(knows_text, Boolean)
	local asked, rest = { texts = {} }, {}
	--: is(asked, Narrowed); is(rest, List(property.Condition))
	local function ask_for(name, text)
		--: is(name, Optional(String)); is(text, String)
		local where, piece = "anywhere", longest_in(text)
		--: is(where, Optional(Where))
		if name then where = WHERE[name] end
		if where == nil or not piece then return false end
		asked.texts[#asked.texts + 1] = { where = where, text = piece }
		return piece == text and (where == "anywhere" or where == "text" and knows_text)
	end
	--: is_function(ask_for, { Optional(String), String }, { Boolean })
	for _, one in ipairs(conditions) do
		local is_all_asked = false
		if one.is == "text has" then is_all_asked = ask_for(one.name, one.text)
		elseif one.is == "text is" then
			ask_for(one.name, one.text)
			-- Others aren't names of labels in IMAP.
			if one.name == property.names.tag and one.text:find("^[%w_.-]+$") then asked.label = one.text end
		elseif one.is == "time from before" then
			if one.name == "arrived_at" then asked.arrived_since_unix_seconds, asked.arrived_before_unix_seconds = one.from_unix_seconds, one.before_unix_seconds end
		elseif one.is == "is so" then
			if one.name == "is_read" then asked.is_read = one.is_so end
		else is_all_asked = false end
		if not is_all_asked then rest[#rest + 1] = one end
	end
	return asked, rest
end
--: is_function(narrowed_by, { List(property.Condition), Boolean }, { Narrowed, List(property.Condition) })

function M.find(knows_text, list, conditions, told)
	--: is(knows_text, Boolean)
	--: is(list, Function({ Narrowed, results.Told(results.Part(Mail)) }, { Running }))
	--: is(conditions, List(property.Condition))
	--: is(told, results.Told(results.Part(Mail)))
	local asked, rest = narrowed_by(conditions, knows_text)
	return by_asking(function(hear) return list(asked, hear) end, function(_, mail, _, next_) return next_(M.properties_of(mail)) end).find(rest, told)
end
--: is_function(M.find, { Boolean, Function({ Narrowed, results.Told(results.Part(Mail)) }, { Running }), List(property.Condition), results.Told(results.Part(Mail)) }, { Running })

return M
