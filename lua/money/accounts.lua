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
--   accounts.source(tools, account) -> a finding.sources Source of the same, for finding.indexed
--   accounts.properties_of(booking), accounts.findable(account) -> for finding: "amount EUR" is a number, "booked_at" a time
local amounts = require("money.amount")
local days = require("times.days")
local finding = require("finding.finding")
local property = require("finding.property")
local keys = require("finding.keys")
local results = require("results")
local sources = require("finding.sources")

local M = {}

--: local Running = results.Running
--: local Amount = amounts.Amount
--: Said = { on = days.Day, amount = Amount, with = String, text = String, is_pending = Boolean, categories = List(String) }
--: Booking = { key = results.Key(String), on = days.Day, amount = Amount, with = String, text = String, is_pending = Boolean, categories = List(String) }
--: extends(Booking, Said)
--: Balance = { amount = Amount, on = Optional(days.Day) }
--: Account = { name = results.Key(String), read_balances = results.ReadOnly(Function({ results.Told(List(Balance)) }, { Running })), list_bookings = results.ReadOnly(Function({ results.Told(results.Part(Booking)) }, { Running })), find_one = results.ReadOnly(Function({ String, results.Told(Optional(Booking)) }, { Running })) }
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

function M.source(tools, account)
	--: is(tools, results.Tools); is(account, Account)
	return sources.listed({ tools = tools, list = account.list_bookings, key_of = function(booking) return booking.key end, find_one = account.find_one, properties_of = M.properties_of, follow = nil, again_ms = sources.AGAIN_MS })
end
--: is_function(M.source, { results.Tools, Account }, { sources.Source(Booking) })

-- For impls: what is the same for the same booking, wherever it's read from.
function M.key_of(said)
	--: is(said, Said)
	return keys.of_content({ ("%d"):format(days.number(said.on)), amounts.write(said.amount), said.with, said.text })
end
--: is_function(M.key_of, { Said }, { String })

-- For impls: said: in the order of the source.
function M.account(tools, name, said, read_balances)
	--: is(tools, results.Tools)
	--: is(name, String)
	--: is(said, List(Said))
	--: is(read_balances, Function({ results.Told(List(Balance)) }, { Running }))
	local all, by_key = nil, {}
	--: is(all, Optional(List(Booking))); is(by_key, Map(String, Booking))
	local function bookings()
		local before = all
		if before then return before end
		local now, distinct = {}, keys.new()
		--: is(now, List(Booking))
		for i, one in ipairs(said) do
			local own = { key = distinct(M.key_of(one)), on = one.on, amount = one.amount, with = one.with, text = one.text, is_pending = one.is_pending, categories = one.categories }
			--: is(own, Booking)
			now[i], by_key[own.key] = own, own
		end
		all = M.newest_first(now)
		return all or now
	end
	--: is_function(bookings, {}, { List(Booking) })
	return { name = name, read_balances = read_balances, list_bookings = function(told) return results.later(tools, told, results.part(bookings(), nil)) end, find_one = function(key, told)
		bookings()
		return results.later(tools, told, results.done(by_key[key]))
	end }
end
--: is_function(M.account, { results.Tools, String, List(Said), Function({ results.Told(List(Balance)) }, { Running }) }, { Account })

-- The newest first, and of one day what comes last in the source.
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
