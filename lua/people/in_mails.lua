-- Whom one has had mails with, as an address book that can only be read: whoever the mails in some mailboxes are from or to.
--
--   in_mails({ mailboxes, name, my_addresses, most_mails }) -> a people.AddressBook. most_mails: so many of each mailbox, the newest, are looked at
--
-- Somebody is an address there, as two people can have the same name; whose address isn't an address is left out. Each has the first name that isn't empty.
local mails = require("mails.mail")
local people = require("people.people")
local results = require("results")

--: Options = { mailboxes = List(mails.Mailbox), name = String, my_addresses = List(String), most_mails = Number }
--: local Person = people.Person
--: local Running = results.Running

local function in_mails(options)
	--: is(options, Options)
	local function list(told)
		--: is(told, results.Told(results.Part(Person)))
		local steps, names, order, mine, losses, at = results.steps(), {}, {}, {}, {}, 0
		--: is(names, Map(String, String)); is(order, List(String)); is(mine, Set(String)); is(losses, List(results.Loss))
		for _, one in ipairs(options.my_addresses) do mine[one:lower()] = true end
		local function add(person)
			--: is(person, mails.Person)
			local address = person.address:lower()
			if mine[address] or not address:find("^[^@%s]+@[^@%s]+$") then return end
			if not names[address] then
				names[address] = ""
				order[#order + 1] = address
			end
			if names[address] == "" then names[address] = person.name end
		end
		--: is_function(add, { mails.Person }, {})
		local function finish()
			local all = {}
			--: is(all, List(Person))
			for _, address in ipairs(order) do
				local name = names[address] or ""
				local person = { key = address, name = name ~= "" and name or address, nicknames = {}, organization = "", position = "", mail_addresses = { { address = address, label = "" } }, phone_numbers = {}, postal_addresses = {}, links = {},
					birthday = nil, notes = "", labels = {}, read_picture = nil, change = nil, remove = nil } --: is(person, Person)
				all[#all + 1] = person
			end
			table.sort(all, function(a, b) return a.name:lower() < b.name:lower() end)
			told(results.part(all, nil, losses))
		end
		local function next_mailbox()
			at = at + 1
			local mailbox, count = options.mailboxes[at], 0
			if not mailbox then return finish() end
			local function heard(part)
				--: is(part, results.Result(results.Part(mails.Mail)))
				if part.is ~= "done" then return told(part) end
				for _, mail in ipairs(part.value.items) do
					local sender = mail.sender
					if sender then add(sender) end
					for _, one in ipairs(mail.recipients) do add(one) end
					for _, one in ipairs(mail.copy_recipients) do add(one) end
				end
				for _, one in ipairs(part.value.losses) do losses[#losses + 1] = one end
				count = count + #part.value.items
				local list_more = part.value.list_more
				if list_more and count < options.most_mails then return steps.now(list_more(heard)) end
				next_mailbox()
			end
			--: is(heard, results.Told(results.Part(mails.Mail)))
			steps.now(mailbox.list_mails(heard))
		end
		--: is_function(next_mailbox, {}, {})
		next_mailbox()
		return steps.running
	end
	--: is_function(list, { results.Told(results.Part(Person)) }, { Running })
	return { name = options.name, list_people = list, find_one = function(key, told)
		-- Who is in it only the mails say.
		return list(function(listed)
			if listed.is ~= "done" then return told(listed) end
			for _, one in ipairs(listed.value.items) do if one.key == key then return told(results.done(one)) end end
			told(results.done(nil))
		end)
	end }
end
--: is_function(in_mails, { Options }, { people.AddressBook })

return in_mails
