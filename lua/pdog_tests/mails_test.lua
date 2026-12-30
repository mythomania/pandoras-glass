-- Mails as others write them. The mailboxes and senders themselves need real servers.
local message = require("mails.message")
local neighbors = require("pdog_tests.neighbors")
local support = ...
local tests = {}

function tests.reading_what_others_write()
	local eq, world = support.eq, neighbors.new(support)
	local tools = world.tools
	eq(message.decode_header_value("=?ISO-8859-1?Q?Gr=F6=DFe?= is =?utf-8?B?w6TDtg==?=\t =?UTF-8?q?_x?= end"), "Größe is äö x end")
	eq(message.decode_header_value("=?utf-8?B?w6TD?= =?utf-8?B?tg==?="), "äö")
	eq(message.decode_header_value("no = ? words =?x?= \255"), "no = ? words =?x?= ÿ")
	local read = message.read(tools, table.concat({ "Content-Type: multipart/mixed;", "\tboundary=\"a=b\"", "", "before", "--a=b", 'Content-Type: multipart/alternative; boundary=in', "",
		"--in", "Content-Type: text/plain; charset=windows-1252", "Content-Transfer-Encoding: quoted-printable", "", "5 =80 and a line that goes=", " on", "--in",
		"Content-Type: text/html; charset=utf-8", "", "<p>5 €</p>", "--in--", "--a=b", "Content-Type: application/pdf; name*0*=utf-8''%C3%A4%20; name*1=b.pdf", "Content-Disposition: attachment",
		"Content-Transfer-Encoding: base64", "", "aGVs", "bG8=", "--a=b--", "after" }, "\r\n"))
	eq(read.text, "5 € and a line that goes on")
	eq(read.html, "<p>5 €</p>")
	eq(#read.attachments, 1)
	eq(read.attachments[1].name, "ä b.pdf")
	eq(world.value(read.attachments[1].read), "hello")
	eq(message.read(tools, "").text, "")
	local persons = { recipients = { { name = "Ann", address = "ann@example.org" } }, copy_recipients = {}, hidden_recipients = {}, subject = "x" }
	local draft, losses = message.draft("Reply-To: <other@x>\r\nIn-Reply-To: <2@x>\r\nReferences: <1@x>\r\n <2@x>\r\nContent-Type: text/html\r\n\r\n<img src=\"cid:1\">", persons)
	eq(draft.text .. draft.html, '<img src="cid:1">')
	eq(draft.replies_to.message_id .. table.concat(draft.replies_to.earlier_message_ids), "<2@x><1@x>")
	eq(#losses, 2)
	eq(message.read(tools, "Subject: x\n\nonly text").text, "only text")
	world.close()
end

return tests
