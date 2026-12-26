-- Mails as what can be found (docs/finding.md): the server looks for words, and the rest is seen by what is known of each mail.
--
--   finding.findable(mailbox) -> a finding.Findable of its Mails, the newest first. A word can be anywhere in the mail, also in its text. With several, those that the
--     server finds for the longest are read, unless all are in what is known already. How a server looks for a word is up to it: some only find whole ones
--   finding.properties_of(mail): "title": the subject. "person": whoever it names, by name and address, and "sender". "tag": its labels. "arrived_at", "is_read", "is_flagged"
local finding = require("finding.finding")
local has_words = require("finding.words")
local mails = require("mails.mail")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Mail = mails.Mail

function M.properties_of(mail)
	--: is(mail, Mail)
	local all = { property.title(mail.subject), { is = "time", name = "arrived_at", unix_seconds = mail.arrived_at_unix_seconds }, { is = "yes or no", name = "is_read", is_so = mail.is_read } }
	--: is(all, List(property.Property))
	local flagged, sender = mail.is_flagged, mail.sender
	if flagged ~= nil then all[#all + 1] = { is = "yes or no", name = "is_flagged", is_so = flagged } end
	local function add(name, person)
		--: is(name, String); is(person, mails.Person)
		all[#all + 1] = { is = "text", name = name, text = person.address }
		if person.name ~= "" then all[#all + 1] = { is = "text", name = name, text = person.name } end
	end
	if sender then
		add("sender", sender)
		add(property.names.person, sender)
	end
	for _, list in ipairs({ mail.recipients, mail.copy_recipients, mail.hidden_recipients }) do for _, one in ipairs(list) do add(property.names.person, one) end end
	for _, one in ipairs(mail.labels) do all[#all + 1] = property.tag(one) end
	return all
end
--: is_function(M.properties_of, { Mail }, { List(property.Property) })

-- What a server can leave out by itself, without leaving out anything that fits.
local function search_of(wanted, longest)
	--: is(wanted, property.Wanted)
	--: is(longest, Optional(String))
	local search = { words = longest } --: is(search, mails.Search)
	for _, one in ipairs(wanted.conditions) do
		if one.is == "time from before" and one.name == "arrived_at" then search.arrived_since_unix_seconds, search.arrived_before_unix_seconds = one.from_unix_seconds, one.before_unix_seconds
		elseif one.is == "is so" and one.name == "is_read" then search.is_read = one.is_so
		else continue end
	end
	return search
end
--: is_function(search_of, { property.Wanted, Optional(String) }, { mails.Search })

function M.findable(mailbox)
	--: is(mailbox, mails.Mailbox)
	return { find = function(wanted, told)
		--: is(wanted, property.Wanted)
		--: is(told, results.Told(results.Part(Mail)))
		local longest, count = nil, 0
		--: is(longest, Optional(String))
		for word in wanted.words:gmatch("%S+") do
			count = count + 1
			if not longest or #word > #longest then longest = word end
		end
		local rest = { words = "", conditions = wanted.conditions } --: is(rest, property.Wanted)
		local function go_on(steps, ask, tell)
			--: is(steps, results.Steps)
			--: is(ask, Function({ results.Told(results.Part(Mail)) }, { Running }))
			--: is(tell, results.Told(results.Part(Mail)))
			steps.now(ask(function(part)
				if part.is ~= "done" then return tell(part) end
				local some, more, at = {}, part.value.list_more, 0
				--: is(some, List(Mail))
				local function next_one()
					if steps.is_stopped() then return tell({ is = "stopped" }) end
					at = at + 1
					local mail = part.value.items[at]
					if not mail then
						if #some == 0 and more then return go_on(steps, more, tell) end
						return tell(results.part(some, more and function(told_more)
							local later = results.steps()
							go_on(later, more, told_more)
							return later.running
						end or nil))
					end
					local known = M.properties_of(mail)
					if not property.fits(known, rest) then return next_one() end
					if count < 2 or property.fits(known, wanted) then
						some[#some + 1] = mail
						return next_one()
					end
					steps.now(mail.read(function(read)
						if read.is ~= "done" then return tell(read) end
						local texts = { read.value.text or read.value.html or "" }
						--: is(texts, List(String))
						for _, one in ipairs(known) do if one.is == "text" then texts[#texts + 1] = one.text else continue end end
						if has_words(table.concat(texts, "\n"), wanted.words) then some[#some + 1] = mail end
						next_one()
					end))
				end
				--: is_function(next_one, {}, {})
				next_one()
			end))
		end
		--: is_function(go_on, { results.Steps, Function({ results.Told(results.Part(Mail)) }, { Running }), results.Told(results.Part(Mail)) }, {})
		local steps, search = results.steps(), search_of(wanted, longest)
		go_on(steps, function(hear) if #wanted.conditions == 0 and not longest then return mailbox.list_mails(hear) end return mailbox.search(search, hear) end, told)
		return steps.running
	end }
end
--: is_function(M.findable, { mails.Mailbox }, { finding.Findable(Mail) })

return M
