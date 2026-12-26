-- The accounts of which there are statements in a folder.
--
--   in_files({ tools, folder, tables }) -> accounts.Accounts. tables: money.statements'
-- Statements overlap, so what is the same in two files (day, amount, who and text) counts once; the same twice in one file is two bookings. Files that aren't statements are told
-- as lost.
local accounts = require("money.accounts")
local amounts = require("money.amount")
local days = require("times.days")
local folders = require("folders.folder")
local results = require("results")
local statements = require("money.statements")

--: Options = { tools = results.Tools, folder = folders.Folder, tables = List(statements.Table) }
--: Known = { name = String, balance = Optional(accounts.Balance), bookings = List(accounts.Booking), counts = Map(String, Number) }

local function key_of(booking)
	--: is(booking, accounts.Booking)
	return table.concat({ ("%d"):format(days.number(booking.on)), amounts.write(booking.amount), booking.with, booking.text }, "\n")
end
--: is_function(key_of, { accounts.Booking }, { String })

local function add(known, one)
	--: is(known, Known)
	--: is(one, statements.Statement)
	local seen, balance, before = {}, one.balance, known.balance
	--: is(seen, Map(String, Number))
	for _, booking in ipairs(one.bookings) do
		local key = key_of(booking)
		local count = (seen[key] or 0) + 1
		seen[key] = count
		if count > (known.counts[key] or 0) then
			known.counts[key] = count
			known.bookings[#known.bookings + 1] = booking
		end
	end
	local on, last = balance and balance.on, before and before.on
	if balance and (not before or on and (not last or days.number(on) >= days.number(last))) then known.balance = balance end
end
--: is_function(add, { Known, statements.Statement }, {})

return function(options)
	--: is(options, Options)
	local tools = options.tools
	local function read(told)
		--: is(told, results.Told(results.WithLosses(List(Known))))
		local steps, all, by_name, losses = results.steps(), {}, {}, {}
		--: is(all, List(Known)); is(by_name, Map(String, Known)); is(losses, List(results.Loss))
		steps.now(results.list_all(options.folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local left = listed.value
			table.sort(left, function(a, b) return a.name > b.name end)
			local function go_on()
				if steps.is_stopped() then return told({ is = "stopped" }) end
				local entry = table.remove(left)
				if not entry then return told(results.with_losses(all, losses)) end
				if entry.is ~= "file" then return go_on() end
				local name = entry.name
				steps.now(entry.file.read(function(content)
					if content.is == "stopped" then return told(content) end
					local list, why = nil, nil
					--: is(list, Optional(List(statements.Statement))); is(why, Optional(String))
					if content.is == "done" then list, why = statements.read(content.value, options.tables) else why = results.why(content) end
					if not list then losses[#losses + 1] = { what = name, why = why or "" } end
					for _, one in ipairs(list or {}) do
						local known = by_name[one.account]
						local new = { name = one.account, balance = nil, bookings = {}, counts = {} } --: is(new, Known)
						if not known then all[#all + 1], by_name[one.account] = new, new end
						add(known or new, one)
					end
					go_on()
				end))
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
		return steps.running
	end
	--: is_function(read, { results.Told(results.WithLosses(List(Known))) }, { results.Running })
	return { list_accounts = function(told)
		return read(function(result)
			if result.is ~= "done" then return told(result) end
			local all = {}
			--: is(all, List(accounts.Account))
			for i, known in ipairs(result.value.value) do
				all[i] = { name = known.name, read_balances = function(told_it) return results.later(tools, told_it, results.done({ known.balance })) end,
					list_bookings = function(told_it) return results.later(tools, told_it, results.part(accounts.newest_first(known.bookings), nil)) end }
			end
			told(results.with_losses(all, result.value.losses))
		end)
	end }
end
