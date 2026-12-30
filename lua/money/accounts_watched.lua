-- From lua/money/accounts.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local accounts = require("money.accounts")
local results = require("results")
local watching = require("watching")
local amount = require("money.amount")
local amount_watched = require("money.amount_watched")
local days = require("times.days")
local days_watched = require("times.days_watched")

--: Account_read_balances = { does = "accounts.Account.read_balances", on = accounts.Account, result = Optional(results.Result(List(accounts.Balance))) }
--: Account_list_bookings = { does = "accounts.Account.list_bookings", on = accounts.Account, part = Number, result = Optional(results.Result(watching.ObservedListPage(accounts.Booking))) }
--: Account_find_one = { does = "accounts.Account.find_one", on = accounts.Account, given = String, result = Optional(results.Result(Optional(accounts.Booking))) }
--: Accounts_list_accounts = { does = "accounts.Accounts.list_accounts", on = accounts.Accounts, result = Optional(results.Result(watching.ObservedWithDataLosses(List(accounts.Account)))) }
--: Call = OneOf(Account_read_balances, Account_list_bookings, Account_find_one, Accounts_list_accounts)
--: Watcher = { began = watching.CallStartedCallback(Call) }
--: Visitor = { Account = Optional(Function({ accounts.Account }, {})), Accounts = Optional(Function({ accounts.Accounts }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Account_originals = weak_map() --: is(Account_originals, Map(accounts.Account, accounts.Account))
local Accounts_originals = weak_map() --: is(Accounts_originals, Map(accounts.Accounts, accounts.Accounts))

local function amount_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(amount_watched.Watcher)
	return {  }
end
local function kind_amount_Amount(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(amount.Amount, amount.Amount))
	return amount_watched.kinds.Amount(amount_watcher(watcher))
end

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(days_watched.Watcher)
	return {  }
end
local function kind_days_Day(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(days.Day, days.Day))
	return days_watched.kinds.Day(days_watcher(watcher))
end

function kinds.Said(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(accounts.Said, accounts.Said))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Said(value)
	--: is(value, accounts.Said)
	--: returns(String)
	return watching.fields("Said", watching.field("on", days_watched.texts.Day(value.on)) .. watching.field("amount", amount_watched.texts.Amount(value.amount)) .. watching.field("with", watching.quoted(value.with)) .. watching.field("text", watching.quoted(value.text)) .. watching.field("is_pending", watching.boolean_text(value.is_pending)) .. watching.field("categories", watching.list_text(watching.quoted)(value.categories)))
end

function kinds.Booking(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(accounts.Booking, accounts.Booking))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Booking(value)
	--: is(value, accounts.Booking)
	--: returns(String)
	return watching.fields("Booking", watching.field("key", watching.quoted(value.key)) .. watching.field("on", days_watched.texts.Day(value.on)) .. watching.field("amount", amount_watched.texts.Amount(value.amount)) .. watching.field("with", watching.quoted(value.with)) .. watching.field("text", watching.quoted(value.text)) .. watching.field("is_pending", watching.boolean_text(value.is_pending)) .. watching.field("categories", watching.list_text(watching.quoted)(value.categories)))
end

function kinds.Balance(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(accounts.Balance, accounts.Balance))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Balance(value)
	--: is(value, accounts.Balance)
	--: returns(String)
	return watching.fields("Balance", watching.field("amount", amount_watched.texts.Amount(value.amount)) .. watching.field("on", watching.optional_text(days_watched.texts.Day)(value.on)))
end

function kinds.Account(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(accounts.Account, accounts.Account))
	local function unwrap(value)
		--: is(value, accounts.Account)
		--: returns(accounts.Account)
		return Account_originals[value] or value
	end
	local function wrap(value)
		--: is(value, accounts.Account)
		--: returns(accounts.Account)
		local own_read_balances = value.read_balances
		local own_list_bookings = value.list_bookings
		local own_find_one = value.find_one
		local kept = {} --: is(kept, List(accounts.Account))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			read_balances = watching.wrap_async_function(own_read_balances, watching.list(kinds.Balance(watcher)), watcher.began, function(result)
				local call = { does = "accounts.Account.read_balances", on = on(), result = result } --: is(call, Account_read_balances)
				return call
			end),
			list_bookings = watching.wrap_list_function(own_list_bookings, kinds.Booking(watcher), watcher.began, function(part, result)
				local call = { does = "accounts.Account.list_bookings", on = on(), part = part, result = result } --: is(call, Account_list_bookings)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = watching.text.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Booking(watcher)), watcher.began, function(result)
				local call = { does = "accounts.Account.find_one", on = on(), given = given_noted, result = result } --: is(call, Account_find_one)
				return call
			end)(told)
		end,
		} --: is(wrapped, accounts.Account)
		kept[1] = wrapped
		Account_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Account(value)
	--: is(value, accounts.Account)
	--: returns(String)
	return watching.fields("Account", watching.field("name", watching.quoted(value.name)))
end
function walks.Account(value, visitor)
	--: is(value, accounts.Account)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Account
	if take then take(value) end
end

function kinds.Accounts(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(accounts.Accounts, accounts.Accounts))
	local function unwrap(value)
		--: is(value, accounts.Accounts)
		--: returns(accounts.Accounts)
		return Accounts_originals[value] or value
	end
	local function wrap(value)
		--: is(value, accounts.Accounts)
		--: returns(accounts.Accounts)
		local own_list_accounts = value.list_accounts
		local kept = {} --: is(kept, List(accounts.Accounts))
		local function on() return kept[1] or value end
		local wrapped = {
			list_accounts = watching.wrap_async_function(own_list_accounts, watching.with_losses(watching.list(kinds.Account(watcher))), watcher.began, function(result)
				local call = { does = "accounts.Accounts.list_accounts", on = on(), result = result } --: is(call, Accounts_list_accounts)
				return call
			end),
		} --: is(wrapped, accounts.Accounts)
		kept[1] = wrapped
		Accounts_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Accounts(_)
	--: is(_, accounts.Accounts)
	--: returns(String)
	return "Accounts"
end
function walks.Accounts(value, visitor)
	--: is(value, accounts.Accounts)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Accounts
	if take then take(value) end
end

function M.Account(value, watcher)
	--: is(value, accounts.Account)
	--: is(watcher, Watcher)
	--: returns(accounts.Account)
	return kinds.Account(watcher).wrap(value)
end

function M.Accounts(value, watcher)
	--: is(value, accounts.Accounts)
	--: is(watcher, Watcher)
	--: returns(accounts.Accounts)
	return kinds.Accounts(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "accounts.Account.read_balances" then
		walks.Account(call.on, visitor)
	elseif call.does == "accounts.Account.list_bookings" then
		walks.Account(call.on, visitor)
	elseif call.does == "accounts.Account.find_one" then
		walks.Account(call.on, visitor)
	else
		walks.Accounts(call.on, visitor)
		watching.walk_result(watching.walk_losses(watching.walk_list(walks.Account)))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "accounts.Account.read_balances" then
		return texts.Account(call.on) .. ": read_balances()" .. watching.result_text(watching.list_text(texts.Balance))(call.result)
	elseif call.does == "accounts.Account.list_bookings" then
		return texts.Account(call.on) .. ": list_bookings(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Booking))(call.result)
	elseif call.does == "accounts.Account.find_one" then
		return texts.Account(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Booking))(call.result)
	else
		return texts.Accounts(call.on) .. ": list_accounts()" .. watching.result_text(watching.losses_text(watching.list_text(texts.Account)))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
