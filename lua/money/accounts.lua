-- What went in and out of accounts, to be read. Nothing here can pay.
--
--   Accounts: list_accounts(told): lost is what is there, but can't be understood
--   Account: name: of a bank usually its number (IBAN)
--     read_balances(told): what is on it: an Amount for each currency, on the last day that is known; none if nobody said
--     list_bookings(told): the newest first
--   Booking: on: the day that counts. amount: negative: it went out. with: who got it or whom it's from, or "". text: what it says besides
--     is_pending: the bank can still take it back. categories: what somebody said it's for, such as "expenses:tea"
--
--   accounts.properties_of(booking), accounts.findable(account) -> for finding: "amount EUR" is a number, "booked_at" a time
local amounts = require("money.amount")
local days = require("times.days")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Amount = amounts.Amount
--: Booking = { on = days.Day, amount = Amount, with = String, text = String, is_pending = Boolean, categories = List(String) }
--: Balance = { amount = Amount, on = Optional(days.Day) }
--: Account = { name = String, read_balances = results.ReadOnly(Function({ results.Told(List(Balance)) }, { Running })), list_bookings = results.ReadOnly(Function({ results.Told(results.Part(Booking)) }, { Running })) }
--: Accounts = { list_accounts = results.ReadOnly(Function({ results.Told(results.WithLosses(List(Account))) }, { Running })) }

function M.properties_of(booking)
	--: is(booking, Booking)
	local amount = booking.amount
	local all = { { is = "number", name = "amount " .. amount.currency, number = amount.units / 10 ^ amount.digits }, { is = "time", name = "booked_at", unix_seconds = days.number(booking.on) * 86400 }, { is = "yes or no", name = "is_pending", is_so = booking.is_pending } }
	--: is(all, List(property.Property))
	if booking.with ~= "" then all[#all + 1] = property.person(booking.with) end
	if booking.text ~= "" then all[#all + 1] = property.note(booking.text) end
	for _, one in ipairs(booking.categories) do all[#all + 1] = property.tag(one) end
	return all
end
--: is_function(M.properties_of, { Booking }, { List(property.Property) })

function M.findable(account)
	--: is(account, Account)
	return finding.by_looking(account.list_bookings, M.properties_of)
end
--: is_function(M.findable, { Account }, { finding.Findable(Booking) })

-- For impls: the newest first, and of one day what comes last in the source.
function M.newest_first(bookings)
	--: is(bookings, List(Booking))
	local places, all = {}, {}
	--: is(places, Map(Booking, Number)); is(all, List(Booking))
	for i, one in ipairs(bookings) do places[one], all[i] = i, one end
	table.sort(all, function(a, b)
		local x, y = days.number(a.on), days.number(b.on)
		if x ~= y then return x > y end
		return (places[a] or 0) > (places[b] or 0)
	end)
	return all
end
--: is_function(M.newest_first, { List(Booking) }, { List(Booking) })

return M
