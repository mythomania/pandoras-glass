-- The mailboxes and senders of mail: the same tests for each impl of lua/mails/mail.lua, against real servers. STALWART and MAILPIT say where these are.
local json = require("web.json")
local message = require("mails.message")
local neighbors = require("neighbors")
local results = require("results")
local support = ...
local text_of = function(name) return support.read(support.root .. "/data/net/" .. name) end

local ANN, BOB = { name = "Ann \"the\" Ä, B.", address = "ann@example.org" }, { name = "", address = "bob@example.org" }

-- make(world) -> { mailbox: Bob's, sender: Ann's, put(bytes): a mail that comes to Bob from elsewhere, leave(): the server of the mailbox goes away }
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

function IMPLS.with_imap_and_smtp(world)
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
	return { mailbox = require("mails.imap")({ tools = world.tools, connection = session(), name = "INBOX" }), server = server,
		sender = require("mails.smtp")({ tools = world.tools, connection = smtp(world, ports.smtp, { user = "ann", password = "made up" }), from = ANN }),
		put = function(bytes) call(world, other, "append", { mailbox = "INBOX", literal = bytes }) end }
end

local function mailpit(world, make_sender)
	local http, port, own = world.port(), world.port(), world.directory()
	local server = world.serve(world.need("mailpit", "MAILPIT"), { "--listen", "127.0.0.1:" .. http, "--smtp", "127.0.0.1:" .. port, "--database", own.path .. "/mails.db", "--disable-version-check" }, {}, http)
	local read = assert(require("net.openapi").read(assert(json.read(text_of("mailpit.json"), 100))))
	local connection = require("net.routes").connect(world.tools, world.to(http), read.about, read.routes, { base = "", headers = {} })
	local module, by_smtp = require("mails.mailpit"), smtp(world, port, nil)
	return { mailbox = module.mailbox({ tools = world.tools, connection = connection, poll_ms = 100 }), server = server,
		sender = make_sender and make_sender(by_smtp) or module.sender({ tools = world.tools, connection = connection, from = ANN }),
		put = function(bytes) call(world, by_smtp, "send", { from = "x@example.org", to = json.read('["bob@example.org"]'), message = bytes }) end }
end
IMPLS.with_mailpit = function(world) return mailpit(world, nil) end
IMPLS.with_mailpit_and_smtp = function(world) return mailpit(world, function(connection)
	return require("mails.smtp")({ tools = world.tools, connection = connection, from = ANN })
end) end
IMPLS.with_mailpit_watched = function(world)
	local own, watched = mailpit(world, nil), require("mails.mail_watched")
	own.mailbox, own.sender = watched.Mailbox(own.mailbox, world.watcher), watched.MailSender(own.sender, world.watcher)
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
	world.value(mails[2].remove)
	now = list(world, own)
	eq(#now, 2)
	eq(now[1].subject .. now[2].subject, "threeone")
	eq(world.ask(mails[2].read).is, "failed")
	eq(world.ask(mails[2].mark_as_read).is, "failed")
	eq(world.ask(mails[2].remove).is, "done")
	eq(#list(world, own), 2)
end

function CHECKS.many(world, own, eq)
	for i = 1, 120 do own.put(plain("m" .. i)) end
	local first = world.value(own.mailbox.list_mails)
	assert(first.list_more, "all at once")
	-- What moves the others between two parts.
	own.put(plain("later"))
	world.value(first.items[1].remove)
	world.value(first.items[2].remove)
	world.value(first.items[#first.items].remove)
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
	world.value(list(world, own)[1].remove)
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
