-- The line between a page and this computer (web.line), who is let in (web.devices), and both over sockets (web.server).
-- It listens on ports of this machine that are free.
local changes = require("things.changes")
local devices_of = require("web.devices")
local files_of = require("web.files")
local frames = require("web.frames")
local hash = require("web.hash")
local http = require("web.http")
local inflate = require("inflate")
local json = require("web.json")
local lines = require("web.line")
local connections = require("linux.connections")
local libc = require("c.libc")
local listeners = require("linux.listeners")
local memories = require("bind.memory")
local noted = require("everything_tests.noted")
local servers = require("web.server")
local sockets_of = require("linux.sockets")
local values = require("web.values")

--: Support = { connections = Function({ Function({ String }, {}) }, { sockets_of.M, OneOf(String, Number, Boolean, Map(String, String)), Function({}, { sockets_of.Socket, sockets_of.Socket }) }), libc = libc.Library, memory = memories.Memory, setting = Function({ String, Number }, { Number }) }
--: extends(connections.Connection, servers.Connection)
--: extends(listeners.Listener, servers.Listener)
local support = ... or error("lua/everything_tests/run.lua runs this", 0)
--: is(support, Support)

local function eq(got, want, what)
	--: is(got, Optional(json.Json))
	--: is(want, Optional(OneOf(String, Number, Boolean)))
	--: is(what, Optional(String))
	if got ~= want then error((what and what .. ": " or "") .. "expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end
--: is_function(eq, { Optional(json.Json), Optional(OneOf(String, Number, Boolean)), Optional(String) }, {})
local function has(text, part)
	--: is(text, Optional(String))
	--: is(part, String)
	if not text or not text:find(part, 1, true) then error("no " .. part .. " in " .. tostring(text), 2) end
end
--: is_function(has, { Optional(String), String }, {})

local T = {}

function T.hashes()
	eq(hash.hex(hash.sha1("abc")), "a9993e364706816aba3e25717850c26c9cd0d89d")
	eq(hash.hex(hash.sha256("abc")), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
	eq(hash.hex(hash.sha256("")), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
	eq(hash.hex(hash.sha256("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq")), "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
	eq(hash.hex(hash.sha1(("a"):rep(1000))), "291e9a6c66994949b57ba5e650361e98fc36b1ba")
	-- RFC 6455, section 1.3
	eq(hash.base64(hash.sha1("dGhlIHNhbXBsZSBub25jZQ==258EAFA5-E914-47DA-95CA-C5AB0DC85B11")), "s3pPLMBiTxaQ9kYGzzhZRbK+xOo=")
	-- From RFC 4648, and then of every length, as many bytes are done at once.
	eq(hash.base64("foobar"), "Zm9vYmFy") eq(hash.base64("fooba"), "Zm9vYmE=") eq(hash.base64("foob"), "Zm9vYg==") eq(hash.base64(""), "")
	eq(hash.from_base64("Zm9v\r\nYm Fy"), "foobar") eq(hash.from_base64("Zm9vYg"), "foob") eq(hash.from_base64("Zm9vYg==Zm9v"), "foob")
	local all = {}
	for i = 0, 60 do
		local text = table.concat(all)
		eq(hash.from_base64(hash.base64(text)), text)
		eq(#hash.base64(text), math.ceil(i / 3) * 4)
		all[#all + 1] = string.char(i * 97 % 256)
	end
	eq(hash.base64("a") .. hash.base64("ab") .. hash.base64("abc"), "YQ==YWI=YWJj")
end
--: is_function(T.hashes, {}, {})

function T.json_from_strangers()
	for _, text in ipairs({ "", " ", "nul", "[1,]", "[1", "[,1]", "{", '{"a"}', '{"a":1,}', '{"a":1,"a":2}', "{a:1}", "01", "1.", ".5", "+1", "1e999", "-", "0x10", "nan", "1 2",
		'"', '"\n"', '"\\x"', '"\\u12"', '"\\ud800"', '"\\ud800\\u0041"', '"\\udc00"', "'a'", "[1]]", ("["):rep(33) .. ("]"):rep(33), ("["):rep(100000) }) do
		eq(json.read(text), nil, text:sub(1, 40))
	end
	eq(json.read('"\\u0041\\ud83d\\ude00\\n"'), "A😀\n") eq(json.read(" -1.5e2 "), -150) eq(json.read("false"), false)
	eq(1 / (json.read("-0") == 0 and 0 or 1) > 0, true)
	assert(json.read(("["):rep(32) .. ("]"):rep(32)))
	eq(json.text('a"\\\0\n'), '"a\\"\\\\\\u0000\\u000a"') eq(json.number(0.1), "0.1") eq(json.number(2 ^ 52), "4503599627370496")
	for _, s in ipairs({ "\255", "\192\128", "\224\128\128", "\237\160\128", "\244\144\128\128", "a\195", "\128" }) do eq(json.is_utf8(s), false) end
	for _, s in ipairs({ "", "abc", "é日😀x", "\237\159\191", "\244\143\191\191" }) do eq(json.is_utf8(s), true) end
	for _, n in ipairs({ 0 / 0, 1 / 0, -1 / 0 }) do eq(attempt(function() return json.number(n) end), nil) end
end
--: is_function(T.json_from_strangers, {}, {})

function T.values_from_strangers()
	local function reads(text, how)
		--: is(text, String)
		--: is(how, Function({ json.Json }, {}))
		return attempt(function()
			how(json.read(text) or error("not JSON"))
			return true
		end) == true
	end
	--: is_function(reads, { String, Function({ json.Json }, {}) }, { Boolean })
	local every = { '"a"', "1", "true", "null", "[1,null]", '{"a":1}' }
	for right, how in ipairs({ function(v) values.text(v) end, function(v) values.number(v) end, function(v) values.boolean(v) end,
		function(v) assert(values.is_nil(v)) end, function(v) eq(#values.items(v), 2) end, function(v) values.only(values.fields(v), { a = true }) end }) do
		for i, text in ipairs(every) do eq(reads(text, how), i == right, text .. " for " .. (every[right] or "")) end
	end
	eq(reads('{"a":1,"b":2}', function(v) values.only(values.fields(v), { a = true }) end), false) eq(reads("[1]", function(v) values.count(values.items(v), 2) end), false)
	eq(values.is_nil(nil), true) eq(attempt(function() return values.text(nil) end), nil)
end
--: is_function(T.values_from_strangers, {}, {})

-- Songs as they'd be handed out -------------------------------------------------------------------------

--: Songs = { titles = Map(String, String), changes = changes.Changes, waiting = List(lines.Answer), ends = List(lines.End), done = List(String), during = Function({ String }, {}) }

local function songs_of()
	local waiting, ends, done, during = {}, {}, {}, function() end
	--: is(waiting, List(lines.Answer))
	--: is(ends, List(lines.End))
	--: is(done, List(String))
	--: is(during, Function({ String }, {}))
	local songs = { titles = { a = "Blue", b = "Green" }, changes = changes.new(), waiting = waiting, ends = ends, done = done, during = during }
	--: is(songs, Songs)
	return songs
end
--: is_function(songs_of, {}, { Songs })

-- As the build writes it for the type of the songs.
local function things_of(songs)
	--: is(songs, Songs)
	local get = { kind = "read", prepare = function(given)
		values.count(given, 1)
		local id = values.text(given[1])
		return function()
			songs.changes:read(id)
			if id == "bad" then error("/home/secret can't be read") end
			if id == "slow" and not songs.titles.slow then return nil end
			local title = songs.titles[id]
			return title and json.text(title) or "null"
		end
	end }
	--: is(get, lines.Reading)
	local rename = { kind = "change", prepare = function(given)
		values.count(given, 2)
		local id, to = values.text(given[1]), values.text(given[2])
		return function(ended)
			songs.during(id)
			songs.done[#songs.done + 1] = id .. "=" .. to
			if to == "" then return ended("A title can't be empty.") end
			if to == "boom" then error("/home/secret is full") end
			local function change()
				songs.titles[id] = to
				songs.changes:wrote(id)
			end
			--: is_function(change, {}, {})
			if to:sub(1, 5) == "later" then
				songs.ends[#songs.ends + 1] = function(why)
					if not why then change() end
					ended(why)
				end
				return
			end
			change()
			ended(nil)
		end
	end }
	--: is(rename, lines.Changing)
	local all = { kind = "ask", prepare = function(given)
		values.count(given, 0)
		return function(answer) songs.waiting[#songs.waiting + 1] = answer end
	end }
	--: is(all, lines.Asking)
	local things = { songs = { get = get, rename = rename, all = all } }
	--: is(things, lines.Things)
	return things
end
--: is_function(things_of, { Songs }, { lines.Things })

-- A page on a line without sockets. came: messages that the line gets; got: what it said; code: why it ended.
--: Clock = { now = Number }
--: Tab = { came = List(String), got = List(String), code = Optional(Number), unsent = Number, connection = Optional(lines.Connection) }
--: Desk = { songs = Songs, line = lines.Line, clock = Clock, log = List(String), noted = noted.Noted }

local function desk_of(saved, songs)
	--: is(saved, Optional(noted.Saved))
	--: is(songs, Optional(Songs))
	local clock, log = { now = 0 }, {}
	--: is(clock, Clock)
	--: is(log, List(String))
	local its, kept = songs or songs_of(), noted.new(saved)
	return { songs = its, clock = clock, log = log, noted = kept, line = lines.new({ things = function() return things_of(its) end, stamp = "s1", now_ms = function() return clock.now end,
		log = function(message) log[#log + 1] = message end, soon = function() end, records = kept.records }) }
end
--: is_function(desk_of, { Optional(noted.Saved), Optional(Songs) }, { Desk })

local function tab_of(desk, device)
	--: is(desk, Desk)
	--: is(device, String)
	local came, got = {}, {}
	--: is(came, List(String))
	--: is(got, List(String))
	local tab = { came = came, got = got, code = nil, unsent = 0, connection = nil }
	--: is(tab, Tab)
	tab.connection = desk.line:connect(device, { next = function() return (table.remove(tab.came, 1)) end, send = function(text)
		eq(tab.code, nil, "said something after the end")
		tab.got[#tab.got + 1] = text
	end, unsent = function() return tab.unsent end, close = function(code) tab.code = code end })
	return tab
end
--: is_function(tab_of, { Desk, String }, { Tab })

-- What the computer says to that, all in one text.
local function say(desk, tab, message)
	--: is(desk, Desk)
	--: is(tab, Tab)
	--: is(message, String)
	tab.got = {}
	tab.came[#tab.came + 1] = message
	desk.line:turn()
	return table.concat(tab.got, " ")
end
--: is_function(say, { Desk, Tab, String }, { String })

local P1, P2 = ("a1"):rep(16), ("b2"):rep(16)
local function hello(page, known, sent)
	--: is(page, String)
	--: is(known, Number)
	--: is(sent, Number)
	return ('["hello","s1","%s",%d,%d]'):format(page, known, sent)
end
--: is_function(hello, { String, Number, Number }, { String })

function T.reading_and_changing()
	local desk = desk_of()
	local one, other = tab_of(desk, "d1"), tab_of(desk, "d2")
	eq(say(desk, one, "[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]]]'), '[["hello",0],["value",1,"Blue"]]')
	eq(say(desk, other, "[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]],["read",2,"songs","get",["x"]]]'), '[["hello",0],["value",1,"Blue"],["value",2,null]]')
	-- Everybody hears of it, and the one who did it, only together with what is different.
	other.got = {}
	eq(say(desk, one, '[["change",1,"songs","rename",["a","Red"]]]'), '[["value",1,"Red"],["done",1]]')
	eq(table.concat(other.got), '[["value",1,"Red"]]')
	-- The same value isn't said again. A change of the program's own is.
	eq(say(desk, one, '[["known",1],["change",2,"songs","rename",["a","Red"]]]'), '[["done",2]]')
	desk.songs.titles.a = "Own" desk.songs.changes:wrote("a") eq(say(desk, one, "[]"), '[["value",1,"Own"]]')
	eq(say(desk, one, '[["change",3,"songs","rename",["a",""]]]'), '[["refused",3,"A title can\'t be empty."]]')
	-- Why something failed is only for the program's log.
	eq(say(desk, one, '[["change",4,"songs","rename",["a","boom"]],["read",2,"songs","get",["bad"]]]'), '[["failed","read",2],["refused",4,""]]')
	has(table.concat(desk.log, "\n"), "/home/secret is full") has(table.concat(desk.log, "\n"), "/home/secret can't be read")
	-- What isn't there yet is said when it is.
	eq(say(desk, one, '[["read",3,"songs","get",["slow"]]]'), "")
	desk.songs.titles.slow = "Here" desk.songs.changes:wrote("slow") eq(say(desk, one, "[]"), '[["value",3,"Here"]]')
	eq(say(desk, one, '[["drop",[1,3]]]'), "")
	desk.songs.titles.a = "Unseen" desk.songs.changes:wrote("a") eq(say(desk, one, "[]"), "")
end
--: is_function(T.reading_and_changing, {}, {})

-- No message can say another device: each does only what its own things do.
function T.each_device_is_handed_its_own()
	local clock, made, named = { now = 0 }, {}, {}
	--: is(clock, Clock)
	--: is(made, Map(String, Songs))
	--: is(named, List(String))
	local line = lines.new({ things = function(device)
		named[#named + 1] = device
		local its = songs_of()
		made[device] = its
		return things_of(its)
	end, stamp = "s1", now_ms = function() return clock.now end, log = function(message) error(message, 0) end, soon = function() end, records = nil })
	local desk = { songs = songs_of(), line = line, clock = clock, log = named, noted = noted.new(nil) }
	--: is(desk, Desk)
	local first = line:first("d1", { '["songs","get",["a"]]', '["songs","get",["slow"]]', '["songs","get",["x"]]' })
	eq(first, '[["songs","get",["a"],"Blue"],["songs","get",["x"],null]]', "what a page brings along, without what isn't there yet")
	local one, two, other = tab_of(desk, "d1"), tab_of(desk, "d1"), tab_of(desk, "d2")
	eq(table.concat(named, " "), "d1 d2", "once for each device")
	for _, tab in ipairs({ one, two, other }) do say(desk, tab, "[" .. hello(tab == two and P2 or P1, 0, 0) .. "]") end
	eq(say(desk, one, '[["change",1,"songs","rename",["a","Red"]]]'), '[["done",1]]')
	eq(say(desk, two, '[["read",1,"songs","get",["a"]]]'), '[["value",1,"Red"]]')
	eq(say(desk, other, '[["read",1,"songs","get",["a"]]]'), '[["value",1,"Blue"]]')
	-- Whoever comes in anew under the same name gets others.
	line:forget("d1") eq(one.code, 4001)
	eq(line:first("d1", { '["songs","get",["a"]]' }), '[["songs","get",["a"],"Blue"]]') eq(table.concat(named, " "), "d1 d2 d1")
	for text, why in pairs({ ['["songs","rename",["a","b"]]'] = "not a reading", ['["songs","none",[]]'] = "nothing of this name is handed out",
		['["songs","get",[1]]'] = "not what was expected" }) do
		local ok, said = attempt(function() return line:first("d1", { text }) end)
		eq(ok, nil) has(said, why)
	end
end
--: is_function(T.each_device_is_handed_its_own, {}, {})

function T.asking()
	local desk = desk_of()
	local one = tab_of(desk, "d1")
	eq(say(desk, one, "[" .. hello(P1, 0, 0) .. ',["ask",1,"songs","all",[]],["ask",2,"songs","all",[]]]'), '[["hello",0]]')
	local first, second = desk.songs.waiting[1], desk.songs.waiting[2]
	assert(first and second)
	local function value() return '["a","b"]' end
	--: is_function(value, {}, { String })
	second(value) second(value)
	eq(say(desk, one, "[]"), '[["answer",2,["a","b"]]]')
	first(function() return json.text("\255") end) eq(say(desk, one, "[]"), '[["failed","ask",1]]')
	-- An answer after the end reaches nobody.
	eq(say(desk, one, '[["ask",3,"songs","all",[]]]'), "")
	desk.line:forget("d1") eq(one.code, 4001)
	local third = desk.songs.waiting[3]
	assert(third)
	third(value) desk.line:turn()
end
--: is_function(T.asking, {}, {})

-- What a page did just before the line broke is done once, and its answer comes later.
function T.a_line_that_breaks()
	local desk = desk_of()
	local one = tab_of(desk, "d1")
	say(desk, one, "[" .. hello(P1, 0, 0) .. ',["change",1,"songs","rename",["a","Red"]],["change",2,"songs","rename",["a",""]]]')
	local connection = one.connection
	assert(connection)
	connection:gone()
	local again = tab_of(desk, "d1")
	eq(say(desk, again, "[" .. hello(P1, 0, 3) .. "]"), '[["hello",2],["done",1],["refused",2,"A title can\'t be empty."]]')
	eq(say(desk, again, '[["change",2,"songs","rename",["a",""]],["change",3,"songs","rename",["b","x"]]]'), '[["refused",2,"A title can\'t be empty."],["done",3]]')
	eq(table.concat(desk.songs.done, " "), "a=Red a= b=x")
	-- The same page a second time: only the newer counts.
	local third = tab_of(desk, "d1")
	eq(say(desk, third, "[" .. hello(P1, 1, 3) .. "]"), '[["hello",3],["refused",2,"A title can\'t be empty."],["done",3]]')
	eq(again.code, 4002)
	-- After a new start, with what was saved together with the songs, and without it.
	local saved = desk.noted.out()
	eq(say(desk, third, '[["change",4,"songs","rename",["b","y"]]]'), '[["done",4]]')
	local new = desk_of(saved, desk.songs)
	local fourth = tab_of(new, "d1")
	eq(say(new, fourth, "[" .. hello(P1, 3, 4) .. "]"), '[["hello",3]]', "saved before the last one")
	local lost = tab_of(new, "d1")
	eq(say(new, lost, "[" .. hello(P1, 4, 4) .. "]"), '[["hello",null]]', "it was told of what is lost")
	local empty = desk_of(nil, desk.songs)
	local fifth = tab_of(empty, "d1")
	eq(say(empty, fifth, "[" .. hello(P2, 0, 1) .. "]"), '[["hello",null]]')
	eq(say(empty, fifth, '[["read",1,"songs","get",["b"]]]'), '[["value",1,"y"]]', "it can still read")
	say(empty, fifth, '[["change",1,"songs","rename",["b","z"]]]') eq(fifth.code, 4000)
	local stamp = tab_of(empty, "d1")
	say(empty, stamp, '[["hello","s2","' .. P2 .. '",0,0],["change",1,"songs","rename",["b","z"]]]') eq(stamp.code, 4003) eq(desk.songs.titles.b, "y")
end
--: is_function(T.a_line_that_breaks, {}, {})

-- Something else is storing, or it's very much, so it takes a while until a change is done. What the page changes after it waits, and only that page.
-- What it reads and asks is answered.
function T.a_change_that_ends_later()
	local desk = desk_of()
	local one, two = tab_of(desk, "d1"), tab_of(desk, "d1")
	say(desk, two, "[" .. hello(P2, 0, 0) .. "]")
	eq(say(desk, one, "[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]],["change",1,"songs","rename",["a","later"]],["read",2,"songs","get",["a"]],["change",2,"songs","rename",["a",""]]]'),
		'[["hello",0],["value",1,"Blue"],["value",2,"Blue"]]')
	eq(say(desk, one, '[["read",3,"songs","get",["b"]],["change",3,"songs","rename",["a","later too"]]]'), '[["value",3,"' .. (desk.songs.titles.b or "") .. '"]]')
	eq(say(desk, two, '[["change",1,"songs","rename",["b","x"]]]'), '[["done",1]]', "another page doesn't wait")
	-- It says that it's still there, and hears the same.
	desk.clock.now = 40000 say(desk, one, "[]") desk.clock.now = 50000 desk.line:turn() eq(one.code, nil)
	one.got = {}
	local first = desk.songs.ends[1]
	assert(first) first(nil)
	eq(say(desk, one, "[]"), '[["value",1,"later"],["value",2,"later"],["done",1],["refused",2,"A title can\'t be empty."]]')
	eq(table.concat(desk.songs.done, " "), "a=later b=x a= a=later too", "the next one comes after this one")
	first("twice") desk.line:turn()
	-- The line breaks while one is open: it isn't begun again, and its end comes over the new one.
	desk.line:turn() eq(#desk.songs.done, 4)
	local connection = one.connection
	assert(connection) connection:gone()
	local again = tab_of(desk, "d1")
	eq(say(desk, again, "[" .. hello(P1, 2, 3) .. ',["read",1,"songs","get",["a"]]]'), '[["hello",3],["value",1,"later"]]', "it can read meanwhile")
	local second = desk.songs.ends[2]
	assert(second) second("No.")
	eq(say(desk, again, "[]"), '[["refused",3,"No."]]') eq(#desk.songs.done, 4)
	-- What was noted is how it ended, and not that it was open.
	local page = (desk.noted.out().d1 or {})[P1]
	eq(page and page.last, 3) eq(page and page.answers[3], '["refused",3,"No."]')
	-- Its device is ended meanwhile: nothing of it is noted any more.
	say(desk, again, '[["change",4,"songs","rename",["a","later"]]]') desk.line:turn() desk.line:forget("d1")
	local third = desk.songs.ends[3]
	assert(third) third(nil) desk.line:turn() assert(not desk.noted.out().d1)
end
--: is_function(T.a_change_that_ends_later, {}, {})

-- A page doesn't wait for ever for somebody who forgets to say how it ended.
function T.a_change_that_never_says_how_it_ended()
	local desk = desk_of()
	local one = tab_of(desk, "d1")
	eq(say(desk, one, "[" .. hello(P1, 0, 0) .. ',["change",1,"songs","rename",["a","later"]],["change",2,"songs","rename",["a","x"]]]'), '[["hello",0]]')
	desk.clock.now = 40000 say(desk, one, "[]")
	desk.clock.now = 59000 desk.line:turn() eq(#desk.songs.done, 1) eq(one.code, nil)
	one.got = {}
	desk.clock.now = 60000 desk.line:turn()
	eq(table.concat(one.got), '[["refused",1,"The connection timed out. The change may or may not have been made."],["done",2]]')
	local first = desk.songs.ends[1]
	assert(first) first(nil)
	eq(say(desk, one, "[]"), "", "too late")
end
--: is_function(T.a_change_that_never_says_how_it_ended, {}, {})

-- One of which it's certain that its end will be told, such as a large one, takes as long as it takes.
function T.a_change_that_takes_very_long()
	local desk = desk_of()
	local one, is_going = tab_of(desk, "d1"), true
	desk.line.is_going = function() return is_going end
	--: is_function(desk.line.is_going, {}, { Boolean })
	say(desk, one, "[" .. hello(P1, 0, 0) .. ',["change",1,"songs","rename",["a","later"]],["change",2,"songs","rename",["a","x"]]]')
	one.got = {}
	for i = 1, 9 do
		desk.clock.now = i * 30000 say(desk, one, "[]")
	end
	eq(#desk.songs.done, 1)
	is_going = false
	for i = 10, 11 do
		desk.clock.now = i * 30000 say(desk, one, "[]")
	end
	assert(table.concat(one.got):find('["refused",1,"The connection timed out', 1, true)) eq(#desk.songs.done, 2)
end
--: is_function(T.a_change_that_takes_very_long, {}, {})

-- Many of them don't fill the memory while the first one takes long.
function T.a_page_that_changes_too_much_meanwhile()
	local desk = desk_of()
	local one = tab_of(desk, "d1")
	say(desk, one, "[" .. hello(P1, 0, 0) .. ',["change",1,"songs","rename",["a","later"]]]')
	for n = 2, 65 do say(desk, one, '[["change",' .. n .. ',"songs","rename",["a","x"]]]') end
	eq(one.code, nil) say(desk, one, '[["change",66,"songs","rename",["a","x"]]]') eq(one.code, 4000)
end
--: is_function(T.a_page_that_changes_too_much_meanwhile, {}, {})

-- If the program were killed before that is noted, the page would know more than the next one.
function T.an_end_is_told_once_it_is_noted()
	local desk = desk_of()
	local records, waiting = desk.noted.records, {}
	--: is(waiting, List(Function({}, {})))
	local put = records.put
	records.put = function(device, id, page, ended)
		waiting[#waiting + 1] = function() put(device, id, page, ended) end
	end
	--: is_function(records.put, { String, String, lines.Page, Function({}, {}) }, {})
	local one = tab_of(desk, "d1")
	eq(say(desk, one, "[" .. hello(P1, 0, 0) .. ',["change",1,"songs","rename",["a","x"]],["change",2,"songs","rename",["a",""]]]'), '[["hello",0]]')
	eq(table.concat(desk.songs.done, " "), "a=x a=", "both are done")
	-- Neither is it told to the page when it comes again.
	local connection = one.connection
	assert(connection) connection:gone()
	local again = tab_of(desk, "d1")
	eq(say(desk, again, "[" .. hello(P1, 0, 2) .. "]"), '[["hello",2]]')
	for _, f in ipairs(waiting) do f() end
	eq(say(desk, again, "[]"), '[["done",1],["refused",2,"A title can\'t be empty."]]')
	eq(say(desk, again, "[]"), "", "once")
end
--: is_function(T.an_end_is_told_once_it_is_noted, {}, {})

-- What isn't noted could be done twice, so it isn't done at all.
function T.a_change_that_cannot_be_noted()
	local desk = desk_of()
	desk.noted.records.begins = function(_, _, _, ended) ended("This couldn't be stored: the disk is full") end
	eq(say(desk, tab_of(desk, "d1"), "[" .. hello(P1, 0, 0) .. ',["change",1,"songs","rename",["a","x"]]]'), '[["hello",0],["refused",1,"This couldn\'t be stored: the disk is full"]]')
	eq(#desk.songs.done, 0)
end
--: is_function(T.a_change_that_cannot_be_noted, {}, {})

-- It counts at once: for the rest of the message, and for all pages of the device.
function T.ending_a_device_while_it_is_being_served()
	local desk = desk_of()
	local one, two, other = tab_of(desk, "d1"), tab_of(desk, "d1"), tab_of(desk, "d2")
	say(desk, one, "[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]]]') say(desk, two, "[" .. hello(P2, 0, 0) .. ',["read",1,"songs","get",["a"]]]')
	say(desk, other, "[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]]]')
	eq(desk.line:pages("d1"), 2)
	desk.songs.during = function(id)
		if id == "a" then desk.line:forget("d1") end
	end
	one.got, two.got, other.got = {}, {}, {}
	two.came = { '[["change",1,"songs","rename",["b","Two"]]]' }
	eq(say(desk, one, '[["change",1,"songs","rename",["b","One"]],["change",2,"songs","rename",["a","Last"]],["change",3,"songs","rename",["b","Late"]]]'), "")
	desk.line:turn()
	-- What was done before the end stays done, also what ended it; nothing after it.
	eq(table.concat(desk.songs.done, " "), "b=One a=Last")
	eq(one.code, 4001) eq(two.code, 4001) eq(#two.got, 0) eq(other.code, nil) eq(desk.line:pages("d1"), 0)
	eq(table.concat(other.got), '[["value",1,"Last"]]')
	assert(not desk.noted.out().d1)
	-- Also when somebody else does it, between two pages of one turn.
	desk.songs.during = function() desk.line:forget("d2") end
	--: is_function(desk.songs.during, {}, {})
	other.got = {}
	local third = tab_of(desk, "d3")
	table.insert(other.came, '[["change",1,"songs","rename",["b","Never"]]]')
	eq(say(desk, third, "[" .. hello(P1, 0, 0) .. ',["change",1,"songs","rename",["b","Third"]]]'), '[["hello",0],["done",1]]')
end
--: is_function(T.ending_a_device_while_it_is_being_served, {}, {})

function T.a_slow_line_gets_the_newest()
	local desk = desk_of()
	local one = tab_of(desk, "d1")
	say(desk, one, "[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]]]')
	one.unsent = 70000
	for i = 1, 100 do
		desk.songs.titles.a = "t" .. i
		desk.songs.changes:wrote("a")
		eq(say(desk, one, "[]"), "")
	end
	eq(say(desk, one, '[["change",1,"songs","rename",["b","x"]]]'), "")
	one.unsent = 0
	eq(say(desk, one, "[]"), '[["value",1,"t100"],["done",1]]')
end
--: is_function(T.a_slow_line_gets_the_newest, {}, {})

function T.who_is_silent_is_gone()
	local desk = desk_of()
	local one = tab_of(desk, "d1")
	say(desk, one, "[" .. hello(P1, 0, 0) .. "]")
	one.got = {}
	desk.clock.now = 14999 eq(desk.line:turn(), 1000) eq(#one.got, 0)
	desk.clock.now = 15000 desk.line:turn() eq(table.concat(one.got), "[]")
	desk.clock.now = 44999 desk.line:turn() eq(one.code, nil)
	desk.clock.now = 45000 desk.line:turn() eq(one.code, 1001) eq(desk.line:turn(), nil)
end
--: is_function(T.who_is_silent_is_gone, {}, {})

function T.what_ends_a_connection()
	local start, change = "[" .. hello(P1, 0, 0) .. ",", '["change",1,"songs","rename",["a","x"]]'
	for _, message in ipairs({ "", "{}", "5", "[5]", "[[]]", '[["hello"]]', '[["read",1,"songs","get",["a"]]]', '[["hello","s1","zz",0,0]]', '[["hello","s1","' .. P1:upper() .. '",0,0]]',
		'[["hello","s1","' .. P1 .. '",2,1]]', '[["hello","s1","' .. P1 .. '",-1,0]]', '[["hello","s1","' .. P1 .. '",0.5,1]]', start .. hello(P1, 0, 0) .. "]", start .. '["bye"]]', start .. '["__index",1]]',
		start .. '["read",2,"songs","get",["a"]]]', start .. '["read",1,"songs","get",[]]]', start .. '["read",1,"songs","get",["a","b"]]]', start .. '["read",1,"songs","get",[1]]]',
		start .. '["read",1,"songs","get",["a"],1]]', start .. '["read",1,"songs","rename",["a","x"]]]', start .. '["read",1,"songs","changes",[]]]', start .. '["read",1,"songs","__index",[]]]',
		start .. '["read",1,"nothing","get",["a"]]]', start .. '["read",1,["songs"],"get",["a"]]]', start .. '["ask",1,"songs","get",["a"]]]', start .. '["change",1,"songs","get",["a"]]]',
		start .. '["change",2,"songs","rename",["a","x"]]]', start .. '["change",0,"songs","rename",["a","x"]]]', start .. '["known",1]]', start .. '["drop",[1]]]', start .. '["drop",1]]',
		start .. change .. ',["known",1],' .. change .. "]", start .. change .. ',["known",1],["known",2]]' }) do
		local desk = desk_of()
		local one, other = tab_of(desk, "d1"), tab_of(desk, "d2")
		say(desk, one, message)
		eq(one.code, 4000, message) eq(#desk.log, 1) eq(other.code, nil)
		if (desk.log[1] or ""):find("%.lua:") then error("a mistake of our own: " .. (desk.log[1] or "")) end
	end
	-- More than there may be.
	local function many(from, to, entry)
		--: is(from, Number)
		--: is(to, Number)
		--: is(entry, String)
		local all = {}
		--: is(all, List(String))
		for i = from, to do all[#all + 1] = (entry:gsub("N", ("%d"):format(i))) end
		return table.concat(all, ",")
	end
	--: is_function(many, { Number, Number, String }, { String })
	local limits = { { 4096, '["read",N,"songs","get",["a"]]' }, { 64, '["change",N,"songs","rename",["a","N"]]' }, { 32, '["ask",N,"songs","all",[]]' } }
	--: is(limits, List({ Number, String }))
	for _, one in ipairs(limits) do
		local desk = desk_of()
		local tab = tab_of(desk, "d1")
		say(desk, tab, start .. many(1, one[1], one[2]) .. "]") eq(tab.code, nil)
		say(desk, tab, "[" .. many(one[1] + 1, one[1] + 1, one[2]) .. "]") eq(tab.code, 4000, one[2])
	end
	-- A device has a certain number of pages; the one not seen for the longest time goes.
	local desk = desk_of()
	local first = tab_of(desk, "d1")
	for i = 1, 17 do say(desk, i == 1 and first or tab_of(desk, "d1"), "[" .. hello(("%032x"):format(i), 0, 0) .. "]") end
	eq(first.code, 4000) eq(desk.line:pages("d1"), 16)
end
--: is_function(T.what_ends_a_connection, {}, {})

local seed = support.setting("SEED", 1)
local function random(n)
	--: is(n, Number)
	seed = (seed * 16807) % 2147483647
	return seed % n
end
--: is_function(random, { Number }, { Number })

-- Right messages with bytes changed, doubled, left out: they are done or refused, and nothing else ends.
function T.nonsense_on_the_line()
	local PIECES = { '"', "[", "]", ",", "{", "}", "null", "1", "-1", "1e9", '"a"', '"songs"', '"get"', '["change",1,"songs","rename",["a","x"]]', '["known",1]', "\\u0000", "\255", ":", "true" }
	--: is(PIECES, List(String))
	for _ = 1, support.setting("COUNT", 3000) do
		local desk = desk_of()
		local one, other = tab_of(desk, "d1"), tab_of(desk, "d2")
		say(desk, other, "[" .. hello(P2, 0, 0) .. ',["read",1,"songs","get",["b"]]]')
		for _, message in ipairs({ "[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]],["ask",1,"songs","all",[]]]',
			'[["change",1,"songs","rename",["a","Red"]],["read",2,"songs","get",["b"]],["change",2,"songs","rename",["b",""]]]', '[["known",2],["drop",[1]],["change",3,"songs","rename",["b","x"]]]' }) do
			for _ = 1, random(3) do
				local at, piece = 1 + random(#message), PIECES[1 + random(#PIECES)] or ""
				message = message:sub(1, at - 1) .. piece .. message:sub(at + random(4))
			end
			if json.is_utf8(message) then one.came[#one.came + 1] = message end
			desk.line:turn()
		end
		for _, message in ipairs(desk.log) do
			if message:find("%.lua:") and not message:find("secret", 1, true) then error("a mistake of our own: " .. message) end
		end
		for _, message in ipairs(one.got) do assert(json.read(message) ~= nil, message) end
		eq(other.code, nil) eq(say(desk, other, '[["read",2,"songs","get",["none"]]]'):find('["value",2,null]', 1, true) ~= nil, true)
	end
end
--: is_function(T.nonsense_on_the_line, {}, {})

-- Over sockets ------------------------------------------------------------------------------------------

local log = {}
--: is(log, List(String))
local sockets, _, pair = support.connections(function(message) log[#log + 1] = message end)
-- To wait with. Without its other end it would be closed.
local idle, idle_end = pair()

local function pump()
	assert(idle_end.fd)
	while true do
		local got = idle:recv(16, 0)
		if not got or not got.served then return end
	end
end
--: is_function(pump, {}, {})

local OWN = "https://machine.example"
--: House = { noted = noted.Noted, devices = Function({}, { devices_of.Saved }), songs = Songs, handing = servers.Handing, clock = Clock, come = Function({}, { sockets_of.Socket }), log = List(String) }

local listen = listeners(support.libc, support.memory, sockets, function(message) log[#log + 1] = message end)
local function connect(port)
	--: is(port, Number)
	local c = support.libc
	local fd = c.socket(c.AF_INET, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
	if not fd or not c.connect(fd, support.memory.view(string.char(c.AF_INET, 0, math.floor(port / 256), port % 256, 127, 0, 0, 1) .. ("\0"):rep(8))) then error("nothing listens at " .. port) end
	return sockets.socket(fd)
end
--: is_function(connect, { Number }, { sockets_of.Socket })

local function house_of(saved, songs, content)
	--: is(saved, Optional(House))
	--: is(songs, Optional(Songs))
	--: is(content, Optional(Function({ String, String }, { Optional(servers.Content) })))
	local clock, its, count, said, kept = { now = 0 }, songs or songs_of(), 0, {}, noted.new(saved and saved.noted.out())
	local devices = saved and saved.devices() or {}
	--: is(devices, devices_of.Saved)
	--: is(clock, Clock)
	--: is(said, List(String))
	local server = servers.new({ listen = listen, wake = function(handler, time) sockets.wake(handler, time and (time <= clock.now and 0 or nil)) end, memory = support.memory,
		now_ms = function() return clock.now end, unix_time = function() return 1000 end, random = function(n)
			count = count + 1
			return hash.sha256("secret " .. count):sub(1, n)
		end, log = function(message) said[#said + 1] = message end })
	local handing, why = server:hand_out({ name = "songs", port = 0, origins = function(port) return { OWN, "http://localhost:" .. port } end, things = function() return things_of(its) end, stamp = "s1", records = kept.records, devices = devices, keep = function(list) devices = list end,
		content = content or function(path) return path == "/" and { type = "text/html", body = "<p>Songs" } or path == "/large" and { type = "text/plain", body = ("x"):rep(3000000) } or nil end })
	if not handing then error(why or "not handed out") end
	return { songs = its, handing = handing, clock = clock, log = said, noted = kept, devices = function() return devices end, come = function()
		local socket = connect(handing.port)
		pump()
		return socket
	end }
end
--: is_function(house_of, { Optional(House), Optional(Songs), Optional(Function({ String, String }, { Optional(servers.Content) })) }, { House })

-- The kernel can hold back a small piece until the one before has been acknowledged, which takes up to 40 ms (tcp.7).
local QUIET = 60

-- All that comes, until nothing has come for a while (ms) or it is closed.
local function hear(socket, quiet)
	--: is(socket, sockets_of.Socket)
	--: is(quiet, Optional(Number))
	local parts, is_closed = {}, false
	--: is(parts, List(String))
	while true do
		pump()
		local got, why = socket:recv(1000000, quiet or QUIET)
		if not got then
			is_closed = why == "closed"
			break
		end
		if got.data == "" and not got.served then break end
		parts[#parts + 1] = got.data
	end
	return table.concat(parts), is_closed
end
--: is_function(hear, { sockets_of.Socket, Optional(Number) }, { String, Boolean })

local function request(method, path, more, body)
	--: is(method, String)
	--: is(path, String)
	--: is(more, Optional(String))
	--: is(body, Optional(String))
	return method .. " " .. path .. " HTTP/1.1\r\nHost: machine.example\r\n" .. (more or "") .. (body and ("Content-Length: %d\r\n"):format(#body) or "") .. "\r\n" .. (body or "")
end
--: is_function(request, { String, String, Optional(String), Optional(String) }, { String })

local function fetch(house, text)
	--: is(house, House)
	--: is(text, String)
	local socket = house.come()
	socket:send(text)
	local answer = hear(socket)
	socket:close()
	pump()
	return answer
end
--: is_function(fetch, { House, String }, { String })

local ORIGIN = "Origin: " .. OWN .. "\r\n"
local UPGRADE = "Upgrade: websocket\r\nConnection: keep-alive, Upgrade\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n"

-- By the cookie of each device, the path that it belongs to.
local ways = {}
--: is(ways, Map(String, String))
local function at(cookie, path)
	--: is(cookie, String)
	--: is(path, String)
	return (ways[cookie] or "") .. path
end
--: is_function(at, { String, String }, { String })

-- The cookie that a new device got.
local function enter(house)
	--: is(house, House)
	local found = house.handing:invite():match("^https://machine%.example/#(%x+)$")
	assert(found)
	local answer = fetch(house, request("POST", "/enter", ORIGIN .. "User-Agent: Telephone\r\n", found))
	has(answer, "HTTP/1.1 200 ") has(answer, "; HttpOnly; SameSite=Lax; Secure\r\n")
	local key, path = answer:match("Set%-Cookie: (key%-songs=%x+); Max%-Age=%d+; Path=/(%x+)/;")
	assert(key and path) eq(#path, 32) has(answer, "\r\n\r\n/" .. path .. "/")
	local cookie = "Cookie: " .. key .. "\r\n"
	ways[cookie] = "/" .. path
	return cookie
end
--: is_function(enter, { House }, { String })

local function masked(text, kind, is_part)
	--: is(text, String)
	--: is(kind, Optional(Number))
	--: is(is_part, Optional(Boolean))
	local n, length = #text, ""
	if n < 126 then length = string.char(128 + n)
	elseif n < 65536 then length = "\254" .. string.char(math.floor(n / 256), n % 256)
	else length = "\255\0\0\0\0" .. string.char(math.floor(n / 2 ^ 24), math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256) end
	-- With zeros as the mask, and once with others.
	if n == 0 or n > 200 then return string.char((is_part and 0 or 128) + (kind or 1)) .. length .. "\0\0\0\0" .. text end
	local bit = require("bit")
	local mask, out, i = { 17, 34, 51, 68 }, {}, 0
	--: is(mask, List(Number))
	--: is(out, List(String))
	for c in text:gmatch(".") do
		out[#out + 1] = string.char(bit.bxor(c:byte() or 0, mask[i % 4 + 1] or 0))
		i = i + 1
	end
	return string.char((is_part and 0 or 128) + (kind or 1)) .. length .. "\17\34\51\68" .. table.concat(out)
end
--: is_function(masked, { String, Optional(Number), Optional(Boolean) }, { String })

-- A page that is connected.
local function open(house, cookie)
	--: is(house, House)
	--: is(cookie, String)
	local socket = house.come()
	socket:send(request("GET", at(cookie, "/line"), ORIGIN .. UPGRADE .. cookie))
	local answer = hear(socket)
	has(answer, "HTTP/1.1 101 ") has(answer, "Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=\r\n")
	return socket, answer:match("\r\n\r\n(.*)$") or ""
end
--: is_function(open, { House, String }, { sockets_of.Socket, String })

function T.getting_in_and_being_ended()
	local house = house_of()
	-- Nobody is let in without a key, and says so in words.
	has(fetch(house, request("GET", "/")), "HTTP/1.1 200 ") has(fetch(house, request("GET", "/")), "This device isn't connected") has(fetch(house, request("GET", "/large")), "HTTP/1.1 403 ")
	has(fetch(house, request("GET", "/enter.js")), "HTTP/1.1 200 ")
	local _, code = open(house, "") eq(code, "\136\2" .. string.char(math.floor(4001 / 256), 4001 % 256))
	-- A word works once, and for five minutes.
	local word_of = house.handing:invite():match("#(.*)$") or ""
	has(fetch(house, request("POST", "/enter", ORIGIN, word_of)), "HTTP/1.1 200 ") has(fetch(house, request("POST", "/enter", ORIGIN, word_of)), "HTTP/1.1 403 ")
	word_of = house.handing:invite():match("#(.*)$") or ""
	house.clock.now = 5 * 60 * 1000 has(fetch(house, request("POST", "/enter", ORIGIN, word_of)), "HTTP/1.1 403 ")
	has(fetch(house, request("POST", "/enter", ORIGIN, "")), "HTTP/1.1 403 ")
	local cookie = enter(house)
	local page = fetch(house, request("GET", at(cookie, "/"), "Cookie: other=1; key-songs=" .. ("0"):rep(64) .. "\r\n" .. cookie))
	has(page, "HTTP/1.1 200 ") has(page, "<p>Songs") has(page, "Content-Security-Policy: default-src 'none'")
	eq(fetch(house, request("HEAD", at(cookie, "/"), cookie)):find("<p>", 1, true), nil) has(fetch(house, request("GET", at(cookie, "/none"), cookie)), "HTTP/1.1 404 ") has(fetch(house, request("PUT", at(cookie, "/"), cookie)), "HTTP/1.1 405 ")
	eq(#fetch(house, request("GET", at(cookie, "/large"), cookie)) > 3000000, true)
	local list = house.handing.devices:list()
	local device = list[2]
	assert(device and #list == 2) eq(device.says, "Telephone") eq(device.since, 1000)
	-- What is saved lets nobody in who reads it.
	eq((house.devices()[2] or error("nobody")).hash:find(cookie:match("=(%x+)") or "", 1, true), nil)
	-- Two pages of it, one with a message on its way, are ended at once.
	local one, two = open(house, cookie), open(house, cookie)
	one:send(masked("[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]]]')) eq((hear(one)), frames.text('[["hello",0],["value",1,"Blue"]]'))
	two:send(masked("[" .. hello(P2, 0, 0) .. "]")) eq((hear(two)), frames.text('[["hello",0]]'))
	eq(house.handing:pages(device.id), 2)
	house.songs.during = function() house.handing:finish(device.id) end
	--: is_function(house.songs.during, {}, {})
	two:send(masked('[["change",1,"songs","rename",["a","First"]],["change",2,"songs","rename",["a","Second"]]]'))
	eq((hear(two)), frames.close(4001)) eq((hear(one)), frames.close(4001))
	eq(house.songs.titles.a, "First")
	one:send(masked('[["change",1,"songs","rename",["a","Late"]]]')) hear(one) eq(house.songs.titles.a, "First")
	one:close() two:close()
	eq(#house.handing.devices:list(), 1) has(fetch(house, request("GET", at(cookie, "/"), cookie)), "HTTP/1.1 403 ")
	local after
	_, after = open(house, cookie) eq(after, frames.close(4001))
	house.handing:stop() eq(attempt(function() return connect(house.handing.port) end) == nil, true) eq(#house.log, 0)
end
--: is_function(T.getting_in_and_being_ended, {}, {})

-- A browser sends the key wherever that path is asked for, also to another port. So it is as secret as the key.
function T.nobody_is_told_the_path_of_a_device()
	local house = house_of()
	local cookie, other = enter(house), enter(house)
	local own, unknown = ways[cookie] or "", "/" .. ("0f"):rep(16)
	eq(own ~= ways[other], true)
	local no = fetch(house, request("GET", unknown .. "/"))
	has(no, "HTTP/1.1 403 ") has(no, "This device isn't connected") eq(no:find("0f0f", 1, true), nil)
	for _, more in ipairs({ "", other, "Cookie: key-songs=" .. ("0"):rep(64) .. "\r\n" }) do
		for _, path in ipairs({ own .. "/", own .. "/large", own .. "/none", unknown .. "/large" }) do eq(fetch(house, request("GET", path, more)), no, path .. " with " .. more) end
		-- Without a slash it's no path of any device.
		eq(fetch(house, request("GET", own, more)), fetch(house, request("GET", unknown, more)))
	end
	-- The key alone is of no use, wherever it's sent.
	eq(fetch(house, request("GET", "/large", cookie)), fetch(house, request("GET", "/large"))) eq(fetch(house, request("GET", unknown .. "/", cookie)), no)
	eq(fetch(house, request("GET", "/", cookie)), fetch(house, request("GET", "/")))
	local function line_at(path, more)
		--: is(path, String)
		--: is(more, String)
		return fetch(house, request("GET", path .. "/line", ORIGIN .. UPGRADE .. more))
	end
	--: is_function(line_at, { String, String }, { String })
	for _, one in ipairs({ { own, "" }, { own, other }, { "", cookie }, { unknown, cookie } }) do
		eq(line_at(one[1] or "", one[2] or ""):match("\r\n\r\n(.*)$"), frames.close(4001))
	end
	-- What is kept, shown and written down.
	local list = house.handing.devices:list()
	local device = list[1] or error("nobody")
	local text = device.id .. " " .. device.says
	for _, one in ipairs(house.devices()) do text = text .. " " .. one.id .. " " .. one.hash .. " " .. one.says end
	local path, key = own:sub(2), cookie:match("=(%x+)") or ""
	eq(text:find(path, 1, true), nil) eq(text:find(key, 1, true), nil) eq(text:find(hash.hex(hash.sha256(path)), 1, true), nil)
	-- Once it's ended, its path is like any other.
	has(fetch(house, request("GET", own .. "/", cookie)), "HTTP/1.1 200 ")
	house.handing:finish(device.id)
	eq(fetch(house, request("GET", own .. "/", cookie)), no) eq(line_at(own, cookie):match("\r\n\r\n(.*)$"), frames.close(4001))
	house.handing:stop() eq(#house.log, 0)
end
--: is_function(T.nobody_is_told_the_path_of_a_device, {}, {})

-- What a frame of the page shows has headers of its own, and what only tells something leaves the page where it is.
function T.a_frame_in_the_page()
	local own = { ["Content-Security-Policy"] = "sandbox; frame-ancestors 'self'" }
	--: is(own, Map(String, String))
	local house = house_of(nil, nil, function(path)
		if path == "/frame/" then return { type = "text/html", body = "<p>In it", headers = own } end
		return path == "/frame/1" and { type = "text/plain", body = "", status = 204 } or { type = "text/html", body = "<p>Songs" }
	end)
	local cookie = enter(house)
	local page, frame, pressed = fetch(house, request("GET", at(cookie, "/"), cookie)), fetch(house, request("GET", at(cookie, "/frame/"), cookie)), fetch(house, request("GET", at(cookie, "/frame/1"), cookie))
	has(page, "frame-ancestors 'none'; frame-src 'self'\r\n")
	has(frame, "\r\nContent-Security-Policy: sandbox; frame-ancestors 'self'\r\n") has(frame, "\r\nX-Content-Type-Options: nosniff\r\n")
	eq(frame:find("frame-src", 1, true), nil)
	has(pressed, "HTTP/1.1 204 No Content\r\n") eq(pressed:find("Content-Length", 1, true), nil)
end
--: is_function(T.a_frame_in_the_page, {}, {})

-- A request that fails is written down without its path.
-- Only what has a hash in its address is kept, and that holds nothing of the person's.
function T.what_a_browser_may_keep()
	local program = ("const a = 1;\n"):rep(200)
	local files = files_of.new({ ["page.js"] = program, ["page.js.map"] = "{}", ["look.css"] = "p {}" })
	local address = files:address("page.js")
	eq(address:find("^page%.%x+%.js$"), 1) eq(#address, 40)
	eq(files_of.new({ ["page.js"] = program }):address("page.js"), address) eq(files_of.new({ ["page.js"] = program .. " " }):address("page.js") == address, false)
	local house = house_of(nil, nil, function(path) return path == "/" and { type = "text/html; charset=utf-8", body = ("<p>Songs"):rep(500) } or files:content(path) end)
	local cookie = enter(house)
	local KEPT, FRESH = "\r\nCache-Control: private, max-age=31536000, immutable\r\n", "\r\nCache-Control: no-store\r\n"
	local function get(path, more)
		--: is(path, String)
		--: is(more, Optional(String))
		return fetch(house, request("GET", at(cookie, path), cookie .. (more or "")))
	end
	--: is_function(get, { String, Optional(String) }, { String })
	has(get("/"), FRESH)
	local plain = get("/" .. address)
	has(plain, KEPT) has(plain, "\r\nVary: Accept-Encoding\r\n") has(plain, "\r\nContent-Type: text/javascript; charset=utf-8\r\n") has(plain, "\r\n\r\n" .. program)
	has(get("/" .. files:address("look.css")), KEPT) has(get("/page.js.map"), FRESH)
	for _, path in ipairs({ "/page.js", "/other." .. address:sub(6), "/look." .. address:sub(6) }) do has(get(path), "HTTP/1.1 404 ") end
	-- The script of a program that was replaced since. It isn't kept, as it says something else.
	local old = get("/page." .. ("0"):rep(32) .. ".js")
	has(old, "HTTP/1.1 200 ") has(old, FRESH) has(old, "\r\n\r\nlocation.reload();\n")
	-- Who isn't let in gets nothing of it.
	eq(fetch(house, request("GET", "/" .. address)):find("const a", 1, true), nil)
	-- Packed only for whoever takes it, and only if it's worth it.
	for more, is_packed in pairs({ ["Accept-Encoding: gzip, deflate, br\r\n"] = true, ["Accept-Encoding: br;q=1, GZIP;q=0.5\r\n"] = true, ["Accept-Encoding: gzip;q=0\r\n"] = false,
		["Accept-Encoding: xgzip\r\n"] = false }) do
		for _, path in ipairs({ "/", "/" .. address, "/" .. address }) do
			local answer = get(path, more)
			local head, body = answer:match("^(.-\r\n)\r\n(.*)$")
			assert(head and body)
			eq(head:find("\r\nContent-Encoding: gzip\r\n", 1, true) ~= nil, is_packed, more)
			eq(tonumber(head:match("\r\nContent%-Length: (%d+)")), #body)
			if is_packed then eq((inflate(support.memory).decompress(body)), path == "/" and ("<p>Songs"):rep(500) or program) end
		end
		eq(get("/" .. files:address("look.css"), more):find("gzip", 1, true), nil)
	end
	eq(#house.log, 0)
end
--: is_function(T.what_a_browser_may_keep, {}, {})

function T.a_path_is_in_no_message()
	local house = house_of(nil, nil, function() error("no such song") end)
	local cookie = enter(house)
	fetch(house, request("GET", at(cookie, "/"), cookie)) fetch(house, request("GET", at(cookie, "/line"), ORIGIN .. UPGRADE .. cookie) .. masked("nonsense")) fetch(house, "GET " .. at(cookie, "/") .. " nonsense\r\n\r\n")
	eq(#house.log > 1, true) eq(table.concat(house.log, " "):find((ways[cookie] or ""):sub(2), 1, true), nil)
	house.handing:stop()
end
--: is_function(T.a_path_is_in_no_message, {}, {})

function T.a_device_stays_after_a_new_start()
	local house = house_of()
	local cookie = enter(house)
	local one = open(house, cookie)
	one:send(masked("[" .. hello(P1, 0, 0) .. ',["change",1,"songs","rename",["a","x"]]]')) hear(one)
	house.handing:stop()
	local rest, is_closed = hear(one) eq(rest, frames.close(1001)) eq(is_closed, true)
	local again = house_of(house, house.songs)
	local other = open(again, cookie)
	other:send(masked("[" .. hello(P1, 0, 1) .. "]")) eq((hear(other)), frames.text('[["hello",1],["done",1]]'))
	again.handing:stop()
end
--: is_function(T.a_device_stays_after_a_new_start, {}, {})

function T.requests_of_others()
	local house = house_of()
	local cookie = enter(house)
	local function status(text) return fetch(house, (text:gsub("PORT", ("%d"):format(house.handing.port)))):match("^HTTP/1%.1 (%d+)") end
	--: is_function(status, { String }, { Optional(String) })
	-- A name that somebody else points here, another page, and one of ours for another of our names.
	eq(status("GET " .. at(cookie, "/") .. " HTTP/1.1\r\nHost: evil.example\r\n" .. cookie .. "\r\n"), "421") eq(status("GET " .. at(cookie, "/") .. " HTTP/1.1\r\n" .. cookie .. "\r\n"), "421")
	eq(status("GET " .. at(cookie, "/") .. " HTTP/1.1\r\nHost: localhost:PORT\r\n" .. cookie .. "\r\n"), "200")
	eq(status(request("GET", at(cookie, "/"), cookie .. "Origin: https://evil.example\r\n")), "403") eq(status(request("GET", at(cookie, "/"), cookie .. "Origin: null\r\n")), "403")
	eq(status(request("GET", at(cookie, "/line"), cookie .. UPGRADE)), "403") eq(status(request("GET", at(cookie, "/line"), cookie .. UPGRADE .. "Origin: https://evil.example\r\n")), "403")
	eq(status(request("GET", at(cookie, "/line"), cookie .. UPGRADE .. "Origin: http://localhost:PORT\r\n")), "403")
	eq(status(request("POST", "/enter", "", "x")), "403") eq(status(request("GET", "/enter", ORIGIN)), "405") eq(status(request("GET", at(cookie, "/line"), cookie .. ORIGIN)), "400")
	for _, text in ipairs({ "\r\n\r\n", "GET /\r\n\r\n", "GET / HTTP/1.0\r\nHost: machine.example\r\n\r\n", "get / HTTP/1.1\r\n\r\n", "GET http://machine.example/ HTTP/1.1\r\n\r\n", "GET / HTTP/1.1\nHost: machine.example\n\n\r\n\r\n",
		request("GET", "/", "Host: evil.example\r\n"), request("GET", "/", "Bad header: 1\r\n"), request("GET", "/", " folded\r\n"), request("GET", "/", "A: \1\r\n"), request("GET", "/", "Content-Length: x\r\n"),
		request("POST", "/enter", ORIGIN .. "Transfer-Encoding: chunked\r\n"), request("POST", "/enter", ORIGIN .. "Content-Length: 99999\r\n"), request("GET", "/", "A: " .. ("x"):rep(20000) .. "\r\n"), ("x"):rep(20000) }) do
		eq(status(text), "400", text:sub(1, 60))
	end
	-- One that never ends its request, and more of them than there may be.
	local slow = house.come()
	slow:send("GET / HT") eq((hear(slow)), "")
	house.clock.now = house.clock.now + 10000 house.handing:soon()
	local _, is_closed = hear(slow) eq(is_closed, true)
	local all = {}
	--: is(all, List(sockets_of.Socket))
	for i = 1, 129 do all[i] = house.come() end
	local first, last = all[1], all[129]
	assert(first and last)
	_, is_closed = hear(last) eq(is_closed, true)
	_, is_closed = hear(first) eq(is_closed, false)
	for _, one in ipairs(all) do one:close() end
	pump() eq(status(request("GET", at(cookie, "/"), cookie)), "200")
	house.handing:stop()
end
--: is_function(T.requests_of_others, {}, {})

function T.frames_in_every_size()
	local house = house_of()
	local one = open(house, enter(house))
	-- Byte by byte, in parts with a ping between them, two at once, and a large one.
	for c in masked("[" .. hello(P1, 0, 0) .. "]"):gmatch(".") do one:send(c) pump() end
	eq((hear(one)), frames.text('[["hello",0]]'))
	one:send(masked('[["read",1,', 1, true) .. masked("hi", 9) .. masked('"songs","get",["a"]]]', 0)) eq((hear(one)), "\138\2hi" .. frames.text('[["value",1,"Blue"]]'))
	one:send(masked('[["read",2,"songs","get",["b"]]]') .. masked('[["read",3,"songs","get",["x"]]]')) eq((hear(one)), frames.text('[["value",2,"Green"]]') .. frames.text('[["value",3,null]]'))
	local long, socket = masked('[["change",1,"songs","rename",["a","' .. ("y"):rep(3000000) .. '"]]]'), one
	for at = 1, #long, 50000 do
		socket:send(long:sub(at, at + 49999))
		pump()
	end
	eq((hear(one)), frames.text('[["value",1,"' .. ("y"):rep(3000000) .. '"],["done",1]]'))
	one:send(masked("", 8)) local said, is_closed = hear(one) eq(said, frames.close(1000)) eq(is_closed, false)
	one:close() pump() eq(#house.handing.visitors, 0)
	-- What is no message.
	for _, bytes in ipairs({ "\129\2[]", "\193\130\0\0\0\0[]", "\130\130\0\0\0\0[]", "\131\128\0\0\0\0", masked("[]", 0), masked("[", 1, true) .. masked("[]"), masked(("x"):rep(126), 9), masked("a", 9, true),
		"\129\255\0\0\0\0\0\64\0\1\0\0\0\0", "\129\255\255\255\255\255\255\255\255\255\0\0\0\0", masked("\255"), "GET / HTTP/1.1\r\n\r\n" }) do
		local other = open(house, enter(house))
		other:send(bytes) eq((hear(other)), frames.close(4000), hash.hex(bytes:sub(1, 20)))
		other:close() pump()
	end
	-- More than 4 MB in parts, of which none is too long. The rest isn't read.
	local other = open(house, enter(house))
	for i = 1, 5 do
		local part = masked(("x"):rep(1000000), i == 1 and 1 or 0, true)
		for at = 1, #part, 50000 do
			if not other:send(part:sub(at, at + 49999)) then break end
			pump()
		end
	end
	eq((hear(other)), frames.close(4000)) other:close() pump() eq(#house.handing.visitors, 0)
	-- What is a frame, but no JSON.
	other = open(house, enter(house))
	other:send(masked("read everything")) eq((hear(other)), frames.close(4000))
	other:close() pump()
	house.handing:stop()
end
--: is_function(T.frames_in_every_size, {}, {})

function T.a_reader_that_takes_nothing()
	local house = house_of()
	local cookie = enter(house)
	local one = open(house, cookie)
	one:send(masked("[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]]]')) hear(one)
	for i = 1, 50 do
		house.songs.titles.a = ("z"):rep(100000) .. i
		house.songs.changes:wrote("a")
		pump()
	end
	local visitor = house.handing.visitors[1]
	assert(visitor) eq(visitor.unsent < 200000, true, "it doesn't pile up")
	has((hear(one)), "z50") house.songs.titles.a = ("z"):rep(30000000) house.songs.changes:wrote("a") pump()
	-- Part of it has left; so nothing more follows, not even the reason.
	local list = house.handing.devices:list()
	house.handing:finish((list[1] or error("nobody")).id)
	local got, is_closed = hear(one) eq(is_closed, true) eq(#got < 30000000, true)
	-- Who takes nothing at all is given up.
	local other = open(house, enter(house))
	other:send(masked("[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]]]')) pump() eq(#house.handing.visitors, 1)
	house.clock.now = house.clock.now + 30000 house.handing:soon() pump() eq(#house.handing.visitors, 0)
	house.handing:stop()
end
--: is_function(T.a_reader_that_takes_nothing, {}, {})

-- Right requests and frames with bytes changed, in pieces: whatever comes, the next page is served.
function T.nonsense_over_sockets()
	local house = house_of()
	local cookie = enter(house)
	for _ = 1, support.setting("COUNT", 3000) / 10 do
		local all = request("GET", at(cookie, "/line"), ORIGIN .. UPGRADE .. cookie) .. masked("[" .. hello(P1, 0, 0) .. ',["read",1,"songs","get",["a"]]]') .. masked("hi", 9)
			.. masked('[["change",1,"songs","rename",["b","x"]]]') .. masked("", 8)
		local from = random(3) == 0 and 1 or #request("GET", at(cookie, "/line"), ORIGIN .. UPGRADE .. cookie)
		for _ = 1, random(4) do
			local at = from + random(#all - from)
			all = all:sub(1, at - 1) .. string.char(random(256)) .. all:sub(at + random(3))
		end
		local socket, at = house.come(), 1
		while at <= #all do
			local n = 1 + random(400)
			if not socket:send(all:sub(at, at + n - 1)) then break end
			at = at + n
			pump()
		end
		hear(socket, 0) socket:close() pump()
	end
	-- The end of a connection can arrive late on a busy machine. One that never ends still fails here.
	for _ = 1, 100 do
		if #house.handing.visitors == 0 then break end
		idle:recv(16, 50)
	end
	eq(#house.handing.visitors, 0) has(fetch(house, request("GET", at(cookie, "/"), cookie)), "HTTP/1.1 200 ")
	for _, message in ipairs(house.log) do
		if message:find("%.lua:") then error("a mistake of our own: " .. message) end
	end
	eq(#log, 0, log[1]) eq(#house.handing.devices:list(), 1)
	house.handing:stop()
end
--: is_function(T.nonsense_over_sockets, {}, {})

-- A browser that closes a page, or a phone that loses its network, resets a connection. That is no mistake of anybody.
function T.a_connection_that_is_reset_ends_quietly()
	local house = house_of()
	local cookie = enter(house)
	local one = open(house, cookie)
	one:send(masked("[" .. hello(P1, 0, 0) .. "]")) pump()
	eq(house.handing:pages((house.handing.devices:list()[1] or error("nobody")).id), 1)
	-- What was sent to it and not read makes the kernel reset it (tcp.7).
	one:close() pump()
	eq(house.handing:pages((house.handing.devices:list()[1] or error("nobody")).id), 0) eq(#house.log, 0, house.log[1])
	house.handing:stop()
end
--: is_function(T.a_connection_that_is_reset_ends_quietly, {}, {})

-- A browser leaves out the usual port, and writes names small.
function T.addresses_are_compared_as_browsers_write_them()
	for text, want in pairs({ ["https://Machine.Example.ts.net/"] = "https://machine.example.ts.net", ["https://machine.example:443"] = "https://machine.example",
		["https://machine.example:8443"] = "https://machine.example:8443", ["http://localhost:80"] = "http://localhost", ["https://localhost:80"] = "https://localhost:80",
		["http://[::1]:8000"] = "http://[::1]:8000" }) do
		eq(servers.origin(text), want, text)
	end
	for _, text in ipairs({ "machine.example", "https://machine.example/songs", "https://a@machine.example", "https://machine.example?a", "ftp://machine.example", "https://" }) do
		eq(servers.origin(text), nil, text)
	end
end
--: is_function(T.addresses_are_compared_as_browsers_write_them, {}, {})

return T
