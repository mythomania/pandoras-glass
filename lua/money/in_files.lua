-- The accounts of which there are statements in a folder.
--
--   in_files({ tools, folder, tables }) -> accounts.Accounts. tables: money.statements'
-- Statements overlap, so what is the same in two files (day, amount, who and text) counts once; the same twice in one file is two bookings. Files that aren't statements are told
-- as lost.
local accounts = require("money.accounts")
local days = require("times.days")
local folders = require("folders.folder")
local results = require("results")
local statements = require("money.statements")

--: Options = { tools = results.EventLoop, folder = folders.Folder, tables = List(statements.Table) }
--: Known = { name = String, balance = Optional(accounts.Balance), bookings = List(accounts.Said), counts = Map(String, Number) }

local function add(known, one)
	--: is(known, Known)
	--: is(one, statements.Statement)
	--: returns()
	local seen, balance, before = {}, one.balance, known.balance
	--: is(seen, Map(String, Number))
	for _, booking in ipairs(one.bookings) do
		local key = accounts.key_from_transaction(booking)
		local count = (seen[key] or 0) + 1
		seen[key] = count
		if count > (known.counts[key] or 0) then
			known.counts[key] = count
			known.bookings[#known.bookings + 1] = booking
		end
	end
	local on, last = balance and balance.on, before and before.on
	if balance and (not before or on and (not last or days.day_number_from_day(on) >= days.day_number_from_day(last))) then known.balance = balance end
end

return function(options)
	--: is(options, Options)
	local tools = options.tools
	local function read(told)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(Known))))
		--: returns(results.Operation)
		local steps, all, by_name, losses = results.create_operation_sequence(), {}, {}, {}
		--: is(all, List(Known)); is(by_name, Map(String, Known)); is(losses, List(results.DataLoss))
		steps.set_current_operation(results.list_all_ignoring_data_losses(options.folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.discriminator ~= "done" then return told(listed) end
			local left = listed.value
			table.sort(left, function(a, b) return a.name > b.name end)
			local function go_on()
				--: returns()
				if steps.is_canceled() then return told({ discriminator = "stopped" }) end
				local entry = table.remove(left)
				if not entry then return told(results.success_with_data_losses(all, losses)) end
				if entry.discriminator ~= "file" then return go_on() end
				local name = entry.name
				steps.set_current_operation(entry.file.read(function(content)
					if content.discriminator == "stopped" then return told(content) end
					local list, why = nil, nil
					--: is(list, Optional(List(statements.Statement))); is(why, Optional(String))
					if content.discriminator == "done" then list, why = statements.read(content.value, options.tables) else why = results.error_message_from_result(content) end
					if not list then losses[#losses + 1] = { lost_item_description = name, reason = why or "" } end
					for _, one in ipairs(list or {}) do
						local known = by_name[one.account]
						local new = { name = one.account, balance = nil, bookings = {}, counts = {} } --: is(new, Known)
						if not known then all[#all + 1], by_name[one.account] = new, new end
						add(known or new, one)
					end
					go_on()
				end))
			end
			go_on()
		end))
		return steps.operation
	end
	return { list_accounts = function(told)
		return read(function(result)
			if result.discriminator ~= "done" then return told(result) end
			local all = {}
			--: is(all, List(accounts.Account))
			for i, known in ipairs(result.value.value) do
				all[i] = accounts.account(tools, known.name, known.bookings, function(told_it) return results.deliver_later(tools, told_it, results.success({ known.balance })) end)
			end
			told(results.success_with_data_losses(all, result.value.data_losses))
		end)
	end }
end
