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

return T
