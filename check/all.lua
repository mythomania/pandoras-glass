-- all.lua: checks the repository: the syntax and names of all Lua files, and at the same time the types of those that repository.lua lists for it. Also
-- compiles the modules that a web page uses to JavaScript, as page/build does. Prints what each part found once it is done, and fails if there is any error.
-- all.lua [--check]: before that, it formats all Lua files, if repository.lua says that formatting is on. --check: it changes none, and fails if one isn't formatted.
local outside = ...
local programs = outside.programs()
local listed = require("listed")

-- A run takes up to 2 GB of memory and three cores, so at most two run at a time on a computer, whichever checkouts they are in. The others wait.
-- CHECK_WORKERS: so many more processes check types at the same time, each on a core of its own with up to 0.6 GB. Without it there are none.
programs.lock_of_user("everything-check", 2)

local files = listed(programs.files, programs.root, function(path) return path:find("%.lua$") or path:find("^page/.*%.js$") end)
-- Alone, as the others read what it writes.
local is_formatted = programs.run(programs.checking({ "format.lua", "--all", unpack(outside.arguments) }), { at = programs.root, input = files }) == 0

local jobs = {}
-- The last one guards conventions.lua. The three before it guard the checker itself: programs that it once let through unsoundly or that it has to judge in a known way, and whether what it keeps
-- between runs, or other processes, change what it prints. check/tests/all.lua has the rest.
for _, words in ipairs({ { "check.lua", "--workers", ("%d"):format(tonumber(programs.get("CHECK_WORKERS")) or 1), "--all" }, { "check_names.lua" }, { "to_js.lua", "--page", "--check", "entry=lua/in_vscode/extension.lua:activate" },
	{ "tests/attack_test.lua" }, { "tests/known_test.lua" }, { "tests/kept_test.lua" }, { "tests/conventions_test.lua" } }) do
	jobs[#jobs + 1] = { name = words[1], words = programs.checking(words), how = { at = programs.root, input = files, output = "text", said = "output" } }
end
-- tests/run.lua runs only those that a change can have affected. tests/all.lua has those that are slow or need the development shell. They run on Linux only.
if programs.os == "Linux" then
	for _, name in ipairs(programs.names(programs.root .. "/tests", "_test%.lua$")) do
		local own = name:gsub("_test%.lua$", "")
		jobs[#jobs + 1] = { name = own, words = programs.luajit({ programs.root .. "/tests/run.lua", own }), how = { at = programs.root, input = "", output = "text", said = "output" } }
	end
end
local all_good = programs.each(jobs, 3, function(job, code, text)
	outside.print((text:gsub("\n+$", "")))
	if code > 128 then outside.print(("%s was killed by signal %d, perhaps for want of memory: nothing is known about its part"):format(job.name, code - 128)) end
end)
return all_good and is_formatted
