-- People whom one knows, and how to reach them.
--
--   AddressBookAccount: list_address_books(told), add_address_book(name, told)
--   AddressBook:
--     list_people(told): by name. search(words, told): those that have all the words in a name, an address, a number, the organization or the notes
--     add_person(person, told): the Person as they are then. nil where one can only read
--     follow_changes(follower): from now on, wherever it was done
--   Person: as they were when they were told
--     label: what one's address or number is for, such as "work" or "home", or ""
--     birthday: year: nil if nobody knows
--     read_picture(told): nil if there is none
--     change(changes, told), remove(told): fail if somebody else has changed them since
--   PersonChanges: nil: stays as it is. A text is taken away with "", and a list is all that there is then. is_without_birthday, is_without_picture: takes that away
--   A book that can't keep something of a NewPerson fails, and adds nothing.
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: MailAddress = { address = String, label = String }
--: PhoneNumber = { number = String, label = String }
--: PostalAddress = { street = String, city = String, region = String, postal_code = String, country = String, label = String }
--: Birthday = { year = Optional(Number), month = Number, day = Number }
--: Picture = { content_type = String, content = results.Content(String) }
--: Person = { name = String, nicknames = List(String), organization = String, position = String, mail_addresses = List(MailAddress), phone_numbers = List(PhoneNumber), postal_addresses = List(PostalAddress), links = List(String), birthday = Optional(Birthday), notes = results.Content(String), labels = List(String), read_picture = Optional(Function({ results.Told(Picture) }, { Running })), change = Optional(Function({ PersonChanges, results.Told(Person) }, { Running })), remove = Optional(Function({ results.Told(Nothing) }, { Running })) }
--: PersonChanges = { name = Optional(String), nicknames = Optional(List(String)), organization = Optional(String), position = Optional(String), mail_addresses = Optional(List(MailAddress)), phone_numbers = Optional(List(PhoneNumber)), postal_addresses = Optional(List(PostalAddress)), links = Optional(List(String)), birthday = Optional(Birthday), is_without_birthday = Optional(Boolean), notes = Optional(results.Content(String)), labels = Optional(List(String)), picture = Optional(Picture), is_without_picture = Optional(Boolean) }
--: NewPerson = { name = String, nicknames = List(String), organization = String, position = String, mail_addresses = List(MailAddress), phone_numbers = List(PhoneNumber), postal_addresses = List(PostalAddress), links = List(String), birthday = Optional(Birthday), notes = results.Content(String), labels = List(String), picture = Optional(Picture) }
--: PersonAdded = { is = "added", person = Person }
--: PersonChanged = { is = "changed", person = Person }
--: PersonRemoved = { is = "removed", person = Person }
--: PersonHappening = OneOf(PersonAdded, PersonChanged, PersonRemoved)
--: AddressBook = { name = String, list_people = Function({ results.Told(results.Part(Person)) }, { Running }), search = Function({ String, results.Told(results.Part(Person)) }, { Running }), add_person = Optional(Function({ NewPerson, results.Told(Person) }, { Running })), follow_changes = Optional(Function({ results.Follower(PersonHappening) }, { Running })), remove_with_all_people = Optional(Function({ results.Told(Nothing) }, { Running })) }
--: AddressBookAccount = { list_address_books = Function({ results.Told(List(AddressBook)) }, { Running }), add_address_book = Optional(Function({ String, results.Told(AddressBook) }, { Running })) }

-- Who only has a name.
function M.new(name)
	--: is(name, String)
	return { name = name, nicknames = {}, organization = "", position = "", mail_addresses = {}, phone_numbers = {}, postal_addresses = {}, links = {}, birthday = nil, notes = "", labels = {}, picture = nil }
end
--: is_function(M.new, { String }, { NewPerson })

-- For impls that have to look themselves.
function M.has_words(person, words)
	--: is(person, Person)
	--: is(words, String)
	local all = { person.name, person.organization, person.position, person.notes }
	--: is(all, List(String))
	for _, one in ipairs(person.nicknames) do all[#all + 1] = one end
	for _, one in ipairs(person.labels) do all[#all + 1] = one end
	for _, one in ipairs(person.mail_addresses) do all[#all + 1] = one.address end
	for _, one in ipairs(person.phone_numbers) do all[#all + 1] = one.number .. " " .. one.number:gsub("[^%d+]", "") end
	for _, one in ipairs(person.postal_addresses) do all[#all + 1] = table.concat({ one.street, one.postal_code, one.city, one.region, one.country }, " ") end
	local text = table.concat(all, "\n"):lower()
	for word in words:lower():gmatch("%S+") do if not text:find(word, 1, true) then return false end end
	return true
end
--: is_function(M.has_words, { Person, String }, { Boolean })

return M
