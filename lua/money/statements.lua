-- Account statements, as banks hand them out as files.
--
--   statements.read(content, tables) -> a list of Statements, or nil and why not. It sees by itself what it is:
--     CAMT.053 (ISO 20022, XML), MT940 (SWIFT, also the way that German banks fill :86:), OFX (1 and 2), or a table (CSV) if it's one of `tables`
--   Statement: { account, balance, bookings }: balance: at its end, or nil. bookings: in the order of the file
--   Table: how a bank writes its tables, as each does it differently: { starts_with, separator, columns, day_form, decimal, account, currency }
--     starts_with: what the file has at its beginning or in the first line of its table, by which it's known. columns: the names in that line, for { day, amount, with, text, currency },
--       currency or with nil if there is none. day_form: "DD.MM.YYYY", "MM/DD/YY". decimal: "," or "."
local accounts = require("money.accounts")
local amounts = require("money.amount")
local days = require("times.days")
local message = require("mails.message")
local xml = require("net.xml")

local M = {}

--: local Amount = amounts.Amount
--: Statement = { account = String, balance = Optional(accounts.Balance), bookings = List(accounts.Said) }
--: Columns = { day = String, amount = String, with = Optional(String), text = Optional(String), currency = Optional(String) }
--: Table = { starts_with = String, separator = String, columns = Columns, day_form = String, decimal = OneOf(",", "."), account = String, currency = String }

local function day_of(text)
	--: is(text, String)
	local year, month, day = text:match("^(%d%d%d%d)%-?(%d%d)%-?(%d%d)")
	local own = { year = tonumber(year) or 0, month = tonumber(month) or 0, day = tonumber(day) or 0 } --: is(own, days.Day)
	if not days.is_real(own) then error(("%q isn't a day"):format(text), 0) end
	return own
end
--: is_function(day_of, { String }, { days.Day })
local function amount_of(currency, text, is_out)
	--: is(currency, String)
	--: is(text, String)
	--: is(is_out, Boolean)
	local own, why = amounts.read(currency, text)
	if not own then error(why or "", 0) end
	if is_out then own.units = -own.units end
	return own
end
--: is_function(amount_of, { String, String, Boolean }, { Amount })
local function trimmed(text)
	--: is(text, String)
	return (text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end
--: is_function(trimmed, { String }, { String })

-- The text at a path of names in it, or "".
local function at(element, ...)
	--: is(element, xml.Element)
	local own = element
	for _, name in ipairs({ ... }) do
		--: is(name, String)
		local inner = xml.child(own, name, nil)
		if not inner then return "" end
		own = inner
	end
	return trimmed(xml.text(own))
end
--: is_function(at, { xml.Element, Rest(String) }, { String })

local function camt(text)
	--: is(text, String)
	local root, why = xml.read(text)
	if not root then error(why or "", 0) end
	local all = {}
	--: is(all, List(Statement))
	local top = xml.child(root, "BkToCstmrStmt", nil) or xml.child(root, "BkToCstmrAcctRpt", nil)
	if not top then error("it's no statement of an account", 0) end
	for _, kind in ipairs({ "Stmt", "Rpt" }) do
		for _, one in ipairs(xml.children(top, kind, nil)) do
			local iban = at(one, "Acct", "Id", "IBAN")
			local own = { account = iban ~= "" and iban or at(one, "Acct", "Id", "Othr", "Id"), balance = nil, bookings = {} } --: is(own, Statement)
			local function money(element, is_turned)
				--: is(element, xml.Element)
				--: is(is_turned, Boolean)
				local amount = xml.child(element, "Amt", nil)
				if not amount then error("an amount is missing", 0) end
				return amount_of(amount.attributes.Ccy or "", trimmed(xml.text(amount)), (at(element, "CdtDbtInd") == "DBIT") ~= is_turned)
			end
			--: is_function(money, { xml.Element, Boolean }, { Amount })
			for _, balance in ipairs(xml.children(one, "Bal", nil)) do
				if at(balance, "Tp", "CdOrPrtry", "Cd") == "CLBD" then own.balance = { amount = money(balance, false), on = day_of(at(balance, "Dt", "Dt") .. at(balance, "Dt", "DtTm")) } end
			end
			for _, entry in ipairs(xml.children(one, "Ntry", nil)) do
				-- CdtDbtInd says which way it goes, also of what is taken back.
				local amount = money(entry, false)
				local texts, names = {}, {}
				--: is(texts, List(String)); is(names, List(String))
				for _, details in ipairs(xml.children(entry, "NtryDtls", nil)) do
					for _, inner in ipairs(xml.children(details, "TxDtls", nil)) do
						local parties, side = xml.child(inner, "RltdPties", nil), amount.units < 0 and "Cdtr" or "Dbtr"
						-- Newer versions have a "Pty" around it.
						local name = parties and (at(parties, side, "Nm") .. at(parties, side, "Pty", "Nm")) or ""
						if name ~= "" then names[#names + 1] = name end
						local remittance = xml.child(inner, "RmtInf", nil)
						for _, line in ipairs(remittance and xml.children(remittance, "Ustrd", nil) or {}) do texts[#texts + 1] = trimmed(xml.text(line)) end
					end
				end
				local more, status = at(entry, "AddtlNtryInf"), at(entry, "Sts", "Cd")
				if #texts == 0 and more ~= "" then texts[1] = more end
				own.bookings[#own.bookings + 1] = { on = day_of((at(entry, "BookgDt", "Dt") .. at(entry, "BookgDt", "DtTm")):gsub("^$", at(entry, "ValDt", "Dt"))), amount = amount, with = table.concat(names, ", "), text = table.concat(texts, " "),
					is_pending = (status ~= "" and status or at(entry, "Sts")) == "PDNG", categories = {} }
			end
			all[#all + 1] = own
		end
	end
	return all
end
--: is_function(camt, { String }, { List(Statement) })

local function mt940(text)
	--: is(text, String)
	local all, tags = {}, {}
	--: is(all, List(Statement)); is(tags, List({ name = String, value = String }))
	for line in (text:gsub("\r", "") .. "\n"):gmatch("([^\n]*)\n") do
		local name, value = line:match("^:(%d%d%a?):(.*)$")
		local last = tags[#tags]
		if name and value then tags[#tags + 1] = { name = name, value = value }
		elseif line == "-" or line:find("^[-{]") then tags[#tags + 1] = { name = "", value = "" }
		elseif last then last.value = last.value .. "\n" .. line end
	end
	local own, currency, booking = nil, "", nil
	--: is(own, Optional(Statement)); is(booking, Optional(accounts.Said))
	local function short_day(short)
		--: is(short, String)
		return day_of("20" .. short)
	end
	for _, tag in ipairs(tags) do
		local name, value = tag.name, tag.value
		if name == "25" then
			local place, new = #all + 1, { account = trimmed(value), balance = nil, bookings = {} }
			--: is(new, Statement)
			all[place] = new
			own = all[place]
			booking = nil
		elseif not own then continue
		elseif name:find("^60") then currency = value:match("^[CD]%d%d%d%d%d%d(%u%u%u)") or ""
		elseif name:find("^62") then
			local side, day, unit, amount = value:match("^([CD])(%d%d%d%d%d%d)(%u%u%u)([%d,]+)")
			if side and day and unit and amount then own.balance = { amount = amount_of(unit, (amount:gsub(",", ".")), side == "D"), on = short_day(day) } end
			booking = nil
		elseif name == "61" then
			-- Value day, day of the booking (without its year), R for what is taken back, D or C, the third letter of the currency, the amount.
			local valued, booked, is_back, side, amount, rest = value:match("^(%d%d%d%d%d%d)(%d?%d?%d?%d?)(R?)([DC])%u?([%d,]+)(.*)$")
			if not valued or not booked or not side or not amount or not rest then error("the booking " .. value:sub(1, 30) .. " can't be read", 0) end
			local on = short_day(valued)
			if #booked == 4 then
				local month = tonumber(booked:sub(1, 2)) or on.month
				-- Around New Year the two are in different years.
				local year = on.year + (month == 1 and on.month == 12 and 1 or month == 12 and on.month == 1 and -1 or 0)
				on = day_of(("%04d%s"):format(year, booked))
			end
			local bookings, new = own.bookings, { on = on, amount = amount_of(currency, (amount:gsub(",", ".")), (side == "D") ~= (is_back == "R")), with = "", text = trimmed((rest:match("\n(.*)$") or "")), is_pending = false, categories = {} }
			--: is(new, accounts.Said)
			local place = #bookings + 1
			bookings[place] = new
			booking = bookings[place]
		elseif name == "86" and booking then
			if value:find("^%d%d%d[?]") then
				-- 20 to 29 and 60 to 63 is the text, 32 and 33 the name. A break belongs to the file, not to the text.
				local parts, with = {}, ""
				--: is(parts, List(String))
				for code, part in value:gsub("\n", ""):gmatch("%?(%d%d)([^?]*)") do
					--: is(code, String); is(part, String)
					if code:find("^2") or code:find("^6[0-3]") then parts[#parts + 1] = part elseif code == "32" or code == "33" then with = with .. part end
				end
				booking.text, booking.with = trimmed(table.concat(parts)), trimmed(with)
			else booking.text = trimmed(value) end
		end
	end
	return all
end
--: is_function(mt940, { String }, { List(Statement) })

-- In version 1 what has a value isn't closed, so it's read as what it is: a list of names with texts.
local function ofx(text)
	--: is(text, String)
	local all = {}
	--: is(all, List(Statement))
	local plain = text:upper():find("CHARSET:1252", 1, true) and message.to_utf8(text, "windows-1252") or text
	local function value(part, name)
		--: is(part, String)
		--: is(name, String)
		local _, stop = part:find("<" .. name .. ">", 1, true)
		local own = stop and part:match("^[^<\r\n]*", stop + 1) or ""
		return trimmed((own:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&nbsp;", " "):gsub("&amp;", "&")))
	end
	--: is_function(value, { String, String }, { String })
	for whole in (plain:gsub("<(/?)CCSTMTRS>", "<%1STMTRS>")):gmatch("<STMTRS>(.-)</STMTRS>") do
		--: is(whole, String)
		local currency = value(whole, "CURDEF")
		local own = { account = value(whole, "ACCTID"), balance = nil, bookings = {} } --: is(own, Statement)
		local balance = whole:match("<LEDGERBAL>(.*)$")
		if balance then own.balance = { amount = amount_of(currency, (value(balance, "BALAMT"):gsub(",", ".")), false), on = day_of(value(balance, "DTASOF")) } end
		for one in whole:gmatch("<STMTTRN>(.-)</STMTTRN>") do
			--: is(one, String)
			own.bookings[#own.bookings + 1] = { on = day_of(value(one, "DTPOSTED")), amount = amount_of(currency, (value(one, "TRNAMT"):gsub(",", ".")), false), with = value(one, "NAME"), text = value(one, "MEMO"), is_pending = false, categories = {} }
		end
		all[#all + 1] = own
	end
	return all
end
--: is_function(ofx, { String }, { List(Statement) })

-- RFC 4180, with any separator.
function M.rows(text, separator)
	--: is(text, String)
	--: is(separator, String)
	local all, row, at_ = {}, {}, 1
	--: is(all, List(List(String))); is(row, List(String))
	while at_ <= #text do
		local value = ""
		if text:sub(at_, at_) == '"' then
			local from = at_ + 1
			while true do
				local stop = text:find('"', from, true) or #text + 1
				value = value .. text:sub(from, stop - 1)
				at_ = stop + 1
				if text:sub(at_, at_) ~= '"' then break end
				value, from = value .. '"', at_ + 1
			end
		else
			local stop = text:find("[\r\n" .. (separator:gsub("%W", "%%%0")) .. "]", at_) or #text + 1
			value, at_ = text:sub(at_, stop - 1), stop
		end
		row[#row + 1] = value
		if text:sub(at_, at_) == separator then
			at_ = at_ + 1
			if at_ > #text then row[#row + 1] = "" end
		else
			at_ = text:match("^[^\r\n]*\r?\n?()", at_) or #text + 1
			all[#all + 1], row = row, {}
		end
	end
	if #row > 0 then all[#all + 1] = row end
	return all
end
--: is_function(M.rows, { String, String }, { List(List(String)) })

local function from_table(text, how)
	--: is(text, String)
	--: is(how, Table)
	local places, own = nil, { account = how.account, balance = nil, bookings = {} }
	--: is(places, Optional(Map(String, Number))); is(own, Statement)
	for _, row in ipairs(M.rows(text, how.separator)) do
		local known = places
		if not known then
			local names = {}
			--: is(names, Map(String, Number))
			for i, one in ipairs(row) do names[trimmed(one)] = i end
			-- Many have lines about the account above the table.
			if names[how.columns.day] and names[how.columns.amount] then places = names end
			continue
		end
		local function value(name)
			--: is(name, Optional(String))
			return name and trimmed(row[known[name] or 0] or "") or ""
		end
		--: is_function(value, { Optional(String) }, { String })
		local day, amount, currency = value(how.columns.day), value(how.columns.amount), value(how.columns.currency)
		if day == "" or amount == "" then continue end
		local parts = {}
		--: is(parts, Map(String, String))
		local next_number = day:gmatch("%d+")
		for part in how.day_form:gmatch("[YMD]+") do
			local digits = next_number() or ""
			parts[part:sub(1, 1)] = ("0"):rep(2 - #digits) .. digits
		end
		local year = parts.Y or ""
		amount = amount:gsub(how.decimal == "," and "[%.%s']" or "[,%s']", ""):gsub(",", "."):gsub("^%+", "")
		own.bookings[#own.bookings + 1] = { on = day_of((#year == 2 and "20" .. year or year) .. (parts.M or "") .. (parts.D or "")), amount = amount_of(currency ~= "" and currency or how.currency, amount, false), with = value(how.columns.with), text = value(how.columns.text),
			is_pending = false, categories = {} }
	end
	if not places then error("the columns of the table are others", 0) end
	return { own }
end
--: is_function(from_table, { String, Table }, { List(Statement) })

function M.read(content, tables)
	--: is(content, String)
	--: is(tables, List(Table))
	local text = content:gsub("^\239\187\191", "")
	-- Banks that don't write UTF-8 write this.
	if not text:find("^%s*<%?xml") and text:find("[\128-\255]") and not text:find("[\194-\244][\128-\191]") then text = message.to_utf8(text, "windows-1252") end
	local own, why = attempt(function()
		for _, one in ipairs(tables) do if text:sub(1, 4000):find(one.starts_with, 1, true) then return from_table(text, one) end end
		if text:find("<BkToCstmr") or text:find("<[%w]+:BkToCstmr") then return camt(text) end
		if text:find("<OFX>", 1, true) then return ofx(text) end
		if ("\n" .. text):find("\n:20:", 1, true) and text:find("\n:25:", 1, true) then return mt940(text) end
		error("it's no statement that is known here", 0)
	end)
	if not own then return nil, why end
	return own, nil
end
--: is_function(M.read, { String, List(Table) }, { Optional(List(Statement)), Optional(String) })

return M
