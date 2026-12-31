-- For lua/pdog_tests/terminals_test.lua and lua/pdog_tests/by_hand/terminals_test.lua: what holds for every impl of lua/terminals/terminal.lua, with real programs in real pseudo terminals.
--
--   checks: for neighbors.each. An impl gives { terminals, bash: where it is, close() }
--   environment(world, bash): of the programs. run(world, impl, script, name) -> a terminal in which bash runs this. screen_with(world, terminal, text): its screen once it has this text.
--   type_text(world, terminal, text)
local results = require("results")
local using = require("terminals.terminal_automation")
local watched = require("terminals.terminal_observer")
local support = ...

local LONG_MS = 20000

local CHECKS = {}

local function own_environment(world, bash) return { "HOME=" .. world.home, "PATH=" .. bash:match("^(.*)/") .. ":/run/current-system/sw/bin:/usr/bin:/bin", "LC_ALL=C.UTF-8" } end

-- Everything in a value, for comparing.
local function told_as(value)
	if type(value) ~= "table" then return tostring(value) end
	local parts = {}
	for key, one in pairs(value) do parts[#parts + 1] = tostring(key) .. "=" .. told_as(one) end
	table.sort(parts)
	return "{" .. table.concat(parts, " ") .. "}"
end

local function new_one(world, impl, script, name)
	return { name = name or "one", program_and_arguments = { impl.bash, "--norc", "--noprofile", "-c", script }, directory = world.home, environment = {}, size = { columns = 40, rows = 10 }, unclear_codes = {} }
end
local function run(world, impl, script, name)
	return world.value(function(told) return impl.terminals.start(new_one(world, impl, script, name), told) end)
end
local function screen_when(world, own, is_so, what)
	local last
	local result = world.ask(function(told)
		return using.wait_until(world.tools, own, function(screen)
			last = screen
			return is_so(screen)
		end, LONG_MS, told)
	end)
	if result.discriminator ~= "done" then error(("%s isn't there, but: %s: %s"):format(what, result.error_message or "", last and table.concat(using.texts(last), "|") or ""), 3) end
	return result.value
end
local function screen_with(world, own, text) return screen_when(world, own, function(screen) return #using.find_text(screen, text) > 0 end, text) end
local function ended(world, own) return screen_when(world, own, function(screen) return screen.ending ~= nil end, "an end") end
local function type_text(world, own, text) world.value(function(told) return own.type_text({ text = text }, told) end) end

function CHECKS.shows_what_a_program_writes(world, impl, eq)
	local own = run(world, impl, [[printf 'hello \033[1;31mred\033[0m\r\n%s' '漢字 und é'; read x]])
	local screen = screen_with(world, own, "und é")
	eq(using.text_from_row(screen.rows[1]), "hello red")
	eq(using.text_from_row(screen.rows[2]), "漢字 und é")
	eq(screen.columns, 40)
	eq(#screen.rows, 10)
	eq(screen.cursor.row, 2)
	eq(screen.cursor.column, 11)
	local found = using.find_text(screen, "red")[1]
	eq(found.row, 1)
	eq(found.column, 7)
	eq(found.look.is_bold, true)
	eq(told_as(found.look.text_color), told_as({ discriminator = "numbered", number = 1 }))
	local wide = using.find_text(screen, "字")[1]
	eq(wide.column, 3)
	eq(wide.columns, 2)
	eq(screen.ending, nil)
end

function CHECKS.types_and_presses(world, impl, eq)
	local own = run(world, impl, [[read x; echo "got:$x"; stty -icanon -echo; echo ready; head -c 7 | od -An -tx1; echo over; read x]])
	type_text(world, own, "käse 1; $x\n")
	screen_with(world, own, "got:käse 1; $x")
	screen_with(world, own, "ready")
	world.value(function(told) return own.press(using.named("up"), told) end)
	world.value(function(told) return own.press(using.with_ctrl("a"), told) end)
	world.value(function(told) return own.press({ key = { discriminator = "character", text = "x" }, has_shift = false, has_ctrl = false, has_alt = true, has_super = false }, told) end)
	world.value(function(told) return own.press(using.named("tab"), told) end)
	local screen = screen_with(world, own, "over")
	eq(#using.find_text(screen, "1b 5b 41 01 1b 78 09"), 1)
	eq(world.ask(function(told) return own.type_text({ text = "a\27[A" }, told) end).discriminator, "failed")
end

function CHECKS.interrupts(world, impl)
	local own = run(world, impl, [[trap 'echo stopped' INT; echo ready; read x; read y]])
	screen_with(world, own, "ready")
	world.value(function(told) return own.press(using.with_ctrl("c"), told) end)
	screen_with(world, own, "stopped")
end

function CHECKS.says_how_it_ended(world, impl, eq)
	local own = run(world, impl, "echo last words; exit 3")
	local screen = ended(world, own)
	eq(told_as(screen.ending), told_as({ discriminator = "returned", exit_code = 3 }))
	eq(using.text_from_row(screen.rows[1]), "last words")
	eq(world.ask(function(told) return own.type_text({ text = "a" }, told) end).discriminator, "failed")
	eq(world.ask(own.kill_process).discriminator, "done")
end

function CHECKS.ends_it_now(world, impl, eq)
	local own = run(world, impl, [[trap '' HUP TERM INT; echo ready; while :; do read x; done]])
	screen_with(world, own, "ready")
	world.value(own.kill_process)
	local ending = ended(world, own).ending
	eq(told_as(ending), told_as({ discriminator = "was ended", signal = 9 }))
end

function CHECKS.asks_it_to_end(world, impl)
	local own = run(world, impl, [[echo ready; read x; read y]])
	screen_with(world, own, "ready")
	world.value(own.ask_to_end)
	ended(world, own)
end

function CHECKS.keeps_what_scrolled_away(world, impl, eq)
	local own = run(world, impl, [[seq 1 200; printf 'a line that is longer than the forty columns of it, at last\n'; seq 1 12; echo over; read x]])
	screen_with(world, own, "over")
	local history = own.history
	local lines = world.value(function(told) return results.list_all_ignoring_data_losses(history.list_lines, told) end)
	local texts, at = {}, nil
	for i, line in ipairs(lines) do texts[i] = using.text_from_row(line) end
	-- The newest first, and a line is whole again.
	for i, text in ipairs(texts) do if text:find("^a line that") then at = i end end
	eq(texts[at], "a line that is longer than the forty columns of it, at last")
	eq(texts[at + 1], "200")
	eq(texts[at + 200], "1")
	local found = world.value(function(told) return results.list_all_ignoring_data_losses(function(own_told) return using.find_in_history(own, "77", own_told) end, told) end)
	eq(#found, 2)
	eq(using.text_from_row(found[1]), "177")
	world.value(history.forget)
	eq(#world.value(function(told) return results.list_all_ignoring_data_losses(history.list_lines, told) end), 0)
end

function CHECKS.changes_its_size(world, impl, eq)
	local own = run(world, impl, [[trap 'stty size' WINCH; echo ready; while :; do read -t 1 x; done]])
	screen_with(world, own, "ready")
	world.value(function(told) return own.resize({ columns = 60, rows = 15 }, told) end)
	local screen = screen_with(world, own, "15 60")
	eq(screen.columns, 60)
	eq(#screen.rows, 15)
end

function CHECKS.pastes_safely(world, impl, eq)
	local own = run(world, impl, [[echo ready; read x; printf 'got:%s\n' "$x" | cat -v; stty -echo; printf '\033[?2004h'; echo marks; read -d '~' a; read -d '~' b; printf '%s|%s' "$a" "$b" | tr '\r\n' '__' | cat -v; read x]])
	screen_with(world, own, "ready")
	local function paste(text, may) return world.ask(function(told) return own.paste({ text = text, may_run_lines = may }, told) end) end
	eq(paste("one\ntwo\n", false).discriminator, "failed")
	eq(paste("on\27e\n", true).discriminator, "done")
	screen_with(world, own, "got:one")
	screen_with(world, own, "marks")
	screen_when(world, own, function(one) return one.knows_pasting end, "that it knows pasting")
	-- What is pasted can't end itself.
	eq(paste("a\nb\27[201~rm", false).discriminator, "done")
	screen_with(world, own, "^[[200|a_b[201")
end

function CHECKS.tells_what_happens(world, impl, eq)
	local own = run(world, impl, [[read x; printf '\a'; printf '\033]777;notify;Done;all of it\033\\'; printf '\033]52;c;%s\033\\' "$(printf copied | base64)"; printf '\033]133;D;7\033\\'; echo over; read x]])
	local heard = {}
	local following = own.follow({ on_started = function() end, on_interrupted = function() end, on_event = function(one) if one.discriminator ~= "seen" then heard[#heard + 1] = one end end })
	type_text(world, own, "\n")
	screen_with(world, own, "over")
	world.run(function() return #heard >= 4 end, function() return "only " .. #heard end)
	following.cancel()
	eq(told_as(heard), told_as({ { discriminator = "rang" }, { discriminator = "notified", title = "Done", text = "all of it" }, { discriminator = "wants to copy", text = "copied" }, { discriminator = "command ended", exit_code = 7 } }))
end

function CHECKS.knows_what_it_waits_for(world, impl, eq)
	do
		local own = run(world, impl, [[echo ready; read x; printf '\033]133;A\033\\$ \033]133;B\033\\'; read x; printf '\033]133;C\033\\'; echo works; read y]])
		screen_with(world, own, "ready")
		type_text(world, own, "\n")
		eq(screen_with(world, own, "$").waits_for, "a command")
		type_text(world, own, "ls\n")
		eq(screen_with(world, own, "works").waits_for, nil)
	end
	do
		local own = run(world, impl, [[read -s -p 'Password: ' x; echo thanks; read x]])
		eq(#using.find_text(screen_when(world, own, function(one) return one.waits_for == "a password" end, "a password"), "Password:"), 1)
		type_text(world, own, "secret\n")
		eq(#using.find_text(screen_with(world, own, "thanks"), "secret"), 0)
		screen_when(world, own, function(one) return one.waits_for == nil end, "nothing it waits for")
	end
end

function CHECKS.shows_a_whole_page(world, impl, eq)
	local own = run(world, impl, [[echo before; printf '\033[?1049h\033[H'; printf 'page'; read x; printf '\033[?1049l'; echo after; read x]])
	local screen = screen_with(world, own, "page")
	eq(screen.is_whole_page, true)
	eq(#using.find_text(screen, "before"), 0)
	type_text(world, own, "\n")
	screen = screen_with(world, own, "after")
	eq(screen.is_whole_page, false)
	eq(#using.find_text(screen, "before"), 1)
end

function CHECKS.hands_the_pointer_on(world, impl, eq)
	local own = run(world, impl, [[stty -icanon -echo; printf '\033[?1000h\033[?1006h'; echo ready; head -c 9 | cat -v; echo; echo over; read x]])
	local screen = screen_with(world, own, "ready")
	eq(screen.takes_pointer, true)
	world.value(function(told) return own.point({ discriminator = "press", button = "left", column = 3, row = 2, x = 0, y = 0, has_shift = false, has_ctrl = false, has_alt = false }, told) end)
	eq(#using.find_text(screen_with(world, own, "over"), "^[[<0;3;2M"), 1)
end

function CHECKS.says_what_the_program_calls_itself(world, impl, eq)
	local own = run(world, impl, [[printf '\033]2;a title\007'; echo ready; read x]])
	eq(screen_when(world, own, function(one) return one.title == "a title" end, "the title").title, "a title")
end

function CHECKS.leads_only_to_pages_and_people(world, impl, eq)
	local own = run(world, impl, [[printf '\033]8;;https://example.org/a\033\\page\033]8;;\033\\ \033]8;;file:///etc/passwd\033\\file\033]8;;\033\\ over'; read x]])
	local screen = screen_with(world, own, "over")
	eq(using.find_text(screen, "page")[1].look.link, "https://example.org/a")
	eq(using.find_text(screen, "file")[1].look.link, nil)
end

function CHECKS.lists_names_and_removes(world, impl, eq)
	local lists = {}
	local following = impl.terminals.follow_list({ on_started = function() end, on_interrupted = function() end, on_event = function(list)
		local names = {}
		for i, one in ipairs(list) do names[i] = one.name end
		table.sort(names)
		lists[#lists + 1] = table.concat(names, " ")
	end })
	local function hears(text) world.run(function() return lists[#lists] == text end, function() return "heard: " .. table.concat(lists, "; ") end) end
	local one, two = run(world, impl, "read x", "one"), run(world, impl, "read x", "two")
	hears("one two")
	eq(one.is_same_as(one), true)
	eq(one.is_same_as(two), false)
	local list = world.value(impl.terminals.list)
	eq(#list, 2)
	eq((list[1].is_same_as(one) or list[2].is_same_as(one)), true)
	eq(world.ask(one.remove).discriminator, "not now")
	world.value(function(told) return one.rename("three", told) end)
	hears("three two")
	world.value(two.kill_process)
	ended(world, two)
	eq(world.ask(two.remove).discriminator, "done")
	hears("three")
	following.cancel()
end

function CHECKS.says_why_it_did_not_start(world, impl, eq)
	local new = new_one(world, impl, "", "one")
	new.program_and_arguments = { "there-is-no-such-program" }
	local result = world.ask(function(told) return impl.terminals.start(new, told) end)
	-- Who isn't told has a terminal that has ended at once.
	eq(result.discriminator, "failed")
	eq(#world.value(impl.terminals.list), 0)
end

function CHECKS.several_look_at_once(world, impl, eq)
	local own = run(world, impl, [[for i in 1 2 3; do read x; echo "n$i"; done; read x]])
	local texts, running = { {}, {} }, {}
	for i = 1, 2 do
		running[i] = own.follow({ on_started = function() end, on_interrupted = function() end, on_event = function(one) if one.discriminator == "seen" then texts[i] = using.texts(one.screen) end end })
	end
	type_text(world, own, "\n")
	world.run(function() return table.concat(texts[1]):find("n1") and table.concat(texts[2]):find("n1") end)
	running[1].cancel()
	type_text(world, own, "\n")
	world.run(function() return table.concat(texts[2]):find("n2") end)
	eq(table.concat(texts[1]):find("n2"), nil)
	running[2].cancel()
end

function CHECKS.can_be_logged_without_what_was_shown(world, impl, eq)
	local terminals = watched.Terminals(impl.terminals, world.watcher)
	local own = world.value(function(told) return terminals.start(new_one(world, impl, [[read -s x; echo "it says $((41 + 1))42"; read y]], "named"), told) end)
	type_text(world, own, "plugh\n")
	screen_with(world, own, "it says 4242")
	local texts = world.texts_in_log()
	eq(texts:find("plugh", 1, true), nil)
	eq(texts:find("4242", 1, true), nil)
	eq(texts:find("terminal.Terminal.follow", 1, true) ~= nil, true)
end

-- However it goes, no program of a test is left.
for name, check in pairs(CHECKS) do
	CHECKS[name] = function(world, impl, eq)
		local ok, trouble = xpcall(function() check(world, impl, eq) end, function(e) return type(e) == "table" and e or support.traceback(e) end)
		if impl.close then impl.close() end
		if not ok then error(trouble, 0) end
	end
end

return { checks = CHECKS, environment = own_environment, run = run, screen_with = screen_with, type_text = type_text }
