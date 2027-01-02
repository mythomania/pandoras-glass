-- What went in and out of accounts, to be read. Nothing here can pay.
--
--   Accounts: list_accounts(told): lost is what is there, but can't be understood
--   Account: name: of a bank usually its number (IBAN)
--     read_balances(told): what is on it: an Amount for each currency, on the last day that is known; none if nobody said
--     list_bookings(told): the newest first. find_one(key, told): the Booking with this key, or nil if there is none
--   Booking: key: which one of its account it is, also after a new start. Banks give none that stays, so it's made of what it says, and is another one once the bank says something else
--     on: the day that counts. amount: negative: it went out. with: who got it or whom it's from, or "". text: what it says besides
--     is_pending: the bank can still take it back. categories: what somebody said it's for, such as "expenses:tea"
--
--   accounts.source(tools, account) -> a search.index_source Source of the same, for search.indexed_source
--   accounts.properties_of(booking), accounts.findable(account) -> for finding: "amount EUR" is a number, "booked_at" a time
local amounts = require("money.amount")
local days = require("times.days")
local finding = require("search.searchable")
local property = require("search.property")
local keys = require("search.item_keys")
local results = require("results")
local sources = require("search.index_source")

local M = {}

--: local Running = results.Operation
--: local Amount = amounts.Amount
--: Said = { on = days.Day, amount = Amount, with = String, text = String, is_pending = Boolean, categories = List(String) }
--: Booking = { key = results.Key(String), on = days.Day, amount = Amount, with = String, text = String, is_pending = Boolean, categories = List(String) }
--: extends(Booking, Said)
--: Balance = { amount = Amount, on = Optional(days.Day) }
local Account = {} --: is_interface(Account)
Account.name = {} --: is_interface_field(Account.name, results.Key(String))
function Account.read_balances(on_account_read_balances_result)
	--: is(on_account_read_balances_result, results.ResultCallback(List(Balance)))
	--: returns(Running)
end
function Account.list_bookings(on_account_list_bookings_result)
	--: is(on_account_list_bookings_result, results.ResultCallback(results.ListPage(Booking)))
	--: returns(Running)
end
function Account.find_one(account_booking_key, on_account_find_one_result)
	--: is(account_booking_key, results.Key(String))
	--: is(on_account_find_one_result, results.ResultCallback(Optional(Booking)))
	--: returns(Running)
end
local Accounts = {} --: is_interface(Accounts)
function Accounts.list_accounts(on_accounts_list_accounts_result)
	--: is(on_accounts_list_accounts_result, results.ResultCallback(results.WithDataLosses(List(Account))))
	--: returns(Running)
end

function M.properties_of(booking)
	--: is(booking, Booking)
	--: returns(List(property.Property))
	local amount = booking.amount
	local all = { { discriminator = "number", name = "amount " .. amount.currency, number = amount.units / 10 ^ amount.digits }, { discriminator = "time", name = "booked_at", unix_seconds = days.day_number_from_day(booking.on) * 86400 }, { discriminator = "yes or no", name = "is_pending", is_true = booking.is_pending } }
	--: is(all, List(property.Property))
	if booking.with ~= "" then all[#all + 1] = property.create_person_property(booking.with) end
	if booking.text ~= "" then all[#all + 1] = property.create_note_property(booking.text) end
	for _, one in ipairs(booking.categories) do all[#all + 1] = property.create_tag_property(one) end
	return all
end

function M.findable(account)
	--: is(account, Account)
	--: returns(finding.SearchableSource(Booking))
	return finding.create_searchable_from_list(account.list_bookings, M.properties_of)
end

function M.source(tools, account)
	--: is(tools, results.EventLoop); is(account, Account)
	--: returns(sources.IndexSource(Booking))
	return sources.create_index_source_from_list({ event_loop = tools, list_all_items = account.list_bookings, get_key = function(booking) return booking.key end, find_item_by_key = account.find_one, properties_from_item = M.properties_of, subscribe_to_item_changes = nil, check_interval_ms = sources.DEFAULT_CHECK_INTERVAL_MS })
end

-- For impls: what is the same for the same booking, wherever it's read from.
function M.key_from_transaction(said)
	--: is(said, Said)
	--: returns(String)
	return keys.key_from_content({ ("%d"):format(days.day_number_from_day(said.on)), amounts.write(said.amount), said.with, said.text })
end

-- For impls: said: in the order of the source.
function M.account(tools, name, said, read_balances)
	--: is(tools, results.EventLoop)
	--: is(name, String)
	--: is(said, List(Said))
	--: is(read_balances, Function({ results.ResultCallback(List(Balance)) }, { Running }))
	--: returns(Account)
	local all, by_key = nil, {}
	--: is(all, Optional(List(Booking))); is(by_key, Map(String, Booking))
	local function bookings()
		--: returns(List(Booking))
		local before = all
		if before then return before end
		local now, distinct = {}, keys.create_deduplicator()
		--: is(now, List(Booking))
		for i, one in ipairs(said) do
			local own = { key = distinct(M.key_from_transaction(one)), on = one.on, amount = one.amount, with = one.with, text = one.text, is_pending = one.is_pending, categories = one.categories }
			--: is(own, Booking)
			now[i], by_key[own.key] = own, own
		end
		all = M.newest_first(now)
		return all or now
	end
	return { name = name, read_balances = read_balances, list_bookings = function(told) return results.deliver_later(tools, told, results.success_with_list_page(bookings(), nil)) end, find_one = function(key, told)
		bookings()
		return results.deliver_later(tools, told, results.success(by_key[key]))
	end }
end

-- The newest first, and of one day what comes last in the source.
function M.newest_first(bookings)
	--: is(bookings, List(Booking))
	--: returns(List(Booking))
	local places, all = {}, {}
	--: is(places, Map(Booking, Number)); is(all, List(Booking))
	for i, one in ipairs(bookings) do places[one], all[i] = i, one end
	table.sort(all, function(a, b)
		local x, y = days.day_number_from_day(a.on), days.day_number_from_day(b.on)
		if x ~= y then return x > y end
		return (places[a] or 0) > (places[b] or 0)
	end)
	return all
end

M.Account, M.Accounts = Account, Accounts
M.accounts_interface_function_effects = {
	[Account.read_balances] = { changes_nothing_observable = true },
	[Account.list_bookings] = { changes_nothing_observable = true },
	[Account.find_one] = { changes_nothing_observable = true },
	[Accounts.list_accounts] = { changes_nothing_observable = true },
}
--: is(M.accounts_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
