-- From lua/money/accounts.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local accounts = require("money.accounts")
local results = require("results")
local call_observer = require("call_observer")
local amount = require("money.amount")
local amount_observer = require("money.amount_observer")
local days = require("times.days")
local days_observer = require("times.days_observer")

--: Account_read_balances = { does = "accounts.Account.read_balances", on = accounts.Account, result = Optional(results.Result(List(accounts.Balance))) }
--: Account_list_bookings = { does = "accounts.Account.list_bookings", on = accounts.Account, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(accounts.Booking))) }
--: Account_find_one = { does = "accounts.Account.find_one", on = accounts.Account, given = String, result = Optional(results.Result(Optional(accounts.Booking))) }
--: Accounts_list_accounts = { does = "accounts.Accounts.list_accounts", on = accounts.Accounts, result = Optional(results.Result(call_observer.ObservedWithDataLosses(List(accounts.Account)))) }
--: Call = OneOf(Account_read_balances, Account_list_bookings, Account_find_one, Accounts_list_accounts)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Account = Optional(Function({ accounts.Account }, {})), Accounts = Optional(Function({ accounts.Accounts }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Account_originals = weak_map() --: is(Account_originals, Map(accounts.Account, accounts.Account))
local Accounts_originals = weak_map() --: is(Accounts_originals, Map(accounts.Accounts, accounts.Accounts))

local function amount_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(amount_observer.Watcher)
	return {  }
end
local function kind_amount_Amount(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(amount.Amount, amount.Amount))
	return amount_observer.kinds.Amount(amount_watcher(watcher))
end

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(days_observer.Watcher)
	return {  }
end
local function kind_days_Day(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(days.Day, days.Day))
	return days_observer.kinds.Day(days_watcher(watcher))
end

function kinds.Said(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(accounts.Said, accounts.Said))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Said(value)
	--: is(value, accounts.Said)
	--: returns(String)
	return call_observer.format_record("Said", call_observer.format_field("on", days_observer.texts.Day(value.on)) .. call_observer.format_field("amount", amount_observer.texts.Amount(value.amount)) .. call_observer.format_field("with", call_observer.quote_text(value.with)) .. call_observer.format_field("text", call_observer.quote_text(value.text)) .. call_observer.format_field("is_pending", call_observer.text_from_boolean(value.is_pending)) .. call_observer.format_field("categories", call_observer.create_list_formatter(call_observer.quote_text)(value.categories)))
end

function kinds.Booking(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(accounts.Booking, accounts.Booking))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Booking(value)
	--: is(value, accounts.Booking)
	--: returns(String)
	return call_observer.format_record("Booking", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("on", days_observer.texts.Day(value.on)) .. call_observer.format_field("amount", amount_observer.texts.Amount(value.amount)) .. call_observer.format_field("with", call_observer.quote_text(value.with)) .. call_observer.format_field("text", call_observer.quote_text(value.text)) .. call_observer.format_field("is_pending", call_observer.text_from_boolean(value.is_pending)) .. call_observer.format_field("categories", call_observer.create_list_formatter(call_observer.quote_text)(value.categories)))
end

function kinds.Balance(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(accounts.Balance, accounts.Balance))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Balance(value)
	--: is(value, accounts.Balance)
	--: returns(String)
	return call_observer.format_record("Balance", call_observer.format_field("amount", amount_observer.texts.Amount(value.amount)) .. call_observer.format_field("on", call_observer.create_optional_formatter(days_observer.texts.Day)(value.on)))
end

function kinds.Account(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(accounts.Account, accounts.Account))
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
			read_balances = call_observer.wrap_async_function(own_read_balances, call_observer.create_list_wrapper(kinds.Balance(watcher)), watcher.began, function(result)
				local call = { does = "accounts.Account.read_balances", on = on(), result = result } --: is(call, Account_read_balances)
				return call
			end),
			list_bookings = call_observer.wrap_list_function(own_list_bookings, kinds.Booking(watcher), watcher.began, function(part, result)
				local call = { does = "accounts.Account.list_bookings", on = on(), part = part, result = result } --: is(call, Account_list_bookings)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Booking(watcher)), watcher.began, function(result)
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
	return call_observer.format_record("Account", call_observer.format_field("name", call_observer.quote_text(value.name)))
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
	--: returns(call_observer.ValueWrapper(accounts.Accounts, accounts.Accounts))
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
			list_accounts = call_observer.wrap_async_function(own_list_accounts, call_observer.create_with_data_losses_wrapper(call_observer.create_list_wrapper(kinds.Account(watcher))), watcher.began, function(result)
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
		call_observer.walk_result(call_observer.walk_with_data_losses(call_observer.walk_list(walks.Account)))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "accounts.Account.read_balances" then
		return texts.Account(call.on) .. ": read_balances()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Balance))(call.result)
	elseif call.does == "accounts.Account.list_bookings" then
		return texts.Account(call.on) .. ": list_bookings(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Booking))(call.result)
	elseif call.does == "accounts.Account.find_one" then
		return texts.Account(call.on) .. ": find_one(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Booking))(call.result)
	else
		return texts.Accounts(call.on) .. ": list_accounts()" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.create_list_formatter(texts.Account)))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
