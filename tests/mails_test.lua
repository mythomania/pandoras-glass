-- The mailboxes and senders of mail: the same tests for each impl of lua/mails/mail.lua, against real servers. STALWART and MAILPIT say where these are.
local json = require("web.json")
local message = require("mails.message")
local neighbors = require("neighbors")
local results = require("results")
local support = ...
local text_of = function(name) return support.read(support.root .. "/data/net/" .. name) end

local ANN, BOB = { name = "Ann \"the\" Ä, B.", address = "ann@example.org" }, { name = "", address = "bob@example.org" }

-- make(world) -> { account, mailbox: Bob's inbox, sender: Ann's, has: the names of what is Optional and there, blank: a label that it can't have, put(bytes): a mail that comes to Bob from elsewhere, leave(): the server of the mailbox goes away }
local IMPLS, CHECKS = {}, {}

local function call(world, connection, name, arguments)
	local ended
	connection.call(name, arguments, { ended = function(outcome) ended = outcome end })
	world.run(function() return ended end)
	assert(ended.is == "answer", ended.why)
end
local function smtp(world, port, keys)
	local module = require("net.smtp")
	return module.connect(world.tools, world.to(port), module.speaker(text_of("smtp.abnf") .. text_of("smtp.added.abnf")), { host = "[127.0.0.1]", keys = keys })
end

local function stalwart(world)
	local own, ports = world.directory(), { smtp = world.port(), imap = world.port(), http = world.port() }
	support.run(5, "mkdir", own.path .. "/data")
	local lines = { '[server]\nhostname = "mail.example.org"' }
	for name, port in pairs(ports) do lines[#lines + 1] = ('[server.listener.%s]\nbind = ["127.0.0.1:%d"]\nprotocol = "%s"'):format(name, port, name) end
	lines[#lines + 1] = '[storage]\ndata = "db"\nblob = "db"\nfts = "db"\nlookup = "db"\ndirectory = "memory"\n[store.db]\ntype = "sqlite"\npath = "' .. own.path .. '/data/db"\n[directory.memory]\ntype = "memory"'
	for _, name in ipairs({ "ann", "bob" }) do
		lines[#lines + 1] = ('[[directory.memory.principals]]\nclass = "individual"\nname = "%s"\nsecret = "made up"\nemail = ["%s@example.org"]'):format(name, name)
	end
	lines[#lines + 1] = '[[directory.memory.principals]]\nclass = "domain"\nname = "example.org"\n[imap.auth]\nallow-plain-text = true\n[session.auth]\nmechanisms = "[plain, login]"\nallow-plain-text = true\n[tracer.log]\ntype = "stdout"\nlevel = "info"\nansi = false\nenable = true'
	own.write("conf.toml", table.concat(lines, "\n") .. "\n")
	local server = world.serve(world.need("stalwart", "STALWART"), { "--config", own.path .. "/conf.toml" }, {}, ports.imap)
	local imap = require("net.imap")
	local speech = imap.speaker(text_of("imap.abnf") .. text_of("imap.added.abnf"))
	local function session() return imap.connect(world.tools, world.to(ports.imap), speech, { user = "bob", password = "made up" }) end
	local other = session()
	return { session = session, server = server, blank = "two words",
		sender = require("mails.smtp")({ tools = world.tools, connection = smtp(world, ports.smtp, { user = "ann", password = "made up" }), from = ANN }),
		put = function(bytes) call(world, other, "append", { mailbox = "INBOX", literal = bytes }) end }
end

-- The mailbox of an account that is for this, or nil.
local function mailbox_for(world, account, purpose)
	for _, one in ipairs(world.value(account.list_mailboxes)) do if one.is_for == purpose then return one end end
	return nil
end
local ALL_OF_IMAP = "account.add_mailbox drafts.add_draft mail.mark_as_flagged mail.mark_as_unflagged mail.move_to mail.move_to_trash mail.remove_for_good mail.set_labels"
local function imap_account(world, wrap)
	local own = stalwart(world)
	own.account = require("mails.imap").account({ tools = world.tools, connect = own.session, from = BOB })
	if wrap then own.account, own.sender = wrap.MailAccount(own.account, world.watcher), wrap.MailSender(own.sender, world.watcher) end
	own.mailbox, own.has = mailbox_for(world, own.account, "inbox"), ALL_OF_IMAP
	return own
end
function IMPLS.with_imap_and_smtp(world) return imap_account(world, nil) end
function IMPLS.with_imap_watched(world) return imap_account(world, require("mails.mail_watched")) end
function IMPLS.with_one_mailbox_by_imap(world)
	local own = stalwart(world)
	own.mailbox, own.has = require("mails.imap").mailbox({ tools = world.tools, connection = own.session(), name = "INBOX" }), "mail.mark_as_flagged mail.mark_as_unflagged mail.remove_for_good mail.set_labels"
	return own
end

local function mailpit(world, make_sender)
	local http, port, own = world.port(), world.port(), world.directory()
	local server = world.serve(world.need("mailpit", "MAILPIT"), { "--listen", "127.0.0.1:" .. http, "--smtp", "127.0.0.1:" .. port, "--database", own.path .. "/mails.db", "--disable-version-check" }, {}, http)
	local read = assert(require("net.openapi").read(assert(json.read(text_of("mailpit.json"), 100))))
	local connection = require("net.routes").connect(world.tools, world.to(http), read.about, read.routes, { base = "", headers = {} })
	local module, by_smtp = require("mails.mailpit"), smtp(world, port, nil)
	local account = module.account({ tools = world.tools, connection = connection, poll_ms = 100 })
	return { account = account, mailbox = mailbox_for(world, account, "inbox"), server = server, blank = "a/b", has = "mail.remove_for_good mail.set_labels",
		sender = make_sender and make_sender(by_smtp) or module.sender({ tools = world.tools, connection = connection, from = ANN }),
		put = function(bytes) call(world, by_smtp, "send", { from = "x@example.org", to = json.read('["bob@example.org"]'), message = bytes }) end }
end
IMPLS.with_mailpit = function(world) return mailpit(world, nil) end
IMPLS.with_mailpit_and_smtp = function(world) return mailpit(world, function(connection)
	return require("mails.smtp")({ tools = world.tools, connection = connection, from = ANN })
end) end
IMPLS.with_mailpit_watched = function(world)
	local own, watched = mailpit(world, nil), require("mails.mail_watched")
	own.account, own.sender = watched.MailAccount(own.account, world.watcher), watched.MailSender(own.sender, world.watcher)
	own.mailbox = mailbox_for(world, own.account, "inbox")
	return own
end

local function list(world, own) return world.value(function(told) return results.list_all(own.mailbox.list_mails, told) end) end
local function new_mail(about)
	local mail = { recipients = { BOB }, copy_recipients = {}, hidden_recipients = {}, subject = "", text = "", attachments = {} }
	for name, value in pairs(about) do mail[name] = value end
	return mail
end
local function send(world, own, about) return world.value(function(told) return own.sender.send_mail(new_mail(about), told) end) end
-- What was sent needs a while to arrive.
local function arrived(world, own, count)
	local mails, is_asking = {}, false
	world.run(function()
		if not is_asking and #mails < count then
			is_asking = true
			results.list_all(own.mailbox.list_mails, function(result)
				assert(result.is == "done", result.why)
				mails, is_asking = result.value, false
			end)
		end
		return #mails >= count
	end, own.server.said)
	return mails
end
local function plain(subject) return "From: x@example.org\r\nTo: bob@example.org\r\nSubject: " .. subject .. "\r\nMessage-ID: <" .. subject .. "@x>\r\n\r\nText of " .. subject .. "\r\n" end

function CHECKS.what_was_sent_arrives(world, own, eq)
	eq(#list(world, own), 0)
	local picture = world.tools.random(5000)
	local subject = "Größe: 5 €, \"so\" =?x? " .. ("long "):rep(30) .. "日本語"
	local sent = send(world, own, { subject = subject, text = "Hi Bob,\n\n.dot\nFrom here\nä €\n", copy_recipients = { { name = "Bob 2", address = "bob@example.org" } },
		attachments = { { name = "a picture ä.png", content_type = "image/png", content = picture }, { name = "b.txt", content_type = "text/plain", content = "plain" } } })
	eq(#sent.not_sent_to, 0)
	local mail = arrived(world, own, 1)[1]
	eq(mail.subject, subject)
	eq(mail.sender.name .. " " .. mail.sender.address, ANN.name .. " " .. ANN.address)
	eq(#mail.recipients, 1)
	eq(mail.recipients[1].address, "bob@example.org")
	eq(mail.copy_recipients[1].name, "Bob 2")
	eq(mail.is_read, false)
	local ago = world.tools.unix_time() - mail.arrived_at_unix_seconds
	assert(ago > -5 and ago < 60, ago)
	local content = world.value(mail.read)
	eq((content.text:gsub("%s+$", "")), "Hi Bob,\n\n.dot\nFrom here\nä €")
	eq(content.html, nil)
	eq(#content.attachments, 2)
	eq(content.attachments[1].name, "a picture ä.png")
	eq(content.attachments[1].content_type, "image/png")
	eq(content.attachments[1].content == picture, true)
	eq(content.attachments[2].content, "plain")
	eq(list(world, own)[1].is_read, false, "reading it marked it")

	send(world, own, { subject = "Re", text = "yes", replies_to = mail })
	eq(arrived(world, own, 2)[1].subject, "Re")
	assert(mail.message_id:find("^<[^<>%s]+@[^<>%s]+>$"), mail.message_id)
end

function CHECKS.nobody_sees_the_hidden(world, own, eq)
	send(world, own, { recipients = { { name = "Ann", address = "ann@example.org" } }, hidden_recipients = { BOB }, subject = "psst" })
	local mail = arrived(world, own, 1)[1]
	eq(#mail.recipients, 1)
	eq(mail.recipients[1].address, "ann@example.org")
	eq(#mail.copy_recipients, 0)
end

function CHECKS.what_cannot_be_sent(world, own, eq)
	eq(world.ask(function(told) return own.sender.send_mail(new_mail({ recipients = {} }), told) end).is, "failed")
	eq(world.ask(function(told) return own.sender.send_mail(new_mail({ recipients = { { name = "", address = "nobody at all" } } }), told) end).is, "failed")
	-- Nothing can add a header, or a command.
	send(world, own, { subject = "one\r\nX-Two: 2\r\n\r\nthree" })
	local mail = arrived(world, own, 1)[1]
	eq(mail.subject, "one X-Two: 2 three")
end

function CHECKS.marking_and_removing(world, own, eq)
	for _, subject in ipairs({ "one", "two", "three" }) do own.put(plain(subject)) end
	local mails = list(world, own)
	eq(#mails, 3)
	eq(mails[1].subject .. mails[2].subject .. mails[3].subject, "threetwoone")
	eq(mails[2].message_id, "<two@x>")
	local read = world.value(mails[2].mark_as_read)
	eq(read.is_read, true)
	eq(mails[2].is_read, false)
	eq(world.value(read.read).text, "Text of two\n")
	local now = list(world, own)
	eq(tostring(now[1].is_read) .. tostring(now[2].is_read) .. tostring(now[3].is_read), "falsetruefalse")
	eq(world.value(read.mark_as_unread).is_read, false)
	eq(list(world, own)[2].is_read, false)
	world.value(mails[2].remove_for_good)
	now = list(world, own)
	eq(#now, 2)
	eq(now[1].subject .. now[2].subject, "threeone")
	eq(world.ask(mails[2].read).is, "failed")
	eq(world.ask(mails[2].mark_as_read).is, "failed")
	eq(world.ask(mails[2].remove_for_good).is, "done")
	eq(#list(world, own), 2)
end

function CHECKS.many(world, own, eq)
	for i = 1, 120 do own.put(plain("m" .. i)) end
	local first = world.value(own.mailbox.list_mails)
	assert(first.list_more, "all at once")
	-- What moves the others between two parts.
	own.put(plain("later"))
	world.value(first.items[1].remove_for_good)
	world.value(first.items[2].remove_for_good)
	world.value(first.items[#first.items].remove_for_good)
	local seen, count = {}, 0
	local part = first
	while true do
		for _, mail in ipairs(part.items) do
			assert(not seen[mail.subject], "twice: " .. mail.subject)
			seen[mail.subject], count = true, count + 1
		end
		if not part.list_more then break end
		part = world.value(part.list_more)
	end
	eq(count, 120)
	eq(#list(world, own), 118)
end

function CHECKS.hearing_of_new_ones(world, own, eq)
	own.put(plain("old"))
	local heard = {}
	local running = own.mailbox.follow_new_mails({ started = function(gap) heard[#heard + 1] = "started " .. tostring(gap.can_have_missed_some) end,
		heard = function(mail) heard[#heard + 1] = mail.subject end, interrupted = function() heard[#heard + 1] = "interrupted" end })
	world.run(function() return heard[1] end)
	own.put(plain("one"))
	own.put(plain("two"))
	local function so_far() return table.concat(heard, ", ") end
	world.run(function() return heard[3] end, so_far)
	eq(so_far(), "started false, one, two")
	world.value(list(world, own)[1].remove_for_good)
	own.server.stop()
	world.run(function() return heard[4] end, so_far)
	eq(world.ask(own.mailbox.list_mails).is, "not now")
	own.server.start()
	-- It can say more than once why it doesn't hear.
	world.run(function() return heard[#heard] ~= "interrupted" end, so_far)
	eq(heard[4] .. ", " .. heard[#heard], "interrupted, started false")
	own.put(plain("three"))
	world.run(function() return heard[#heard] == "three" end, so_far)
	local count = #heard
	running.stop()
	own.put(plain("four"))
	list(world, own)
	eq(#heard, count)
end

-- So that nothing goes missing without anybody noticing, as the checks below only run where there is something to check.
function CHECKS.what_can_be_done(world, own, eq)
	own.put(plain("one"))
	local mail, all = list(world, own)[1], {}
	local function look(prefix, thing, names)
		for _, name in ipairs(names) do if thing and thing[name] then all[#all + 1] = prefix .. "." .. name end end
	end
	look("account", own.account, { "add_mailbox" })
	look("drafts", own.account and mailbox_for(world, own.account, "drafts"), { "add_draft", "remove_with_all_mails" })
	look("inbox", own.mailbox, { "add_draft", "remove_with_all_mails" })
	look("mail", mail, { "mark_as_flagged", "mark_as_unflagged", "move_to", "move_to_trash", "remove_for_good", "set_labels" })
	eq(table.concat(all, " "), own.has)
	if mail.mark_as_flagged then eq(mail.is_flagged, false) else eq(mail.is_flagged, nil) end
	eq(own.mailbox.is_for, "inbox")
	assert(own.mailbox.name ~= "")
end

function CHECKS.searching(world, own, eq)
	own.put("From: Carla Rossi <carla@example.net>\r\nTo: Dan <dan@example.net>\r\nCc: Bob <bob@example.org>\r\nSubject: Holiday plans\r\nMessage-ID: <1@x>\r\n\r\nThe harbor at noon.\r\n")
	own.put("From: Dan <dan@example.net>\r\nTo: Bob <bob@example.org>\r\nSubject: Invoice\r\nMessage-ID: <2@x>\r\n\r\nHoliday money, to:nobody and -5 \195\164\r\n")
	own.put(plain("third"))
	world.value(list(world, own)[1].mark_as_read)
	local function found(search)
		local all = {}
		for i, mail in ipairs(world.value(function(told) return results.list_all(function(part) return own.mailbox.search(search, part) end, told) end)) do all[i] = mail.subject end
		return table.concat(all, ", ")
	end
	local now = world.tools.unix_time()
	eq(found({}), "third, Invoice, Holiday plans")
	eq(found({ words = "holiday" }), "Invoice, Holiday plans")
	eq(found({ words = "harbor" }), "Holiday plans")
	eq(found({ words = "nothing like it" }), "")
	eq(found({ sender = "carla" }), "Holiday plans")
	eq(found({ sender = "dan@example.net" }), "Invoice")
	eq(found({ recipient = "dan" }), "Holiday plans")
	eq(found({ recipient = "bob" }), "third, Invoice, Holiday plans")
	eq(found({ recipient = "bob", sender = "dan" }), "Invoice")
	eq(found({ subject = "holiday" }), "Holiday plans")
	eq(found({ is_read = true }), "third")
	eq(found({ is_read = false, words = "holiday", subject = "invoice" }), "Invoice")
	eq(found({ arrived_since_unix_seconds = now - 3600 }), "third, Invoice, Holiday plans")
	eq(found({ arrived_since_unix_seconds = now + 3600 }), "")
	eq(found({ arrived_before_unix_seconds = now - 3600 }), "")
	eq(found({ arrived_since_unix_seconds = now - 3600, arrived_before_unix_seconds = now + 3600, sender = "dan" }), "Invoice")
	-- What would be a search of its own in some.
	eq(found({ words = "to:nobody" }), "Invoice")
	eq(found({ words = "is:read" }), "")
	for _, words in ipairs({ "", "  ", "a\r\nb" }) do eq(world.ask(function(told) return own.mailbox.search({ words = words }, told) end).is, "failed") end
end

function CHECKS.a_long_search(world, own, eq)
	for i = 1, 60 do own.put(plain((i <= 55 and "many " or "few ") .. i)) end
	-- A server can take a while until it finds what it has just got.
	local rest
	world.run(function()
		local first = world.value(function(told) return own.mailbox.search({ subject = "many" }, told) end)
		rest = first.list_more and world.value(first.list_more)
		return rest and #first.items + #rest.items == 55
	end, function() return "not all in two parts" end)
	eq(rest.items[#rest.items].subject, "many 1")
end

function CHECKS.flags_and_labels(world, own, eq)
	own.put(plain("one"))
	own.put(plain("two"))
	local mail = list(world, own)[2]
	eq(#mail.labels, 0)
	local mark = mail.mark_as_flagged
	if mark then
		local flagged = world.value(mark)
		eq(flagged.is_flagged, true)
		eq(flagged.is_read, false)
		eq(list(world, own)[2].is_flagged, true)
		eq(list(world, own)[1].is_flagged, false)
		eq(world.value(flagged.mark_as_unflagged).is_flagged, false)
	end
	local set = mail.set_labels
	if set then
		local function labels(of) return table.concat(of.labels, " ") end
		local function set_to(of, all) return world.value(function(told) return of.set_labels(all, told) end) end
		local labeled = set_to(mail, { "work", "Later" })
		eq(labels(labeled):lower(), "later work")
		eq(labels(list(world, own)[2]):lower(), "later work")
		eq(labels(list(world, own)[1]), "")
		local read = world.value(labeled.mark_as_read)
		eq(labels(read):lower(), "later work")
		local result = world.value(function(told) return own.mailbox.search({ label = "work" }, told) end)
		eq(#result.items, 1)
		eq(result.items[1].subject, "one")
		eq(labels(set_to(read, { "WORK", "home" })):lower(), "home work")
		eq(world.ask(function(told) return read.set_labels({ "fine", own.blank }, told) end).is, "failed")
		eq(labels(list(world, own)[2]):lower(), "home work")
		eq(labels(set_to(list(world, own)[2], {})), "")
		eq(labels(list(world, own)[2]), "")
		eq(list(world, own)[2].is_read, true)
	end
end

function CHECKS.moving(world, own, eq)
	own.put(plain("one"))
	own.put(plain("two"))
	local mails = list(world, own)
	local move = mails[1].move_to
	if not move then return end
	local function mails_in(mailbox) return world.value(mailbox.list_mails).items end
	local archive = world.value(function(told) return own.account.add_mailbox("Old Ä & 日本 𝄞", told) end)
	eq(archive.name, "Old Ä & 日本 𝄞")
	eq(archive.is_for, "ordinary")
	eq(#mails_in(archive), 0)
	world.value(function(told) return move(archive, told) end)
	eq(#list(world, own), 1)
	local moved = mails_in(archive)[1]
	eq(moved.subject, "two")
	eq(world.value(moved.read).text, "Text of two\n")
	eq(world.ask(function(told) return move(archive, told) end).is, "failed")
	eq(world.ask(function(told) return moved.move_to(archive, told) end).is, "failed")
	-- One of somebody else.
	local foreign = {}
	for name, value in pairs(archive) do foreign[name] = value end
	eq(world.ask(function(told) return mails[2].move_to(foreign, told) end).is, "failed")
	eq(#list(world, own), 1)
	world.value(function(told) return moved.move_to(own.mailbox, told) end)
	eq(#list(world, own), 2)
	world.value(mails[2].move_to_trash)
	eq(#list(world, own), 1)
	local trash = mailbox_for(world, own.account, "trash")
	eq(mails_in(trash)[1].subject, "one")
	eq(mails_in(trash)[1].move_to_trash, nil)
	world.value(mails_in(trash)[1].remove_for_good)
	eq(#mails_in(trash), 0)

	local function names()
		local all = {}
		for i, one in ipairs(world.value(own.account.list_mailboxes)) do all[i] = one.name end
		return table.concat(all, "|")
	end
	assert(names():find("Old Ä & 日本 𝄞", 1, true), names())
	eq(world.ask(function(told) return own.account.add_mailbox("Old Ä & 日本 𝄞", told) end).is, "failed")
	eq(world.ask(function(told) return own.account.add_mailbox("", told) end).is, "failed")
	world.value(archive.remove_with_all_mails)
	assert(not names():find("Old", 1, true), names())
end

function CHECKS.drafts(world, own, eq)
	local drafts = own.account and mailbox_for(world, own.account, "drafts")
	if not drafts then return end
	local draft = world.value(function(told) return drafts.add_draft(new_mail({ subject = "Not yet ä", text = "half a", hidden_recipients = { { name = "", address = "ann@example.org" } } }), told) end)
	eq(draft.subject, "Not yet ä")
	eq(draft.sender.address, "bob@example.org")
	eq(draft.recipients[1].address, "bob@example.org")
	eq(draft.hidden_recipients[1].address, "ann@example.org")
	eq((world.value(draft.read).text:gsub("%s+$", "")), "half a")
	eq(#world.value(drafts.list_mails).items, 1)
	eq(#list(world, own), 0)
	world.value(draft.remove_for_good)
	eq(#world.value(drafts.list_mails).items, 0)
end

function CHECKS.progress_of_a_long_mail(world, own, eq)
	local long = ("0123456789\r\n"):rep(200000)
	own.put(plain("long") .. long)
	local mail, content, heard = list(world, own)[1], nil, {}
	local running = mail.read(function(result)
		assert(result.is == "done", result.why)
		content = result.value
	end)
	local follow = running.follow_progress
	if follow then follow(function(progress) heard[#heard + 1] = progress end) end
	world.run(function() return content end)
	assert(#content.text > 2000000, #content.text)
	if follow then
		assert(#heard > 1, #heard)
		local last = heard[#heard]
		eq(last.unit, "bytes")
		assert(last.done > 0 and last.done <= last.total and last.total >= #long, last.total)
	end
end

local tests = neighbors.each(support, IMPLS, CHECKS)

-- What others write, which the servers above don't show.
function tests.reading_what_others_write()
	local eq = support.eq
	eq(message.words("=?ISO-8859-1?Q?Gr=F6=DFe?= is =?utf-8?B?w6TDtg==?=\t =?UTF-8?q?_x?= end"), "Größe is äö x end")
	eq(message.words("=?utf-8?B?w6TD?= =?utf-8?B?tg==?="), "äö")
	eq(message.words("no = ? words =?x?= \255"), "no = ? words =?x?= ÿ")
	local read = message.read(table.concat({ "Content-Type: multipart/mixed;", "\tboundary=\"a=b\"", "", "before", "--a=b", 'Content-Type: multipart/alternative; boundary=in', "",
		"--in", "Content-Type: text/plain; charset=windows-1252", "Content-Transfer-Encoding: quoted-printable", "", "5 =80 and a line that goes=", " on", "--in",
		"Content-Type: text/html; charset=utf-8", "", "<p>5 €</p>", "--in--", "--a=b", "Content-Type: application/pdf; name*0*=utf-8''%C3%A4%20; name*1=b.pdf", "Content-Disposition: attachment",
		"Content-Transfer-Encoding: base64", "", "aGVs", "bG8=", "--a=b--", "after" }, "\r\n"))
	eq(read.text, "5 € and a line that goes on")
	eq(read.html, "<p>5 €</p>")
	eq(#read.attachments, 1)
	eq(read.attachments[1].name, "ä b.pdf")
	eq(read.attachments[1].content, "hello")
	eq(message.read("").text, "")
	eq(message.read("Subject: x\n\nonly text").text, "only text")
end

return tests
