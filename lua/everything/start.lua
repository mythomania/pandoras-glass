-- Starts the program: gives everything.starting.passing and everything.starting.main what only LuaJIT's outside can do (sandbox.lua). Nothing checks this file, so there is nothing else in it, and each function here has to give
-- exactly what the Outside of those two says. That `computer` gives a Computer is proven where the table is made (computer.lua).
--
--   bin/everything           opens finding, if it runs already: something for a key of the desktop
--   bin/everything PATH...   opens files and folders, in the instance that runs already if there is one. Also file:// addresses; what comes after "--" is always a path
--   bin/everything drop=FILE opens what was dropped on another program, such as the shell that draws the desktop, as everything.handed_over describes it; drop=- reads it from the input. If the program doesn't run yet, that
--                            starts it as a program of its own and ends at once, so that it doesn't end with whoever called it
--   bin/everything do ACTION [ARGUMENTS]  does an action that needs no window, such as shelf or capture_screen: something for a key of the desktop. ARGUMENTS: a JSON object
--                            It waits for the action and prints its result (docs/asking.md). It ends with 0: done, or the person accepted; 1: they gave up;
--                            2: they closed the window without answering; 3: the program ended first or couldn't be started; 4: the command was wrong
--   bin/everything state=DIR where it keeps what is open, instead of where the system has such things
--   bin/everything web=PATH  also shares that file or folder with a browser on this computer, only to be read and until the program ends, and prints the link
--   bin/everything change=PATH  the same, and it can be changed there
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../.."
dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/").install()

-- LuaJIT's own error at Ctrl+C.
local INTERRUPTED = "interrupted!"
local function computer(opts) return dofile(root .. "/lua/computer.lua")(opts) end

local outside = {
	root = root,
	arguments = { unpack(arg) },
	is_linux = jit.os == "Linux",
	computer = computer,
	few = function(process_name) return computer({ root = root, only_c = true, process_name = process_name }) end,
	getenv = os.getenv,
	exit = os.exit,
	execute = os.execute,
	read_file = function(path)
		local file, why = io.open(path, "rb")
		if not file then return nil, why end
		local bytes, trouble = file:read("*a")
		file:close()
		return bytes, trouble
	end,
	read_input = function() return (io.stdin:read("*a")) end,
	write = function(text)
		io.stdout:write(text)
		io.stdout:flush()
	end,
	write_error = function(text) io.stderr:write(text) end,
	guarded = function(f)
		local ok, trouble = xpcall(f, function(e)
			e = tostring(e)
			return e:sub(-#INTERRUPTED) == INTERRUPTED and INTERRUPTED or debug.traceback(e, 2)
		end)
		return not ok and trouble or nil
	end,
}
local start = require("everything.starting.passing")(outside)
if start then require("everything.starting.main")(outside, start) end
