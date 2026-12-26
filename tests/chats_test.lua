-- The chats: the same tests for each impl of lua/chats/chat.lua, against real servers. ERGO and TUWUNEL say where these are.
local json = require("web.json")
local neighbors = require("neighbors")
local results = require("results")
local support = ...
local text_of = function(name) return support.read(support.root .. "/data/net/" .. name) end

-- make(world) -> { ann, bob: a Chat for each, in the same place; past: Ann's PastMessages of it; cut(), mend(): what is between Ann and the server; server }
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
	return { ann = ann, bob = chat(world.to(port), "bob"), past = require("chats.remembered")(world.tools, ann, 1000), cut = cut, mend = mend, server = server }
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
	local own_chat, past = chat(reach, ann, "@ann:example.org")
	return { ann = own_chat, past = past, bob = chat(world.to(port), bob, "@bob:example.org"), cut = cut, mend = mend, server = server }
end
function IMPLS.on_matrix(world) return on_matrix(world, nil) end
function IMPLS.on_matrix_and_remembered(world)
	local own = on_matrix(world, nil)
	own.past = require("chats.remembered")(world.tools, own.ann, 1000)
	return own
end
function IMPLS.on_matrix_watched(world)
	local own, watched = on_matrix(world, nil), require("chats.chat_watched")
	own.ann, own.bob, own.past = watched.Chat(own.ann, world.watcher), watched.Chat(own.bob, world.watcher), watched.PastMessages(own.past, world.watcher)
	return own
end

-- What a follower hears, as texts.
local function listen(world, chat)
	local heard = {}
	local running = chat.follow_messages({ started = function(gap) heard[#heard + 1] = "started " .. tostring(gap.can_have_missed_some) end, interrupted = function() heard[#heard + 1] = "interrupted" end,
		heard = function(message) heard[#heard + 1] = (message.is_mine and "me: " or "other: ") .. message.text end })
	local function so_far() return table.concat(heard, ", ") end
	world.run(function() return heard[1] end)
	return heard, so_far, running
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

function CHECKS.what_was_said_before(world, own, eq)
	local ann = listen(world, own.ann)
	listen(world, own.bob)
	eq(#world.value(own.past.list_messages).items, 0)
	for i = 1, 120 do send(world, i % 2 == 0 and own.ann or own.bob, "m" .. i) end
	world.run(function() return #ann >= 121 end)
	local all
	-- What is remembered comes by a way of its own, a moment later perhaps.
	world.run(function()
		all = world.value(function(told) return results.list_all(own.past.list_messages, told) end)
		return #all >= 120
	end)
	eq(#all, 120)
	for i, one in ipairs(all) do
		eq(one.text, "m" .. 121 - i)
		eq(one.is_mine, i % 2 == 1)
		assert(one.sender_name:find(one.is_mine and "ann" or "bob"), one.sender_name)
		assert(math.abs(world.tools.unix_time() - one.said_at_unix_seconds) < 100)
	end
	local first = world.value(own.past.list_messages)
	assert(first.list_more, "all at once")
end

local tests = neighbors.each(support, IMPLS, CHECKS)

local function encrypted(world) return on_matrix(world, '{"type":"m.room.encryption","state_key":"","content":{"algorithm":"m.megolm.v1.aes-sha2"}}') end
for name, test in pairs(neighbors.each(support, { on_matrix = encrypted }, { an_encrypted_room = function(world, own, eq)
	eq(world.ask(function(told) return own.ann.send_text("a secret", told) end).is, "failed")
	eq(world.ask(own.past.list_messages).is, "failed")
	eq(listen(world, own.ann)[1], "interrupted")
end })) do tests[name] = test end

return tests
