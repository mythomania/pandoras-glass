-- What a start with `do` hears when the program ends before, while or after it connects (pdog.startup.action_results), and what is handed over for that (pdog.open_requests).
local answers_of = require("pdog.startup.action_results")
local asked = require("pdog.open_requests")

local support = ...
local eq = support.eq
local T = {}

-- An app without a socket. come(ticket) -> a caller: heard: what it got, "left" if the connection ended without an answer, or nil. go(): it's killed. pass(): 30 s are over
local function app(waiting)
	local came, wakes, own = nil, {}, { left = {}, is_listening = true, left_while_listening = true }
	own.answers = answers_of({ serve = function(_, told)
		came = told
		return function() own.is_listening = false end
	end, path = "", wake = function(f) wakes[#wakes + 1] = f end, now_ms = function() return 0 end, log = function(text) error(text) end, read_input = function() return nil end, who_of = function() return nil end,
		is_untaken = function(ticket) return waiting == ticket end, leave_result = function(ticket, result)
			own.left[ticket] = result
			own.left_while_listening = own.left_while_listening and own.is_listening
		end })
	function own.come(ticket)
		local caller, gone = { heard = nil }, nil
		function caller.go() gone() end
		came(ticket, { send_response = function(text) caller.heard = text end, end_unanswered = function() caller.heard = "left" end, set_disconnect_callback = function(f) gone = f end, client_process_id = nil })
		return caller
	end
	function own.pass() for _, f in ipairs(wakes) do f() end end
	return own
end

function T.a_result_waits_for_a_caller_that_comes_after_the_end()
	local own = app()
	own.answers.expect("a").finish(0, "done")
	own.answers.stop()
	eq(own.left.a, "0\ndone")
	eq(own.left_while_listening, true)
end

function T.what_was_not_done_is_not_said_to_be()
	local own = app()
	own.answers.expect("a")
	own.answers.expect("b")
	local caller = own.come("b")
	own.answers.stop()
	eq(own.left.a, "3\n") eq(caller.heard, "3\n") eq(own.left.b, nil)
end

function T.a_caller_that_is_there_gets_it_at_once()
	local own = app()
	local one = own.answers.expect("a")
	local caller = own.come("a")
	one.finish(0, "x")
	eq(caller.heard, "0\nx")
	own.answers.stop()
	eq(next(own.left), nil)
end

function T.nothing_is_left_for_a_caller_that_was_killed_while_it_waited()
	local own = app()
	local one, heard = own.answers.expect("a"), 0
	one.gone(function() heard = heard + 1 end)
	own.come("a").go()
	eq(heard, 1)
	one.finish(0, "x")
	own.answers.stop()
	eq(next(own.left), nil)
end

function T.a_late_caller_finds_the_result()
	local own = app()
	local first, second = own.answers.expect("a"), own.answers.expect("b")
	first.finish(0, "x")
	own.pass()
	eq(own.left.a, "0\nx")
	second.finish(1, "")
	eq(own.left.b, "1\n")
	eq(own.come("a").heard, "left")
end

function T.what_was_not_taken_is_for_the_next_one()
	local own = app("a")
	local caller = own.come("a")
	eq(caller.heard, nil)
	own.answers.stop()
	eq(caller.heard, "left") eq(next(own.left), nil)
	-- Another one had it, and is gone.
	eq(app().come("a").heard, "left")
end

function T.an_ending_program_takes_only_one_action()
	local there, times = {}, {}
	local disk = { list_directory = function()
		local names = {}
		for path in pairs(there) do names[#names + 1] = { name = path:match("[^/]*$") } end
		return names
	end, read_file = function(path) return there[path] end, remove_file_or_link = function(path)
		there[path] = nil
		return true
	end, status = function(path) return { mtime = times[path] or 0 } end, create_private_directories = function() return true end, replace_file = function(path, text)
		there[path] = text
		return true
	end, rename_and_replace = function(from, to)
		there[from], there[to] = nil, there[from]
		return true
	end }
	local own = asked.new({ files = disk, directory = "/d", now_unix_seconds = function() return 1 end, random_bytes = function() return "12345678" end })
	own.put_action("shelf", "", nil, "a")
	own.put_action("quit", "{}", "token", "b")
	own.put({ "/x" }, nil)
	eq(own.has_ticket("a"), true) eq(own.has_ticket("c"), false)
	local got = own.take("quit")
	eq(#got, 1) eq(got[1].action.id, "quit") eq(got[1].action.ticket, "b") eq(got[1].action.args, "{}") eq(got[1].token, "token")
	eq(own.has_ticket("b"), false)
	eq(#own.take(), 2)
	there["/d/old.result"], there["/d/new.result"], there["/d/old.input"], times["/d/new.result"] = "", "", "", 90000
	asked.forget_results(disk, "/d", 100000)
	eq(there["/d/old.result"], nil) eq(there["/d/new.result"], "") eq(there["/d/old.input"], "")
end

return T
