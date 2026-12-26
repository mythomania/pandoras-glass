-- Sessions with coding agents: the same tests for each impl of lua/agent_sessions/session.lua. Those that run are the real programs, shut in and with a stand-in for their service
-- (tests/shut_in_agents.lua): CLAUDE, CODEX, OPENCODE and BWRAP say where these are.
local neighbors = require("neighbors")
local results = require("results")
local sessions = require("agent_sessions.session")
local shut_in = require("shut_in_agents")
local support = ...
local eq = support.eq
local M = {}

-- What a session tells, as a list of short texts, and its last state.
local function short(entry)
	if entry.is == "text" then return entry.by .. ": " .. entry.text end
	if entry.is == "action" then return entry.how .. ": " .. sessions.describe(entry.does):gsub("\n.*", "") end
	if entry.is == "unknown" then return "unknown: " .. entry.called end
	return entry.is .. ": " .. entry.text
end
local function follow(world, own)
	local heard = { happenings = {}, entries = {}, writing = "", state = nil }
	heard.running = own.follow({ started = function() heard.has_started = true end, interrupted = function(why) heard.interrupted = why end, heard = function(happening)
		if happening.is == "state" then heard.state = happening.state
		elseif happening.is == "writing" then heard.writing = heard.writing .. happening.piece
		else
			heard.entries[#heard.entries + 1] = happening.entry
			heard.happenings[#heard.happenings + 1] = happening.is .. " " .. short(happening.entry)
		end
	end })
	function heard.wait(is) world.run(function() return heard.state and heard.state.is == is end, function() return table.concat(heard.happenings, "\n") .. "\nstate: " .. (heard.state and heard.state.is or "none") end) end
	return heard
end
local function watch(permissions)
	local heard = { asked = {}, settled = 0 }
	heard.running = permissions.follow_requests({ started = function() end, interrupted = function() end, heard = function(one)
		if one.is == "asked" then heard.asked[#heard.asked + 1] = one.request else heard.settled = heard.settled + 1 end
	end })
	return heard
end
local function start(world, own)
	local started = world.value(own.agent.start_session)
	return started.session, started.permissions, follow(world, started.session)
end
local function say(world, session, text) return world.value(function(told) return session.talk.send_text(text, told) end) end
local function list(world, session)
	local all = world.value(function(told) return results.list_all(session.list_entries, told) end)
	local texts = {}
	-- What the program adds for the agent is only in what is saved.
	for i = #all, 1, -1 do if all[i].by ~= "program" then texts[#texts + 1] = short(all[i]) end end
	return table.concat(texts, "\n"), all
end
local function find(entries, is)
	for i = #entries, 1, -1 do if entries[i].is == is then return entries[i] end end
	error("there is no " .. is)
end

-- make(world) -> { agent; saved: its SavedSessions; at: where it works; stand_in: tests/shut_in_agents.lua's; can: what not all can; kill(): ends the program from outside }
local IMPLS, CHECKS = {}, {}

-- The program of a stand-in, and what ends all that it started, as a computer does that has too little memory.
local function program_of(world, stand_in)
	local program, runs = assert(world.commands.open(stand_in.path)), {}
	return { name = program.name, run = function(_, ...)
		local run, why, refusal = program:run(...)
		runs[#runs + 1] = run
		return run, why, refusal
	end }, function() for _, run in ipairs(runs) do run:stop() end end
end

function IMPLS.with_claude_code(world)
	local stand_in = shut_in.shut_in(world, support, "claude", "CLAUDE", function(at)
		return { "CLAUDE_CONFIG_DIR=" .. at .. "/home/claude", "ANTHROPIC_BASE_URL=http://127.0.0.1:" .. shut_in.PORT, "ANTHROPIC_API_KEY=made-up", "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1" }
	end)
	support.run(5, "mkdir", "-p", stand_in.at .. "/home/claude/projects")
	local known = require("agent_sessions.known").new()
	local at = stand_in.at .. "/project"
	local program, kill = program_of(world, stand_in)
	local agent = require("agent_sessions.claude_code")({ tools = world.tools, known = known, program = program, place = world.commands.place(at, "write"), environment = {}, setting_sources = {} })
	return { agent = agent, saved = require("agent_sessions.claude_saved")({ tools = world.tools, known = known, folder = world.folder(stand_in.at .. "/home/claude/projects") }), at = at, stand_in = stand_in, can = "ask delegate", kill = kill }
end

function IMPLS.with_codex(world)
	local stand_in = shut_in.shut_in(world, support, "codex", "CODEX", function(at) return { "CODEX_HOME=" .. at .. "/home/codex" } end)
	support.run(5, "mkdir", "-p", stand_in.at .. "/home/codex/sessions")
	stand_in.own.write("home/codex/config.toml", ([=[
model = "made-up"
model_provider = "made_up"
check_for_update_on_startup = false
[model_providers.made_up]
name = "Made up"
base_url = "http://127.0.0.1:%d/v1"
wire_api = "responses"
requires_openai_auth = false
[analytics]
enabled = false
[features]
default_mode_request_user_input = true
]=]):format(shut_in.PORT))
	local known, connections = require("agent_sessions.known").new(), {}
	local codex = require("net.codex")
	local about = codex.read(assert(require("web.json").read(support.read(support.root .. "/data/net/codex.json"), 200)))
	local function connect(answer_slowly, hear, lost)
		local connection = codex.connect(world.tools, world.program(stand_in.path, { "app-server" }, {}), about, { version = "1", answer_slowly = answer_slowly, hear = hear, lost = lost })
		connections[#connections + 1] = connection
		return connection
	end
	local at = stand_in.at .. "/project"
	local function kill() for _, one in ipairs(connections) do one.close() end end
	world.finally(kill)
	return { agent = require("agent_sessions.codex")({ tools = world.tools, known = known, connect = connect, directory = at }),
		saved = require("agent_sessions.codex_saved")({ tools = world.tools, known = known, folder = world.folder(stand_in.at .. "/home/codex/sessions") }), at = at, stand_in = stand_in, can = "ask delegate", kill = kill }
end

function CHECKS.says_and_answers(world, own)
	local session, _, heard = start(world, own)
	heard.wait("idle")
	local mine = say(world, session, "Hello, there")
	eq(mine.is .. mine.by .. mine.text, "textpersonHello, there")
	heard.wait("idle")
	-- That one can go on from here can be a change.
	eq(table.concat(heard.happenings, "\n"):gsub("\nchanged.*", ""), "added person: Hello, there\nadded agent: Hello, you.")
	eq(heard.writing, "Hello, you.")
	eq(list(world, session), "person: Hello, there\nagent: Hello, you.")
	assert(heard.entries[1].is_same_as(mine) and not heard.entries[2].is_same_as(mine))
	eq(heard.entries[#heard.entries].can_go_on_from, true)
	eq(session.about.directory, own.at)
	local usage = world.value(session.find_usage)
	assert(usage.input_tokens >= 120 and usage.output_tokens >= 12 and usage.cached_input_tokens >= 20)
	say(world, session, "please think")
	heard.wait("idle")
	eq(list(world, session), "person: Hello, there\nagent: Hello, you.\nperson: please think\nthought: Let me see.\nagent: I've thought.")
	world.value(session.talk.end_session)
	eq(heard.state.is, "ended")
	eq(world.ask(function(told) return session.talk.send_text("more", told) end).is, "failed")
end

function CHECKS.asks_before_it_runs_something(world, own)
	local session, permissions, heard = start(world, own)
	local watched = watch(permissions)
	say(world, session, "please run `echo made > made.txt`")
	heard.wait("waiting")
	eq(#watched.asked, 1)
	local request, wait = watched.asked[1], heard.state.waits_for[1]
	eq(request.does.is, "runs")
	assert(request.does.command:find("echo made > made.txt", 1, true))
	eq(wait.is .. wait.does.is, "permissionruns")
	eq(wait.allow, nil)
	eq(support.read(own.at .. "/made.txt"), nil)
	-- Whoever comes later hears it, too.
	local later = watch(permissions)
	world.run(function() return later.asked[1] end)
	assert(later.asked[1].is_same_as(request))
	world.value(request.allow)
	heard.wait("idle")
	eq(watched.settled, 1)
	eq(support.read(own.at .. "/made.txt"), "made\n")
	eq(world.ask(request.allow).is, "failed")
	local text, all = list(world, session)
	assert(text:find("^person: please run `echo made > made.txt`\nagent: I'll run it.\ndone: .*\nagent: It said: "), text)
	eq(find(all, "action").how, "done")
	assert(find(all, "action").is_same_as(heard.entries[3]))
end

function CHECKS.does_nothing_that_is_refused(world, own)
	local session, permissions, heard = start(world, own)
	local watched = watch(permissions)
	say(world, session, "please run `echo made > made.txt`")
	heard.wait("waiting")
	world.value(function(told) return watched.asked[1].refuse("Not that one", told) end)
	heard.wait("idle")
	eq(support.read(own.at .. "/made.txt"), nil)
	local _, all = list(world, session)
	eq(find(all, "action").how, "refused")
end

function CHECKS.waits_as_long_as_nobody_answers(world, own)
	local session, _, heard = start(world, own)
	say(world, session, "please run `echo made > made.txt`")
	heard.wait("waiting")
	local before = world.tools.now_ms()
	world.run(function() return world.tools.now_ms() > before + 1500 end)
	eq(heard.state.is, "waiting")
	eq(support.read(own.at .. "/made.txt"), nil)
	world.value(session.talk.stop_working)
	eq(heard.state.is, "idle")
	eq(support.read(own.at .. "/made.txt"), nil)
	say(world, session, "Hello, there")
	heard.wait("idle")
end

function CHECKS.can_allow_what_is_alike(world, own)
	local session, permissions, heard = start(world, own)
	local watched = watch(permissions)
	say(world, session, "please write `a.txt` `one`")
	heard.wait("waiting")
	local alike = watched.asked[1].allow_alike
	assert(#alike.covers > 0)
	world.value(alike.allow)
	heard.wait("idle")
	eq(support.read(own.at .. "/a.txt"):gsub("\n$", ""), "one")
	say(world, session, "please change `a.txt` `one` `two`")
	heard.wait("idle")
	eq(support.read(own.at .. "/a.txt"):gsub("\n$", ""), "two")
	eq(#watched.asked, 1)
end

function CHECKS.says_what_it_changed(world, own)
	local session, permissions, heard = start(world, own)
	local watched = watch(permissions)
	say(world, session, "please write `a.txt` `one\ntwo\nthree`")
	heard.wait("waiting")
	eq(watched.asked[1].does.is, "changes")
	assert(sessions.describe(watched.asked[1].does):find("+one\n+two\n+three", 1, true))
	world.value(watched.asked[1].allow)
	heard.wait("idle")
	say(world, session, "please change `a.txt` `two` `zwei`")
	heard.wait("waiting")
	world.value(watched.asked[2].allow)
	heard.wait("idle")
	local _, all = list(world, session)
	local changes = {}
	for i = #all, 1, -1 do if all[i].is == "action" then changes[#changes + 1] = all[i].does.files[1] end end
	eq(changes[1].is .. " " .. changes[1].path:match("[^/]*$") .. " " .. changes[1].content:gsub("\n$", ""), "written a.txt one\ntwo\nthree")
	eq(changes[2].is .. " " .. #changes[2].parts, "edited 1")
	eq(changes[2].parts[1].old_text .. changes[2].parts[1].new_text, "two\nzwei\n")
	eq(support.read(own.at .. "/a.txt"):gsub("\n$", ""), "one\nzwei\nthree")
end

function CHECKS.can_be_stopped(world, own)
	local session, _, heard = start(world, own)
	say(world, session, "please be slow")
	world.run(function() return heard.writing:find("Slowly", 1, true) end)
	eq(heard.state.is, "working")
	world.value(session.talk.stop_working)
	eq(heard.state.is, "idle")
	say(world, session, "Hello, there")
	heard.wait("idle")
	assert(list(world, session):find("agent: Hello, you.$"))
end

function CHECKS.says_what_went_wrong(world, own)
	local session, _, heard = start(world, own)
	say(world, session, "please break")
	heard.wait("idle")
	local _, all = list(world, session)
	eq(all[1].is .. " " .. tostring(all[1].is_trouble), "notice true")
	assert(all[1].text:find("made up trouble", 1, true), all[1].text)
end

function CHECKS.asks_a_question(world, own)
	if not own.can:find("ask") then return end
	local session, permissions, heard = start(world, own)
	local watched = watch(permissions)
	say(world, session, "please ask `Which?` `left` `right`")
	heard.wait("waiting")
	eq(#watched.asked, 0)
	local wait = heard.state.waits_for[1]
	eq(wait.questions[1].text .. wait.questions[1].choices[1].text .. wait.questions[1].choices[2].text, "Which?leftright")
	-- Who may only read can't answer.
	local reading = sessions.only_reading(session)
	eq(reading.talk, nil)
	local other = follow(world, reading)
	other.wait("waiting")
	eq(other.state.waits_for[1].questions[1].text .. tostring(other.state.waits_for[1].answer), "Which?nil")
	eq(world.ask(function(told) return wait.answer({}, told) end).is, "failed")
	world.value(function(told) return wait.answer({ { { text = "right" } } }, told) end)
	heard.wait("idle")
	local _, all = list(world, session)
	assert(all[1].text:find("right", 1, true), all[1].text)
end

function CHECKS.tells_what_it_delegated(world, own)
	if not own.can:find("delegate") then return end
	local session, permissions, heard = start(world, own)
	local watched = watch(permissions)
	say(world, session, "please delegate `please think`")
	heard.wait("idle")
	eq(#watched.asked, 0)
	local _, all = list(world, session)
	local does = find(all, "action").does
	eq(does.is .. " " .. does.task, "delegates please think")
	eq(does.session.talk, nil)
	local inner = follow(world, does.session)
	world.run(function() return inner.state and (inner.state.is == "idle" or inner.state.is == "ended") end)
	eq((list(world, does.session)), "person: please think\nthought: Let me see.\nagent: I've thought.")
	world.value(session.talk.end_session)
	local saved = world.value(function(told) return results.list_all(own.saved.list_sessions, told) end)
	eq(#saved, 1)
	local _, again = list(world, saved[1])
	eq((list(world, find(again, "action").does.session)), (list(world, does.session)))
end

function CHECKS.goes_on(world, own)
	local first, _, heard = start(world, own)
	say(world, first, "Hello, there")
	heard.wait("idle")
	local point = heard.entries[#heard.entries]
	say(world, first, "please think")
	heard.wait("idle")
	eq(world.ask(function(told) return own.agent.go_on(first, told) end).is, "failed")
	world.value(first.talk.end_session)
	local saved = world.value(function(told) return results.list_all(own.saved.list_sessions, told) end)
	eq(#saved, 1)
	assert(saved[1].is_same_as(first))
	eq(saved[1].talk, nil)
	eq(saved[1].about.title, "Hello, there")
	eq(saved[1].about.directory, own.at)
	local before = "person: Hello, there\nagent: Hello, you."
	local whole = before .. "\nperson: please think\nthought: Let me see.\nagent: I've thought."
	eq(list(world, saved[1]), whole)
	-- From where it ended, with what is saved.
	local again = world.value(function(told) return own.agent.go_on(saved[1], told) end)
	assert(again.session.is_same_as(first))
	local second = follow(world, again.session)
	say(world, again.session, "Hello, once more")
	second.wait("idle")
	eq(list(world, again.session), whole .. "\nperson: Hello, once more\nagent: Hello, you.")
	local usage = world.value(again.session.find_usage)
	assert(usage.input_tokens >= 360, usage.input_tokens)
	world.value(again.session.talk.end_session)
	-- From an earlier point. The model is only told what was before it, and the first session stays.
	local _, all = list(world, saved[1])
	local place = nil
	for _, one in ipairs(all) do if one.is == "text" and one.text == point.text then place = one end end
	local branch = world.value(function(told) return own.agent.go_on_from(place, told) end)
	assert(not branch.session.is_same_as(first))
	local third = follow(world, branch.session)
	say(world, branch.session, "Hello, otherwise")
	third.wait("idle")
	eq(list(world, branch.session), before .. "\nperson: Hello, otherwise\nagent: Hello, you.")
	local asked = own.stand_in.asked():match("([^\n]*Hello, otherwise[^\n]*)\n")
	assert(asked:find("Hello, there", 1, true) and not asked:find("please think", 1, true), "the model was told what came after")
	world.value(branch.session.talk.end_session)
	eq(list(world, saved[1]), whole .. "\nperson: Hello, once more\nagent: Hello, you.")
	eq(world.ask(function(told) return own.agent.go_on_from(heard.entries[1], told) end).is, "failed")
end

function CHECKS.can_be_followed_where_it_is_saved(world, own)
	local session, permissions, heard = start(world, own)
	local watched = watch(permissions)
	say(world, session, "Hello, there")
	heard.wait("idle")
	local saved
	world.run(function()
		saved = world.value(function(told) return results.list_all(own.saved.list_sessions, told) end)
		return #saved == 1 and #list(world, saved[1]) > 30
	end)
	local other = follow(world, saved[1])
	world.run(function() return other.has_started end)
	say(world, session, "please run `echo made > made.txt`")
	heard.wait("waiting")
	world.value(watched.asked[1].allow)
	heard.wait("idle")
	world.run(function() return #other.happenings >= 5 end, function() return table.concat(other.happenings, "\n") end)
	local text = table.concat(other.happenings, "\n")
	assert(text:find("^added person: please run `echo made > made.txt`\nadded agent: I'll run it.\nadded running: .*\nchanged done: .*\nadded agent: It said"), text)
	other.running.stop()
end

function CHECKS.says_that_it_ended(world, own)
	local session, _, heard = start(world, own)
	say(world, session, "please be slow")
	own.kill()
	heard.wait("ended")
	assert(#heard.state.why > 0)
end

for name, test in pairs(neighbors.each(support, IMPLS, CHECKS)) do M[name] = test end
return M
