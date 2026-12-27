-- What `ssh` starts to ask the person something (SSH_ASKPASS in ssh(1)): hands the question to the app that started that `ssh`, waits for the answer, and prints it.
-- Only the C library is loaded for it, as for a start that passes on what to open.
--
--   bin/everything-askpass QUESTION
--     EVERYTHING_ASKPASS_SOCKET: where the app waits (linux.answering). EVERYTHING_ASKPASS_TOKEN: which `ssh` of the app this is
--     SSH_ASKPASS_PROMPT, as ssh sets it: "confirm": yes or no, said by the exit status alone; "none": something to read; else: a text to type
--   It sends one line, "TOKEN KIND QUESTION-IN-HEX", and gets "0\n" and the text, or "1\n": the person gave up, which ends it with 1.
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../../.."
dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/").install()
local few = dofile(root .. "/lua/computer.lua")({ root = root, only_c = true })
local path, token = os.getenv("EVERYTHING_ASKPASS_SOCKET") or "", os.getenv("EVERYTHING_ASKPASS_TOKEN") or ""
local kind = os.getenv("SSH_ASKPASS_PROMPT") or ""
if kind ~= "confirm" and kind ~= "none" then kind = "text" end
if path == "" or not token:find("^%x+$") then os.exit(1) end
-- A line there has at most 4096 bytes.
local question = (arg[1] or ""):sub(1, 1900):gsub(".", function(one) return ("%02x"):format(one:byte()) end)
local socket = require("linux.sockets")(few.c, few.memory, function() end)
local answer = require("linux.answering").awaiting(few.c, few.memory, socket)(path, token .. " " .. kind .. " " .. question, 2000)
local status, text = (answer or ""):match("^(%d)\n(.*)$")
if status ~= "0" then os.exit(1) end
io.stdout:write(text, "\n")
os.exit(0)
