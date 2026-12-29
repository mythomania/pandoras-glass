-- From lua/people/people.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local people = require("people.people")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("NewPerson.notes", "Person.notes", "PersonChanges.notes", "Picture.content")
--: Picture = { content_type = String, content = watching.Content }
--: Person = { key = String, name = String, nicknames = List(String), organization = String, position = String, mail_addresses = List(people.MailAddress), phone_numbers = List(people.PhoneNumber), postal_addresses = List(people.PostalAddress), links = List(String), birthday = Optional(people.Birthday), notes = watching.Content, labels = List(String), read_picture = Optional(Function({ results.Told(people.Picture) }, { results.Running })), change = Optional(Function({ people.PersonChanges, results.Told(people.Person) }, { results.Running })), remove = Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }
--: PersonChanges = { name = Optional(String), nicknames = Optional(List(String)), organization = Optional(String), position = Optional(String), mail_addresses = Optional(List(people.MailAddress)), phone_numbers = Optional(List(people.PhoneNumber)), postal_addresses = Optional(List(people.PostalAddress)), links = Optional(List(String)), birthday = Optional(people.Birthday), is_without_birthday = Optional(Boolean), notes = Optional(watching.Content), labels = Optional(List(String)), picture = Optional(Picture), is_without_picture = Optional(Boolean) }
--: NewPerson = { name = String, nicknames = List(String), organization = String, position = String, mail_addresses = List(people.MailAddress), phone_numbers = List(people.PhoneNumber), postal_addresses = List(people.PostalAddress), links = List(String), birthday = Optional(people.Birthday), notes = watching.Content, labels = List(String), picture = Optional(Picture) }
--: PersonAdded = { is = "added", person = Person }
--: PersonChanged = { is = "changed", person = Person }
--: PersonRemoved = { is = "removed", person = Person }
--: PersonHappening = OneOf(PersonAdded, PersonChanged, PersonRemoved)
--: Person_read_picture = { does = "people.Person.read_picture", on = Person, result = Optional(results.Result(Picture)) }
--: Person_change = { does = "people.Person.change", on = Person, given = PersonChanges, result = Optional(results.Result(Person)) }
--: Person_remove = { does = "people.Person.remove", on = Person, result = Optional(results.Result(results.Nothing)) }
--: AddressBook_list_people = { does = "people.AddressBook.list_people", on = people.AddressBook, part = Number, result = Optional(results.Result(watching.SomeOf(Person))) }
--: AddressBook_find_one = { does = "people.AddressBook.find_one", on = people.AddressBook, given = String, result = Optional(results.Result(Optional(Person))) }
--: AddressBook_add_person = { does = "people.AddressBook.add_person", on = people.AddressBook, given = NewPerson, result = Optional(results.Result(Person)) }
--: AddressBook_follow_changes = { does = "people.AddressBook.follow_changes", on = people.AddressBook, heard = Optional(watching.Heard(PersonHappening)) }
--: AddressBook_remove_with_all_people = { does = "people.AddressBook.remove_with_all_people", on = people.AddressBook, result = Optional(results.Result(results.Nothing)) }
--: AddressBookAccount_list_address_books = { does = "people.AddressBookAccount.list_address_books", on = people.AddressBookAccount, result = Optional(results.Result(List(people.AddressBook))) }
--: AddressBookAccount_add_address_book = { does = "people.AddressBookAccount.add_address_book", on = people.AddressBookAccount, given = String, result = Optional(results.Result(people.AddressBook)) }
--: Call = OneOf(Person_read_picture, Person_change, Person_remove, AddressBook_list_people, AddressBook_find_one, AddressBook_add_person, AddressBook_follow_changes, AddressBook_remove_with_all_people, AddressBookAccount_list_address_books, AddressBookAccount_add_address_book)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Person = Optional(Function({ Person }, {})), AddressBook = Optional(Function({ people.AddressBook }, {})), AddressBookAccount = Optional(Function({ people.AddressBookAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Person_originals = weak_map() --: is(Person_originals, Map(people.Person, people.Person))
local AddressBook_originals = weak_map() --: is(AddressBook_originals, Map(people.AddressBook, people.AddressBook))
local AddressBookAccount_originals = weak_map() --: is(AddressBookAccount_originals, Map(people.AddressBookAccount, people.AddressBookAccount))
local Person_whole = weak_map() --: is(Person_whole, Map(Person, people.Person))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.MailAddress(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.MailAddress, { Watcher }, { watching.Kind(people.MailAddress, people.MailAddress) })
function texts.MailAddress(value)
	--: is(value, people.MailAddress)
	return watching.fields("MailAddress", watching.field("address", watching.quoted(value.address)) .. watching.field("label", watching.quoted(value.label)))
end

function kinds.PhoneNumber(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.PhoneNumber, { Watcher }, { watching.Kind(people.PhoneNumber, people.PhoneNumber) })
function texts.PhoneNumber(value)
	--: is(value, people.PhoneNumber)
	return watching.fields("PhoneNumber", watching.field("number", watching.quoted(value.number)) .. watching.field("label", watching.quoted(value.label)))
end

function kinds.PostalAddress(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.PostalAddress, { Watcher }, { watching.Kind(people.PostalAddress, people.PostalAddress) })
function texts.PostalAddress(value)
	--: is(value, people.PostalAddress)
	return watching.fields("PostalAddress", watching.field("street", watching.quoted(value.street)) .. watching.field("city", watching.quoted(value.city)) .. watching.field("region", watching.quoted(value.region)) .. watching.field("postal_code", watching.quoted(value.postal_code)) .. watching.field("country", watching.quoted(value.country)) .. watching.field("label", watching.quoted(value.label)))
end

function kinds.Birthday(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Birthday, { Watcher }, { watching.Kind(people.Birthday, people.Birthday) })
function texts.Birthday(value)
	--: is(value, people.Birthday)
	return watching.fields("Birthday", watching.field("year", watching.optional_text(watching.number_text)(value.year)) .. watching.field("month", watching.number_text(value.month)) .. watching.field("day", watching.number_text(value.day)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, people.Picture)
		local own = { content_type = value.content_type, content = watching.content(keeps(watcher, "Picture.content")).note(value.content) } --: is(own, Picture)
		return own
	end
	--: is_function(note, { people.Picture }, { Picture })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Picture, { Watcher }, { watching.Kind(people.Picture, Picture) })
function texts.Picture(value)
	--: is(value, Picture)
	return watching.fields("Picture", watching.field("content_type", watching.quoted(value.content_type)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.Person(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, people.Person)
		local own = { key = value.key, name = value.name, nicknames = value.nicknames, organization = value.organization, position = value.position, mail_addresses = value.mail_addresses, phone_numbers = value.phone_numbers, postal_addresses = value.postal_addresses, links = value.links, birthday = value.birthday, notes = watching.content(keeps(watcher, "Person.notes")).note(value.notes), labels = value.labels, read_picture = value.read_picture, change = value.change, remove = value.remove } --: is(own, Person)
		if keeps(watcher, "Person.notes") then Person_whole[own] = value end
		return own
	end
	--: is_function(note, { people.Person }, { Person })
	local function unwrap(value)
		--: is(value, people.Person)
		return Person_originals[value] or value
	end
	--: is_function(unwrap, { people.Person }, { people.Person })
	local function wrap(value)
		--: is(value, people.Person)
		local own_read_picture = value.read_picture
		local own_change = value.change
		local own_remove = value.remove
		local kept = {} --: is(kept, List(people.Person))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			name = value.name,
			nicknames = value.nicknames,
			organization = value.organization,
			position = value.position,
			mail_addresses = value.mail_addresses,
			phone_numbers = value.phone_numbers,
			postal_addresses = value.postal_addresses,
			links = value.links,
			birthday = value.birthday,
			notes = value.notes,
			labels = value.labels,
			read_picture = own_read_picture and watching.called(own_read_picture, kinds.Picture(watcher), watcher.began, function(result)
				local call = { does = "people.Person.read_picture", on = on(), result = result } --: is(call, Person_read_picture)
				return call
			end) or nil,
			change = own_change and function(given, told)
			local given_noted = kinds.PersonChanges(watcher).note(given)
			return watching.called(function(own_told) return own_change(kinds.PersonChanges(watcher).unwrap(given), own_told) end, kinds.Person(watcher), watcher.began, function(result)
				local call = { does = "people.Person.change", on = on(), given = given_noted, result = result } --: is(call, Person_change)
				return call
			end)(told)
		end or nil,
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "people.Person.remove", on = on(), result = result } --: is(call, Person_remove)
				return call
			end) or nil,
		} --: is(wrapped, people.Person)
		kept[1] = wrapped
		Person_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { people.Person }, { people.Person })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Person, { Watcher }, { watching.Kind(people.Person, Person) })
function texts.Person(value)
	--: is(value, Person)
	return watching.fields("Person", watching.field("key", watching.quoted(value.key)) .. watching.field("name", watching.quoted(value.name)) .. watching.field("nicknames", watching.list_text(watching.quoted)(value.nicknames)) .. watching.field("organization", watching.quoted(value.organization)) .. watching.field("position", watching.quoted(value.position)) .. watching.field("mail_addresses", watching.list_text(texts.MailAddress)(value.mail_addresses)) .. watching.field("phone_numbers", watching.list_text(texts.PhoneNumber)(value.phone_numbers)) .. watching.field("postal_addresses", watching.list_text(texts.PostalAddress)(value.postal_addresses)) .. watching.field("links", watching.list_text(watching.quoted)(value.links)) .. watching.field("birthday", watching.optional_text(texts.Birthday)(value.birthday)) .. watching.field("notes", watching.content_text(value.notes)) .. watching.field("labels", watching.list_text(watching.quoted)(value.labels)))
end
function walks.Person(value, visitor)
	--: is(value, Person)
	--: is(visitor, Visitor)
	local take = visitor.Person
	if take then take(value) end
end

function kinds.PersonChanges(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, people.PersonChanges)
		local own = { name = value.name, nicknames = value.nicknames, organization = value.organization, position = value.position, mail_addresses = value.mail_addresses, phone_numbers = value.phone_numbers, postal_addresses = value.postal_addresses, links = value.links, birthday = value.birthday, is_without_birthday = value.is_without_birthday, notes = watching.optional(watching.content(keeps(watcher, "PersonChanges.notes"))).note(value.notes), labels = value.labels, picture = watching.optional(kinds.Picture(watcher)).note(value.picture), is_without_picture = value.is_without_picture } --: is(own, PersonChanges)
		return own
	end
	--: is_function(note, { people.PersonChanges }, { PersonChanges })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.PersonChanges, { Watcher }, { watching.Kind(people.PersonChanges, PersonChanges) })
function texts.PersonChanges(value)
	--: is(value, PersonChanges)
	return watching.fields("PersonChanges", watching.field("name", watching.optional_text(watching.quoted)(value.name)) .. watching.field("nicknames", watching.optional_text(watching.list_text(watching.quoted))(value.nicknames)) .. watching.field("organization", watching.optional_text(watching.quoted)(value.organization)) .. watching.field("position", watching.optional_text(watching.quoted)(value.position)) .. watching.field("mail_addresses", watching.optional_text(watching.list_text(texts.MailAddress))(value.mail_addresses)) .. watching.field("phone_numbers", watching.optional_text(watching.list_text(texts.PhoneNumber))(value.phone_numbers)) .. watching.field("postal_addresses", watching.optional_text(watching.list_text(texts.PostalAddress))(value.postal_addresses)) .. watching.field("links", watching.optional_text(watching.list_text(watching.quoted))(value.links)) .. watching.field("birthday", watching.optional_text(texts.Birthday)(value.birthday)) .. watching.field("is_without_birthday", watching.optional_text(watching.boolean_text)(value.is_without_birthday)) .. watching.field("notes", watching.optional_text(watching.content_text)(value.notes)) .. watching.field("labels", watching.optional_text(watching.list_text(watching.quoted))(value.labels)) .. watching.field("picture", watching.optional_text(texts.Picture)(value.picture)) .. watching.field("is_without_picture", watching.optional_text(watching.boolean_text)(value.is_without_picture)))
end

function kinds.NewPerson(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, people.NewPerson)
		local own = { name = value.name, nicknames = value.nicknames, organization = value.organization, position = value.position, mail_addresses = value.mail_addresses, phone_numbers = value.phone_numbers, postal_addresses = value.postal_addresses, links = value.links, birthday = value.birthday, notes = watching.content(keeps(watcher, "NewPerson.notes")).note(value.notes), labels = value.labels, picture = watching.optional(kinds.Picture(watcher)).note(value.picture) } --: is(own, NewPerson)
		return own
	end
	--: is_function(note, { people.NewPerson }, { NewPerson })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewPerson, { Watcher }, { watching.Kind(people.NewPerson, NewPerson) })
function texts.NewPerson(value)
	--: is(value, NewPerson)
	return watching.fields("NewPerson", watching.field("name", watching.quoted(value.name)) .. watching.field("nicknames", watching.list_text(watching.quoted)(value.nicknames)) .. watching.field("organization", watching.quoted(value.organization)) .. watching.field("position", watching.quoted(value.position)) .. watching.field("mail_addresses", watching.list_text(texts.MailAddress)(value.mail_addresses)) .. watching.field("phone_numbers", watching.list_text(texts.PhoneNumber)(value.phone_numbers)) .. watching.field("postal_addresses", watching.list_text(texts.PostalAddress)(value.postal_addresses)) .. watching.field("links", watching.list_text(watching.quoted)(value.links)) .. watching.field("birthday", watching.optional_text(texts.Birthday)(value.birthday)) .. watching.field("notes", watching.content_text(value.notes)) .. watching.field("labels", watching.list_text(watching.quoted)(value.labels)) .. watching.field("picture", watching.optional_text(texts.Picture)(value.picture)))
end

function kinds.PersonAdded(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, people.PersonAdded)
		local own = { is = "added", person = kinds.Person(watcher).note(value.person) } --: is(own, PersonAdded)
		return own
	end
	--: is_function(note, { people.PersonAdded }, { PersonAdded })
	local function unwrap(value)
		--: is(value, people.PersonAdded)
		return { is = "added", person = kinds.Person(watcher).unwrap(value.person) }
	end
	--: is_function(unwrap, { people.PersonAdded }, { people.PersonAdded })
	local function wrap(value)
		--: is(value, people.PersonAdded)
		return {
			is = "added",
			person = kinds.Person(watcher).wrap(value.person),
		}
	end
	--: is_function(wrap, { people.PersonAdded }, { people.PersonAdded })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.PersonAdded, { Watcher }, { watching.Kind(people.PersonAdded, PersonAdded) })
function texts.PersonAdded(value)
	--: is(value, PersonAdded)
	return watching.fields("PersonAdded", watching.field("person", texts.Person(value.person)))
end
function walks.PersonAdded(value, visitor)
	--: is(value, PersonAdded)
	--: is(visitor, Visitor)
	walks.Person(value.person, visitor)
end

function kinds.PersonChanged(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, people.PersonChanged)
		local own = { is = "changed", person = kinds.Person(watcher).note(value.person) } --: is(own, PersonChanged)
		return own
	end
	--: is_function(note, { people.PersonChanged }, { PersonChanged })
	local function unwrap(value)
		--: is(value, people.PersonChanged)
		return { is = "changed", person = kinds.Person(watcher).unwrap(value.person) }
	end
	--: is_function(unwrap, { people.PersonChanged }, { people.PersonChanged })
	local function wrap(value)
		--: is(value, people.PersonChanged)
		return {
			is = "changed",
			person = kinds.Person(watcher).wrap(value.person),
		}
	end
	--: is_function(wrap, { people.PersonChanged }, { people.PersonChanged })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.PersonChanged, { Watcher }, { watching.Kind(people.PersonChanged, PersonChanged) })
function texts.PersonChanged(value)
	--: is(value, PersonChanged)
	return watching.fields("PersonChanged", watching.field("person", texts.Person(value.person)))
end
function walks.PersonChanged(value, visitor)
	--: is(value, PersonChanged)
	--: is(visitor, Visitor)
	walks.Person(value.person, visitor)
end

function kinds.PersonRemoved(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, people.PersonRemoved)
		local own = { is = "removed", person = kinds.Person(watcher).note(value.person) } --: is(own, PersonRemoved)
		return own
	end
	--: is_function(note, { people.PersonRemoved }, { PersonRemoved })
	local function unwrap(value)
		--: is(value, people.PersonRemoved)
		return { is = "removed", person = kinds.Person(watcher).unwrap(value.person) }
	end
	--: is_function(unwrap, { people.PersonRemoved }, { people.PersonRemoved })
	local function wrap(value)
		--: is(value, people.PersonRemoved)
		return {
			is = "removed",
			person = kinds.Person(watcher).wrap(value.person),
		}
	end
	--: is_function(wrap, { people.PersonRemoved }, { people.PersonRemoved })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.PersonRemoved, { Watcher }, { watching.Kind(people.PersonRemoved, PersonRemoved) })
function texts.PersonRemoved(value)
	--: is(value, PersonRemoved)
	return watching.fields("PersonRemoved", watching.field("person", texts.Person(value.person)))
end
function walks.PersonRemoved(value, visitor)
	--: is(value, PersonRemoved)
	--: is(visitor, Visitor)
	walks.Person(value.person, visitor)
end

function kinds.PersonHappening(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, people.PersonHappening)
		if value.is == "added" then return kinds.PersonAdded(watcher).note(value)
		elseif value.is == "changed" then return kinds.PersonChanged(watcher).note(value)
		else return kinds.PersonRemoved(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, people.PersonHappening)
		if value.is == "added" then return kinds.PersonAdded(watcher).unwrap(value)
		elseif value.is == "changed" then return kinds.PersonChanged(watcher).unwrap(value)
		else return kinds.PersonRemoved(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, people.PersonHappening)
		if value.is == "added" then return kinds.PersonAdded(watcher).wrap(value)
		elseif value.is == "changed" then return kinds.PersonChanged(watcher).wrap(value)
		else return kinds.PersonRemoved(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.PersonHappening, { Watcher }, { watching.Kind(people.PersonHappening, PersonHappening) })
function texts.PersonHappening(value)
	--: is(value, PersonHappening)
		if value.is == "added" then return texts.PersonAdded(value)
		elseif value.is == "changed" then return texts.PersonChanged(value)
		else return texts.PersonRemoved(value) end
end
function walks.PersonHappening(value, visitor)
	--: is(value, PersonHappening)
	--: is(visitor, Visitor)
		if value.is == "added" then walks.PersonAdded(value, visitor)
		elseif value.is == "changed" then walks.PersonChanged(value, visitor)
		else walks.PersonRemoved(value, visitor) end
end

function kinds.AddressBook(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, people.AddressBook)
		return AddressBook_originals[value] or value
	end
	--: is_function(unwrap, { people.AddressBook }, { people.AddressBook })
	local function wrap(value)
		--: is(value, people.AddressBook)
		local own_list_people = value.list_people
		local own_find_one = value.find_one
		local own_add_person = value.add_person
		local own_follow_changes = value.follow_changes
		local own_remove_with_all_people = value.remove_with_all_people
		local kept = {} --: is(kept, List(people.AddressBook))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			list_people = watching.listed(own_list_people, kinds.Person(watcher), watcher.began, function(part, result)
				local call = { does = "people.AddressBook.list_people", on = on(), part = part, result = result } --: is(call, AddressBook_list_people)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Person(watcher)), watcher.began, function(result)
				local call = { does = "people.AddressBook.find_one", on = on(), given = given_noted, result = result } --: is(call, AddressBook_find_one)
				return call
			end)(told)
		end,
			add_person = own_add_person and function(given, told)
			local given_noted = kinds.NewPerson(watcher).note(given)
			return watching.called(function(own_told) return own_add_person(kinds.NewPerson(watcher).unwrap(given), own_told) end, kinds.Person(watcher), watcher.began, function(result)
				local call = { does = "people.AddressBook.add_person", on = on(), given = given_noted, result = result } --: is(call, AddressBook_add_person)
				return call
			end)(told)
		end or nil,
			follow_changes = own_follow_changes and watching.followed(own_follow_changes, kinds.PersonHappening(watcher), watcher.began, function(heard)
				local call = { does = "people.AddressBook.follow_changes", on = on(), heard = heard } --: is(call, AddressBook_follow_changes)
				return call
			end) or nil,
			remove_with_all_people = own_remove_with_all_people and watching.called(own_remove_with_all_people, watching.nothing, watcher.began, function(result)
				local call = { does = "people.AddressBook.remove_with_all_people", on = on(), result = result } --: is(call, AddressBook_remove_with_all_people)
				return call
			end) or nil,
		} --: is(wrapped, people.AddressBook)
		kept[1] = wrapped
		AddressBook_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { people.AddressBook }, { people.AddressBook })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.AddressBook, { Watcher }, { watching.Kind(people.AddressBook, people.AddressBook) })
function texts.AddressBook(value)
	--: is(value, people.AddressBook)
	return watching.fields("AddressBook", watching.field("name", watching.quoted(value.name)))
end
function walks.AddressBook(value, visitor)
	--: is(value, people.AddressBook)
	--: is(visitor, Visitor)
	local take = visitor.AddressBook
	if take then take(value) end
end

function kinds.AddressBookAccount(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, people.AddressBookAccount)
		return AddressBookAccount_originals[value] or value
	end
	--: is_function(unwrap, { people.AddressBookAccount }, { people.AddressBookAccount })
	local function wrap(value)
		--: is(value, people.AddressBookAccount)
		local own_list_address_books = value.list_address_books
		local own_add_address_book = value.add_address_book
		local kept = {} --: is(kept, List(people.AddressBookAccount))
		local function on() return kept[1] or value end
		local wrapped = {
			list_address_books = watching.called(own_list_address_books, watching.list(kinds.AddressBook(watcher)), watcher.began, function(result)
				local call = { does = "people.AddressBookAccount.list_address_books", on = on(), result = result } --: is(call, AddressBookAccount_list_address_books)
				return call
			end),
			add_address_book = own_add_address_book and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_address_book(watching.text.unwrap(given), own_told) end, kinds.AddressBook(watcher), watcher.began, function(result)
				local call = { does = "people.AddressBookAccount.add_address_book", on = on(), given = given_noted, result = result } --: is(call, AddressBookAccount_add_address_book)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, people.AddressBookAccount)
		kept[1] = wrapped
		AddressBookAccount_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { people.AddressBookAccount }, { people.AddressBookAccount })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.AddressBookAccount, { Watcher }, { watching.Kind(people.AddressBookAccount, people.AddressBookAccount) })
function texts.AddressBookAccount(_)
	--: is(_, people.AddressBookAccount)
	return "AddressBookAccount"
end
function walks.AddressBookAccount(value, visitor)
	--: is(value, people.AddressBookAccount)
	--: is(visitor, Visitor)
	local take = visitor.AddressBookAccount
	if take then take(value) end
end

function M.Person(value, watcher)
	--: is(value, people.Person)
	--: is(watcher, Watcher)
	return kinds.Person(watcher).wrap(value)
end
--: is_function(M.Person, { people.Person, Watcher }, { people.Person })

function M.AddressBook(value, watcher)
	--: is(value, people.AddressBook)
	--: is(watcher, Watcher)
	return kinds.AddressBook(watcher).wrap(value)
end
--: is_function(M.AddressBook, { people.AddressBook, Watcher }, { people.AddressBook })

function M.AddressBookAccount(value, watcher)
	--: is(value, people.AddressBookAccount)
	--: is(watcher, Watcher)
	return kinds.AddressBookAccount(watcher).wrap(value)
end
--: is_function(M.AddressBookAccount, { people.AddressBookAccount, Watcher }, { people.AddressBookAccount })

function M.whole_Person(value)
	--: is(value, Person)
	return Person_whole[value]
end
--: is_function(M.whole_Person, { Person }, { Optional(people.Person) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "people.Person.read_picture" then
		walks.Person(call.on, visitor)
	elseif call.does == "people.Person.change" then
		walks.Person(call.on, visitor)
		watching.walk_result(walks.Person)(call.result, visitor)
	elseif call.does == "people.Person.remove" then
		walks.Person(call.on, visitor)
	elseif call.does == "people.AddressBook.list_people" then
		walks.AddressBook(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Person))(call.result, visitor)
	elseif call.does == "people.AddressBook.find_one" then
		walks.AddressBook(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Person))(call.result, visitor)
	elseif call.does == "people.AddressBook.add_person" then
		walks.AddressBook(call.on, visitor)
		watching.walk_result(walks.Person)(call.result, visitor)
	elseif call.does == "people.AddressBook.follow_changes" then
		walks.AddressBook(call.on, visitor)
		watching.walk_heard(walks.PersonHappening)(call.heard, visitor)
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		walks.AddressBook(call.on, visitor)
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		walks.AddressBookAccount(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.AddressBook))(call.result, visitor)
	else
		walks.AddressBookAccount(call.on, visitor)
		watching.walk_result(walks.AddressBook)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "people.Person.read_picture" then
		return texts.Person(call.on) .. ": read_picture()" .. watching.result_text(texts.Picture)(call.result)
	elseif call.does == "people.Person.change" then
		return texts.Person(call.on) .. ": change(" .. texts.PersonChanges(call.given) .. ")" .. watching.result_text(texts.Person)(call.result)
	elseif call.does == "people.Person.remove" then
		return texts.Person(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "people.AddressBook.list_people" then
		return texts.AddressBook(call.on) .. ": list_people(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Person))(call.result)
	elseif call.does == "people.AddressBook.find_one" then
		return texts.AddressBook(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Person))(call.result)
	elseif call.does == "people.AddressBook.add_person" then
		return texts.AddressBook(call.on) .. ": add_person(" .. texts.NewPerson(call.given) .. ")" .. watching.result_text(texts.Person)(call.result)
	elseif call.does == "people.AddressBook.follow_changes" then
		return texts.AddressBook(call.on) .. ": follow_changes()" .. watching.heard_text(texts.PersonHappening)(call.heard)
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		return texts.AddressBook(call.on) .. ": remove_with_all_people()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		return texts.AddressBookAccount(call.on) .. ": list_address_books()" .. watching.result_text(watching.list_text(texts.AddressBook))(call.result)
	else
		return texts.AddressBookAccount(call.on) .. ": add_address_book(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.AddressBook)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
