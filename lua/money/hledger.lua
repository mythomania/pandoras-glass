-- Accounts in a journal of hledger (https://hledger.org/hledger.html), and of the other programs whose journals it reads.
--
--   hledger({ tools, program, environment, place, file_name }) -> accounts.Accounts. program: linux.commands' Program of hledger. place: a commands.path_capabilities' Place of the folder
--     that has the journal, called file_name
-- All of its accounts, also those that say what money was for. Of a booking the categories are the other accounts that it's booked on.
local accounts = require("money.accounts")
local amounts = require("money.amount")
local commands = require("commands.process_runner")
local hledger = require("commands.made.hledger")
local json = require("web.json")
local places = require("commands.path_capabilities")
local results = require("results")
local schema = require("net.json_schema")
local words = require("commands.argument_list")

--: local Json = json.Json
--: local Running = results.Operation
--: Options = { tools = results.EventLoop, program = commands.Program, environment = List(String), place = places.PathCapability, file_name = String }
--: Known = { name = String, bookings = List(accounts.Said) }

local function amounts_of(value)
	--: is(value, Optional(Json))
	--: returns(List(amounts.Amount))
	local all = {}
	--: is(all, List(amounts.Amount))
	for _, one in ipairs(schema.items_from_json(value) or {}) do
		local own = schema.fields_from_json(one)
		local quantity = own and schema.fields_from_json(own.aquantity)
		if own and quantity then all[#all + 1] = amounts.create(schema.text_from_json(own.acommodity) or "", schema.number_from_json(quantity.decimalMantissa) or 0, schema.number_from_json(quantity.decimalPlaces) or 0) end
	end
	return all
end

return function(options)
	--: is(options, Options)
	local function run(call, told)
		--: is(call, words.Call)
		--: is(told, results.ResultCallback(Json))
		--: returns(Running)
		local output, said, is_stopped = {}, "", false
		--: is(output, List(String))
		local started, why = options.program:run(call, { process_working_directory = options.place, environment = options.environment }, { on_output = function(bytes) output[#output + 1] = bytes end, on_stderr = function(bytes) said = (said .. bytes):sub(-2000) end, on_exit = function(ending)
			if is_stopped then return told({ discriminator = "stopped" }) end
			local worked, value = pcall(function() return json.parse(table.concat(output)) end)
			if ending.process_exit_code ~= 0 or not worked or value == nil or value == false then return told(results.failed(said ~= "" and said or "hledger said nothing that can be understood")) end
			told(results.success(value))
		end })
		if not started then return results.deliver_later(options.tools, told, results.failed(why or "")) end
		return { cancel = function()
			is_stopped = true
			started:stop()
		end }
	end

	local function read(value)
		--: is(value, Json)
		--: returns(List(Known))
		local all, by_name = {}, {}
		--: is(all, List(Known)); is(by_name, Map(String, Known))
		for _, one in ipairs(schema.items_from_json(value) or {}) do
			local own = schema.fields_from_json(one)
			if not own then continue end
			local postings = schema.items_from_json(own.tpostings) or {}
			local with, text = (schema.text_from_json(own.tdescription) or ""):match("^(.-)%s*|%s*(.*)$")
			for i, each in ipairs(postings) do
				local posting = schema.fields_from_json(each)
				local name = posting and schema.text_from_json(posting.paccount)
				if not posting or not name then continue end
				local year, month, day = (schema.text_from_json(posting.pdate) or schema.text_from_json(own.tdate) or ""):match("^(%d+)%-(%d+)%-(%d+)$")
				local categories = {}
				--: is(categories, List(String))
				for k, other in ipairs(postings) do
					local fields = schema.fields_from_json(other)
					if k ~= i and fields then categories[#categories + 1] = schema.text_from_json(fields.paccount) end
				end
				local new = { name = name, bookings = {} } --: is(new, Known)
				local known = by_name[name] or new
				for _, amount in ipairs(amounts_of(posting.pamount)) do
					local booking = { on = { year = tonumber(year) or 1970, month = tonumber(month) or 1, day = tonumber(day) or 1 }, amount = amount, with = with or "", text = text or schema.text_from_json(own.tdescription) or "",
						is_pending = own.tstatus == "Pending" or posting.pstatus == "Pending", categories = categories } --: is(booking, accounts.Said)
					known.bookings[#known.bookings + 1] = booking
				end
				if known == new then all[#all + 1], by_name[name] = new, new end
			end
		end
		return all
	end

	return { list_accounts = function(told)
		return run(hledger.print.call({ hledger.print.raw("--no-conf"), hledger.print.file(options.file_name), hledger.print.output_format("json") }), function(result)
			if result.discriminator ~= "done" then return told(result) end
			local worked, known_or_why = pcall(function() return read(result.value) end)
			if not worked then return told(results.failed(known_or_why)) end
			local known = known_or_why
			local all = {}
			--: is(all, List(accounts.Account))
			for i, one in ipairs(known) do
				all[i] = accounts.account(options.tools, one.name, one.bookings, function(told_it)
					local query = "acct:^" .. one.name:gsub("[%^%$%(%)%[%]%.%*%+%?%{%}|\\]", "\\%0") .. "$"
					return run(hledger.balance.call({ hledger.balance.raw("--no-conf"), hledger.balance.file(options.file_name), hledger.balance.output_format("json"), hledger.balance.flat(), hledger.balance.no_total(), hledger.balance.text(query) }), function(found)
						if found.discriminator ~= "done" then return told_it(found) end
						local balances = {}
						--: is(balances, List(accounts.Balance))
						local row = schema.items_from_json((schema.items_from_json((schema.items_from_json(found.value) or {})[1]) or {})[1]) or {}
						for k, amount in ipairs(amounts_of(row[4])) do balances[k] = { amount = amount, on = nil } end
						told_it(results.success(balances))
					end)
				end)
			end
			told(results.success_with_data_losses(all, {}))
		end)
	end }
end
