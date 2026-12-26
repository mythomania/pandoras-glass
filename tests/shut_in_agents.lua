-- Coding agents for tests: the real programs, each in a world of its own (bubblewrap) that has no network, no home and no settings but a directory of the test, and in which the service
-- of the model is a stand-in (tests/made_up_models.lua). So they can't use anybody's account, whatever they try.
--
--   shut_in(world, support, name, variable, environment) -> { own: the directory, which has "home" and "project"; path: of the program to start, which is shut in; environment: what it needs;
--     asked(): what the stand-in was asked, as a text }
--     environment(own_path) -> a list of "NAME=value" besides; the stand-in listens on PORT
local M = {}
M.PORT = 2000

local function quoted(word) return "'" .. word:gsub("'", "'\\''") .. "'" end

function M.shut_in(world, support, name, variable, environment)
	local wall, shell, program = world.need("bwrap", "BWRAP"), world.need("bash", "BASH_PROGRAM"), world.need(name, variable)
	local own = world.directory()
	local at = assert(support.files.realpath(own.path))
	support.run(5, "mkdir", at .. "/home", at .. "/project", at .. "/bin")
	local words = { wall, "--unshare-all", "--die-with-parent", "--clearenv", "--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp" }
	local function add(...) for _, word in ipairs({ ... }) do words[#words + 1] = word end end
	for _, path in ipairs({ "/nix", "/bin", "/usr", "/lib", "/lib64" }) do add("--ro-bind-try", path, path) end
	add("--ro-bind", assert(support.files.realpath(support.root)), "/everything", "--bind", at, at)
	-- Where a shell and the ordinary programs are, for what the agent runs.
	add("--setenv", "HOME", at .. "/home", "--setenv", "PATH", shell:match("^(.*)/") .. ":" .. world.need("cat", "CAT_PROGRAM"):match("^(.*)/"), "--setenv", "LANG", "C.UTF-8", "--setenv", "SHELL", shell)
	for _, one in ipairs(environment(at)) do add("--setenv", one:match("^([^=]*)=(.*)$")) end
	add("--chdir", at .. "/project", shell, "-c", ([[/everything/bin/luajit /everything/tests/made_up_models.lua %d %s & n=0; until [ $((n+=1)) -gt 100000 ] || (: < /dev/tcp/127.0.0.1/%d) 2>/dev/null; do :; done; exec "$@"]]):format(M.PORT, quoted(at .. "/asked"), M.PORT), "sh", program)
	for i, word in ipairs(words) do words[i] = quoted(word) end
	own.write("bin/" .. name, "#!" .. shell .. "\nexec " .. table.concat(words, " ") .. ' "$@"\n')
	support.run(5, "chmod", "+x", at .. "/bin/" .. name)
	return { own = own, at = at, path = at .. "/bin/" .. name, asked = function() return support.read(at .. "/asked") or "" end }
end

return M
