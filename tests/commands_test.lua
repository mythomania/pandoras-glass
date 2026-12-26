-- commands/ and linux.commands: reading what describes a command, writing what it's called with, and running it. GIT, GM and
-- BWRAP say where these programs are, if not in PATH. Without them, what needs them is skipped.
local blocks = require("commands.blocks")
local description = require("commands.description")
local git = require("commands.made.git")
local gm = require("commands.made.gm")
local manuals = require("linux.manuals")
local output = require("commands.output")
local runner = require("linux.commands")
local sources = require("commands.sources")
local words = require("commands.words")
local support = ...
local eq = support.eq

local T = {}

local function read(name, text)
	local commands = sources.read(name, text, function() return nil end)
	return commands[1] or error("nothing was read"), commands
end
-- An option as one text: names, how the value follows, its kind and choices.
local function shown(command, name)
	local _, found = description.find(command, name)
	if not found then return "none" end
	local parts = { name, found.how }
	for _, value in ipairs(found.values) do
		parts[#parts + 1] = (value.is_optional and "?" or "") .. value.name .. ":" .. value.kind .. (value.is_closed and "=" .. table.concat(value.choices, "/") or "")
	end
	return table.concat(parts, " ")
end

function T.a_manual_page_for_man()
	local command = read("ls.1", [[
.TH LS 1
.SH NAME
ls \- list directory contents
.SH SYNOPSIS
.B ls
[\fI\,OPTION\/\fR]... [\fI\,FILE\/\fR]...
.SH DESCRIPTION
.TP
\fB\-a\fR, \fB\-\-all\fR
do not ignore entries starting with .
.TP
\fB\-\-color\fR[=\fI\,WHEN\/\fR]
color the output WHEN
.TP
\fB\-w\fR, \fB\-\-width\fR=\fI\,COLS\/\fR
set output width
.SS "Exit status:"
.TP
0
if OK,
.TP
2
if serious trouble
]])
	eq(command.summary, "list directory contents")
	eq(shown(command, "-a"), "-a next")
	eq(shown(command, "--color"), "--color equals ?WHEN:text")
	eq(shown(command, "-w"), "-w next COLS:text")
	eq(shown(command, "--width"), "--width equals COLS:text")
	eq(#command.forms, 1)
	eq(command.forms[1].operands[1].kind, "path")
	eq(command.forms[1].operands[1].is_many, true)
	eq(#command.statuses, 2)
	eq(command.statuses[2].text, "if serious trouble")
end

function T.a_manual_page_of_bsd()
	local command, all = read("got.1", [[
.Dd $Mdocdate$
.Dt GOT 1
.Os
.Sh NAME
.Nm got
.Nd Game of Trees
.Sh SYNOPSIS
.Nm
.Op Fl hV
.Ar command
.Op Ar arg ...
.Sh DESCRIPTION
The commands are as follows:
.Bl -tag -width checkout
.It Xo
.Cm init
.Op Fl b Ar branch
.Ar repository-path
.Xc
Create a new repository.
.Bl -tag -width Ds
.It Fl b Ar branch
Make HEAD point there.
.El
.El
]])
	eq(shown(command, "-h"), "-h next")
	eq(shown(command, "-V"), "-V next")
	eq(command.commands[1].name, "init")
	eq(table.concat(all[2].words, " "), "got init")
	eq(shown(all[2], "-b"), "-b next branch:text")
	eq(all[2].forms[1].operands[1].name, "repository-path")
end

function T.macros_and_conditions_of_a_page_are_carried_out()
	local command = read("x.1", [[
.de OPT
.TP
\fB\-\\$1\fR \fI\\$2\fR
..
.ie n .ds Aq \(aq
.el .ds Aq '
.TH X 1
.SH NAME
x \- y
.SH OPTIONS
.OPT size number
Of it.
.if t \{\
.OPT never seen
\}
.if !t .OPT seen
.OPT format type
]])
	eq(shown(command, "-size"), "-size next number:number")
	eq(shown(command, "-never"), "none")
	eq(shown(command, "-seen"), "-seen next")
end

function T.what_programs_print_for_help()
	local command = read("pijul record.help", [[
Creates a new change

Usage: pijul record [OPTIONS] [PREFIXES]...

Options:
  -m, --message <MESSAGE>      Set the change message
      --amend [<AMEND>]        Amend this change
      --algorithm <ALGORITHM>  Which to use
                               [possible values: patience, histogram]
]])
	eq(shown(command, "-m"), "-m next MESSAGE:text")
	eq(shown(command, "--amend"), "--amend next ?AMEND:text")
	eq(shown(command, "--algorithm"), "--algorithm next ALGORITHM:text=patience/histogram")
	command = read("svn commit.help", "commit (ci): Send changes.\nusage: commit [PATH...]\n\nValid options:\n  -q [--quiet]             : print nothing\n  -m [--message] ARG       : the message\n")
	eq(shown(command, "--quiet"), "--quiet next")
	eq(shown(command, "--message"), "--message next ARG:text")
	eq(command.options[2].text, "the message")
	command = read("magick.help", "Usage: magick [ {option} | {image} ... ] {output_image}\n\nImage Settings:\n  -blur geometry       reduce noise\n  -negate              the other colors\n")
	eq(shown(command, "-blur"), "-blur next geometry:text")
	eq(shown(command, "-negate"), "-negate next")
end

function T.commands_with_options_of_their_own_on_one_page()
	local first, all = read("x.8", ".TH X 8\n.SH NAME\nx \\- y\n.SH SYNOPSIS\n\\fBx\\fR stop\n.SH OPTIONS\n.SS \"x stop [\\fIoptions\\fR]\"\n.PP\n\\fB\\-s\\fR, \\fB\\-\\-soon\\fR\n.RS 4\nSoon.\n.RE\n"
		.. ".SS \"x go [\\fIoptions\\fR]\"\n.PP\n\\fB\\-s\\fR, \\fB\\-\\-slow\\=N\\fR\n.RS 4\nSlowly.\n.RE\n")
	eq(first.words[1], "x")
	local by_name = {}
	for _, command in ipairs(all) do by_name[table.concat(command.words, " ")] = command end
	eq(shown(by_name["x stop"], "--slow"), "none")
	eq(shown(by_name["x stop"], "--soon"), "--soon next")
	eq(shown(by_name["x go"], "--slow"), "--slow equals N:number")
end

function T.names_in_columns_and_after_commas()
	local command = read("x.help", "Usage: x [options]\n\nOptions:\n -v,  --verbose     Print more\n      --quiet       Print less\n -D   --dry         Print only\n")
	eq(shown(command, "--verbose"), "--verbose next")
	eq(shown(command, "--quiet"), "--quiet next")
	eq(shown(command, "--dry"), "--dry next")
	command = read("x.1", ".Dd x\n.Dt X 1\n.Os\n.Sh NAME\n.Nm x\n.Nd y\n.Sh OPTIONS\n.Bl -tag\n.It Fl A , -askpass\nAsks.\n.El\n")
	eq(shown(command, "--askpass"), "--askpass next")
end

function T.completions_for_fish()
	local command, all = read("x.fish", [[
complete -c x -s q -l quiet -d 'Say nothing'
complete -c x -l file -r -d "Read this"
complete -c x -l when -x -a 'always never'
complete -c x -n '__fish_seen_subcommand_from add' -l force
]])
	eq(shown(command, "--quiet"), "--quiet equals")
	eq(shown(command, "--file"), "--file equals value:path")
	eq(command.options[3].names[1].values[1].choices[2], "never")
	eq(table.concat(all[2].words, " "), "x add")
end

function T.a_call_is_refused_if_it_does_not_fit()
	local command = read("x.help", "Usage: x [OPTIONS] FILE\n\nOptions:\n  -n, --count=NUM  how many\n  --color=(always|never)  when\n  -v  more\n")
	local function why(name, values)
		local argument, reason = words.option(command, name, values)
		return argument and table.concat(argument.words, " ") or reason
	end
	eq(why("--count", { 3 }), "--count=3")
	eq(why("-n", { 3 }), "-n 3")
	eq(why("--count", { "three" }), "--count takes a number, not three")
	eq(why("--color", { "maybe" }), "--color takes one of always, never, not maybe")
	eq(why("--count", {}), "--count takes 1 values, not 0")
	eq(why("--missing", {}), "x has no option --missing")
	local _, reason = words.operand("-rf")
	eq(reason, "'-rf' would be taken for an option")
	eq((pcall(words.raw, "a\0b")), false)
end

function T.what_is_written_while_it_works()
	local all = {}
	local reader = output.progress(function(said) all[#all + 1] = said end)
	reader.push("Receiving objects:  45% (9/20)\rReceiving ob")
	reader.push("jects: 100% (20/20), done.\nfatal: it broke\nframe=  10 fps=2.5 time=00:00:01\r")
	reader.finish()
	eq(#all, 4)
	eq(all[1].percent, 45)
	eq(all[1].done, 9)
	eq(all[1].all, 20)
	eq(all[1].is_passing, true)
	eq(all[2].is_passing, false)
	eq(all[3].level, "error")
	eq(all[4].fields.time, "00:00:01")
end

-- What runs programs, and a directory for them, which `apart` takes away again.
local directories = {}
local function programs(walled)
	local problems = {}
	local sockets = support.connections(function(text) problems[#problems + 1] = text end)
	local bwrap = walled and support.program("BWRAP", "bwrap")
	if walled and not bwrap then support.skip("there is no bwrap") end
	local directory = support.directory()
	directories[#directories + 1] = directory
	local commands = runner({ c = support.libc, memory = support.memory, socket = sockets, now_ms = support.now_ms,
		environment = { "HOME=" .. directory.path, "LC_ALL=C", "GIT_CONFIG_NOSYSTEM=1", "PATH=/nonexistent" },
		shut_in = walled and { path = bwrap, reads = { "/nix/store", "/usr", "/lib", "/lib64", "/bin", "/etc" } } or nil })
	local function finish(is_done)
		local last = support.now_ms() + 20000
		while not is_done() do
			assert(support.now_ms() < last, "it doesn't end")
			sockets.wait(100)
			assert(#problems == 0, problems[1])
		end
	end
	-- Runs it to its end, and returns what it wrote, what it said and how it ended.
	local function done(program, call, how, input)
		local got, said, ending = {}, {}, nil
		how.input = input ~= nil
		local run, why, refusal = program:run(call, how, { output = function(bytes) got[#got + 1] = bytes end, said = function(bytes) said[#said + 1] = bytes end, ended = function(e) ending = e end })
		if not run then return nil, why, refusal end
		if input then
			run:write(input)
			run:finish_input()
		end
		finish(function() return ending end)
		return table.concat(got), table.concat(said), ending
	end
	return commands, commands.place(directory.path, "write"), done, finish, directory
end

local function found(name, variable)
	local path = support.program(variable, name)
	if not path then support.skip("there is no " .. name) end
	return assert(support.files.realpath(path))
end

local function open(commands, name, variable)
	-- What it's called decides what many programs do, so not where a link leads.
	return assert(commands.open(found(name, variable):match("^.*/") .. name))
end

-- A program that has its pipes at 3 and 4, also shut in, and also if these are open here.
local function through_3_and_4(walled)
	local commands, place, done = programs(walled)
	local program = open(commands, "sh", "SH")
	local got, _, ending = done(program, words.call("sh", {}, { words.raw("-c"), words.raw("read -r x <&3; echo \"got $x\" >&4; echo lost; exit 7") }), { directory = place, on_pipes_of_its_own = true }, "a line\n")
	eq(got, "got a line\n")
	eq(ending.code, 7)
end
function T.pipes_at_3_and_4() through_3_and_4(false) end
function T.pipes_at_3_and_4_in_a_wall() through_3_and_4(true) end

function T.a_repository_of_git()
	local commands, place, done, _, directory = programs()
	local program = open(commands, "git", "GIT")
	local how = { directory = place, notes_files = true }
	local _, said, ending = done(program, git.init.call({ git.init.quiet() }), how)
	eq(ending.code, 0, said)
	directory.write("-a file", "one\n")
	how.notes_files = nil
	_, said, ending = done(program, git.add.call({ git.add.path(assert(place:child("-a file"))) }), how)
	eq(ending.code, 0, said)
	local who = { "GIT_AUTHOR_NAME=A", "GIT_AUTHOR_EMAIL=a@example.invalid", "GIT_COMMITTER_NAME=A", "GIT_COMMITTER_EMAIL=a@example.invalid" }
	_, said, ending = done(program, git.commit.call({ git.commit.message("First; $(rm) 'it'\n\nmore") }), { directory = place, environment = who })
	eq(ending.code, 0, said)
	-- %x00 is what git writes a zero byte for.
	local format = output.format({ { name = "%s", text = "" }, { name = "%an", text = "" }, { name = "%b", text = "" } }, "%x00")
	local text = done(program, git.log.call({ git.log.z(), git.log.format(format.text) }), how)
	local records = {}
	local reader = output.pieces("\0", function(piece) records[#records + 1] = piece end)
	reader.push(text)
	reader.finish()
	eq(records[1], "First; $(rm) 'it'")
	eq(records[2], "A")
	_, said, ending = done(program, git.log.call({ git.log.text("no-such-branch") }), how)
	eq(ending.code, 128)
	eq(output.said(said, false).level, "error")
end

function T.a_picture_changed_by_graphicsmagick()
	local commands, place, done = programs()
	local program = open(commands, "gm", "GM")
	local convert = gm.convert
	local out = assert(place:child("out.png"))
	local _, said, ending = done(program, convert.call({ convert.size("40x20"), convert.text("xc:red"), convert.rotate("90"), convert.path(out) }), { directory = place, notes_files = true })
	eq(ending.code, 0, said)
	eq(#ending.files.list, 1)
	eq(ending.files.list[1].path, out.path)
	eq(ending.files.list[1].how, "new")
	eq(ending.files.is_whole, true)
	local identify = gm.identify
	eq(done(program, identify.call({ identify.format("%w %h %m"), identify.path(out) }), { directory = place }), "20 40 PNG\n")
end

function T.a_program_that_is_missing_or_not_given()
	local commands, place, done, _, directory = programs()
	local _, _, refusal = commands.open("/nonexistent/program")
	eq(refusal, "missing")
	directory.write("plain", "text")
	local program = assert(commands.open(place.path .. "/plain"))
	local run, _, second = done(program, words.call("plain", {}, {}), { directory = place })
	eq(run, nil)
	eq(second, "not_allowed")
	-- Another one's place.
	local stranger = require("commands.places")().give("/etc", "read")
	_, _, second = done(program, words.call("plain", {}, { { words = { "x" }, places = { stranger } } }), { directory = place })
	eq(second, "not_allowed")
	_, _, second = done(program, words.call("other", {}, {}), { directory = place })
	eq(second, "wrong")
	eq(place:child("../up"), nil)
	eq(place:child("/etc"), nil)
end

function T.much_in_both_directions_and_nothing_waits()
	local commands, place, done = programs()
	local program = open(commands, "cat", "CAT")
	local much = ("0123456789abcdef"):rep(65536 * 3)
	local text, _, ending = done(program, words.call("cat", {}, {}), { directory = place }, much)
	eq(ending.code, 0)
	eq(#text, #much)
	eq(text == much, true)
end

function T.it_can_be_stopped()
	local commands, place, _, finish = programs()
	local program = open(commands, "sleep", "SLEEP")
	local ending
	local run = assert(program:run(words.call("sleep", {}, { words.raw("1000") }), { directory = place }, { ended = function(e) ending = e end }))
	run:stop()
	finish(function() return ending end)
	eq(ending.stopped, true)
	eq(ending.signal, support.libc.SIGTERM)
	eq(ending.code, nil)
end

function T.holding_makes_the_program_wait()
	local commands, place, _, finish = programs()
	local program = open(commands, "yes", "YES")
	local got, ending = 0, nil
	local run = assert(program:run(words.call("yes", {}, {}), { directory = place }, { output = function(bytes) got = got + #bytes end, ended = function(e) ending = e end }))
	finish(function() return got > 0 end)
	run:hold()
	local before, from = got, support.now_ms()
	finish(function() return support.now_ms() - from > 100 end)
	eq(got, before)
	run:go_on()
	finish(function() return got > before end)
	run:stop()
	finish(function() return ending end)
	eq(ending.stopped, true)
end

function T.shut_in_it_sees_only_what_it_was_given()
	local commands, place, done, _, directory = programs(true)
	directory.write("given", "inside\n")
	local program = open(commands, "cat", "CAT")
	local given = assert(place:child("given"))
	eq(done(program, words.call("cat", {}, { { words = { given.path }, places = { given } } }), { directory = place }), "inside\n")
	local _, said, ending = done(program, words.call("cat", {}, { words.raw(support.root .. "/tests/run.lua") }), { directory = place })
	eq(ending.code, 1)
	eq(said:find("No such file", 1, true) ~= nil, true, said)
end

function T.given_one_thing_it_does_not_see_what_is_beside_it()
	local commands, place, done, _, directory = programs(true)
	directory.write("given", "inside\n")
	directory.write("beside", "secret\n")
	support.run(5, "mkdir", directory.path .. "/work")
	local program = open(commands, "sh", "SH")
	local given, work = assert(place:only("given", "read")), assert(place:only("work", "write"))
	local function run(script) return done(program, words.call("sh", {}, { words.raw("-c"), words.raw(script), words.raw("sh"), { words = { given.path }, places = { given } } }), { directory = work }) end
	local got, said = run('read x < "$1"; echo "$x"')
	eq(got, "inside\n", said)
	eq(select(3, run('read x < "${1%given}beside"')).code ~= 0, true)
	assert(select(3, run('echo x > "$1"')).code ~= 0)
	eq(directory.read("given"), "inside\n")
	eq(select(3, run("echo x > made")).code, 0)
	eq(directory.read("work/made"), "x\n")
	eq(given:only("x", "write"), nil)
	eq(place:only("../up", "read"), nil)
end

function T.limits_of_memory_and_time()
	for _, walled in ipairs({ false, true }) do
		local commands, place, done = programs(walled)
		local program = open(commands, "sh", "SH")
		local function run(script, limits) return select(3, done(program, words.call("sh", {}, { words.raw("-c"), words.raw(script) }), { directory = place, limits = limits })) end
		-- A variable of 2^24 letters
		local grow = "a=x; i=0; while [ $i -lt 24 ]; do a=$a$a; i=$((i+1)); done; exit 0"
		eq(run(grow, { memory_bytes = 2 ^ 30 }).code, 0)
		eq(run(grow, { memory_bytes = 2 ^ 24 }).code ~= 0, true)
		local ending = run("while :; do :; done", { memory_bytes = 2 ^ 30, seconds = 0.3 })
		eq(ending.is_too_long, true)
		eq(ending.stopped, false)
		eq(ending.ms >= 300 and ending.ms < 5000, true, ending.ms)
		eq(run("exit 3", { memory_bytes = 2 ^ 30, seconds = 60 }).code, 3)
	end
end

function T.the_pages_that_are_installed()
	local git_path = found("git", "GIT")
	local directory = git_path:gsub("/bin/[^/]*$", "") .. "/share/man"
	if not support.files.kind(directory .. "/man1") then support.skip("git has no manual") end
	local pages = manuals({ files = support.files, decompress = support.zlib.decompress, directories = { directory } })
	local commands, problems = pages.read("git")
	eq(#problems, 0)
	eq(#commands > 100, true)
	for _, command in ipairs(commands) do
		if table.concat(command.words, " ") == "git log" then eq(shown(command, "--max-count"), "--max-count equals number:number") end
	end
end

function T.blocks_keep_text_and_fonts_together()
	local text, fonts = blocks.tidy("  a  bc ", "RRBRRIIR")
	eq(text, "a bc")
	eq(#fonts, #text)
end

for name, test in pairs(T) do
	T[name] = function()
		local ok, trouble = pcall(test)
		for _, directory in ipairs(directories) do directory.remove() end
		directories = {}
		if not ok then error(trouble, 0) end
	end
end

return T
