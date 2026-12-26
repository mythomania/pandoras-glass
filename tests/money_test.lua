-- Accounts: the same bookings in statements of each kind and in a journal of hledger, and the same tests for all. All of it is made up.
local amounts = require("money.amount")
local accounts = require("money.accounts")
local days = require("times.days")
local neighbors = require("neighbors")
local statements = require("money.statements")
local support = ...
local eq = support.eq

local IBAN = "DE00000000000000000001"
local HOW = { { starts_with = "Buchungstag;", separator = ";", columns = { day = "Buchungstag", amount = "Betrag", with = "Name", text = "Zweck", currency = "Währung" }, day_form = "DD.MM.YYYY", decimal = ",", account = IBAN, currency = "EUR" } }
-- The first of the month and the second, each with the balance after it.
local FILES = {}
FILES.camt = function(first)
	local function entry(day, side, amount, name, text)
		return ('<Ntry><Amt Ccy="EUR">%s</Amt><CdtDbtInd>%s</CdtDbtInd><Sts><Cd>BOOK</Cd></Sts><BookgDt><Dt>%s</Dt></BookgDt><NtryDtls><TxDtls><RltdPties><%s><Pty><Nm>%s</Nm></Pty></%s></RltdPties><RmtInf><Ustrd>%s</Ustrd></RmtInf></TxDtls></NtryDtls></Ntry>')
			:format(amount, side, day, side == "DBIT" and "Cdtr" or "Dbtr", name, side == "DBIT" and "Cdtr" or "Dbtr", text)
	end
	local pay = entry("2026-03-01", "CRDT", "1000.00", "Work &amp; Co", "March")
	return '<?xml version="1.0"?><Document xmlns="urn:iso:std:iso:20022:tech:xsd:camt.053.001.08"><BkToCstmrStmt><Stmt><Acct><Id><IBAN>' .. IBAN .. "</IBAN></Id></Acct>"
		.. ('<Bal><Tp><CdOrPrtry><Cd>%s</Cd></CdOrPrtry></Tp><Amt Ccy="EUR">%s</Amt><CdtDbtInd>CRDT</CdtDbtInd><Dt><Dt>%s</Dt></Dt></Bal>'):format("OPBD", "0.00", "2026-03-01") .. ('<Bal><Tp><CdOrPrtry><Cd>%s</Cd></CdOrPrtry></Tp><Amt Ccy="EUR">%s</Amt><CdtDbtInd>CRDT</CdtDbtInd><Dt><Dt>%s</Dt></Dt></Bal>')
		:format("CLBD", first and "1000.00" or "987.50", first and "2026-03-01" or "2026-03-02") .. pay .. (first and "" or entry("2026-03-02", "DBIT", "12.50", "Tea shop", "green tea")) .. "</Stmt></BkToCstmrStmt></Document>"
end
FILES.mt940 = function(first)
	return (":20:STARTUMS\n:25:" .. IBAN .. "\n:28C:0\n:60F:C260228EUR0,00\n:61:2603010301C1000,00NTRFNONREF\n:86:166?00GUTSCHRIFT?20Mar?21ch?32Work & Co\n"
		.. (first and ":62F:C260301EUR1000,00\n-" or ":61:2603020302D12,50NMSCNONREF\n:86:105?00KARTE?20green\n?21 tea?32Tea ?33shop\n:62F:C260302EUR987,50\n-")):gsub("\n", "\r\n")
end
FILES.ofx = function(first)
	local function entry(day, amount, name, text) return ("<STMTTRN>\n<TRNTYPE>OTHER\n<DTPOSTED>%s120000[+1:CET]\n<TRNAMT>%s\n<FITID>1\n<NAME>%s\n<MEMO>%s\n</STMTTRN>\n"):format(day, amount, name, text) end
	return "OFXHEADER:100\nDATA:OFXSGML\nVERSION:102\n\n<OFX>\n<BANKMSGSRSV1><STMTTRNRS><STMTRS>\n<CURDEF>EUR\n<BANKACCTFROM>\n<BANKID>1\n<ACCTID>" .. IBAN .. "\n<ACCTTYPE>CHECKING\n</BANKACCTFROM>\n<BANKTRANLIST>\n" .. entry("20260301", "1000.00", "Work &amp; Co", "March")
		.. (first and "" or entry("20260302", "-12.50", "Tea shop", "green tea")) .. "</BANKTRANLIST>\n<LEDGERBAL><BALAMT>" .. (first and "1000.00\n<DTASOF>20260301" or "987.50\n<DTASOF>20260302") .. "\n</LEDGERBAL>\n</STMTRS></STMTTRNRS></BANKMSGSRSV1>\n</OFX>\n"
end
FILES.csv = function(first)
	return "\239\187\191Buchungstag;Name;Zweck;Betrag;Währung\r\n01.03.2026;\"Work & Co\";March;1.000,00;EUR\r\n" .. (first and "" or '02.03.2026;"Tea shop";"green tea";-12,50;EUR\r\n')
end

local IMPLS, CHECKS = {}, {}
for kind, make in pairs(FILES) do
	IMPLS["in_" .. kind] = function(world)
		local there = world.directory()
		-- They overlap, as the ones of banks do.
		there.write("1", make(true))
		there.write("2", make(false))
		there.write("notes.txt", "not a statement")
		return { accounts = require("money.in_files")({ tools = world.tools, folder = world.folder(there.path), tables = HOW }), name = IBAN, losses = 1, says_balance = kind ~= "csv" }
	end
end
function IMPLS.by_hledger(world)
	local there = world.directory()
	there.write("made up.journal", "2026-03-02 Tea shop | green tea\n    assets:bank    -12.50 EUR\n    expenses:tea\n\n2026-03-01 Work & Co | March\n    assets:bank    1,000.00 EUR\n    income:work\n\n2026-03-05 ! Trip | far\n    assets:bank (old)   -300 JPY\n    expenses:trip\n")
	return { accounts = require("money.hledger")({ tools = world.tools, program = assert(world.commands.open(world.need("hledger", "HLEDGER"))), environment = { "HOME=" .. world.home }, place = world.commands.place(there.path, "read"), file_name = "made up.journal" }),
		name = "assets:bank", losses = 0, says_balance = true, has_categories = true }
end

local function account(world, own, name)
	local listed = world.value(own.accounts.list_accounts)
	eq(#listed.losses, own.losses)
	for _, one in ipairs(listed.value) do if one.name == (name or own.name) then return one end end
	error("the account isn't there", 0)
end
function CHECKS.what_went_in_and_out(world, own)
	local all = world.value(account(world, own).list_bookings).items
	eq(#all, 2)
	local tea, pay = all[1], all[2]
	eq(amounts.write(tea.amount), "-12.50 EUR")
	eq(tea.with .. "|" .. tea.text, "Tea shop|green tea")
	eq(days.number(tea.on), days.number({ year = 2026, month = 3, day = 2 }))
	eq(amounts.write(pay.amount), "1000.00 EUR")
	eq(pay.with .. "|" .. pay.text, "Work & Co|March")
	eq(tea.is_pending, false)
	eq(table.concat(tea.categories, " "), own.has_categories and "expenses:tea" or "")
end
function CHECKS.what_is_on_it(world, own)
	local balances = world.value(account(world, own).read_balances)
	eq(#balances, own.says_balance and 1 or 0)
	if own.says_balance then eq(amounts.write(balances[1].amount), "987.50 EUR") end
end
function CHECKS.finding(world, own)
	local findable = accounts.findable(account(world, own))
	local found = world.value(function(told) return findable.find({ words = "tea", conditions = { { is = "number from to", name = "amount EUR", to = 0 } } }, told) end)
	eq(#found.items, 1)
end

neighbors.add_watched(IMPLS, "in_camt", require("money.accounts_watched").Accounts, "accounts")
local tests = neighbors.each(support, IMPLS, CHECKS)

function tests.other_accounts_of_a_journal()
	local world = neighbors.new(support)
	local own = IMPLS.by_hledger(world)
	local old = account(world, own, "assets:bank (old)")
	eq(amounts.write(world.value(old.read_balances)[1].amount), "-300 JPY")
	eq(world.value(old.list_bookings).items[1].is_pending, true)
	world.close()
end

function tests.amounts()
	for text, wanted in pairs({ ["12.5"] = "12.50", ["-0.01"] = "-0.01", ["0"] = "0.00", ["1000"] = "1000.00", ["0.125"] = "0.125", ["7.100"] = "7.10" }) do eq(amounts.write(amounts.read("EUR", text)), wanted .. " EUR", text) end
	eq(amounts.write(amounts.read("JPY", "300")), "300 JPY")
	eq(amounts.write(amounts.read("KWD", "1.5")), "1.500 KWD")
	for _, text in ipairs({ "", "1,5", "1.2.3", "a", "1e5", "12345678901234567" }) do eq(amounts.read("EUR", text), nil, text) end
	-- Ten times a dime is a dollar.
	local sum = amounts.of("USD", 0, 2)
	for _ = 1, 10 do sum = amounts.add(sum, amounts.read("USD", "0.1")) end
	eq(amounts.is_same(sum, amounts.read("USD", "1")), true)
	eq(amounts.add(sum, amounts.read("EUR", "1")), nil)
	eq(amounts.is_same(amounts.of("EUR", 1000, 3), amounts.of("EUR", 100, 2)), true)
end

function tests.odd_statements()
	local function first(text) return assert(statements.read(text, HOW))[1].bookings[1] end
	-- Taken back, and booked in the other year.
	local back = first(":20:1\n:25:1\n:60F:C251231EUR0,00\n:61:2512310102RD5,NTRF\nmore\n:86:free text\nin two lines\n-")
	eq(amounts.write(back.amount), "5.00 EUR")
	eq(back.on.year, 2026)
	eq(back.text, "free text in two lines")
	eq(assert(statements.read('Kontoauszug\nBuchungstag;Betrag;Zweck;Name;Währung\n1.3.2026;5,00;"a ""b"" ;c";;\n', HOW))[1].bookings[1].text, 'a "b" ;c')
	for _, text in ipairs({ "", "hello", "<OFX><STMTRS><CURDEF>EUR<STMTTRN><DTPOSTED>x</STMTTRN></STMTRS></OFX>", "<a><BkToCstmrStmt>", "Buchungstag;x\n1;2" }) do
		local got, why = statements.read(text, HOW)
		eq(got, nil, text)
		assert(why and why ~= "", text)
	end
end

return tests
