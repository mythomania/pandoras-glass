-- From lua/people/people.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local people = require("people.people")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("NewPerson.notes", "Person.notes", "PersonChanges.notes", "Picture.content")
--: Picture = { content_type = String, content = call_observer.ObservedContent }
--: Person = { key = String, name = String, nicknames = List(String), organization = String, position = String, mail_addresses = List(people.MailAddress), phone_numbers = List(people.PhoneNumber), postal_addresses = List(people.PostalAddress), links = List(String), birthday = Optional(people.Birthday), notes = call_observer.ObservedContent, labels = List(String), read_picture = Optional(Function({ results.ResultCallback(people.Picture) }, { results.Operation })), change = Optional(Function({ people.PersonChanges, results.ResultCallback(people.Person) }, { results.Operation })), remove = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })) }
--: PersonChanges = { name = Optional(String), nicknames = Optional(List(String)), organization = Optional(String), position = Optional(String), mail_addresses = Optional(List(people.MailAddress)), phone_numbers = Optional(List(people.PhoneNumber)), postal_addresses = Optional(List(people.PostalAddress)), links = Optional(List(String)), birthday = Optional(people.Birthday), is_without_birthday = Optional(Boolean), notes = Optional(call_observer.ObservedContent), labels = Optional(List(String)), picture = Optional(Picture), is_without_picture = Optional(Boolean) }
--: NewPerson = { name = String, nicknames = List(String), organization = String, position = String, mail_addresses = List(people.MailAddress), phone_numbers = List(people.PhoneNumber), postal_addresses = List(people.PostalAddress), links = List(String), birthday = Optional(people.Birthday), notes = call_observer.ObservedContent, labels = List(String), picture = Optional(Picture) }
--: PersonAdded = { discriminator = "added", person = Person }
--: PersonChanged = { discriminator = "changed", person = Person }
--: PersonRemoved = { discriminator = "removed", person = Person }
--: PersonHappening = OneOf(PersonAdded, PersonChanged, PersonRemoved)
--: Person_read_picture = { does = "people.Person.read_picture", on = Person, result = Optional(results.Result(Picture)) }
--: Person_change = { does = "people.Person.change", on = Person, given = PersonChanges, result = Optional(results.Result(Person)) }
--: Person_remove = { does = "people.Person.remove", on = Person, result = Optional(results.Result(results.NoValue)) }
--: AddressBook_list_people = { does = "people.AddressBook.list_people", on = people.AddressBook, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Person))) }
--: AddressBook_find_one = { does = "people.AddressBook.find_one", on = people.AddressBook, given = String, result = Optional(results.Result(Optional(Person))) }
--: AddressBook_add_person = { does = "people.AddressBook.add_person", on = people.AddressBook, given = NewPerson, result = Optional(results.Result(Person)) }
--: AddressBook_subscribe_to_changes = { does = "people.AddressBook.subscribe_to_changes", on = people.AddressBook, heard = Optional(call_observer.SubscriptionEvent(PersonHappening)) }
--: AddressBook_remove_with_all_people = { does = "people.AddressBook.remove_with_all_people", on = people.AddressBook, result = Optional(results.Result(results.NoValue)) }
--: AddressBookAccount_list_address_books = { does = "people.AddressBookAccount.list_address_books", on = people.AddressBookAccount, result = Optional(results.Result(List(people.AddressBook))) }
--: AddressBookAccount_add_address_book = { does = "people.AddressBookAccount.add_address_book", on = people.AddressBookAccount, given = String, result = Optional(results.Result(people.AddressBook)) }
--: Call = OneOf(Person_read_picture, Person_change, Person_remove, AddressBook_list_people, AddressBook_find_one, AddressBook_add_person, AddressBook_subscribe_to_changes, AddressBook_remove_with_all_people, AddressBookAccount_list_address_books, AddressBookAccount_add_address_book)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Person = Optional(Function({ Person }, {})), AddressBook = Optional(Function({ people.AddressBook }, {})), AddressBookAccount = Optional(Function({ people.AddressBookAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Person_originals = weak_map() --: is(Person_originals, Map(people.Person, people.Person))
local AddressBook_originals = weak_map() --: is(AddressBook_originals, Map(people.AddressBook, people.AddressBook))
local AddressBookAccount_originals = weak_map() --: is(AddressBookAccount_originals, Map(people.AddressBookAccount, people.AddressBookAccount))
local Person_whole = weak_map() --: is(Person_whole, Map(Person, people.Person))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.MailAddress(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(people.MailAddress, people.MailAddress))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MailAddress(value)
	--: is(value, people.MailAddress)
	--: returns(String)
	return call_observer.format_record("MailAddress", call_observer.format_field("address", call_observer.quote_text(value.address)) .. call_observer.format_field("label", call_observer.quote_text(value.label)))
end

function kinds.PhoneNumber(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(people.PhoneNumber, people.PhoneNumber))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PhoneNumber(value)
	--: is(value, people.PhoneNumber)
	--: returns(String)
	return call_observer.format_record("PhoneNumber", call_observer.format_field("number", call_observer.quote_text(value.number)) .. call_observer.format_field("label", call_observer.quote_text(value.label)))
end

function kinds.PostalAddress(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(people.PostalAddress, people.PostalAddress))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PostalAddress(value)
	--: is(value, people.PostalAddress)
	--: returns(String)
	return call_observer.format_record("PostalAddress", call_observer.format_field("street", call_observer.quote_text(value.street)) .. call_observer.format_field("city", call_observer.quote_text(value.city)) .. call_observer.format_field("region", call_observer.quote_text(value.region)) .. call_observer.format_field("postal_code", call_observer.quote_text(value.postal_code)) .. call_observer.format_field("country", call_observer.quote_text(value.country)) .. call_observer.format_field("label", call_observer.quote_text(value.label)))
end

function kinds.Birthday(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(people.Birthday, people.Birthday))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Birthday(value)
	--: is(value, people.Birthday)
	--: returns(String)
	return call_observer.format_record("Birthday", call_observer.format_field("year", call_observer.create_optional_formatter(call_observer.text_from_number)(value.year)) .. call_observer.format_field("month", call_observer.text_from_number(value.month)) .. call_observer.format_field("day", call_observer.text_from_number(value.day)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.Picture, Picture))
	local function create_observed_value(value)
		--: is(value, people.Picture)
		--: returns(Picture)
		local own = { content_type = value.content_type, content = call_observer.create_content_wrapper(keeps(watcher, "Picture.content")).create_observed_value(value.content) } --: is(own, Picture)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Picture(value)
	--: is(value, Picture)
	--: returns(String)
	return call_observer.format_record("Picture", call_observer.format_field("content_type", call_observer.quote_text(value.content_type)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.Person(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.Person, Person))
	local function create_observed_value(value)
		--: is(value, people.Person)
		--: returns(Person)
		local own = { key = value.key, name = value.name, nicknames = value.nicknames, organization = value.organization, position = value.position, mail_addresses = value.mail_addresses, phone_numbers = value.phone_numbers, postal_addresses = value.postal_addresses, links = value.links, birthday = value.birthday, notes = call_observer.create_content_wrapper(keeps(watcher, "Person.notes")).create_observed_value(value.notes), labels = value.labels, read_picture = value.read_picture, change = value.change, remove = value.remove } --: is(own, Person)
		if keeps(watcher, "Person.notes") then Person_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, people.Person)
		--: returns(people.Person)
		return Person_originals[value] or value
	end
	local function wrap(value)
		--: is(value, people.Person)
		--: returns(people.Person)
		local own_read_picture = value.read_picture
		local own_change = value.change
		local own_remove = value.remove
		local kept = {} --: is(kept, List(people.Person))
		local function on() return create_observed_value(kept[1] or value) end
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
			read_picture = own_read_picture and call_observer.wrap_async_function(own_read_picture, kinds.Picture(watcher), watcher.began, function(result)
				local call = { does = "people.Person.read_picture", on = on(), result = result } --: is(call, Person_read_picture)
				return call
			end) or nil,
			change = own_change and function(given, told)
			local given_noted = kinds.PersonChanges(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(kinds.PersonChanges(watcher).unwrap(given), own_told) end, kinds.Person(watcher), watcher.began, function(result)
				local call = { does = "people.Person.change", on = on(), given = given_noted, result = result } --: is(call, Person_change)
				return call
			end)(told)
		end or nil,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "people.Person.remove", on = on(), result = result } --: is(call, Person_remove)
				return call
			end) or nil,
		} --: is(wrapped, people.Person)
		kept[1] = wrapped
		Person_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Person(value)
	--: is(value, Person)
	--: returns(String)
	return call_observer.format_record("Person", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("nicknames", call_observer.create_list_formatter(call_observer.quote_text)(value.nicknames)) .. call_observer.format_field("organization", call_observer.quote_text(value.organization)) .. call_observer.format_field("position", call_observer.quote_text(value.position)) .. call_observer.format_field("mail_addresses", call_observer.create_list_formatter(texts.MailAddress)(value.mail_addresses)) .. call_observer.format_field("phone_numbers", call_observer.create_list_formatter(texts.PhoneNumber)(value.phone_numbers)) .. call_observer.format_field("postal_addresses", call_observer.create_list_formatter(texts.PostalAddress)(value.postal_addresses)) .. call_observer.format_field("links", call_observer.create_list_formatter(call_observer.quote_text)(value.links)) .. call_observer.format_field("birthday", call_observer.create_optional_formatter(texts.Birthday)(value.birthday)) .. call_observer.format_field("notes", call_observer.text_from_content(value.notes)) .. call_observer.format_field("labels", call_observer.create_list_formatter(call_observer.quote_text)(value.labels)))
end
function walks.Person(value, visitor)
	--: is(value, Person)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Person
	if take then take(value) end
end

function kinds.PersonChanges(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.PersonChanges, PersonChanges))
	local function create_observed_value(value)
		--: is(value, people.PersonChanges)
		--: returns(PersonChanges)
		local own = { name = value.name, nicknames = value.nicknames, organization = value.organization, position = value.position, mail_addresses = value.mail_addresses, phone_numbers = value.phone_numbers, postal_addresses = value.postal_addresses, links = value.links, birthday = value.birthday, is_without_birthday = value.is_without_birthday, notes = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "PersonChanges.notes"))).create_observed_value(value.notes), labels = value.labels, picture = call_observer.create_optional_wrapper(kinds.Picture(watcher)).create_observed_value(value.picture), is_without_picture = value.is_without_picture } --: is(own, PersonChanges)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.PersonChanges(value)
	--: is(value, PersonChanges)
	--: returns(String)
	return call_observer.format_record("PersonChanges", call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.quote_text)(value.name)) .. call_observer.format_field("nicknames", call_observer.create_optional_formatter(call_observer.create_list_formatter(call_observer.quote_text))(value.nicknames)) .. call_observer.format_field("organization", call_observer.create_optional_formatter(call_observer.quote_text)(value.organization)) .. call_observer.format_field("position", call_observer.create_optional_formatter(call_observer.quote_text)(value.position)) .. call_observer.format_field("mail_addresses", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.MailAddress))(value.mail_addresses)) .. call_observer.format_field("phone_numbers", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.PhoneNumber))(value.phone_numbers)) .. call_observer.format_field("postal_addresses", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.PostalAddress))(value.postal_addresses)) .. call_observer.format_field("links", call_observer.create_optional_formatter(call_observer.create_list_formatter(call_observer.quote_text))(value.links)) .. call_observer.format_field("birthday", call_observer.create_optional_formatter(texts.Birthday)(value.birthday)) .. call_observer.format_field("is_without_birthday", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_without_birthday)) .. call_observer.format_field("notes", call_observer.create_optional_formatter(call_observer.text_from_content)(value.notes)) .. call_observer.format_field("labels", call_observer.create_optional_formatter(call_observer.create_list_formatter(call_observer.quote_text))(value.labels)) .. call_observer.format_field("picture", call_observer.create_optional_formatter(texts.Picture)(value.picture)) .. call_observer.format_field("is_without_picture", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_without_picture)))
end

function kinds.NewPerson(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.NewPerson, NewPerson))
	local function create_observed_value(value)
		--: is(value, people.NewPerson)
		--: returns(NewPerson)
		local own = { name = value.name, nicknames = value.nicknames, organization = value.organization, position = value.position, mail_addresses = value.mail_addresses, phone_numbers = value.phone_numbers, postal_addresses = value.postal_addresses, links = value.links, birthday = value.birthday, notes = call_observer.create_content_wrapper(keeps(watcher, "NewPerson.notes")).create_observed_value(value.notes), labels = value.labels, picture = call_observer.create_optional_wrapper(kinds.Picture(watcher)).create_observed_value(value.picture) } --: is(own, NewPerson)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewPerson(value)
	--: is(value, NewPerson)
	--: returns(String)
	return call_observer.format_record("NewPerson", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("nicknames", call_observer.create_list_formatter(call_observer.quote_text)(value.nicknames)) .. call_observer.format_field("organization", call_observer.quote_text(value.organization)) .. call_observer.format_field("position", call_observer.quote_text(value.position)) .. call_observer.format_field("mail_addresses", call_observer.create_list_formatter(texts.MailAddress)(value.mail_addresses)) .. call_observer.format_field("phone_numbers", call_observer.create_list_formatter(texts.PhoneNumber)(value.phone_numbers)) .. call_observer.format_field("postal_addresses", call_observer.create_list_formatter(texts.PostalAddress)(value.postal_addresses)) .. call_observer.format_field("links", call_observer.create_list_formatter(call_observer.quote_text)(value.links)) .. call_observer.format_field("birthday", call_observer.create_optional_formatter(texts.Birthday)(value.birthday)) .. call_observer.format_field("notes", call_observer.text_from_content(value.notes)) .. call_observer.format_field("labels", call_observer.create_list_formatter(call_observer.quote_text)(value.labels)) .. call_observer.format_field("picture", call_observer.create_optional_formatter(texts.Picture)(value.picture)))
end

function kinds.PersonAdded(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.PersonAdded, PersonAdded))
	local function create_observed_value(value)
		--: is(value, people.PersonAdded)
		--: returns(PersonAdded)
		local own = { discriminator = "added", person = kinds.Person(watcher).create_observed_value(value.person) } --: is(own, PersonAdded)
		return own
	end
	local function unwrap(value)
		--: is(value, people.PersonAdded)
		--: returns(people.PersonAdded)
		return { discriminator = "added", person = kinds.Person(watcher).unwrap(value.person) }
	end
	local function wrap(value)
		--: is(value, people.PersonAdded)
		--: returns(people.PersonAdded)
		return {
			discriminator = "added",
			person = kinds.Person(watcher).wrap(value.person),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.PersonAdded(value)
	--: is(value, PersonAdded)
	--: returns(String)
	return call_observer.format_record("PersonAdded", call_observer.format_field("person", texts.Person(value.person)))
end
function walks.PersonAdded(value, visitor)
	--: is(value, PersonAdded)
	--: is(visitor, Visitor)
	--: returns()
	walks.Person(value.person, visitor)
end

function kinds.PersonChanged(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.PersonChanged, PersonChanged))
	local function create_observed_value(value)
		--: is(value, people.PersonChanged)
		--: returns(PersonChanged)
		local own = { discriminator = "changed", person = kinds.Person(watcher).create_observed_value(value.person) } --: is(own, PersonChanged)
		return own
	end
	local function unwrap(value)
		--: is(value, people.PersonChanged)
		--: returns(people.PersonChanged)
		return { discriminator = "changed", person = kinds.Person(watcher).unwrap(value.person) }
	end
	local function wrap(value)
		--: is(value, people.PersonChanged)
		--: returns(people.PersonChanged)
		return {
			discriminator = "changed",
			person = kinds.Person(watcher).wrap(value.person),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.PersonChanged(value)
	--: is(value, PersonChanged)
	--: returns(String)
	return call_observer.format_record("PersonChanged", call_observer.format_field("person", texts.Person(value.person)))
end
function walks.PersonChanged(value, visitor)
	--: is(value, PersonChanged)
	--: is(visitor, Visitor)
	--: returns()
	walks.Person(value.person, visitor)
end

function kinds.PersonRemoved(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.PersonRemoved, PersonRemoved))
	local function create_observed_value(value)
		--: is(value, people.PersonRemoved)
		--: returns(PersonRemoved)
		local own = { discriminator = "removed", person = kinds.Person(watcher).create_observed_value(value.person) } --: is(own, PersonRemoved)
		return own
	end
	local function unwrap(value)
		--: is(value, people.PersonRemoved)
		--: returns(people.PersonRemoved)
		return { discriminator = "removed", person = kinds.Person(watcher).unwrap(value.person) }
	end
	local function wrap(value)
		--: is(value, people.PersonRemoved)
		--: returns(people.PersonRemoved)
		return {
			discriminator = "removed",
			person = kinds.Person(watcher).wrap(value.person),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.PersonRemoved(value)
	--: is(value, PersonRemoved)
	--: returns(String)
	return call_observer.format_record("PersonRemoved", call_observer.format_field("person", texts.Person(value.person)))
end
function walks.PersonRemoved(value, visitor)
	--: is(value, PersonRemoved)
	--: is(visitor, Visitor)
	--: returns()
	walks.Person(value.person, visitor)
end

function kinds.PersonHappening(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.PersonHappening, PersonHappening))
	local function create_observed_value(value)
		--: is(value, people.PersonHappening)
		--: returns(PersonHappening)
		if value.discriminator == "added" then return kinds.PersonAdded(watcher).create_observed_value(value)
		elseif value.discriminator == "changed" then return kinds.PersonChanged(watcher).create_observed_value(value)
		else return kinds.PersonRemoved(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, people.PersonHappening)
		--: returns(people.PersonHappening)
		if value.discriminator == "added" then return kinds.PersonAdded(watcher).unwrap(value)
		elseif value.discriminator == "changed" then return kinds.PersonChanged(watcher).unwrap(value)
		else return kinds.PersonRemoved(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, people.PersonHappening)
		--: returns(people.PersonHappening)
		if value.discriminator == "added" then return kinds.PersonAdded(watcher).wrap(value)
		elseif value.discriminator == "changed" then return kinds.PersonChanged(watcher).wrap(value)
		else return kinds.PersonRemoved(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.PersonHappening(value)
	--: is(value, PersonHappening)
	--: returns(String)
		if value.discriminator == "added" then return texts.PersonAdded(value)
		elseif value.discriminator == "changed" then return texts.PersonChanged(value)
		else return texts.PersonRemoved(value) end
end
function walks.PersonHappening(value, visitor)
	--: is(value, PersonHappening)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "added" then walks.PersonAdded(value, visitor)
		elseif value.discriminator == "changed" then walks.PersonChanged(value, visitor)
		else walks.PersonRemoved(value, visitor) end
end

function kinds.AddressBook(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.AddressBook, people.AddressBook))
	local function unwrap(value)
		--: is(value, people.AddressBook)
		--: returns(people.AddressBook)
		return AddressBook_originals[value] or value
	end
	local function wrap(value)
		--: is(value, people.AddressBook)
		--: returns(people.AddressBook)
		local own_list_people = value.list_people
		local own_find_one = value.find_one
		local own_add_person = value.add_person
		local own_subscribe_to_changes = value.subscribe_to_changes
		local own_remove_with_all_people = value.remove_with_all_people
		local kept = {} --: is(kept, List(people.AddressBook))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			list_people = call_observer.wrap_list_function(own_list_people, kinds.Person(watcher), watcher.began, function(part, result)
				local call = { does = "people.AddressBook.list_people", on = on(), part = part, result = result } --: is(call, AddressBook_list_people)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Person(watcher)), watcher.began, function(result)
				local call = { does = "people.AddressBook.find_one", on = on(), given = given_noted, result = result } --: is(call, AddressBook_find_one)
				return call
			end)(told)
		end,
			add_person = own_add_person and function(given, told)
			local given_noted = kinds.NewPerson(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_person(kinds.NewPerson(watcher).unwrap(given), own_told) end, kinds.Person(watcher), watcher.began, function(result)
				local call = { does = "people.AddressBook.add_person", on = on(), given = given_noted, result = result } --: is(call, AddressBook_add_person)
				return call
			end)(told)
		end or nil,
			subscribe_to_changes = own_subscribe_to_changes and call_observer.observe_subscription(own_subscribe_to_changes, kinds.PersonHappening(watcher), watcher.began, function(heard)
				local call = { does = "people.AddressBook.subscribe_to_changes", on = on(), heard = heard } --: is(call, AddressBook_subscribe_to_changes)
				return call
			end) or nil,
			remove_with_all_people = own_remove_with_all_people and call_observer.wrap_async_function(own_remove_with_all_people, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "people.AddressBook.remove_with_all_people", on = on(), result = result } --: is(call, AddressBook_remove_with_all_people)
				return call
			end) or nil,
		} --: is(wrapped, people.AddressBook)
		kept[1] = wrapped
		AddressBook_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.AddressBook(value)
	--: is(value, people.AddressBook)
	--: returns(String)
	return call_observer.format_record("AddressBook", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.AddressBook(value, visitor)
	--: is(value, people.AddressBook)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.AddressBook
	if take then take(value) end
end

function kinds.AddressBookAccount(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.AddressBookAccount, people.AddressBookAccount))
	local function unwrap(value)
		--: is(value, people.AddressBookAccount)
		--: returns(people.AddressBookAccount)
		return AddressBookAccount_originals[value] or value
	end
	local function wrap(value)
		--: is(value, people.AddressBookAccount)
		--: returns(people.AddressBookAccount)
		local own_list_address_books = value.list_address_books
		local own_add_address_book = value.add_address_book
		local kept = {} --: is(kept, List(people.AddressBookAccount))
		local function on() return kept[1] or value end
		local wrapped = {
			list_address_books = call_observer.wrap_async_function(own_list_address_books, call_observer.create_list_wrapper(kinds.AddressBook(watcher)), watcher.began, function(result)
				local call = { does = "people.AddressBookAccount.list_address_books", on = on(), result = result } --: is(call, AddressBookAccount_list_address_books)
				return call
			end),
			add_address_book = own_add_address_book and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_address_book(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.AddressBook(watcher), watcher.began, function(result)
				local call = { does = "people.AddressBookAccount.add_address_book", on = on(), given = given_noted, result = result } --: is(call, AddressBookAccount_add_address_book)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, people.AddressBookAccount)
		kept[1] = wrapped
		AddressBookAccount_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.AddressBookAccount(_)
	--: is(_, people.AddressBookAccount)
	--: returns(String)
	return "AddressBookAccount"
end
function walks.AddressBookAccount(value, visitor)
	--: is(value, people.AddressBookAccount)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.AddressBookAccount
	if take then take(value) end
end

function M.Person(value, watcher)
	--: is(value, people.Person)
	--: is(watcher, Watcher)
	--: returns(people.Person)
	return kinds.Person(watcher).wrap(value)
end

function M.AddressBook(value, watcher)
	--: is(value, people.AddressBook)
	--: is(watcher, Watcher)
	--: returns(people.AddressBook)
	return kinds.AddressBook(watcher).wrap(value)
end

function M.AddressBookAccount(value, watcher)
	--: is(value, people.AddressBookAccount)
	--: is(watcher, Watcher)
	--: returns(people.AddressBookAccount)
	return kinds.AddressBookAccount(watcher).wrap(value)
end

function M.whole_Person(value)
	--: is(value, Person)
	--: returns(Optional(people.Person))
	return Person_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "people.Person.read_picture" then
		walks.Person(call.on, visitor)
	elseif call.does == "people.Person.change" then
		walks.Person(call.on, visitor)
		call_observer.walk_result(walks.Person)(call.result, visitor)
	elseif call.does == "people.Person.remove" then
		walks.Person(call.on, visitor)
	elseif call.does == "people.AddressBook.list_people" then
		walks.AddressBook(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Person))(call.result, visitor)
	elseif call.does == "people.AddressBook.find_one" then
		walks.AddressBook(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Person))(call.result, visitor)
	elseif call.does == "people.AddressBook.add_person" then
		walks.AddressBook(call.on, visitor)
		call_observer.walk_result(walks.Person)(call.result, visitor)
	elseif call.does == "people.AddressBook.subscribe_to_changes" then
		walks.AddressBook(call.on, visitor)
		call_observer.walk_subscription_event(walks.PersonHappening)(call.heard, visitor)
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		walks.AddressBook(call.on, visitor)
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		walks.AddressBookAccount(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.AddressBook))(call.result, visitor)
	else
		walks.AddressBookAccount(call.on, visitor)
		call_observer.walk_result(walks.AddressBook)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "people.Person.read_picture" then
		return texts.Person(call.on) .. ": read_picture()" .. call_observer.create_result_formatter(texts.Picture)(call.result)
	elseif call.does == "people.Person.change" then
		return texts.Person(call.on) .. ": change(" .. texts.PersonChanges(call.given) .. ")" .. call_observer.create_result_formatter(texts.Person)(call.result)
	elseif call.does == "people.Person.remove" then
		return texts.Person(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "people.AddressBook.list_people" then
		return texts.AddressBook(call.on) .. ": list_people(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Person))(call.result)
	elseif call.does == "people.AddressBook.find_one" then
		return texts.AddressBook(call.on) .. ": find_one(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Person))(call.result)
	elseif call.does == "people.AddressBook.add_person" then
		return texts.AddressBook(call.on) .. ": add_person(" .. texts.NewPerson(call.given) .. ")" .. call_observer.create_result_formatter(texts.Person)(call.result)
	elseif call.does == "people.AddressBook.subscribe_to_changes" then
		return texts.AddressBook(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(texts.PersonHappening)(call.heard)
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		return texts.AddressBook(call.on) .. ": remove_with_all_people()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		return texts.AddressBookAccount(call.on) .. ": list_address_books()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.AddressBook))(call.result)
	else
		return texts.AddressBookAccount(call.on) .. ": add_address_book(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.AddressBook)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
