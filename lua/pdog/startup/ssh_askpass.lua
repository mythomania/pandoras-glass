-- What `ssh` starts to ask the person something (SSH_ASKPASS in ssh(1)): hands the question to the app that started that `ssh`, waits for the answer, and prints it.
-- Only the C library is loaded for it, as for a start that passes on what to open.
--
--   bin/pdog-askpass QUESTION
--     PDOG_ASKPASS_SOCKET: where the app waits (linux.request_socket). PDOG_ASKPASS_TOKEN: which `ssh` of the app this is
--     SSH_ASKPASS_PROMPT, as ssh sets it: "confirm": yes or no, said by the exit status alone; "none": something to read; else: a text to type
--   It sends one line, "TOKEN KIND QUESTION-IN-HEX", and gets "0\n" and the text, or "1\n": the person gave up, which ends it with 1.
local passing = require("pdog.startup.single_instance")

return function(outside)
	--: is(outside, passing.Outside)
	local few = outside.few()
	local path, token = outside.getenv("PDOG_ASKPASS_SOCKET") or "", outside.getenv("PDOG_ASKPASS_TOKEN") or ""
	local kind = outside.getenv("SSH_ASKPASS_PROMPT") or ""
	if kind ~= "confirm" and kind ~= "none" then kind = "text" end
	if path == "" or not token:find("^%x+$") then return false end
	-- A line there has at most 4096 bytes.
	local question = (outside.arguments[1] or ""):sub(1, 1900):gsub(".", function(one) return ("%02x"):format(one:byte() or 0) end)
	local socket = require("pdog.startup.socket_event_loop_implementation").create_socket_event_loop(few.c, few.memory, function() end)
	local answer = require("linux.request_socket").create_request_sender(socket)(path, token .. " " .. kind .. " " .. question, 2000)
	local status, text = (answer or ""):match("^(%d)\n(.*)$")
	if status ~= "0" or not text then return false end
	outside.write(text .. "\n")
	return true
end
