-- tests/kept.lua: the written steps of kept_steps.lua once more, with what kept_test.lua has only a likeness of: files in a folder, cache.lua over a folder of its
-- own, and check.lua --workers with real processes. After each step, a check with what the steps before kept, and one with that and two more processes, have to
-- print what a check without a cache prints. The first step also from an empty cache. Fails if any differs or doesn't end.
local outside = ...
local programs = outside.programs()
local listed = require("annotated_lua.listed")

-- What kept_test.lua prints: "==== <label>" begins a step, and "=== <path>" a file that it changes, unless " gone" follows. An empty label is written once every step was.
local steps, is_whole = {}, false
do
	local step, lines
	for line in programs.run_or_fail(programs.create_annotated_lua_command({ "tests/kept_test.lua", "trees" }), { output = "text" }):gmatch("([^\n]*)\n") do
		local label, path = line:match("^==== (.*)$"), line:match("^=== (.*)$")
		if label then
			step, lines = { label = label, files = {}, gone = {} }, nil
			if label == "" then is_whole = true else steps[#steps + 1] = step end
		elseif path then
			local gone = path:match("^(.*) gone$")
			lines = not gone and {} or nil
			if gone then step.gone[#step.gone + 1] = gone else step.files[path] = lines end
		elseif lines then lines[#lines + 1] = line .. "\n" end
	end
end

return programs.with_temporary_folder(function(work)
	local tree, failures, label, alone = work .. "/tree", 0, nil, nil
	programs.make_dirs(tree .. "/data/conventions")
	-- check.lua reads them. All functions without declared types , all undeclared interfaces and all loaded implementations are errors here, so what is kept of them shows in what is printed.
	programs.replace_file(tree .. "/data/conventions/undeclared_functions.txt", "")
	programs.replace_file(tree .. "/data/conventions/undeclared_interfaces.txt", "")
	programs.replace_file(tree .. "/data/conventions/loaded_implementations.txt", "")
	-- What check.lua prints of the tree, without the time it took. cache: a folder's name, or nil for none
	local function check(cache, ...)
		local words = { "check.lua", ... }
		words[#words + 1] = "--all"
		local code, text = programs.run(programs.create_annotated_lua_command(words), { working_directory = tree, input = listed(programs.files, tree, function(path) return path:find("%.lua$") end),
			output = "text", stderr = { work .. "/said" }, timeout_seconds = 60, environment_changes = cache and { XDG_CACHE_HOME = work .. "/" .. cache } or { XDG_CACHE_HOME = false, HOME = false } })
		return (programs.read_file(work .. "/said") .. text):gsub(" errors, [%d.]* s;", " errors;") .. "ends with " .. code
	end
	-- Compares it with what the check without a cache printed
	local function same(which, printed)
		if printed ~= alone then
			failures = failures + 1
			outside.print(("FAIL %s, %s\n---- without a cache\n%s\n---- %s\n%s"):format(label, which, alone, which, printed))
		end
	end
	for number, step in ipairs(steps) do
		label = step.label
		for path, lines in pairs(step.files) do
			programs.make_dirs(tree .. "/" .. path:match("^(.*)/"))
			programs.replace_file(tree .. "/" .. path, table.concat(lines))
		end
		for _, path in ipairs(step.gone) do programs.remove_all(tree .. "/" .. path) end
		alone = check(nil)
		if number == 1 then
			same("with an empty cache", check("empty"))
			same("with an empty cache and processes", check("processes", "--workers", "2"))
		end
		same("with what is kept", check("kept"))
		same("with what is kept and processes", check("both", "--workers", "2"))
	end
	outside.print(("kept, with real files and processes: %d steps, %d failures"):format(#steps, failures))
	return failures == 0 and is_whole
end)
