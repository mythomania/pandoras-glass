-- Kept secrets: the same tests for each impl of lua/secrets/secrets.lua, with GNOME Keyring and KeePassXC, both real, with secrets that are made up. That the person is asked is
-- tested with a stand-in, as GNOME's window for it needs a desktop.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local values = require("dbus.values")
local support = ...

local MASTER = "made up password"
-- make(world) -> { secrets, asks: whether it needs the password }
local IMPLS, CHECKS = {}, {}
function IMPLS.secret_service(world)
	local bus = surroundings.bus(world, support)
	local keyring = surroundings.start(world, world.need("gnome-keyring-daemon", "GNOME_KEYRING"), { "--unlock", "--components=secrets", "--foreground" }, { "DBUS_SESSION_BUS_ADDRESS=" .. bus.address, "XDG_RUNTIME_DIR=" .. world.directory().path }, nil)
	keyring.write(MASTER)
	keyring.finish_input()
	local service, is_there = bus.bus.service("org.freedesktop.secrets"), false
	service.there(function(is) is_there = is end)
	world.run(function() return is_there end, keyring.said)
	return { secrets = require("secrets.secret_service")(world.tools, service), asks = false }
end
function IMPLS.keepass(world)
	local own, path = world.directory(), world.need("keepassxc-cli", "KEEPASSXC_CLI")
	local made = surroundings.start(world, path, { "db-create", "-p", own.path .. "/made up.kdbx" }, {}, nil)
	made.write(MASTER .. "\n" .. MASTER .. "\n")
	made.finish_input()
	world.run(function() return not made.is_running() end, made.said)
	return { asks = true, secrets = require("secrets.keepass")({ tools = world.tools, program = assert(world.commands.open(path)), place = world.commands.place(own.path, "write"),
		database = world.commands.place(own.path .. "/made up.kdbx", "write") }) }
end
for _, name in ipairs({ "secret_service", "keepass" }) do
	IMPLS[name .. "_watched"] = function(world)
		local own = IMPLS[name](world)
		own.secrets = require("secrets.secrets_watched").Secrets(own.secrets, world.watcher)
		return own
	end
end

local function opened(world, own, eq)
	local opening = world.value(own.secrets.open)
	eq(opening.is == "needs password", own.asks)
	if opening.is == "needs password" then
		eq(opening.is_first, true)
		opening = world.value(function(told) return opening.go_on({ password = "a wrong one" }, told) end)
		eq(opening.is, "needs password")
		eq(opening.is_first, false)
		opening = world.value(function(told) return opening.go_on({ password = MASTER }, told) end)
	end
	eq(opening.is, "open")
	return opening.secrets
end
local function names(world, secrets)
	local all = {}
	for i, one in ipairs(world.value(secrets.list)) do all[i] = one.name end
	table.sort(all)
	return table.concat(all, ", ")
end

function CHECKS.keeping(world, own, eq)
	local secrets = opened(world, own, eq)
	eq(names(world, secrets), "")
	local new = { name = "A letter, ä", notes = { { name = "UserName", content = "somebody" }, { name = "URL", content = "https://example.org/?a=b" } }, password = "se cret 'ü\"" }
	local secret = world.value(function(told) return secrets.add(new, told) end)
	eq(world.ask(function(told) return secrets.add(new, told) end).is, "failed")
	world.value(function(told) return secrets.add({ name = "Other", notes = {}, password = "" }, told) end)
	eq(names(world, secrets), "A letter, ä, Other")
	eq(world.value(secret.read_secret).password, new.password)
	local notes = world.value(secret.find_notes)
	table.sort(notes, function(a, b) return a.name > b.name end)
	eq(#notes, 2)
	eq(notes[1].name .. notes[1].content .. notes[2].name .. notes[2].content, "UserNamesomebodyURLhttps://example.org/?a=b")
	world.value(function(told) return secret.replace_secret({ password = "another" }, told) end)
	for _, one in ipairs(world.value(secrets.list)) do if one.name == new.name then secret = one end end
	eq(world.value(secret.read_secret).password, "another")
	world.value(secret.remove)
	eq(names(world, secrets), "Other")
	eq(world.ask(secret.read_secret).is, "failed")
	eq(world.ask(secret.remove).is, "failed")
	-- Whoever watches sees that there is a password, and not which.
	local log = table.concat(world.log, "\n")
	assert(not log:find("se cret", 1, true) and not log:find("another", 1, true) and not log:find(MASTER, 1, true), log)
end
function CHECKS.locking(world, own, eq)
	local secrets = opened(world, own, eq)
	local secret = world.value(function(told) return secrets.add({ name = "one", notes = {}, password = "x" }, told) end)
	world.value(secrets.lock)
	eq(world.ask(secret.read_secret).is, "failed")
end

local tests = neighbors.each(support, IMPLS, CHECKS)

-- A program that keeps secrets and asks first; `answer(done)` says what the person does.
local function asking(world, answer)
	local bus = surroundings.bus(world, support)
	local far, is_offered, dismissed = bus.connect(), false, { count = 0 }
	far.offer("org.freedesktop.secrets", function(call)
		local member = call.message.member
		if member == "ReadAlias" then call.answer("o", function(to) to:o("/collection") end)
		elseif member == "Unlock" then call.answer("aoo", function(to)
			to:array(4, function() end)
			to:o("/prompt")
		end)
		elseif member == "Prompt" then
			call.answer("", function() end)
			answer(function(is_dismissed)
				far.connection:signal("/prompt", "org.freedesktop.Secret.Prompt", "Completed", "bv", function(to)
					to:b(is_dismissed)
					values.write_variant(to, values.variant("s", values.text("")))
				end)
			end)
		elseif member == "Dismiss" then
			dismissed.count = dismissed.count + 1
			call.answer("", function() end)
		else call.refuse("org.freedesktop.DBus.Error.UnknownMethod", member) end
	end, function(problem) is_offered = assert(not problem) end)
	world.run(function() return is_offered end)
	return require("secrets.secret_service")(world.tools, bus.bus.service("org.freedesktop.secrets")), dismissed
end
local function with_world(f)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() f(world, support.eq) end, support.traceback)
		world.close()
		if not ok then error(why, 0) end
	end
end
tests.the_person_opens_them = with_world(function(world, eq)
	eq(world.value(asking(world, function(done) done(false) end).open).is, "open")
end)
tests.the_person_does_not_open_them = with_world(function(world, eq)
	eq(world.ask(asking(world, function(done) done(true) end).open).is, "failed")
end)
tests.nobody_waits_for_the_person_any_more = with_world(function(world, eq)
	local is_asked, told = false, nil
	local secrets, dismissed = asking(world, function() is_asked = true end)
	local running = secrets.open(function(result) told = result end)
	world.run(function() return is_asked end)
	running.stop()
	world.run(function() return dismissed.count == 1 end)
	eq(told.is, "stopped")
end)

return tests
