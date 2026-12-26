-- The chats: the same tests for each impl of lua/chats/chat.lua, against real servers. ERGO and TUWUNEL say where these are.
local json = require("web.json")
local neighbors = require("neighbors")
local results = require("results")
local support = ...
local text_of = function(name) return support.read(support.root .. "/data/net/" .. name) end

-- make(world) -> { ann, bob: a Chat for each, in the same place; can: which functions Ann's has that not all have; cut(), mend(): what is between Ann and the
--   server; server }
local IMPLS, CHECKS = {}, {}

function IMPLS.on_irc(world)
	local ergo, own, port = world.need("ergo", "ERGO"), world.directory(), world.port()
	local _, text = support.run(20, ergo, "defaultconfig")
	text = text:gsub('\n        "127.0.0.1:6667":.-\n        # Example of a Unix', '\n        "127.0.0.1:' .. port .. '":\n        # Example of a Unix', 1):gsub("\n    path: ircd.db", "\n    path: " .. own.path .. "/ircd.db", 1)
		:gsub("(\nfakelag:.-enabled: )true", "%1false", 1):gsub("\n    motd: ergo.motd", "", 1):gsub("(\nlanguages:.-enabled: )true", "%1false", 1)
	own.write("ircd.yaml", text)
	assert(support.run(20, ergo, "initdb", "--conf", own.path .. "/ircd.yaml"))
	local server = world.serve(ergo, { "run", "--conf", own.path .. "/ircd.yaml" }, {}, port)
	local irc = require("net.irc")
	local speech = irc.read(text_of("irc.txt") .. text_of("irc.added.txt"))
	local function chat(reach, nick)
		return require("chats.irc")({ tools = world.tools, connection = irc.connect(world.tools, reach, speech, { nick = nick, user = nick, name = nick }), nick = nick, channel = "#place" })
	end
	local reach, cut, mend = world.breakable(world.to(port))
	local ann = chat(reach, "ann")
	return { ann = ann, bob = chat(world.to(port), "bob"), can = "", cut = cut, mend = mend, server = server }
end

local function on_matrix(world, state)
	local own, port = world.directory(), world.port()
	own.write("conf.toml", ('[global]\nserver_name = "example.org"\ndatabase_path = "%s/db"\nport = %d\naddress = "127.0.0.1"\nallow_registration = true\n'
		.. 'yes_i_am_very_very_sure_i_want_an_open_registration_server_prone_to_abuse = true\nallow_federation = false\ntrusted_servers = []\nallow_check_for_updates = false\nlog = "warn"\n'):format(own.path, port))
	local server = world.serve(world.need("tuwunel", "TUWUNEL"), { "-c", own.path .. "/conf.toml" }, {}, port)
	local openapi = require("net.openapi")
	local read = assert(openapi.read(assert(json.read(text_of("matrix.json"), 200))))
	local function connect(reach, token)
		return require("net.routes").connect(world.tools, reach, read.about, read.routes, { base = "", headers = {}, sign = token and openapi.sign(read.keys, { accessTokenBearer = token }) })
	end
	local function call(connection, name, arguments)
		local ended
		connection.call(name, assert(json.read(arguments)).fields, { ended = function(outcome) ended = outcome end })
		world.run(function() return ended end)
		assert(ended.is == "answer", (ended.why or "") .. table.concat(ended.problems or {}, "; "))
		return ended.value.fields
	end
	local function register(name) return call(connect(world.to(port)), "register", '{"body":{"username":"' .. name .. '","password":"made up","auth":{"type":"m.login.dummy"}}}').access_token end
	local ann, bob = register("ann"), register("bob")
	local room = call(connect(world.to(port), bob), "createRoom", '{"body":{"preset":"public_chat","initial_state":[' .. (state or "") .. "]}}").room_id
	call(connect(world.to(port), ann), "joinRoom", '{"roomIdOrAlias":' .. json.text(room) .. ',"body":{}}')
	local function chat(reach, token, user)
		return require("chats.matrix")({ tools = world.tools, connection = connect(reach, token), room = room, user = user })
	end
	local reach, cut, mend = world.breakable(world.to(port))
	local own_chat = chat(reach, ann, "@ann:example.org")
	return { ann = own_chat, can = "list_messages send_file edit react remove reply", bob = chat(world.to(port), bob, "@bob:example.org"), cut = cut, mend = mend, server = server }
end
function IMPLS.on_matrix(world) return on_matrix(world, nil) end
function IMPLS.on_irc_and_remembered(world)
	local own = IMPLS.on_irc(world)
	own.ann, own.can = require("chats.remembered")(world.tools, own.ann, 1000), "list_messages"
	return own
end
function IMPLS.on_matrix_and_remembered(world)
	local own = on_matrix(world, nil)
	own.ann = require("chats.remembered")(world.tools, own.ann, 1000)
	return own
end
function IMPLS.on_matrix_watched(world)
	local own, watched = on_matrix(world, nil), require("chats.chat_watched")
	own.ann, own.bob = watched.Chat(own.ann, world.watcher), watched.Chat(own.bob, world.watcher)
	return own
end

-- What a follower hears, as texts.
local function listen(world, chat)
	local heard, messages = {}, {}
	local running = chat.follow_messages({ started = function(gap) heard[#heard + 1] = "started " .. tostring(gap.can_have_missed_some) end, interrupted = function() heard[#heard + 1] = "interrupted" end,
		heard = function(happening)
			local message, what = happening.message, happening.is == "said" and "" or happening.is .. " "
			if happening.reaction then what = what .. happening.reaction.text .. (happening.reaction.is_mine and " by me " or " by another ") end
			messages[#messages + 1] = happening
			heard[#heard + 1] = what .. (message.is_mine and "me: " or "other: ") .. message.text
		end })
	local function so_far() return table.concat(heard, ", ") end
	world.run(function() return heard[1] end)
	return heard, so_far, running, messages
end
local function send(world, chat, text) return world.value(function(told) return chat.send_text(text, told) end) end

function CHECKS.everybody_hears_all(world, own, eq)
	local ann, so_far = listen(world, own.ann)
	local bob, so_far_bob, running = listen(world, own.bob)
	eq(so_far() .. so_far_bob(), "started falsestarted false")
	local text = ":a \"quote\" <b> é 日本 %s \\"
	local message = send(world, own.ann, text)
	eq(message.text, text)
	eq(message.is_mine, true)
	send(world, own.bob, "hello ann")
	world.run(function() return #ann >= 3 and #bob >= 3 end, so_far)
	eq(so_far(), "started false, me: " .. text .. ", other: hello ann")
	eq(so_far_bob(), "started false, other: " .. text .. ", me: hello ann")
	running.stop()
	send(world, own.ann, "without bob")
	world.run(function() return #ann >= 4 end, so_far)
	eq(#bob, 3)
end

function CHECKS.it_comes_whole_or_not_at_all(world, own, eq)
	local bob, so_far = listen(world, own.bob)
	for _, text in ipairs({ "", "two\nlines", ("long "):rep(200), ("ä"):rep(240), ("x"):rep(400) }) do
		local count = #bob
		local result = world.ask(function(told) return own.ann.send_text(text, told) end)
		assert(result.is == "done" or result.is == "failed", result.is)
		if text == "" then eq(result.is, "failed") end
		if result.is == "done" then
			world.run(function() return #bob > count end, so_far)
			eq(bob[#bob], "other: " .. text)
		end
	end
	eq(bob[#bob], "other: " .. ("x"):rep(400))
end

function CHECKS.what_was_missed(world, own, eq)
	local ann, so_far = listen(world, own.ann)
	send(world, own.bob, "one")
	world.run(function() return #ann >= 2 end, so_far)
	own.cut()
	world.run(function() return #ann >= 3 end, so_far)
	eq(ann[3], "interrupted")
	eq(world.ask(function(told) return own.ann.send_text("x", told) end).is, "not now")
	for i = 1, 70 do send(world, own.bob, "meanwhile " .. i) end
	own.mend()
	local at
	world.run(function()
		for i = 2, #ann do if ann[i]:find("^started") then at = i end end
		return at
	end, so_far)
	local can_have_missed_some = ann[at] == "started true"
	send(world, own.bob, "last")
	world.run(function() return ann[#ann] == "other: last" end, so_far)
	eq(#ann - at, can_have_missed_some and 1 or 71)
end

function CHECKS.after_the_server_was_away(world, own, eq)
	local ann, so_far = listen(world, own.ann)
	own.server.stop()
	world.run(function() return #ann >= 2 end, so_far)
	eq(so_far():sub(1, 26), "started false, interrupted")
	eq(world.ask(function(told) return own.bob.send_text("x", told) end).is, "not now")
	own.server.start()
	world.run(function() return so_far():find(", started", 1, true) end, so_far)
	local result
	-- Bob's connection waits a while before it tries again.
	world.run(function()
		if not result or result.is == "not now" then result = world.ask(function(told) return own.bob.send_text("back", told) end) end
		return result.is ~= "not now"
	end)
	eq(result.is, "done")
	world.run(function() return ann[#ann] == "other: back" end, so_far)
end

local function everything(world, chat) return world.value(function(told) return results.list_all(chat.list_messages, told) end) end
function CHECKS.what_was_said_before(world, own, eq)
	if not own.ann.list_messages then return end
	local ann = listen(world, own.ann)
	listen(world, own.bob)
	eq(#world.value(own.ann.list_messages).items, 0)
	for i = 1, 120 do send(world, i % 2 == 0 and own.ann or own.bob, "m" .. i) end
	world.run(function() return #ann >= 121 end)
	local all
	-- What is remembered comes by a way of its own, a moment later perhaps.
	world.run(function()
		all = everything(world, own.ann)
		return #all >= 120
	end)
	eq(#all, 120)
	for i, one in ipairs(all) do
		eq(one.text, "m" .. 121 - i)
		eq(one.is_mine, i % 2 == 1)
		assert(one.sender_name:find(one.is_mine and "ann" or "bob"), one.sender_name)
		assert(math.abs(world.tools.unix_time() - one.said_at_unix_seconds) < 100)
	end
	local first = world.value(own.ann.list_messages)
	assert(first.list_more, "all at once")
end

-- That nobody takes something for missing, or for there, by mistake.
function CHECKS.what_there_is(world, own, eq)
	local can = {}
	for _, name in ipairs({ "list_messages", "send_file" }) do if own.ann[name] then can[#can + 1] = name end end
	local message = send(world, own.ann, "x")
	for _, name in ipairs({ "edit", "react", "remove", "reply" }) do if message[name] then can[#can + 1] = name end end
	eq(table.concat(can, " "), own.can)
	eq(message.is_same_as(message), true)
	eq(message.is_same_as(send(world, own.ann, "x")), false)
	-- A line more is possible where it says so, and nowhere else.
	eq(world.ask(function(told) return own.ann.send_text("a\nb", told) end).is, own.ann.can_have_lines and "done" or "failed")
end

function CHECKS.who_is_there(world, own, eq)
	listen(world, own.bob)
	local all = world.value(own.ann.list_people)
	eq(#all, 2)
	table.sort(all, function(a, b) return a.name < b.name end)
	eq(tostring(all[1].is_me) .. tostring(all[2].is_me), "truefalse")
	eq(send(world, own.ann, "x").sender_name, all[1].name)
	eq(send(world, own.bob, "x").sender_name, all[2].name)
end

function CHECKS.several_at_once(world, own, eq)
	local several = require("chats.chat").send_in_several
	local bob, so_far = listen(world, own.bob)
	local told = world.value(function(tell) return several(own.ann, "one\n\ntwo\r\nthree\n", tell) end)
	eq(#told.sent .. " " .. #told.not_sent, "3 0")
	world.run(function() return #bob >= 4 end, so_far)
	eq(so_far(), "started false, other: one, other: two, other: three")
	told = world.ask(function(tell) return several(own.ann, "four\n" .. ("x"):rep(100000) .. "\nfive", tell) end)
	eq(told.is, "done")
	eq(#told.value.sent, 1)
	eq(#told.value.not_sent, 2)
	eq(told.value.not_sent[2], "five")
	assert(told.value.why)
	eq(world.ask(function(tell) return several(own.ann, "", tell) end).is, "failed")
end

function CHECKS.answering_and_editing(world, own, eq)
	if not own.can:find("reply") then return end
	local ann, so_far, _, by_ann = listen(world, own.ann)
	local _, so_far_bob, _, by_bob = listen(world, own.bob)
	local message = send(world, own.bob, "hello\nann")
	eq(message.answers, nil)
	world.run(function() return #ann >= 2 and #by_bob >= 1 end)
	local answer = world.value(function(told) return by_bob[1].message.reply("> hello\nbob", told) end)
	eq(answer.text, "> hello\nbob")
	eq(answer.answers.text, "hello\nann")
	world.run(function() return #ann >= 3 end)
	local edited = world.value(function(told) return answer.edit("hello everybody", told) end)
	eq(edited.text, "hello everybody")
	eq(edited.is_same_as(answer) and answer.is_same_as(edited) and not answer.is_same_as(message), true)
	eq(edited.said_at_unix_seconds, answer.said_at_unix_seconds)
	eq(edited.answers.text, "hello\nann")
	world.run(function() return #ann >= 4 end)
	eq(so_far(), "started false, other: hello\nann, other: > hello\nbob, edited other: hello everybody")
	world.run(function() return #by_bob >= 3 end)
	eq(so_far_bob(), "started false, me: hello\nann, me: > hello\nbob, edited me: hello everybody")
	eq(by_bob[2].message.answers.sender_name, message.sender_name)
	eq(by_bob[3].message.is_same_as(by_bob[2].message), true)
	-- What others said can be answered, but not changed.
	send(world, own.bob, "last")
	world.run(function() return #by_ann >= 4 end)
	local heard = by_ann[4].message
	eq(heard.edit, nil)
	eq(heard.remove, nil)
	eq(world.value(function(told) return heard.reply("yes", told) end).answers.text, "last")
	local all
	world.run(function() all = everything(world, own.ann) return #all >= 4 end)
	eq(all[1].answers.text, "last")
	eq(all[3].text, "hello everybody")
	eq(all[4].text, "hello\nann")
	eq(#all, 4)
end

function CHECKS.reacting_and_removing(world, own, eq)
	local ann, so_far, _, by_ann = listen(world, own.ann)
	local message = send(world, own.ann, "a joke")
	if not message.react then return end
	world.run(function() return #ann >= 2 end)
	local reaction = world.value(function(told) return by_ann[1].message.react("😀", told) end)
	eq(reaction.is_mine and reaction.text, "😀")
	world.run(function() return #ann >= 3 end)
	eq(ann[3], "reacted 😀 by me me: a joke")
	world.value(reaction.take_back)
	world.run(function() return #ann >= 4 end)
	eq(ann[4], "reaction taken back 😀 by me me: a joke")
	world.value(message.remove)
	world.run(function() return #ann >= 5 end)
	eq(ann[5], "removed me: a joke")
	eq(by_ann[4].message.is_same_as(message), true)
	local _, so_far_bob, _, by_bob = listen(world, own.bob)
	local other = send(world, own.ann, "another")
	world.run(function() return #by_bob >= 1 end, so_far_bob)
	world.value(function(told) return by_bob[1].message.react("+1", told) end)
	world.run(function() return #ann >= 7 end)
	eq(ann[7], "reacted +1 by another me: another")
	eq(by_ann[6].reaction.take_back, nil)
	-- Bob made the room, so there he may remove what others said.
	if by_bob[1].message.remove then
		world.value(by_bob[1].message.remove)
		world.run(function() return #ann >= 8 end)
		eq(ann[8], "removed me: another")
		world.run(function() return #everything(world, own.ann) == 0 end)
	end
	eq(other.is_mine, true)
	assert(so_far())
end

-- Somebody who comes later still gets to know what a change is about.
function CHECKS.what_nobody_here_has_heard(world, own, eq)
	local message = send(world, own.ann, "from before")
	if not message.edit then return end
	local gone = send(world, own.ann, "to be removed")
	local bob, so_far, _, by_bob = listen(world, own.bob)
	world.value(function(told) return message.react("+1", told) end)
	world.value(function(told) return message.reply("an answer", told) end)
	world.value(function(told) return message.edit("edited", told) end)
	world.value(gone.remove)
	world.run(function() return #bob >= 5 end, so_far)
	eq(so_far(), "started false, reacted +1 by another other: from before, other: an answer, edited other: edited, removed other: ")
	eq(by_bob[2].message.answers.text, "from before")
end

function CHECKS.files(world, own, eq)
	if not own.ann.send_file then return end
	local bob, so_far, _, by_bob = listen(world, own.bob)
	local bytes, told, parts = world.tools.random(300000), nil, {}
	local running = own.ann.send_file({ name = "a picture ä.png", content_type = "image/png", content = bytes, text = "look" }, function(result) told = result end)
	running.follow_progress(function(progress) parts[#parts + 1] = progress end)
	world.run(function() return told end)
	eq(told.is, "done", told.why)
	assert(#parts > 0 and parts[#parts].unit == "bytes" and parts[#parts].done == parts[#parts].total, #parts .. " " .. tostring(parts[#parts] and parts[#parts].done) .. " of " .. tostring(parts[#parts] and parts[#parts].total))
	world.run(function() return #bob >= 2 end, so_far)
	local message = by_bob[1].message
	eq(message.text, "look")
	eq(message.file.name .. " " .. message.file.content_type .. " " .. message.file.size_bytes, "a picture ä.png image/png 300000")
	eq(world.value(message.file.read) == bytes, true)
	eq(message.edit, nil)
	-- What looks like something that the service could read itself comes as the bytes that it was.
	for _, one in ipairs({ { "a.json", "application/json", '{ "a": 1.0 }' }, { "a.txt", "text/plain", "ä\n" }, { "empty", "application/octet-stream", "" } }) do
		local sent = world.value(function(tell) return own.ann.send_file({ name = one[1], content_type = one[2], content = one[3] }, tell) end)
		eq(sent.text, "")
		eq(sent.file.name, one[1])
		eq(world.value(sent.file.read), one[3])
	end
end

local tests = neighbors.each(support, IMPLS, CHECKS)

local function encrypted(world) return on_matrix(world, '{"type":"m.room.encryption","state_key":"","content":{"algorithm":"m.megolm.v1.aes-sha2"}}') end
for name, test in pairs(neighbors.each(support, { on_matrix = encrypted }, { an_encrypted_room = function(world, own, eq)
	eq(world.ask(function(told) return own.ann.send_text("a secret", told) end).is, "failed")
	eq(world.ask(own.ann.list_messages).is, "failed")
	eq(world.ask(function(told) return own.ann.send_file({ name = "a", content_type = "text/plain", content = "a secret" }, told) end).is, "failed")
	eq(listen(world, own.ann)[1], "interrupted")
end })) do tests[name] = test end

return tests
