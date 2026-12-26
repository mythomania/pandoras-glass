-- Both ends of notifications. Notifier: the same tests for dunst (real, on a hidden desktop), for our own Notices as the program that shows them, and for ntfy (a real server, on this
-- computer). Notices: the same for ours on a bus, told by our own Notifier and by dunstify, and for ntfy.
local neighbors = require("neighbors")
local results = require("results")
local surroundings = require("surroundings")
local support = ...

local NAME, PATH = "org.freedesktop.Notifications", "/org/freedesktop/Notifications"
local function notification(fields)
	local all = { title = "A title", text = "Text with <b> & \"ä\"", urgency = "normal", answers = {}, shown_ms = nil }
	for key, value in pairs(fields) do all[key] = value end
	return all
end
-- Starts something -> { running, result }: result once it's told.
local function begin(start)
	local own = {}
	own.running = start(function(result)
		assert(not own.result, "told twice")
		own.result = result
	end)
	return own
end

-- What the person does: person.see() -> how many are shown; person.dismiss(), person.choose(answer): the only one that is shown
local function dunst(world)
	local bus, desktop, own = surroundings.bus(world, support), surroundings.desktop(world, support, 1), world.directory()
	own.write("dunstrc", "[global]\nmonitor = 0\n")
	local environment = { "DBUS_SESSION_BUS_ADDRESS=" .. bus.address }
	for _, one in ipairs(desktop.environment) do environment[#environment + 1] = one end
	local program = surroundings.start(world, world.need("dunst", "DUNST"), { "-conf", own.path .. "/dunstrc" }, environment, nil)
	local service, is_there = bus.bus.service(NAME), false
	service.there(function(is) is_there = is end)
	world.run(function() return is_there end, program.said)
	local object = service.object(PATH)
	local function control(member, signature, write)
		local is_done
		object.call({ interface = "org.dunstproject.cmd0", member = member, signature = signature, write = write, within = 10000 }, function(got, problem) is_done = got or error(problem.text) end)
		world.run(function() return is_done end)
	end
	local function see()
		local count
		object.read("org.dunstproject.cmd0", "displayedLength", {}, function(got, problem)
			if not got then error(problem.text) end
			got.body:g()
			count = got.body:u()
		end)
		world.run(function() return count end)
		return count
	end
	return { notifier = require("notifications.desktop")(world.tools, service, "Tests"), end_it = program.stop, person = { see = see,
		dismiss = function() control("NotificationCloseLast", "", function() end) end,
		choose = function(answer)
			-- 0 is the newest. Dunst does the one that is called "default" or, without one, the only one.
			control("NotificationAction", "u", function(to) to:u(answer) end)
		end } }
end

local function following(notices)
	local own = { all = {}, said = {}, last = nil }
	own.running = notices.follow({ started = function(gap) own.said[#own.said + 1] = "started" .. (gap.can_have_missed_some and ", missed" or "") end, interrupted = function(why) own.said[#own.said + 1] = "interrupted" own.why = why end,
		heard = function(happening)
			own.said[#own.said + 1] = happening.is
			own.last = happening
			if happening.is == "came" then own.all[#own.all + 1] = happening.notice end
		end })
	return own
end
local function ours(world)
	local bus = surroundings.bus(world, support)
	local notices = require("notifications.desktop_notices")(world.tools, bus.connect().connection)
	return { bus = bus, notices = notices, notifier = require("notifications.desktop")(world.tools, bus.bus.service(NAME), "Tests") }
end
local function ntfy(world)
	local own, port = world.directory(), world.port()
	local server = world.serve(world.need("ntfy", "NTFY"), { "serve", "--config", "/dev/null", "--listen-http", "127.0.0.1:" .. port, "--cache-file", own.path .. "/cache.db", "--base-url", "http://127.0.0.1:" .. port }, {}, port)
	local reach, cut, mend = world.breakable(world.to(port))
	local module, topic = require("notifications.ntfy"), { path = "", name = "made_up", token = nil }
	return { notices = module.notices(world.tools, reach, topic), notifier = module.notifier(world.tools, world.to(port), topic), server = server, cut = cut, mend = mend }
end

local NOTIFIERS, NOTIFIER_CHECKS = { dunst = dunst }, {}
function NOTIFIERS.ours(world)
	local own = ours(world)
	local heard = following(own.notices)
	world.run(function() return heard.said[1] end)

	own.person = { see = function() return #heard.all end, dismiss = function() world.value(heard.all[#heard.all].dismiss) end, choose = function(answer) world.value(function(told) return heard.all[#heard.all].choose(answer, told) end) end }
	return own
end
NOTIFIERS.ours_watched = function(world)
	local own = NOTIFIERS.ours(world)
	own.notifier = require("notifications.notifier_watched").Notifier(own.notifier, world.watcher)
	return own
end

local function until_seen(world, own, count) return surroundings.wait(world, function() return own.person.see() == count end) end

function NOTIFIER_CHECKS.dismissing(world, own, eq)
	eq(world.value(own.notifier.find_abilities).has_answers, true)
	local one = begin(function(told) return own.notifier.show(notification({}), told) end)
	until_seen(world, own, 1)
	eq(one.result, nil)
	own.person.dismiss()
	world.run(function() return one.result end)
	eq(one.result.is, "done")
	eq(one.result.value.is, "dismissed")
end
function NOTIFIER_CHECKS.taking_it_back(world, own, eq)
	local one = begin(function(told) return own.notifier.show(notification({ urgency = "critical" }), told) end)
	until_seen(world, own, 1)
	one.running.stop()
	world.run(function() return one.result end)
	eq(one.result.is, "stopped")
end

local tests = neighbors.each(support, NOTIFIERS, NOTIFIER_CHECKS)

local function with_world(f)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() f(world, support.eq) end, support.traceback)
		world.close()
		if not ok then error(why, 0) end
	end
end

tests.it_expires = with_world(function(world, eq)
	local own = dunst(world)
	local one = begin(function(told) return own.notifier.show(notification({ shown_ms = 300 }), told) end)
	world.run(function() return one.result end)
	eq(one.result.value.is, "expired")
end)
tests.whoever_shows_them_ends = with_world(function(world, eq)
	local own = dunst(world)
	local one = begin(function(told) return own.notifier.show(notification({}), told) end)
	until_seen(world, own, 1)
	own.end_it()
	world.run(function() return one.result end)
	eq(one.result.is, "unclear")
	eq(world.ask(function(told) return own.notifier.show(notification({}), told) end).is, "not now")
end)
tests.it_is_clicked = with_world(function(world, eq)
	local own = dunst(world)
	local one = begin(function(told) return own.notifier.show(notification({}), told) end)
	until_seen(world, own, 1)
	own.person.choose(0)
	world.run(function() return one.result end)
	eq(one.result.value.is, "opened")
end)

local NOTICES, NOTICES_CHECKS = { ours = ours, ntfy = ntfy }, {}
for _, name in ipairs({ "ours", "ntfy" }) do
	NOTICES[name .. "_watched"] = function(world)
		local own = NOTICES[name](world)
		own.notices = require("notifications.notices_watched").Notices(own.notices, world.watcher)
		return own
	end
end
function NOTICES_CHECKS.hearing(world, own, eq)
	local heard = following(own.notices)
	world.run(function() return heard.said[1] end, function() return heard.why end)
	eq(heard.said[1], "started")
	local one = begin(function(told) return own.notifier.show(notification({ urgency = "critical" }), told) end)
	world.run(function() return heard.all[1] end)
	local notice = heard.all[1]
	eq(notice.title, "A title")
	eq(notice.text, "Text with <b> & \"ä\"")
	eq(notice.urgency, "critical")
	eq(notice.is_same_as(notice), true)
	if own.server then
		world.run(function() return one.result end)
		eq(one.result.value.is, "handed on")
		world.value(one.result.value.take_back)
	else one.running.stop() end
	world.run(function() return heard.last.is == "taken back" end)
	eq(heard.last.notice.is_same_as(notice), true)
	begin(function(told) return own.notifier.show(notification({ title = "Second", text = "", urgency = "low" }), told) end)
	world.run(function() return heard.all[2] end)
	eq(heard.all[2].text .. heard.all[2].urgency, "low")
	eq(heard.all[2].is_same_as(notice), false)
	world.value(heard.all[2].dismiss)
	heard.running.stop()
end

for name, test in pairs(neighbors.each(support, NOTICES, NOTICES_CHECKS)) do tests[name] = test end

tests.an_answer_is_chosen = with_world(function(world, eq)
	local own = ours(world)
	local heard = following(own.notices)
	world.run(function() return heard.said[1] end)
	local one = begin(function(told) return own.notifier.show(notification({ answers = { "Yes", "No" } }), told) end)
	world.run(function() return heard.all[1] end)
	eq(table.concat(heard.all[1].answers, "|"), "Yes|No")
	eq(world.ask(function(told) return heard.all[1].choose(3, told) end).is, "failed")
	world.value(function(told) return heard.all[1].choose(2, told) end)
	world.run(function() return one.result end)
	eq(one.result.value.is, "chosen")
	eq(one.result.value.answer, 2)
	eq(world.ask(heard.all[1].dismiss).is, "failed")
end)
tests.another_program_sends_one_and_changes_it = with_world(function(world, eq)
	local own = ours(world)
	local heard = following(own.notices)
	world.run(function() return heard.said[1] end)
	local function dunstify(...) surroundings.start(world, world.need("dunstify", "DUNSTIFY"), { ... }, { "DBUS_SESSION_BUS_ADDRESS=" .. own.bus.address }, nil) end
	dunstify("-a", "Somebody", "-r", "0", "-u", "low", "one", "text")
	world.run(function() return heard.all[1] end)
	eq(heard.all[1].sender_name .. heard.all[1].title .. heard.all[1].text .. heard.all[1].urgency, "Somebodyonetextlow")
	dunstify("-a", "Somebody", "-r", "1", "two")
	world.run(function() return heard.last.is == "changed" end)
	eq(heard.last.notice.title, "two")
	eq(heard.last.notice.is_same_as(heard.all[1]), true)
end)
tests.only_one_program_can_show_them = with_world(function(world, eq)
	local own = ours(world)
	local first = following(own.notices)
	world.run(function() return first.said[1] end)
	local second = following(require("notifications.desktop_notices")(world.tools, own.bus.connect().connection))
	world.run(function() return second.said[1] end)
	eq(second.said[1], "interrupted")
	first.running.stop()
	world.run(function() return second.said[2] end)
	eq(second.said[2], "started, missed")
end)
tests.nothing_is_missed_by_an_interruption = with_world(function(world, eq)
	local own = ntfy(world)
	local heard = following(own.notices)
	world.run(function() return heard.said[1] end)
	world.value(function(told) return own.notifier.show(notification({ title = "before" }), told) end)
	world.run(function() return heard.all[1] end)
	own.cut()
	world.run(function() return heard.said[#heard.said] == "interrupted" end)
	world.value(function(told) return own.notifier.show(notification({ title = "meanwhile" }), told) end)
	own.mend()
	world.run(function() return heard.all[2] end)
	eq(heard.all[2].title, "meanwhile")
	eq(table.concat(heard.said, " "), "started came interrupted started came")
end)

return tests
