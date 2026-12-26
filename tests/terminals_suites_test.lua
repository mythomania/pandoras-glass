-- terminals.screen against published suites: ESCTEST is the directory of esctest2 (https://github.com/ThomasDickey/esctest2) that has esctest.py, PYTHON runs it.
-- With ESCTEST_LOG, the suite's log is kept in that file. ESCTEST_ONLY: the names of the tests to run, as a pattern of Python.
local neighbors = require("neighbors")
local support = ...
local screens = require("terminals.screen")

local T = {}

local function program_in(world, words, environment, columns, rows, options)
	local c = support.libc
	local watching = require("linux.watching")({ c = c, memory = support.memory, socket = world.sockets })
	local start = require("linux.terminal_programs")({ c = c, memory = support.memory, socket = world.sockets, now_ms = world.tools.now_ms, watch = watching.process })
	local program, ending
	options = options or {}
	local screen = screens.new({ columns = columns, rows = rows, history_bytes = 1048576, answer = function(bytes) program:write(bytes) end,
		tell = options.tell or function() end, decompress = options.decompress, has_screen_reading = true })
	screen:resize(columns, rows, 8, 16)
	screen:colors({ text = 0, back = 0xFFFFFF, cursor = 0, palette = {}, is_dark = false })
	program = assert(start({ words = words, directory = options.directory or world.home, environment = environment }, { columns = columns, rows = rows, cell_width = 8, cell_height = 16 },
		{ output = function(bytes) screen:write(bytes) end, ended = function(how) ending = how end }))
	return { screen = screen, program = program, ending = function() return ending end, close = function()
		program:end_now()
		world.run(function() return ending end)
		watching.close()
	end }
end

-- What the suite wants of xterm and is left out here, and why.
local DIFFERENCES = {
	{ "^test_XtermWinops_", "a program can't move, resize or read anything of the window" },
	{ "Color_CIE", "colors are written as numbers of red, green and blue" }, { "Color_TekHVC$", "the same" }, { "Color_RGBI$", "the same" },
	{ "SpecialColor", "no other colors for bold and the like" },
	{ "^test_DA_", "it wants 132 columns, a printer, national sets, a locator and user windows, which aren't there" },
	{ "^test_DECRQM_ANSI_[KS][AR]M$", "they are told as off for good" }, { "^test_DECRQM_DEC_DEC[CNPS][ORECF][LCXFM]", "the same" },
	{ "^test_DECRQSS_DECS[LN][PL][PS]$", "a program can't change the size" }, { "DECCOLM", "the same" }, { "Allow80To132", "the same" }, { "DECNCSM", "the same" },
	{ "^test_RIS_ResetTitleMode$", "the title isn't told" },
}

function T.esctest()
	local world = neighbors.new(support)
	local directory, python = support.program("ESCTEST"), nil
	if not directory then support.skip("esctest2 isn't here (ESCTEST)") end
	python = world.need("python3", "PYTHON")
	local log = support.program("ESCTEST_LOG") or world.home .. "/log"
	local words = { python, "./esctest.py", "--expected-terminal=xterm", "--max-vt-level=4", "--xterm-version=412", "--xterm-checksum=1", "--timeout=0.6", "--no-print-logs", "--logfile=" .. log }
	if support.program("ESCTEST_ONLY") then words[#words + 1] = "--include=" .. support.program("ESCTEST_ONLY") end
	local own = program_in(world, words, { "HOME=" .. world.home, "TERM=xterm-256color", "LC_ALL=C.UTF-8", "PYTHONDONTWRITEBYTECODE=1" }, 80, 25, { directory = directory })
	local last = world.tools.now_ms() + 900000
	while not own.ending() and world.tools.now_ms() < last do world.sockets.wait(100) end
	local text = support.files.read_file(log) or ""
	own.close()
	world.close()
	local passed, list = text:match("%*%*%* (%d+) tests? passed[^\n]*(.*)$")
	assert(passed, "it didn't get to the end: " .. text:sub(-600))
	local unknown = {}
	for name in list:gmatch("test_[%w_]+") do
		local is_known = false
		for _, one in ipairs(DIFFERENCES) do if name:find(one[1]) then is_known = true end end
		if not is_known then unknown[#unknown + 1] = name end
	end
	assert(#unknown == 0, passed .. " passed, and these fail: " .. table.concat(unknown, " "))
	assert(tonumber(passed) >= 500 or support.program("ESCTEST_ONLY"), "only " .. passed .. " passed")
end


-- The same random output, in a real xterm on a display that nobody sees and here: xterm "prints" what it shows then to a file. An @ shows where the cursor was.
function T.random_output_looks_the_same_as_in_xterm()
	local world = neighbors.new(support)
	local xterm, server = world.need("xterm", "XTERM"), world.need("Xvfb", "XVFB")
	local seed = support.setting("SEED", 4711)
	local function pick(n)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return math.floor(seed / 65536) % n + 1
	end
	-- CASE: only this output, with ^ for ESC.
	local given = support.program("CASE")
	local columns, rows, count = 30, 10, given and 1 or support.setting("CASES", 300)
	local function piece()
		local kind = pick(40)
		local function n(most) return pick(3) == 1 and "" or tostring(pick(most)) end
		if kind <= 12 then return ({ "abc", "xyzuvw", "0123456789", "hello world ", "a", "q", ("m"):rep(35), "漢字", "b漢c" })[pick(9)] end
		if kind <= 16 then return "\27[" .. n(rows + 1) .. ";" .. n(columns + 2) .. "H" end
		if kind <= 24 then
			local finals = "ABCDEFGIJKLMPSTXZ@ade`"
			local at = pick(#finals)
			local final = finals:sub(at, at)
			return "\27[" .. ((final == "J" or final == "K") and tostring(pick(3) - 1) or n(6)) .. final
		end
		if kind <= 28 then return ({ "\r\n", "\n", "\r", "\8", "\t", "\27M", "\27D", "\27E" })[pick(8)] end
		if kind == 29 then return "\27[" .. pick(4) .. ";" .. 3 + pick(rows - 3) .. "r" end
		if kind == 30 then return "\27[?69h\27[" .. pick(8) .. ";" .. 9 + pick(columns - 9) .. "s" end
		if kind == 31 then return ({ "\27[?69l", "\27[r", "\27[?6h", "\27[?6l", "\27[?7l", "\27[?7h", "\27[4hxy\27[4l", "\27[4l" })[pick(8)] end
		if kind == 32 then return ({ "\0277", "\0278", "\27[s", "\27[u", "\27H", "\27[g" })[pick(6)] end
		if kind == 33 then return ({ "\27[?1049h", "\27[?1049l", "\27[?47h", "\27[?47l", "\27[!p", "\27#8" })[pick(6)] end
		if kind == 34 then return "\27[" .. n(5) .. "b" end
		if kind == 35 then return "\27[" .. n(4) .. ({ "'}", "'~", " @", " A" })[pick(4)] end
		if kind == 36 then return "\27[" .. pick(5) .. ";" .. pick(10) .. ";" .. 4 + pick(5) .. ";" .. 9 + pick(15) .. ({ "$z", "${" })[pick(2)] end
		if kind == 37 then return "\27[37;" .. pick(5) .. ";" .. pick(10) .. ";" .. 4 + pick(5) .. ";" .. 9 + pick(15) .. "$x" end
		if kind == 38 then return "\27[" .. pick(5) .. ";" .. pick(10) .. ";" .. 4 + pick(5) .. ";" .. 9 + pick(15) .. ";1;" .. pick(8) .. ";" .. pick(20) .. ";1$v" end
		if kind == 39 then return ({ "\27(0lqk\27(B", "\27)0\14lqk\15", "\27[1\"qkeep\27[0\"q", "\27[?0J", "\27[?1K" })[pick(5)] end
		return "\27[1;3" .. pick(7) .. "mc\27[m"
	end
	local own = world.directory()
	-- xterm keeps where the cursor of the other screen was, also after a reset, so each case begins with that.
	local cases, script = {}, { "exec 2>/dev/null\nstty raw -echo\n" }
	-- Leaves all modes, writes where the cursor is, and has the whole page printed.
	local LEAVE = "\27[?7l@\27[4l\27[?6l\27[?69l\27[r\27[i\27[5i\27[4i"
	for i = 1, count do
		local parts = {}
		for j = 1, 3 + pick(25) do parts[j] = piece() end
		cases[i] = table.concat(parts)
		if given then cases[i] = given:gsub("%^", "\27") end
		-- A tab after the right margin goes back to it in xterm.
		if cases[i]:find("?69h", 1, true) then cases[i] = cases[i]:gsub("\t", ""):gsub("\27%[%d*I", "") end
		own.write("case" .. i, cases[i] .. LEAVE)
		script[#script + 1] = "echo " .. i .. " > '" .. own.path .. "/number_of_case'; printf '\\033c\\033[?47h\\033[2J\\0337\\033[?47l\\0337'; cat '" .. own.path .. "/case" .. i .. "'; read done < '" .. own.path .. "/is_printed'\n"
	end
	own.write("script", table.concat(script))
	own.write("print", "cat > '" .. own.path .. "/page'; read case < '" .. own.path .. "/number_of_case'; mv '" .. own.path .. "/page' \"" .. own.path .. "/printed$case\"; echo > '" .. own.path .. "/is_printed'\n")
	own.write("run", "#!/bin/sh\nmkfifo '" .. own.path .. "/number' '" .. own.path .. "/is_printed'\n" .. server .. " -displayfd 3 -screen 0 800x600x24 -nolisten tcp 3> '" .. own.path .. "/number' > /dev/null 2>&1 &\nserver=$!\nread number < '" .. own.path .. "/number'\n"
		.. "DISPLAY=:$number " .. xterm .. " -fn fixed -geometry " .. columns .. "x" .. rows .. " -xrm '*printerCommand: sh " .. own.path .. "/print' -xrm '*printerAutoClose: true' -xrm '*printAttributes: 0' -xrm '*eightBitInput: false' -u8 -e /bin/sh '" .. own.path .. "/script'\nkill $server\n")
	assert(support.run(120, "sh", own.path .. "/run"))
	local different = {}
	for i = 1, count do
		local theirs = own.read("printed" .. i):gsub("[ \r]+\n", "\n"):gsub("%s+$", "")
		local screen = screens.new({ columns = columns, rows = rows, history_bytes = 1000, answer = function() end, tell = function() end })
		screen:write(cases[i] .. LEAVE)
		local list = {}
		for y, row in ipairs(screen:rows()) do list[y] = table.concat(row.text) end
		local ours = (table.concat(list, "\n") .. "\n"):gsub(" +\n", "\n"):gsub("%s+$", "")
		if ours ~= theirs then different[#different + 1] = "case " .. i .. ": " .. cases[i]:gsub("\27", "^"):gsub("%c", function(c) return "\\" .. c:byte() end) .. "\n--- xterm\n" .. theirs .. "\n--- ours\n" .. ours end
	end
	world.close()
	assert(#different == 0 or not given, different[1])
	-- What is left was looked at, and xterm is the odd one: inserting into the first row does nothing just after scrolling down; deleting cells before a wide letter loses the last one of
	-- the row; and a copied rectangle that ends in the middle of a wide letter has all of it.
	assert(#different <= count / 50, #different .. " of " .. count .. " differ\n" .. (different[1] or "") .. "\n" .. table.concat(different, "\n", 2, math.min(#different, 12)))
end

return T
