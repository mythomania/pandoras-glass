-- Mailbox.find for impls whose server can look for some of it: it leaves out what it can, and what it tells is looked at here.
--
--   finding.find(tools, list, wanted, told): list(narrowed, told): the mails that a server finds, the newest first
--     Narrowed: nil: it doesn't matter. No text in it has a quotation mark or a line break. word: anywhere in the mail. sender, recipient (also of copies and hidden ones): a word
--       in the name or the address. subject: a word in it. label: the whole. A server can tell too many, as when it only knows days
--   finding.properties_of(mail): "title": the subject. "person": whoever it names, by name and address, and "sender" and "recipient". "tag": its labels. "arrived_at", "is_read",
--     "is_flagged"
local has_words = require("finding.words")
local mails = require("mails.mail")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Mail = mails.Mail
--: Narrowed = { word = Optional(String), sender = Optional(String), recipient = Optional(String), subject = Optional(String), label = Optional(String), is_read = Optional(Boolean), arrived_since_unix_seconds = Optional(Number), arrived_before_unix_seconds = Optional(Number) }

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
	return all
end
--: is_function(M.properties_of, { Mail }, { List(property.Property) })

-- The longest piece of it that every server can be asked for, or nil.
local function longest_in(text)
	--: is(text, String)
	local longest = nil
	--: is(longest, Optional(String))
	for piece in text:gmatch('[^%s%c"]+') do if not longest or #piece > #longest then longest = piece end end
	return longest
end
--: is_function(longest_in, { String }, { Optional(String) })

local function narrowed_by(wanted)
	--: is(wanted, property.Wanted)
	local all = { word = longest_in(wanted.words) } --: is(all, Narrowed)
	local function narrow(name, text)
		--: is(name, String); is(text, String)
		local piece = longest_in(text)
		if name == "sender" then all.sender = piece or all.sender
		elseif name == "recipient" then all.recipient = piece or all.recipient
		elseif name == property.names.title then all.subject = piece or all.subject end
	end
	for _, one in ipairs(wanted.conditions) do
		if one.is == "time from before" then
			if one.name == "arrived_at" then all.arrived_since_unix_seconds, all.arrived_before_unix_seconds = one.from_unix_seconds, one.before_unix_seconds end
		elseif one.is == "is so" then
			if one.name == "is_read" then all.is_read = one.is_so end
		elseif one.is == "text has words" then narrow(one.name, one.words)
		elseif one.is == "text is" then
			narrow(one.name, one.text)
			-- Others aren't names of labels in IMAP.
			if one.name == property.names.tag and one.text:find("^[%w_.-]+$") then all.label = one.text end
		else continue end
	end
	return all
end
--: is_function(narrowed_by, { property.Wanted }, { Narrowed })

function M.find(tools, list, wanted, told)
	--: is(tools, results.Tools)
	--: is(list, Function({ Narrowed, results.Told(results.Part(Mail)) }, { Running }))
	--: is(wanted, property.Wanted)
	--: is(told, results.Told(results.Part(Mail)))
	local narrowed, words = narrowed_by(wanted), wanted.words:match("^%s*(.-)%s*$") or ""
	if words ~= "" and not narrowed.word then return results.later(tools, told, results.failed("mail servers can't search for quotation marks alone")) end
	-- What the server has looked for by itself needn't be looked for again: it knows the text, and it isn't known here until it's read.
	local is_all_asked = narrowed.word == nil or narrowed.word == words
	local rest = { words = "", conditions = wanted.conditions } --: is(rest, property.Wanted)
	local function go_on(steps, ask, tell)
		--: is(steps, results.Steps)
		--: is(ask, Function({ results.Told(results.Part(Mail)) }, { Running }))
		--: is(tell, results.Told(results.Part(Mail)))
		steps.now(ask(function(part)
			if part.is ~= "done" then return tell(part) end
			local some, losses, more, at = {}, {}, part.value.list_more, 0
			--: is(some, List(Mail)); is(losses, List(results.Loss))
			for i, one in ipairs(part.value.losses) do losses[i] = one end
			local function next_one()
				if steps.is_stopped() then return tell({ is = "stopped" }) end
				at = at + 1
				local mail = part.value.items[at]
				if not mail then
					if #some + #losses == 0 and more then return go_on(steps, more, tell) end
					return tell(results.part(some, more and function(told_more)
						local later = results.steps()
						go_on(later, more, told_more)
						return later.running
					end or nil, losses))
				end
				local known = M.properties_of(mail)
				if not property.fits(known, rest) then return next_one() end
				if is_all_asked or property.fits(known, wanted) then
					some[#some + 1] = mail
					return next_one()
				end
				steps.now(mail.read(function(read)
					if read.is == "failed" then
						losses[#losses + 1] = { what = "a mail", content = mail.subject, why = read.why }
						return next_one()
					end
					if read.is ~= "done" then return tell(read) end
					local texts = { read.value.text or read.value.html or "" }
					--: is(texts, List(String))
					for _, one in ipairs(known) do if one.is == "text" then texts[#texts + 1] = one.text else continue end end
					if has_words(table.concat(texts, "\n"), words) then some[#some + 1] = mail end
					next_one()
				end))
			end
			--: is_function(next_one, {}, {})
			next_one()
		end))
	end
	--: is_function(go_on, { results.Steps, Function({ results.Told(results.Part(Mail)) }, { Running }), results.Told(results.Part(Mail)) }, {})
	local steps = results.steps()
	go_on(steps, function(hear) return list(narrowed, hear) end, told)
	return steps.running
end
--: is_function(M.find, { results.Tools, Function({ Narrowed, results.Told(results.Part(Mail)) }, { Running }), property.Wanted, results.Told(results.Part(Mail)) }, { Running })

return M
