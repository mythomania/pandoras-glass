-- Accounts in a journal of hledger (https://hledger.org/hledger.html), and of the other programs whose journals it reads.
--
--   hledger({ tools, program, environment, place, file_name }) -> accounts.Accounts. program: linux.commands' Program of hledger. place: a commands.places' Place of the folder
--     that has the journal, called file_name
-- All of its accounts, also those that say what money was for. Of a booking the categories are the other accounts that it's booked on.
local accounts = require("money.accounts")
local amounts = require("money.amount")
local commands = require("commands.running")
local hledger = require("commands.made.hledger")
local json = require("web.json")
local places = require("commands.places")
local results = require("results")
local schema = require("net.schema")
local words = require("commands.words")

--: local Json = json.Json
--: local Running = results.Running
--: Options = { tools = results.Tools, program = commands.Program, environment = List(String), place = places.Place, file_name = String }
--: Known = { name = String, bookings = List(accounts.Booking) }

local function amounts_of(value)
	--: is(value, Optional(Json))
	local all = {}
	--: is(all, List(amounts.Amount))
	for _, one in ipairs(schema.items(value) or {}) do
		local own = schema.fields(one)
		local quantity = own and schema.fields(own.aquantity)
		if own and quantity then all[#all + 1] = amounts.of(schema.text(own.acommodity) or "", schema.number(quantity.decimalMantissa) or 0, schema.number(quantity.decimalPlaces) or 0) end
	end
	return all
end
--: is_function(amounts_of, { Optional(Json) }, { List(amounts.Amount) })

return function(options)
	--: is(options, Options)
	local function run(call, told)
		--: is(call, words.Call)
		--: is(told, results.Told(Json))
		local output, said, is_stopped = {}, "", false
		--: is(output, List(String))
		local started, why = options.program:run(call, { directory = options.place, environment = options.environment }, { output = function(bytes) output[#output + 1] = bytes end, said = function(bytes) said = (said .. bytes):sub(-2000) end, ended = function(ending)
			if is_stopped then return told({ is = "stopped" }) end
			local value = ending.code == 0 and attempt(function() return json.read(table.concat(output)) end) or nil
			if value == nil or value == false then return told(results.failed(said ~= "" and said or "hledger said nothing that can be understood")) end
			told(results.done(value))
		end })
		if not started then return results.later(options.tools, told, results.failed(why or "")) end
		return { stop = function()
			is_stopped = true
			started:stop()
		end }
	end
	--: is_function(run, { words.Call, results.Told(Json) }, { Running })

	local function read(value)
		--: is(value, Json)
		local all, by_name = {}, {}
		--: is(all, List(Known)); is(by_name, Map(String, Known))
		for _, one in ipairs(schema.items(value) or {}) do
			local own = schema.fields(one)
			if not own then continue end
			local postings = schema.items(own.tpostings) or {}
			local with, text = (schema.text(own.tdescription) or ""):match("^(.-)%s*|%s*(.*)$")
			for i, each in ipairs(postings) do
				local posting = schema.fields(each)
				local name = posting and schema.text(posting.paccount)
				if not posting or not name then continue end
				local year, month, day = (schema.text(posting.pdate) or schema.text(own.tdate) or ""):match("^(%d+)%-(%d+)%-(%d+)$")
				local categories = {}
				--: is(categories, List(String))
				for k, other in ipairs(postings) do
					local fields = schema.fields(other)
					if k ~= i and fields then categories[#categories + 1] = schema.text(fields.paccount) end
				end
				local new = { name = name, bookings = {} } --: is(new, Known)
				local known = by_name[name] or new
				if known == new then all[#all + 1], by_name[name] = new, new end
				for _, amount in ipairs(amounts_of(posting.pamount)) do
					local booking = { on = { year = tonumber(year) or 1970, month = tonumber(month) or 1, day = tonumber(day) or 1 }, amount = amount, with = with or "", text = text or schema.text(own.tdescription) or "",
						is_pending = own.tstatus == "Pending" or posting.pstatus == "Pending", categories = categories } --: is(booking, accounts.Booking)
					known.bookings[#known.bookings + 1] = booking
				end
			end
		end
		return all
	end
	--: is_function(read, { Json }, { List(Known) })

	return { list_accounts = function(told)
		return run(hledger.print.call({ hledger.print.raw("--no-conf"), hledger.print.file(options.file_name), hledger.print.output_format("json") }), function(result)
			if result.is ~= "done" then return told(result) end
			local known, why = attempt(function() return read(result.value) end)
			if not known then return told(results.failed(why or "")) end
			local all = {}
			--: is(all, List(accounts.Account))
			for i, one in ipairs(known) do
				all[i] = { name = one.name, read_balances = function(told_it)
					local query = "acct:^" .. one.name:gsub("[%^%$%(%)%[%]%.%*%+%?%{%}|\\]", "\\%0") .. "$"
					return run(hledger.balance.call({ hledger.balance.raw("--no-conf"), hledger.balance.file(options.file_name), hledger.balance.output_format("json"), hledger.balance.flat(), hledger.balance.no_total(), hledger.balance.text(query) }), function(found)
						if found.is ~= "done" then return told_it(found) end
						local balances = {}
						--: is(balances, List(accounts.Balance))
						local row = schema.items((schema.items((schema.items(found.value) or {})[1]) or {})[1]) or {}
						for k, amount in ipairs(amounts_of(row[4])) do balances[k] = { amount = amount, on = nil } end
						told_it(results.done(balances))
					end)
				end, list_bookings = function(told_it) return results.later(options.tools, told_it, results.part(accounts.newest_first(one.bookings), nil)) end }
			end
			told(results.with_losses(all, {}))
		end)
	end }
end
